-- Target database design (Phase 0). PostgreSQL 16+ with PostGIS and btree_gist.
--
-- This is a DESIGN document that is kept executable so that it can be checked,
-- not a Flyway migration. Each phase copies its own tables into a new
-- migration under backend/van-marketplace-api/src/main/resources/db/migration.
-- From then on the migrations are the source of truth.
--
-- Conventions
--   * UUID primary keys, TIMESTAMPTZ for every instant, DATE for service days.
--   * Money is NUMERIC(12,2) in LKR. Never floating point.
--   * Statuses are TEXT with a CHECK, because adding a value to a CHECK is a
--     simpler migration than changing a PostgreSQL enum type.
--   * Triggers are the last line of defence. Services check the same rules
--     first so that users get a clear error message.

CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE FUNCTION forbid_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = 'restrict_violation';
END $$;

-- ===================================================================== identity, users
CREATE TABLE users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  phone text UNIQUE CHECK (phone ~ '^\+[1-9][0-9]{7,14}$'),
  email text,
  password_hash text,
  full_name text,
  locale text NOT NULL DEFAULT 'en' CHECK (locale IN ('ta','si','en')),
  status text NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','SUSPENDED','CLOSED')),
  created_at timestamptz NOT NULL DEFAULT now(),
  nic_sealed text, nic_fingerprint text, nic_ending text CHECK (length(nic_ending) = 4),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (phone IS NOT NULL OR email IS NOT NULL),
  CONSTRAINT nic_complete CHECK (num_nonnulls(nic_sealed, nic_fingerprint, nic_ending) IN (0, 3))
);
CREATE UNIQUE INDEX users_email_key ON users (lower(email));
CREATE INDEX users_nic_idx ON users (nic_fingerprint) WHERE nic_fingerprint IS NOT NULL;
COMMENT ON COLUMN users.nic_sealed IS 'Number of the identity card, encrypted by the server. Optional.';
COMMENT ON COLUMN users.nic_fingerprint IS 'Finds the number without storing it in clear. The old and the new form of one number have the same fingerprint. Not unique, because a number can be mistyped.';
COMMENT ON COLUMN users.nic_ending IS 'The last four characters. Nothing more of the number is ever shown.';
COMMENT ON TABLE users IS 'One account per person, whatever roles they hold.';
COMMENT ON COLUMN users.phone IS 'E.164 format, for example +94771234567.';
COMMENT ON COLUMN users.password_hash IS 'Argon2id or bcrypt. Null for accounts that only use OTP.';

CREATE TABLE roles (
  code text PRIMARY KEY,
  description text NOT NULL
);
COMMENT ON TABLE roles IS 'PASSENGER, OWNER, DRIVER, SUPPORT, FINANCE, ADMIN. One user can be both owner and driver.';
INSERT INTO roles VALUES
  ('PASSENGER','Books trips'),('OWNER','Runs a company account with its vans, drivers and money'),('DRIVER','Drives assigned trips'),
  ('SUPPORT','Handles tickets and disputes'),('FINANCE','Handles refunds and settlements'),('ADMIN','Full administration');

CREATE TABLE user_roles (
  user_id uuid NOT NULL REFERENCES users,
  role_code text NOT NULL REFERENCES roles,
  granted_by uuid REFERENCES users,
  granted_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, role_code)
);
COMMENT ON TABLE user_roles IS 'Roles held by each user.';

CREATE TABLE otp_challenges (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  phone text NOT NULL,
  purpose text NOT NULL CHECK (purpose IN ('LOGIN','REGISTER','PHONE_CHANGE','STEP_UP')),
  code_hash text NOT NULL,
  attempts smallint NOT NULL DEFAULT 0,
  expires_at timestamptz NOT NULL,
  consumed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX otp_challenges_phone_idx ON otp_challenges (phone, created_at DESC);
COMMENT ON TABLE otp_challenges IS 'One-time codes, stored hashed. rate_limits limits how many are sent.';

CREATE TABLE refresh_tokens (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users,
  family_id uuid NOT NULL,
  token_hash text NOT NULL UNIQUE,
  device_label text,
  second_factor boolean NOT NULL DEFAULT false,
  expires_at timestamptz NOT NULL,
  rotated_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX refresh_tokens_family_idx ON refresh_tokens (family_id);
CREATE INDEX refresh_tokens_user_idx ON refresh_tokens (user_id);
COMMENT ON TABLE refresh_tokens IS 'Rotating refresh tokens. Reuse of a rotated token revokes its whole family.';
COMMENT ON COLUMN refresh_tokens.second_factor IS 'True after a login with password and second factor. Staff roles count only in such sessions.';

CREATE TABLE second_factors (
  user_id uuid PRIMARY KEY REFERENCES users,
  secret_encrypted bytea NOT NULL,
  confirmed_at timestamptz,
  last_used_step bigint NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE second_factors IS 'Authenticator app secrets of staff, encrypted by the application. last_used_step stops a code from being used twice.';

CREATE TABLE staff_invitations (
  user_id uuid PRIMARY KEY REFERENCES users,
  token_hash text NOT NULL UNIQUE,
  expires_at timestamptz NOT NULL,
  created_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (user_id <> created_by)
);
CREATE INDEX staff_invitations_created_by_idx ON staff_invitations (created_by);
COMMENT ON TABLE staff_invitations IS 'Links with which staff choose their password, for the first time or after they lost it. A row is deleted when its link was used. Only a hash of the link is stored.';

CREATE TABLE rate_limits (
  bucket text PRIMARY KEY,
  hits integer NOT NULL,
  resets_at timestamptz NOT NULL
);
CREATE INDEX rate_limits_resets_idx ON rate_limits (resets_at);
COMMENT ON TABLE rate_limits IS 'Counters that limit SMS codes and logins. Kept here so that the limits also hold when Redis is away. Buckets hold a hash, never a phone number or address.';

-- ===================================================================== owners
CREATE TABLE owners (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL UNIQUE REFERENCES users,
  owner_type text NOT NULL CHECK (owner_type IN ('INDIVIDUAL','BUSINESS')),
  display_name text NOT NULL,
  legal_name text NOT NULL,
  business_registration_no text,
  identity_number_encrypted text,
  contact_phone text NOT NULL,
  address text,
  town text,
  car_sharing_only boolean NOT NULL DEFAULT false,
  verification_status text NOT NULL DEFAULT 'DRAFT'
    CHECK (verification_status IN ('DRAFT','PENDING','MORE_INFO','VERIFIED','REJECTED','SUSPENDED')),
  submitted_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE owners IS 'The company account of a van owner, also for a person with one van. It holds any number of vans and drivers, and receives all earnings. Tenancy boundary for vehicles, drivers, trips and money.';
COMMENT ON COLUMN owners.user_id IS 'The login. One person has one owner account.';
COMMENT ON COLUMN owners.car_sharing_only IS 'Registered only to share a private car, so the address and its proof were not asked for. Such an owner cannot offer van trips.';
COMMENT ON COLUMN owners.display_name IS 'The name customers see, for example Nila Travels.';

CREATE TABLE owner_documents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  document_type text NOT NULL
    CHECK (document_type IN ('IDENTITY_FRONT','IDENTITY_BACK','BUSINESS_REGISTRATION','ADDRESS_PROOF','BANK_PROOF','OTHER')),
  storage_key text NOT NULL UNIQUE,
  content_type text NOT NULL,
  expires_on date,
  status text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','ACCEPTED','REJECTED','EXPIRED')),
  uploaded_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX owner_documents_owner_idx ON owner_documents (owner_id);
COMMENT ON TABLE owner_documents IS 'Private S3 object keys for business documents. Files are never public.';

CREATE TABLE owner_verification_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  from_status text, to_status text NOT NULL,
  reason text, decided_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX owner_verification_history_owner_idx ON owner_verification_history (owner_id, created_at);
COMMENT ON TABLE owner_verification_history IS 'Append-only owner verification decisions.';

CREATE TABLE owner_bank_accounts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  bank_code text NOT NULL, branch_code text NOT NULL, branch_name text NOT NULL,
  holder_name text NOT NULL,
  account_number_encrypted text NOT NULL,
  account_last4 char(4) NOT NULL,
  account_fingerprint text NOT NULL,
  proof_storage_key text NOT NULL,
  status text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','VERIFIED','REJECTED','REPLACED')),
  verification_method text CHECK (verification_method IN ('DOCUMENT','TEST_TRANSFER','BANK_API')),
  verified_by uuid REFERENCES users,
  decided_at timestamptz, reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, owner_id),
  CHECK (status NOT IN ('VERIFIED','REPLACED') OR (verification_method IS NOT NULL AND verified_by IS NOT NULL AND decided_at IS NOT NULL)),
  CHECK (status <> 'REJECTED' OR (reason IS NOT NULL AND decided_at IS NOT NULL))
);
CREATE UNIQUE INDEX one_verified_bank_account ON owner_bank_accounts (owner_id) WHERE status = 'VERIFIED';
CREATE UNIQUE INDEX one_pending_bank_account ON owner_bank_accounts (owner_id) WHERE status = 'PENDING';
CREATE INDEX owner_bank_accounts_fingerprint_idx ON owner_bank_accounts (account_fingerprint);
COMMENT ON COLUMN owner_bank_accounts.account_fingerprint IS 'A keyed hash. It shows when another company uses the same account, without revealing the number.';
COMMENT ON TABLE owner_bank_accounts IS 'Where earnings are paid. New details are a new row that must be verified again; the earlier account stays in use until then.';
COMMENT ON COLUMN owner_bank_accounts.account_number_encrypted IS 'Encrypted by the application before storage. Screens show only the last four digits.';
COMMENT ON COLUMN owner_bank_accounts.proof_storage_key IS 'Private S3 object key of the bank book page or statement.';

-- ===================================================================== drivers
CREATE TABLE drivers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  user_id uuid REFERENCES users,
  full_name text NOT NULL,
  phone text NOT NULL,
  email text,
  address text,
  identity_document_ref text,
  licence_number text,
  licence_class text,
  licence_expires_on date,
  verification_status text NOT NULL DEFAULT 'DRAFT'
    CHECK (verification_status IN ('DRAFT','PENDING','MORE_INFO','VERIFIED','REJECTED')),
  submitted_at timestamptz,
  account_status text NOT NULL DEFAULT 'ACTIVE' CHECK (account_status IN ('ACTIVE','SUSPENDED','INACTIVE')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, owner_id),
  CHECK (verification_status IN ('DRAFT','REJECTED')
    OR (user_id IS NOT NULL AND licence_number IS NOT NULL AND licence_expires_on IS NOT NULL)),
  CHECK (verification_status <> 'VERIFIED' OR licence_class IS NOT NULL)
);
CREATE INDEX drivers_owner_idx ON drivers (owner_id);
CREATE UNIQUE INDEX one_company_per_driver ON drivers (user_id) WHERE account_status <> 'INACTIVE';
CREATE UNIQUE INDEX one_invitation_per_phone ON drivers (phone) WHERE account_status <> 'INACTIVE';
CREATE UNIQUE INDEX one_driver_per_licence ON drivers (licence_number) WHERE account_status <> 'INACTIVE';
COMMENT ON COLUMN drivers.user_id IS 'The own login of the driver. The same user as the owner when the owner drives. Empty until the driver has signed in for the first time.';
COMMENT ON TABLE drivers IS 'A driver of one company. Drivers have no bank account or earnings here; the company receives the money. Suspension is separate from verification so that lifting it restores the earlier decision.';
COMMENT ON COLUMN drivers.licence_class IS 'What the admin read on the licence when it was approved.';
COMMENT ON COLUMN drivers.identity_document_ref IS 'Encrypted by the application before storage. Never returned by public APIs.';

CREATE TABLE driver_documents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  driver_id uuid NOT NULL REFERENCES drivers,
  document_type text NOT NULL CHECK (document_type IN ('IDENTITY','LICENCE_FRONT','LICENCE_BACK','PHOTO','OTHER')),
  storage_key text NOT NULL UNIQUE,
  content_type text NOT NULL,
  expires_on date,
  status text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','ACCEPTED','REJECTED','EXPIRED')),
  uploaded_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX driver_documents_driver_idx ON driver_documents (driver_id);
COMMENT ON TABLE driver_documents IS 'Private S3 object keys for identity and licence documents.';

CREATE TABLE driver_verification_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  driver_id uuid NOT NULL REFERENCES drivers,
  from_status text, to_status text NOT NULL,
  reason text, decided_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX driver_verification_history_driver_idx ON driver_verification_history (driver_id, created_at);
COMMENT ON TABLE driver_verification_history IS 'Append-only verification and suspension decisions for drivers.';

CREATE TABLE driver_availability (
  driver_id uuid PRIMARY KEY REFERENCES drivers,
  state text NOT NULL DEFAULT 'AVAILABLE'
    CHECK (state IN ('AVAILABLE','ASSIGNED','ON_TRIP','UNAVAILABLE','SUSPENDED','INACTIVE')),
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE driver_availability IS 'Current state for display and filtering. Eligibility is always decided from assignments and unavailability periods, never from this cached state.';

CREATE TABLE driver_unavailability (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  driver_id uuid NOT NULL REFERENCES drivers,
  period tstzrange NOT NULL CHECK (NOT isempty(period)),
  reason text,
  created_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  EXCLUDE USING gist (driver_id WITH =, period WITH &&)
);
COMMENT ON TABLE driver_unavailability IS 'Leave and other periods when a driver must not be assigned.';

-- ===================================================================== vehicle catalogue
CREATE TABLE vehicle_brands (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  active boolean NOT NULL DEFAULT true
);
CREATE UNIQUE INDEX vehicle_brands_name_key ON vehicle_brands (lower(name));
COMMENT ON TABLE vehicle_brands IS 'Manufacturers, for example Toyota.';

CREATE TABLE vehicle_categories (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL UNIQUE,
  name text NOT NULL, name_ta text, name_si text,
  min_passenger_seats smallint NOT NULL,
  max_passenger_seats smallint NOT NULL,
  sort_order smallint NOT NULL DEFAULT 0,
  active boolean NOT NULL DEFAULT true,
  CHECK (min_passenger_seats > 0 AND max_passenger_seats >= min_passenger_seats)
);
COMMENT ON TABLE vehicle_categories IS 'Marketplace search classes, not manufacturer specifications. Ranges overlap on purpose, so a category is chosen and never derived from the seat count.';

CREATE TABLE vehicle_models (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES vehicle_brands,
  name text NOT NULL,
  local_aliases text[] NOT NULL DEFAULT '{}',
  active boolean NOT NULL DEFAULT true
);
CREATE UNIQUE INDEX vehicle_models_name_key ON vehicle_models (brand_id, lower(name));
COMMENT ON TABLE vehicle_models IS 'Models under a brand.';
COMMENT ON COLUMN vehicle_models.local_aliases IS 'Names people search for in Sri Lanka, such as "Dolphin" or "KDH".';

CREATE TABLE vehicle_variants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  model_id uuid NOT NULL REFERENCES vehicle_models,
  model_code text CHECK (model_code = upper(model_code)),
  name text NOT NULL,
  body_type text,
  roof_type text,
  suggested_category_id uuid REFERENCES vehicle_categories,
  reference_passenger_seats smallint CHECK (reference_passenger_seats > 0),
  capacity_status text NOT NULL DEFAULT 'UNKNOWN' CHECK (capacity_status IN ('UNKNOWN','REQUIRES_VERIFICATION','REFERENCE_ONLY')),
  code_verified boolean NOT NULL DEFAULT false,
  source_note text,
  active boolean NOT NULL DEFAULT true,
  CHECK ((capacity_status = 'REFERENCE_ONLY') = (reference_passenger_seats IS NOT NULL)),
  CHECK (reference_passenger_seats IS NULL OR source_note IS NOT NULL),
  CHECK (NOT code_verified OR (model_code IS NOT NULL AND source_note IS NOT NULL))
);
CREATE UNIQUE INDEX vehicle_variants_key ON vehicle_variants (model_id, model_code, lower(name)) NULLS NOT DISTINCT;
COMMENT ON TABLE vehicle_variants IS 'Model codes and variants. A capacity here is a hint only and is never copied to a vehicle.';
COMMENT ON COLUMN vehicle_variants.source_note IS 'Where the seat number or the confirmed code comes from. Required for both.';

CREATE TABLE vehicle_features (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL UNIQUE,
  feature_group text NOT NULL CHECK (feature_group IN ('CLIMATE','COMFORT','SAFETY','DRIVING','CONNECTIVITY','PASSENGER')),
  name text NOT NULL, name_ta text, name_si text,
  value_type text NOT NULL DEFAULT 'BOOLEAN' CHECK (value_type IN ('BOOLEAN','NUMBER','TEXT')),
  active boolean NOT NULL DEFAULT true
);
COMMENT ON TABLE vehicle_features IS 'Configurable features. Values are recorded per vehicle, never per model code.';

-- ===================================================================== vehicles
CREATE TABLE vehicles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  variant_id uuid NOT NULL REFERENCES vehicle_variants,
  category_id uuid NOT NULL REFERENCES vehicle_categories,
  registration_number text NOT NULL,
  body_type text, roof_type text,
  manufacture_year smallint CHECK (manufacture_year BETWEEN 1950 AND 2100),
  fuel_type text, transmission text, colour text,
  air_conditioned boolean NOT NULL,
  luggage_capacity_note text,
  luggage_pieces smallint CHECK (luggage_pieces >= 0),
  declared_passenger_seats smallint NOT NULL CHECK (declared_passenger_seats > 0),
  document_passenger_seats smallint CHECK (document_passenger_seats > 0),
  verified_passenger_seats smallint CHECK (verified_passenger_seats > 0),
  document_count_includes_driver boolean,
  verification_status text NOT NULL DEFAULT 'DRAFT'
    CHECK (verification_status IN ('DRAFT','PENDING','MORE_INFO','VERIFIED','REJECTED')),
  check_message text,
  submitted_at timestamptz,
  operating_status text NOT NULL DEFAULT 'ACTIVE' CHECK (operating_status IN ('ACTIVE','UNAVAILABLE','SUSPENDED','RETIRED')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, owner_id),
  CHECK (verification_status <> 'VERIFIED' OR (verified_passenger_seats IS NOT NULL AND document_passenger_seats IS NOT NULL)),
  CHECK (verified_passenger_seats <= document_passenger_seats)
);
CREATE INDEX vehicles_owner_idx ON vehicles (owner_id);
CREATE UNIQUE INDEX one_vehicle_per_registration ON vehicles (registration_number) WHERE operating_status <> 'RETIRED';
CREATE INDEX vehicles_search_idx ON vehicles (category_id, variant_id) WHERE verification_status = 'VERIFIED' AND operating_status = 'ACTIVE';
COMMENT ON COLUMN vehicles.check_message IS 'What the last check asked for, shown to the company.';
COMMENT ON TABLE vehicles IS 'Individual registered vehicles. All seat counts exclude the driver.';
COMMENT ON COLUMN vehicles.declared_passenger_seats IS 'What the owner says, excluding the driver.';
COMMENT ON COLUMN vehicles.document_passenger_seats IS 'What the registration document supports, converted to exclude the driver.';
COMMENT ON COLUMN vehicles.verified_passenger_seats IS 'What an admin approved. The only figure that limits sales.';
COMMENT ON COLUMN vehicles.document_count_includes_driver IS 'Whether the printed figure on the document counted the driver, kept so that the conversion can be re-checked.';

CREATE TABLE vehicle_feature_values (
  vehicle_id uuid NOT NULL REFERENCES vehicles,
  feature_id uuid NOT NULL REFERENCES vehicle_features,
  value text NOT NULL DEFAULT 'true',
  PRIMARY KEY (vehicle_id, feature_id)
);
CREATE INDEX vehicle_feature_values_feature_idx ON vehicle_feature_values (feature_id);
COMMENT ON TABLE vehicle_feature_values IS 'Features of one actual vehicle.';

CREATE TABLE vehicle_seat_layouts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_id uuid NOT NULL REFERENCES vehicles,
  version integer NOT NULL,
  row_count smallint NOT NULL CHECK (row_count > 0),
  column_count smallint NOT NULL CHECK (column_count > 0),
  is_current boolean NOT NULL DEFAULT false,
  created_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (vehicle_id, version)
);
CREATE UNIQUE INDEX vehicle_seat_layouts_current_key ON vehicle_seat_layouts (vehicle_id) WHERE is_current;
COMMENT ON TABLE vehicle_seat_layouts IS 'Versioned layouts. A change creates a new version, so old trips keep the layout they were sold with.';

CREATE TABLE vehicle_seats (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  layout_id uuid NOT NULL REFERENCES vehicle_seat_layouts,
  label text NOT NULL,
  row_no smallint NOT NULL, column_no smallint NOT NULL,
  ladies_designated boolean NOT NULL DEFAULT false,
  closed boolean NOT NULL DEFAULT false,
  UNIQUE (layout_id, label),
  UNIQUE (layout_id, row_no, column_no)
);
COMMENT ON COLUMN vehicle_seats.closed IS 'The owner does not sell this seat.';
COMMENT ON TABLE vehicle_seats IS 'Passenger seats only. The driver seat is drawn by the UI and has no row here.';

CREATE TABLE vehicle_images (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_id uuid NOT NULL REFERENCES vehicles,
  storage_key text NOT NULL UNIQUE,
  view_type text NOT NULL CHECK (view_type IN ('FRONT','BACK','LEFT','RIGHT','INSIDE_FRONT','INSIDE_SEATS')),
  sort_order smallint NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX one_image_per_view ON vehicle_images (vehicle_id, view_type);
COMMENT ON TABLE vehicle_images IS 'Marketplace photos.';

CREATE TABLE vehicle_documents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_id uuid NOT NULL REFERENCES vehicles,
  document_type text NOT NULL CHECK (document_type IN ('REGISTRATION','REVENUE_LICENCE','INSURANCE','FITNESS','PASSENGER_PERMIT','OTHER')),
  storage_key text NOT NULL UNIQUE,
  content_type text NOT NULL,
  expires_on date,
  status text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','ACCEPTED','REJECTED','EXPIRED')),
  uploaded_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX vehicle_documents_vehicle_idx ON vehicle_documents (vehicle_id);
CREATE INDEX vehicle_documents_expiry_idx ON vehicle_documents (expires_on) WHERE status = 'ACCEPTED';
COMMENT ON TABLE vehicle_documents IS 'Private S3 object keys. The list of documents required to publish is configuration, pending legal advice.';

CREATE TABLE vehicle_verification_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_id uuid NOT NULL REFERENCES vehicles,
  from_status text, to_status text NOT NULL,
  declared_passenger_seats smallint, document_passenger_seats smallint, verified_passenger_seats smallint,
  layout_id uuid REFERENCES vehicle_seat_layouts,
  reason text, decided_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX vehicle_verification_history_vehicle_idx ON vehicle_verification_history (vehicle_id, created_at);
COMMENT ON TABLE vehicle_verification_history IS 'Append-only history of status, capacity and layout changes.';

CREATE TABLE vehicle_driver_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL,
  vehicle_id uuid NOT NULL,
  driver_id uuid NOT NULL,
  assignment_role text NOT NULL CHECK (assignment_role IN ('PRIMARY','BACKUP')),
  effective tstzrange NOT NULL CHECK (NOT isempty(effective)),
  assigned_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  FOREIGN KEY (driver_id, owner_id) REFERENCES drivers (id, owner_id),
  CONSTRAINT one_primary_driver_at_a_time EXCLUDE USING gist (vehicle_id WITH =, effective WITH &&) WHERE (assignment_role = 'PRIMARY'),
  CONSTRAINT main_driver_of_one_vehicle EXCLUDE USING gist (driver_id WITH =, effective WITH &&) WHERE (assignment_role = 'PRIMARY'),
  CONSTRAINT one_role_per_driver_at_a_time EXCLUDE USING gist (vehicle_id WITH =, driver_id WITH =, effective WITH &&)
);
CREATE INDEX vehicle_driver_assignments_driver_idx ON vehicle_driver_assignments (driver_id);
COMMENT ON TABLE vehicle_driver_assignments IS 'The main driver of each vehicle, and optional backup drivers. It does not reserve anyone for a trip.';

-- ===================================================================== locations, routes
CREATE TABLE locations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  parent_id uuid REFERENCES locations,
  owner_id uuid REFERENCES owners,
  location_type text NOT NULL CHECK (location_type IN ('PROVINCE','DISTRICT','TOWN','AIRPORT','BUS_STAND','LANDMARK','STOP')),
  name_en text NOT NULL, name_ta text, name_si text,
  aliases text NOT NULL DEFAULT '',
  geo geography(Point,4326),
  geo_source text CHECK (geo_source IN ('GEONAMES','ESTIMATE','TOWN','COMPANY','ADMIN')),
  featured boolean NOT NULL DEFAULT false,
  active boolean NOT NULL DEFAULT true,
  search_text text NOT NULL GENERATED ALWAYS AS
    (lower(name_en || ' ' || coalesce(name_ta, '') || ' ' || coalesce(name_si, '') || ' ' || aliases)) STORED,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (location_type IN ('PROVINCE','DISTRICT') OR (geo IS NOT NULL AND parent_id IS NOT NULL)),
  CHECK ((geo IS NULL) = (geo_source IS NULL)),
  CHECK (owner_id IS NULL OR location_type = 'STOP')
);
CREATE INDEX locations_geo_idx ON locations USING gist (geo);
CREATE INDEX locations_search_idx ON locations USING gin (search_text gin_trgm_ops);
CREATE INDEX locations_owner_idx ON locations (owner_id);
CREATE UNIQUE INDEX one_name_per_parent ON locations (parent_id, location_type, owner_id, lower(name_en)) NULLS NOT DISTINCT;
COMMENT ON TABLE locations IS 'Province, district, town and stop hierarchy with names in three languages.';
COMMENT ON COLUMN locations.owner_id IS 'Set only for stops that an operator defined for itself.';
COMMENT ON COLUMN locations.aliases IS 'Other names and spellings that people search for, separated by commas.';
COMMENT ON COLUMN locations.geo_source IS 'Where the position comes from. ESTIMATE: an admin still has to check it. TOWN: only the town is known.';
COMMENT ON COLUMN locations.featured IS 'Offered before the first letter is typed.';

CREATE TABLE routes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  origin_id uuid NOT NULL REFERENCES locations,
  destination_id uuid NOT NULL REFERENCES locations,
  name text NOT NULL DEFAULT '',
  distance_m integer NOT NULL CHECK (distance_m > 0),
  duration_s integer NOT NULL CHECK (duration_s > 0),
  path geography(LineString,4326),
  distance_source text NOT NULL CHECK (distance_source IN ('ESTIMATE','ADMIN','MAP_PROVIDER')),
  active boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (origin_id <> destination_id),
  UNIQUE (origin_id, destination_id, name)
);
CREATE INDEX routes_destination_idx ON routes (destination_id);
COMMENT ON TABLE routes IS 'Reusable routes, one per direction. The name tells two ways between the same places apart and is empty for the usual one.';
COMMENT ON COLUMN routes.distance_source IS 'ESTIMATE is worked out from the straight line until an admin or a map provider gives the real distance.';

CREATE TABLE route_stops (
  route_id uuid NOT NULL REFERENCES routes,
  stop_no smallint NOT NULL,
  location_id uuid NOT NULL REFERENCES locations,
  offset_minutes integer NOT NULL CHECK (offset_minutes >= 0),
  PRIMARY KEY (route_id, stop_no)
);
COMMENT ON TABLE route_stops IS 'Ordered default stops of a route.';

-- ===================================================================== business rules
CREATE FUNCTION valid_extra_charges(value jsonb) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_typeof(value->'enabled') = 'boolean' AND jsonb_typeof(value->'limits') = 'object'
     AND (SELECT COALESCE(bool_and(kind IN ('WAITING','EXTRA_STOP','ROUTE_CHANGE','NIGHT','TOLL','PARKING','OTHER')
                                   AND jsonb_typeof(most) = 'number' AND (most#>>'{}')::numeric BETWEEN 1 AND 1000000), true)
                 AND (NOT (value->>'enabled')::boolean OR count(*) > 0)
          FROM jsonb_each(CASE WHEN jsonb_typeof(value->'limits') = 'object' THEN value->'limits' ELSE '{}' END) AS x(kind, most))
$$;
COMMENT ON FUNCTION valid_extra_charges(jsonb) IS 'Which kinds of extra charge a company or driver may ask for, and the most for one charge. Kinds without a limit cannot be asked for.';

CREATE FUNCTION valid_passenger_changes(value jsonb) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_typeof(value->'moveAllowed') = 'boolean' AND jsonb_typeof(value->'holdAllowed') = 'boolean'
     AND (value->>'moveUntilHours')::int BETWEEN 0 AND 168 AND (value->>'holdUntilHours')::int BETWEEN 0 AND 168
     AND (value->>'tokenMonths')::int BETWEEN 1 AND 36
$$;
COMMENT ON FUNCTION valid_passenger_changes(jsonb) IS 'Whether passengers may move their seats or hold a ticket, until how many hours before the departure, and how many months a token is valid.';

CREATE FUNCTION valid_refund_steps(value jsonb) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN NOT value ? 'steps' THEN (value->>'freeUntilHours')::numeric >= 0 AND (value->>'lateRefundPercent')::numeric BETWEEN 0 AND 100
    WHEN jsonb_typeof(value->'steps') <> 'array' OR jsonb_array_length(value->'steps') NOT BETWEEN 1 AND 10 THEN false
    ELSE (SELECT bool_and(COALESCE(hours = trunc(hours) AND hours <= 8760 AND percent BETWEEN 0 AND 100 AND (hours < hours_before OR n = 1)
                                   AND (percent <= percent_before OR n = 1), false)) AND min(hours) = 0
          FROM (SELECT n, hours, percent, lag(hours) OVER w AS hours_before, lag(percent) OVER w AS percent_before
                FROM (SELECT n, (step->>'hoursBefore')::numeric AS hours, (step->>'percent')::numeric AS percent
                      FROM jsonb_array_elements(value->'steps') WITH ORDINALITY AS x(step, n)) s WINDOW w AS (ORDER BY n)) s)
  END
$$;
COMMENT ON FUNCTION valid_refund_steps(jsonb) IS 'The refund gets smaller step by step towards the departure, and the last step counts until the departure. Rules from before the steps have one free time and one percentage.';

CREATE TABLE business_rules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  rule_key text NOT NULL,
  owner_id uuid REFERENCES owners,
  product_type text CHECK (product_type IN ('RETURN_TRIP','SCHEDULED','PRIVATE_HIRE','CAR_SHARING')),
  value jsonb NOT NULL,
  effective tstzrange NOT NULL CHECK (NOT isempty(effective) AND lower(effective) IS NOT NULL),
  reason text,
  created_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT rule_value_valid CHECK (COALESCE(CASE rule_key
    WHEN 'COMMISSION' THEN (value->>'percent')::numeric BETWEEN 0 AND 100
    WHEN 'CANCELLATION' THEN valid_refund_steps(value)
    WHEN 'EXTRA_CHARGES' THEN valid_extra_charges(value)
    WHEN 'PASSENGER_CHANGES' THEN valid_passenger_changes(value)
    WHEN 'PAYOUT' THEN (value->>'frequency' = 'DAILY'
                     OR (value->>'frequency' IN ('WEEKLY','FORTNIGHTLY') AND (value->>'weekday')::int BETWEEN 1 AND 7)
                     OR (value->>'frequency' = 'MONTHLY' AND (value->>'dayOfMonth')::int BETWEEN 1 AND 28))
                    AND (value->>'minimumAmount')::numeric >= 0 AND (value->>'hoursAfterTrip')::numeric >= 0
                    AND jsonb_typeof(value->'automatic') = 'boolean'
    WHEN 'CASH_PAYMENT' THEN jsonb_typeof(value->'enabled') = 'boolean'
    WHEN 'TRANSFER_DEADLINE' THEN (value->>'hoursBeforeDeparture')::numeric >= 0
    WHEN 'TRANSFER_DIFFERENCE' THEN value->>'method' = 'EACH_TIME'
                                OR (value->>'method' = 'SHARE' AND (value->>'platformPercent')::numeric >= 0 AND (value->>'firstCompanyPercent')::numeric >= 0
                                    AND (value->>'platformPercent')::numeric + (value->>'firstCompanyPercent')::numeric = 100)
    WHEN 'TRANSFER_REFUSAL' THEN jsonb_typeof(value->'allowed') = 'boolean' AND jsonb_typeof(value->'offerOtherTrip') = 'boolean'
                             AND (value->>'refundPercent')::numeric BETWEEN 0 AND 100 AND (value->>'answerUntilHours')::numeric >= 0
                             AND value->>'withoutAnswer' IN ('ACCEPT','REFUND')
  END, false)),
  CONSTRAINT one_rule_at_a_time EXCLUDE USING gist (
    rule_key WITH =,
    (COALESCE(owner_id, '00000000-0000-0000-0000-000000000000'::uuid)) WITH =,
    (COALESCE(product_type, '*')) WITH =,
    effective WITH &&)
);
COMMENT ON TABLE business_rules IS 'Percentages, fees, deadlines and schedules that admins change. Each change is a new row with its own dates, so bookings and money records can keep pointing at the rule they were made under.';
COMMENT ON COLUMN business_rules.owner_id IS 'Set when the rule is for one company only. It wins over a general rule.';
COMMENT ON COLUMN business_rules.product_type IS 'Set when the rule is for one product only.';
COMMENT ON COLUMN business_rules.effective IS 'From and until when the rule applies. Never starts in the past.';

-- The defaults given by the project owner on 30 December 2026 and 2 January 2027. The refund after refusing a move and the limits
-- of extra charges are suggested start values.
INSERT INTO business_rules (rule_key, value, effective, reason) VALUES
  ('COMMISSION', '{"percent": 10}', tstzrange(now(), NULL), 'Default'),
  ('CANCELLATION', '{"steps": [{"hoursBefore": 72, "percent": 100}, {"hoursBefore": 48, "percent": 80}, {"hoursBefore": 12, "percent": 70}, {"hoursBefore": 0, "percent": 50}]}', tstzrange(now(), NULL), 'Default'),
  ('PAYOUT', '{"frequency": "WEEKLY", "weekday": 5, "minimumAmount": 0, "hoursAfterTrip": 0, "automatic": true}', tstzrange(now(), NULL), 'Default: every Friday'),
  ('CASH_PAYMENT', '{"enabled": false}', tstzrange(now(), NULL), 'Default: customers pay through the platform'),
  ('TRANSFER_DEADLINE', '{"hoursBeforeDeparture": 6}', tstzrange(now(), NULL), 'Default'),
  ('TRANSFER_DIFFERENCE', '{"method": "SHARE", "platformPercent": 100, "firstCompanyPercent": 0}', tstzrange(now(), NULL), 'Default: the platform receives the difference'),
  ('TRANSFER_REFUSAL', '{"allowed": true, "refundPercent": 100, "offerOtherTrip": true, "answerUntilHours": 3, "withoutAnswer": "ACCEPT"}', tstzrange(now(), NULL), 'Default'),
  ('EXTRA_CHARGES', '{"enabled": false, "limits": {"WAITING": 1500, "EXTRA_STOP": 1500, "TOLL": 2000, "PARKING": 2000}}', tstzrange(now(), NULL), 'Default: off until an admin switches it on'),
  ('PASSENGER_CHANGES', '{"moveAllowed": true, "moveUntilHours": 3, "holdAllowed": true, "holdUntilHours": 3, "tokenMonths": 6}', tstzrange(now(), NULL), 'Default');

CREATE FUNCTION business_rule(wanted_key text, for_owner uuid, for_product text, moment timestamptz) RETURNS business_rules
LANGUAGE sql STABLE AS $$
  SELECT * FROM business_rules
  WHERE rule_key = wanted_key AND effective @> moment
    AND (owner_id IS NULL OR owner_id = for_owner) AND (product_type IS NULL OR product_type = for_product)
  ORDER BY owner_id IS NULL, product_type IS NULL LIMIT 1
$$;

-- ===================================================================== scheduled services
CREATE TABLE scheduled_services (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  route_id uuid NOT NULL REFERENCES routes,
  default_vehicle_id uuid NOT NULL,
  departure_local_time time NOT NULL,
  weekdays smallint[] NOT NULL CHECK (weekdays <@ ARRAY[1,2,3,4,5,6,7]::smallint[] AND cardinality(weekdays) > 0),
  starts_on date NOT NULL, ends_on date,
  duration_minutes int NOT NULL CHECK (duration_minutes BETWEEN 1 AND 2160),
  seat_price numeric(12,2) NOT NULL CHECK (seat_price > 0),
  accepts_transfers boolean NOT NULL DEFAULT true,
  status text NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','ACTIVE','PAUSED','ENDED')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (default_vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  CHECK (ends_on IS NULL OR ends_on >= starts_on)
);
CREATE INDEX scheduled_services_owner_idx ON scheduled_services (owner_id);
COMMENT ON TABLE scheduled_services IS 'Recurring service definition. It holds no inventory; each generated trip has its own.';
COMMENT ON COLUMN scheduled_services.departure_local_time IS 'Asia/Colombo wall-clock time.';
COMMENT ON COLUMN scheduled_services.weekdays IS 'ISO weekdays, 1 = Monday. Daily is all seven.';
CREATE TABLE scheduled_service_stops (
  service_id uuid NOT NULL REFERENCES scheduled_services,
  stop_no smallint NOT NULL,
  location_id uuid NOT NULL REFERENCES locations,
  allows_pickup boolean NOT NULL, allows_dropoff boolean NOT NULL,
  after_minutes int NOT NULL CHECK (after_minutes >= 0),
  PRIMARY KEY (service_id, stop_no),
  CHECK (allows_pickup OR allows_dropoff)
);
COMMENT ON TABLE scheduled_service_stops IS 'Stops of a recurring service, in minutes after departure. Without rows people get on at the start and off at the end.';

-- ===================================================================== trips, inventory
CREATE TABLE trips (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reference text NOT NULL UNIQUE,
  owner_id uuid NOT NULL,
  vehicle_id uuid NOT NULL,
  route_id uuid REFERENCES routes,
  origin_id uuid NOT NULL REFERENCES locations,
  destination_id uuid NOT NULL REFERENCES locations,
  product_type text NOT NULL CHECK (product_type IN ('RETURN_TRIP','SCHEDULED','PRIVATE_HIRE')),
  scheduled_service_id uuid REFERENCES scheduled_services,
  service_date date,
  departs_at timestamptz NOT NULL,
  arrives_at timestamptz NOT NULL,
  turnaround interval NOT NULL DEFAULT interval '30 minutes' CHECK (turnaround >= interval '0'),
  occupied tstzrange NOT NULL,
  declared_mode text NOT NULL CHECK (declared_mode IN ('SEAT_ONLY','PRIVATE_ONLY','FLEXIBLE')),
  locked_mode text CHECK (locked_mode IN ('SEAT_ONLY','PRIVATE_ONLY')),
  passenger_seats smallint NOT NULL CHECK (passenger_seats > 0),
  layout_id uuid REFERENCES vehicle_seat_layouts,
  closed_seats text[] NOT NULL DEFAULT '{}',
  own_seats boolean NOT NULL DEFAULT false,
  seat_price numeric(12,2) CHECK (seat_price > 0),
  whole_vehicle_price numeric(12,2) CHECK (whole_vehicle_price > 0),
  luggage_note text, description text,
  status text NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','PUBLISHED','PAUSED','WITHDRAWN','IN_PROGRESS','COMPLETED','CANCELLED')),
  paused_for_trip_id uuid REFERENCES trips,
  accepts_transfers boolean NOT NULL DEFAULT true,
  actual_started_at timestamptz, actual_completed_at timestamptz,
  created_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  UNIQUE (id, owner_id), UNIQUE (id, occupied), UNIQUE (id, passenger_seats),
  UNIQUE (scheduled_service_id, service_date),
  CHECK (origin_id <> destination_id),
  CHECK (arrives_at > departs_at),
  CHECK (lower(occupied) <= departs_at AND upper(occupied) >= arrives_at),
  CHECK (declared_mode = 'FLEXIBLE' OR locked_mode IS NULL OR locked_mode = declared_mode),
  CHECK (declared_mode = 'PRIVATE_ONLY' OR seat_price IS NOT NULL),
  CHECK (declared_mode = 'SEAT_ONLY' OR whole_vehicle_price IS NOT NULL),
  CHECK ((product_type = 'SCHEDULED') = (scheduled_service_id IS NOT NULL)),
  CHECK (scheduled_service_id IS NULL OR service_date IS NOT NULL),
  CHECK (status <> 'PAUSED' OR paused_for_trip_id IS NOT NULL),
  CONSTRAINT trip_times_follow_status CHECK (
    (status NOT IN ('IN_PROGRESS','COMPLETED') OR actual_started_at IS NOT NULL) AND (status = 'COMPLETED') = (actual_completed_at IS NOT NULL)),
  CONSTRAINT vehicle_not_double_scheduled EXCLUDE USING gist (vehicle_id WITH =, occupied WITH &&) WHERE (status IN ('PUBLISHED','IN_PROGRESS'))
);
CREATE UNIQUE INDEX vehicle_one_trip_in_progress ON trips (vehicle_id) WHERE status = 'IN_PROGRESS';
COMMENT ON COLUMN trips.closed_seats IS 'Labels of the seats in the layout of the trip that are not for sale.';
COMMENT ON COLUMN trips.own_seats IS 'True when the company chose the seats for this trip. Otherwise they follow the van until the trip goes on sale.';
CREATE INDEX trips_search_idx ON trips (origin_id, destination_id, departs_at) WHERE status = 'PUBLISHED';
CREATE INDEX trips_owner_idx ON trips (owner_id, departs_at);
COMMENT ON TABLE trips IS 'One dated journey of one vehicle, for all three products. The row is also the lock that serializes booking-mode decisions.';
COMMENT ON COLUMN trips.occupied IS 'Period the vehicle and driver are reserved: departure to arrival plus turnaround. Widened when a trip runs late.';
COMMENT ON COLUMN trips.declared_mode IS 'What the owner offered.';
COMMENT ON COLUMN trips.locked_mode IS 'Set by the first confirmed booking and kept after cancellation. Clearing it needs a trip_mode_overrides row.';
COMMENT ON COLUMN trips.status IS 'PAUSED: not on sale while a customer pays for a full van hire of the same van. WITHDRAWN: that hire was confirmed.';
COMMENT ON COLUMN trips.accepts_transfers IS 'Whether customers of other companies may be moved to this trip.';
COMMENT ON COLUMN trips.passenger_seats IS 'Seats on sale, copied from the verified capacity or lower.';

CREATE TABLE trip_mode_overrides (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL REFERENCES trips,
  previous_mode text NOT NULL,
  reason text NOT NULL CHECK (length(trim(reason)) >= 10),
  authorized_by uuid NOT NULL REFERENCES users,
  transaction_id xid8 NOT NULL DEFAULT pg_current_xact_id(),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX trip_mode_overrides_trip_idx ON trip_mode_overrides (trip_id);
COMMENT ON TABLE trip_mode_overrides IS 'Authorization for the rare case of reopening a locked mode. It must be written in the same transaction as the change.';

CREATE TABLE trip_stops (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL REFERENCES trips,
  stop_no smallint NOT NULL,
  location_id uuid NOT NULL REFERENCES locations,
  allows_pickup boolean NOT NULL, allows_dropoff boolean NOT NULL,
  planned_at timestamptz, arrived_at timestamptz,
  UNIQUE (trip_id, stop_no), UNIQUE (id, trip_id),
  CHECK (allows_pickup OR allows_dropoff)
);
CREATE INDEX trip_stops_pickup_idx ON trip_stops (location_id, planned_at) WHERE allows_pickup;
COMMENT ON TABLE trip_stops IS 'Pickup and drop-off points of one trip, copied from the route so later route edits do not move sold stops.';

CREATE TABLE trip_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL,
  owner_id uuid NOT NULL,
  driver_id uuid NOT NULL,
  occupied tstzrange NOT NULL,
  status text NOT NULL DEFAULT 'ASSIGNED'
    CHECK (status IN ('ASSIGNED','ACKNOWLEDGED','PAUSED','ON_TRIP','COMPLETED','REPLACED','RELEASED')),
  assigned_by uuid NOT NULL REFERENCES users,
  assigned_at timestamptz NOT NULL DEFAULT now(),
  acknowledged_at timestamptz, ended_at timestamptz,
  FOREIGN KEY (trip_id, owner_id) REFERENCES trips (id, owner_id),
  FOREIGN KEY (trip_id, occupied) REFERENCES trips (id, occupied) ON UPDATE CASCADE,
  FOREIGN KEY (driver_id, owner_id) REFERENCES drivers (id, owner_id),
  CONSTRAINT driver_not_double_assigned EXCLUDE USING gist (driver_id WITH =, occupied WITH &&) WHERE (status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP'))
);
CREATE UNIQUE INDEX trip_one_active_driver ON trip_assignments (trip_id) WHERE status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP');
CREATE INDEX trip_assignments_trip_idx ON trip_assignments (trip_id);
CREATE UNIQUE INDEX driver_one_trip_in_progress ON trip_assignments (driver_id) WHERE status = 'ON_TRIP';
COMMENT ON TABLE trip_assignments IS 'The actual driver of each trip. The vehicle is on the trip row.';
COMMENT ON COLUMN trip_assignments.occupied IS 'Follows trips.occupied through the cascading foreign key, so rescheduling a trip re-checks the driver for overlaps.';
COMMENT ON COLUMN trip_assignments.owner_id IS 'Forces trip, vehicle and driver to belong to one company.';

CREATE TABLE driver_assignment_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid REFERENCES trips,
  vehicle_id uuid REFERENCES vehicles,
  action text NOT NULL CHECK (action IN ('ASSIGN','REPLACE','RELEASE','SET_PRIMARY','ADD_BACKUP','REMOVE')),
  previous_driver_id uuid REFERENCES drivers,
  new_driver_id uuid REFERENCES drivers,
  reason text,
  performed_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (trip_id IS NOT NULL OR vehicle_id IS NOT NULL),
  CHECK (action <> 'REPLACE' OR (previous_driver_id IS NOT NULL AND new_driver_id IS NOT NULL AND reason IS NOT NULL))
);
CREATE INDEX driver_assignment_history_trip_idx ON driver_assignment_history (trip_id);
CREATE INDEX driver_assignment_history_vehicle_idx ON driver_assignment_history (vehicle_id);
COMMENT ON TABLE driver_assignment_history IS 'Append-only record of vehicle-level and trip-level driver changes.';

-- ===================================================================== private hire
CREATE TABLE private_hire_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  passenger_id uuid NOT NULL REFERENCES users,
  origin_id uuid NOT NULL REFERENCES locations,
  destination_id uuid NOT NULL REFERENCES locations,
  departs_at timestamptz NOT NULL,
  arrives_at timestamptz NOT NULL,
  passenger_count smallint NOT NULL CHECK (passenger_count > 0),
  large_bags smallint NOT NULL DEFAULT 0 CHECK (large_bags >= 0),
  category_id uuid REFERENCES vehicle_categories,
  air_conditioned boolean NOT NULL DEFAULT false,
  note text,
  status text NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','ACCEPTED','EXPIRED','CANCELLED')),
  answers_until timestamptz NOT NULL,
  prices_until timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (origin_id <> destination_id),
  CHECK (arrives_at > departs_at),
  CHECK (answers_until <= prices_until AND prices_until <= departs_at)
);
CREATE INDEX private_hire_requests_open_idx ON private_hire_requests (answers_until) WHERE status = 'OPEN';
CREATE INDEX private_hire_requests_passenger_idx ON private_hire_requests (passenger_id, created_at DESC);
COMMENT ON TABLE private_hire_requests IS 'A passenger asking for a whole vehicle.';
COMMENT ON COLUMN private_hire_requests.arrives_at IS 'Estimated from the route. The van and the driver are reserved until then.';
COMMENT ON COLUMN private_hire_requests.answers_until IS 'Companies can send a price until then. The passenger can accept one until prices_until.';

CREATE TABLE fare_quotes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL REFERENCES private_hire_requests,
  owner_id uuid NOT NULL,
  vehicle_id uuid NOT NULL,
  driver_id uuid NOT NULL,
  total_amount numeric(12,2) NOT NULL CHECK (total_amount > 0),
  fuel_included boolean NOT NULL,
  tolls_included boolean NOT NULL,
  parking_included boolean NOT NULL,
  waiting_hours_included smallint NOT NULL DEFAULT 0 CHECK (waiting_hours_included BETWEEN 0 AND 48),
  extra_hour_price numeric(12,2) CHECK (extra_hour_price > 0),
  status text NOT NULL DEFAULT 'OFFERED' CHECK (status IN ('OFFERED','ACCEPTED','DECLINED','EXPIRED','WITHDRAWN')),
  trip_id uuid UNIQUE REFERENCES trips,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  FOREIGN KEY (driver_id, owner_id) REFERENCES drivers (id, owner_id),
  CHECK ((status = 'ACCEPTED') = (trip_id IS NOT NULL))
);
CREATE UNIQUE INDEX one_accepted_quote_per_request ON fare_quotes (request_id) WHERE status = 'ACCEPTED';
CREATE UNIQUE INDEX one_open_quote_per_company ON fare_quotes (request_id, owner_id) WHERE status IN ('OFFERED','ACCEPTED');
CREATE INDEX fare_quotes_owner_idx ON fare_quotes (owner_id);
CREATE INDEX fare_quotes_request_idx ON fare_quotes (request_id);
COMMENT ON TABLE fare_quotes IS 'Prices of companies. Accepting one creates a PRIVATE_HIRE trip and its whole-vehicle booking, which the passenger then pays.';
COMMENT ON COLUMN fare_quotes.status IS 'ACCEPTED from the moment the passenger starts to pay. It goes back to OFFERED when the payment does not come.';

-- The price that a passenger saw never changes. A company withdraws it and sends another one.
CREATE FUNCTION protect_quote() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF (to_jsonb(NEW) - 'status' - 'trip_id') IS DISTINCT FROM (to_jsonb(OLD) - 'status' - 'trip_id') THEN
    RAISE EXCEPTION 'a price that was sent cannot change' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER quote_protected BEFORE UPDATE ON fare_quotes FOR EACH ROW EXECUTE FUNCTION protect_quote();

CREATE TABLE private_hire_dismissals (
  request_id uuid NOT NULL REFERENCES private_hire_requests,
  owner_id uuid NOT NULL REFERENCES owners,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (request_id, owner_id)
);
COMMENT ON TABLE private_hire_dismissals IS 'Requests that a company does not want to answer. They leave its list.';

-- ===================================================================== bookings
CREATE TABLE bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reference text NOT NULL UNIQUE,
  trip_id uuid NOT NULL REFERENCES trips,
  original_trip_id uuid NOT NULL REFERENCES trips,
  passenger_id uuid NOT NULL REFERENCES users,
  booking_type text NOT NULL CHECK (booking_type IN ('SEAT','WHOLE_VEHICLE')),
  payment_method text NOT NULL CHECK (payment_method IN ('ONLINE','CASH')),
  pickup_stop_id uuid, dropoff_stop_id uuid,
  passenger_count smallint CHECK (passenger_count > 0),
  women_count smallint CHECK (women_count >= 0), men_count smallint CHECK (men_count >= 0),
  fare_amount numeric(12,2) NOT NULL CHECK (fare_amount > 0),
  fare_breakdown jsonb NOT NULL,
  commission_rule_id uuid NOT NULL REFERENCES business_rules,
  cancellation_rule_id uuid NOT NULL REFERENCES business_rules,
  refund_cap numeric(5,2) CHECK (refund_cap BETWEEN 0 AND 100),
  transfer_notice_version text,
  status text NOT NULL DEFAULT 'PENDING_PAYMENT'
    CHECK (status IN ('PENDING_PAYMENT','CONFIRMED','COMPLETED','CANCELLED','EXPIRED','NO_SHOW')),
  confirmed_at timestamptz, cancelled_at timestamptz,
  reminded_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, trip_id),
  CONSTRAINT whole_vehicle_has_count CHECK (booking_type = 'SEAT' OR passenger_count IS NOT NULL),
  CONSTRAINT group_fits_count CHECK (COALESCE(women_count, 0) + COALESCE(men_count, 0) <= COALESCE(passenger_count, 0)),
  CONSTRAINT transfer_notice_accepted CHECK (booking_type <> 'SEAT' OR status IN ('PENDING_PAYMENT','CANCELLED','EXPIRED') OR transfer_notice_version IS NOT NULL),
  FOREIGN KEY (pickup_stop_id, trip_id) REFERENCES trip_stops (id, trip_id),
  FOREIGN KEY (dropoff_stop_id, trip_id) REFERENCES trip_stops (id, trip_id)
);
CREATE INDEX bookings_trip_idx ON bookings (trip_id);
CREATE INDEX bookings_passenger_idx ON bookings (passenger_id, created_at DESC);
CREATE UNIQUE INDEX one_whole_vehicle_booking ON bookings (trip_id) WHERE booking_type = 'WHOLE_VEHICLE' AND status IN ('CONFIRMED','COMPLETED');
COMMENT ON TABLE bookings IS 'Seat and whole-vehicle bookings. Fare is calculated by the server and frozen when the booking is created.';
COMMENT ON COLUMN bookings.trip_id IS 'The trip the customer will travel on. A transfer changes it.';
COMMENT ON COLUMN bookings.transfer_notice_version IS 'Which wording of "your booking may be transferred" the customer accepted, before paying. A seat cannot be confirmed without it.';
COMMENT ON COLUMN bookings.passenger_count IS 'How many travel in a van that is booked as a whole. Its seats have no names.';
COMMENT ON COLUMN bookings.women_count IS 'Only for a van that is booked as a whole. What is missing to passenger_count was not stated.';
COMMENT ON COLUMN bookings.refund_cap IS 'Most percent that comes back after cancelling. Set for a booking that replaces an earlier one, so that moving never raises the refund.';
COMMENT ON COLUMN bookings.original_trip_id IS 'The trip that was booked. Never changes.';
COMMENT ON COLUMN bookings.commission_rule_id IS 'The rule in force when the booking was made. Later rule changes do not affect the booking.';

CREATE TABLE seat_holds (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL REFERENCES trips,
  user_id uuid NOT NULL REFERENCES users,
  booking_id uuid,
  hold_type text NOT NULL CHECK (hold_type IN ('SEAT','WHOLE_VEHICLE')),
  status text NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','CONVERTED','EXPIRED','RELEASED')),
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, trip_id),
  FOREIGN KEY (booking_id) REFERENCES bookings (id)
);
CREATE INDEX seat_holds_expiry_idx ON seat_holds (expires_at) WHERE status = 'ACTIVE';
CREATE INDEX seat_holds_trip_idx ON seat_holds (trip_id) WHERE status = 'ACTIVE';
CREATE INDEX seat_holds_booking_idx ON seat_holds (booking_id);
CREATE INDEX seat_holds_user_idx ON seat_holds (user_id) WHERE status = 'ACTIVE';
COMMENT ON TABLE seat_holds IS 'Short reservations while a passenger pays. Default length is 8 minutes, from configuration.';

CREATE TABLE trip_seats (
  trip_id uuid NOT NULL,
  seat_no smallint NOT NULL CHECK (seat_no >= 1),
  passenger_seats smallint NOT NULL,
  label text NOT NULL,
  ladies_designated boolean NOT NULL DEFAULT false,
  state text NOT NULL DEFAULT 'AVAILABLE' CHECK (state IN ('AVAILABLE','HELD','BOOKED','BLOCKED')),
  hold_id uuid, booking_id uuid,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (trip_id, seat_no),
  UNIQUE (trip_id, label),
  FOREIGN KEY (trip_id, passenger_seats) REFERENCES trips (id, passenger_seats),
  FOREIGN KEY (hold_id, trip_id) REFERENCES seat_holds (id, trip_id),
  FOREIGN KEY (booking_id, trip_id) REFERENCES bookings (id, trip_id),
  CONSTRAINT seat_within_capacity CHECK (seat_no <= passenger_seats),
  CONSTRAINT seat_has_one_holder CHECK (
    (state = 'HELD') = (hold_id IS NOT NULL) AND (state = 'BOOKED') = (booking_id IS NOT NULL))
);
CREATE INDEX trip_seats_hold_idx ON trip_seats (hold_id) WHERE hold_id IS NOT NULL;
CREATE INDEX trip_seats_booking_idx ON trip_seats (booking_id) WHERE booking_id IS NOT NULL;
COMMENT ON TABLE trip_seats IS 'The inventory. One row per seat with room for one holder, so a seat cannot be sold twice.';
COMMENT ON COLUMN trip_seats.passenger_seats IS 'Repeated from the trip so that a plain CHECK can stop seats beyond capacity.';
COMMENT ON COLUMN trip_seats.ladies_designated IS 'A policy attribute, separate from the inventory state.';

CREATE TABLE trip_seat_changes (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  trip_id uuid NOT NULL REFERENCES trips,
  closed_before text[],
  closed_after text[] NOT NULL,
  on_sale boolean NOT NULL,
  changed_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX trip_seat_changes_trip_idx ON trip_seat_changes (trip_id, created_at);
COMMENT ON TABLE trip_seat_changes IS 'Append-only history of the seats that a company put on and off sale for one trip.';
COMMENT ON COLUMN trip_seat_changes.closed_before IS 'Empty when the trip was written with its own seats.';
COMMENT ON COLUMN trip_seat_changes.on_sale IS 'Whether passengers could already book the trip.';

-- The last line of defence for seats that are not for sale, whatever the program does.
CREATE FUNCTION protect_blocked_seat() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.state = 'BLOCKED' AND NEW.state IN ('HELD','BOOKED') THEN
    RAISE EXCEPTION 'Seat % is not for sale on this trip', OLD.label USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.state = 'BLOCKED' AND (OLD.state = 'BOOKED' OR OLD.state = 'HELD' AND EXISTS (
       SELECT 1 FROM seat_holds h WHERE h.id = OLD.hold_id AND h.status = 'ACTIVE' AND h.expires_at > now())) THEN
    RAISE EXCEPTION 'Seat % has a passenger', OLD.label USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER blocked_seat_protected BEFORE UPDATE OF state ON trip_seats FOR EACH ROW EXECUTE FUNCTION protect_blocked_seat();

CREATE TABLE booking_passengers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES bookings,
  full_name text NOT NULL,
  phone text,
  gender text CHECK (gender IN ('FEMALE','MALE','OTHER','UNDISCLOSED')),
  UNIQUE (id, booking_id)
);
CREATE INDEX booking_passengers_booking_idx ON booking_passengers (booking_id);
COMMENT ON TABLE booking_passengers IS 'People travelling.';
COMMENT ON COLUMN booking_passengers.gender IS 'Needed for the numbers of women and men that the company sees. Empty or UNDISCLOSED when it was not stated.';

-- Who may see the passengers. car-sharing.sql adds the shared cars.
CREATE TABLE passenger_release_settings (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  automatic boolean NOT NULL,
  hours_before smallint NOT NULL CHECK (hours_before BETWEEN 1 AND 168),
  changed_by uuid REFERENCES users,
  changed_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE passenger_release_settings IS 'Append-only. The newest row counts: whether passenger details are released automatically, and how many hours before the departure.';
COMMENT ON COLUMN passenger_release_settings.changed_by IS 'Empty only for the start values.';
INSERT INTO passenger_release_settings (automatic, hours_before) VALUES (true, 4);
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON passenger_release_settings FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON passenger_release_settings EXECUTE FUNCTION forbid_change();

CREATE TABLE passenger_releases (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid UNIQUE REFERENCES trips,
  cs_trip_id uuid UNIQUE,
  method text NOT NULL CHECK (method IN ('MANUAL','AUTOMATIC')),
  released_by uuid REFERENCES users,
  scheduled_for timestamptz,
  released_at timestamptz NOT NULL DEFAULT now(),
  CHECK (num_nonnulls(trip_id, cs_trip_id) = 1),
  CHECK ((method = 'MANUAL') = (released_by IS NOT NULL)),
  CHECK (method = 'MANUAL' OR scheduled_for <= released_at)
);
CREATE INDEX passenger_releases_newest_idx ON passenger_releases (released_at DESC);
COMMENT ON TABLE passenger_releases IS 'Append-only. Since when the owner and the driver of a trip may see who travels. Without a row they see only numbers. One row for a trip, so it is never released twice.';
COMMENT ON COLUMN passenger_releases.scheduled_for IS 'When the automatic release was due. Empty when it was switched off. Before a release this time is not stored, because it follows the departure and the setting.';
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON passenger_releases FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON passenger_releases EXECUTE FUNCTION forbid_change();

CREATE FUNCTION check_passenger_release() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM trips WHERE id = NEW.trip_id AND status IN ('PUBLISHED','IN_PROGRESS')) THEN
    RAISE EXCEPTION 'only a trip that is planned or on the road is released' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER passenger_release_allowed BEFORE INSERT ON passenger_releases FOR EACH ROW EXECUTE FUNCTION check_passenger_release();

CREATE VIEW trip_passenger_counts AS
  SELECT b.trip_id, count(*)::int AS bookings, sum(CASE WHEN b.booking_type = 'SEAT' THEN p.people ELSE t.passenger_seats - cardinality(t.closed_seats) END)::int AS seats,
         sum(COALESCE(b.passenger_count, p.people))::int AS passengers,
         sum(CASE WHEN b.booking_type = 'SEAT' THEN p.women ELSE COALESCE(b.women_count, 0) END)::int AS women,
         sum(CASE WHEN b.booking_type = 'SEAT' THEN p.men ELSE COALESCE(b.men_count, 0) END)::int AS men
  FROM bookings b JOIN trips t ON t.id = b.trip_id
  CROSS JOIN LATERAL (SELECT count(*) AS people, count(*) FILTER (WHERE gender = 'FEMALE') AS women, count(*) FILTER (WHERE gender = 'MALE') AS men
                      FROM booking_passengers WHERE booking_id = b.id) p
  WHERE b.status IN ('CONFIRMED','COMPLETED','NO_SHOW') GROUP BY b.trip_id;
COMMENT ON VIEW trip_passenger_counts IS 'The numbers that the company and the driver may always see. They name nobody.';

CREATE TABLE booking_seats (
  booking_id uuid NOT NULL REFERENCES bookings,
  trip_id uuid NOT NULL,
  seat_no smallint NOT NULL,
  passenger_id uuid,
  seat_fare numeric(12,2) NOT NULL CHECK (seat_fare >= 0),
  released_at timestamptz,
  PRIMARY KEY (booking_id, trip_id, seat_no),
  FOREIGN KEY (trip_id, seat_no) REFERENCES trip_seats (trip_id, seat_no),
  FOREIGN KEY (passenger_id, booking_id) REFERENCES booking_passengers (id, booking_id)
);
COMMENT ON TABLE booking_seats IS 'Every seat a booking has had, kept after cancellation and transfer. Live occupancy is in trip_seats.';

CREATE TABLE trip_transfers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  from_trip_id uuid NOT NULL REFERENCES trips,
  to_trip_id uuid NOT NULL REFERENCES trips,
  requested_by uuid NOT NULL REFERENCES users,
  requested_as text NOT NULL CHECK (requested_as IN ('OWNER','ADMIN','CUSTOMER')),
  reason text NOT NULL,
  deadline_rule_id uuid NOT NULL REFERENCES business_rules,
  refusal_rule_id uuid NOT NULL REFERENCES business_rules,
  difference_rule_id uuid REFERENCES business_rules,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, from_trip_id, to_trip_id),
  CHECK (from_trip_id <> to_trip_id)
);
CREATE INDEX trip_transfers_from_idx ON trip_transfers (from_trip_id);
CREATE INDEX trip_transfers_to_idx ON trip_transfers (to_trip_id);
COMMENT ON COLUMN trip_transfers.requested_as IS 'CUSTOMER: somebody who was moved chose another trip instead.';
COMMENT ON COLUMN trip_transfers.refusal_rule_id IS 'The refusal terms the customers were told. Later rule changes do not affect them.';
COMMENT ON COLUMN trip_transfers.difference_rule_id IS 'The policy for the difference in force at the move. Null when none was set.';
COMMENT ON TABLE trip_transfers IS 'One decision to move customers from a trip with few bookings to another trip on the same route and day. Append-only.';

CREATE TABLE booking_transfers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  transfer_id uuid NOT NULL,
  booking_id uuid NOT NULL REFERENCES bookings,
  from_trip_id uuid NOT NULL,
  to_trip_id uuid NOT NULL,
  seat_count smallint NOT NULL CHECK (seat_count > 0),
  customer_amount numeric(12,2) NOT NULL CHECK (customer_amount > 0),
  receiver_list_amount numeric(12,2) NOT NULL CHECK (receiver_list_amount > 0),
  provider_amount numeric(12,2) NOT NULL CHECK (provider_amount >= 0),
  difference_amount numeric(12,2) NOT NULL CHECK (difference_amount >= 0),
  transaction_id xid8 NOT NULL DEFAULT pg_current_xact_id(),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (transfer_id, booking_id),
  FOREIGN KEY (transfer_id, from_trip_id, to_trip_id) REFERENCES trip_transfers (id, from_trip_id, to_trip_id)
);
CREATE INDEX booking_transfers_booking_idx ON booking_transfers (booking_id);
COMMENT ON TABLE booking_transfers IS 'One moved booking. Its price and its commission stay the same; only the company that earns the rest changes. Append-only.';
COMMENT ON COLUMN booking_transfers.customer_amount IS 'The confirmed price of the booking. The customer never pays more or less because of a transfer.';
COMMENT ON COLUMN booking_transfers.receiver_list_amount IS 'The own price of the receiving company for the same number of seats.';
COMMENT ON COLUMN booking_transfers.provider_amount IS 'What the receiving company earns: its own price, but never more than what is left after the one commission.';
COMMENT ON COLUMN booking_transfers.difference_amount IS 'What is left after that. It is held until the policy says who gets it.';

CREATE TABLE difference_decisions (
  booking_transfer_id uuid PRIMARY KEY REFERENCES booking_transfers,
  platform_percent numeric(5,2) NOT NULL CHECK (platform_percent BETWEEN 0 AND 100),
  decided_by uuid NOT NULL REFERENCES users,
  reason text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE difference_decisions IS 'What an admin decided about one difference when the policy is EACH_TIME. The first company gets the rest. Append-only.';

CREATE TABLE transfer_responses (
  booking_transfer_id uuid PRIMARY KEY REFERENCES booking_transfers,
  response text NOT NULL CHECK (response IN ('ACCEPTED','OTHER_TRIP','REFUSED')),
  replacement_id uuid UNIQUE REFERENCES booking_transfers,
  refund_amount numeric(12,2) CHECK (refund_amount >= 0),
  responded_by uuid REFERENCES users,
  responded_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((response = 'OTHER_TRIP') = (replacement_id IS NOT NULL)),
  CHECK ((response = 'REFUSED') = (refund_amount IS NOT NULL))
);
COMMENT ON TABLE transfer_responses IS 'The customer answer to a transfer: agree, travel on another trip, or refuse and get a refund. No row means the customer has not answered.';
COMMENT ON COLUMN transfer_responses.responded_by IS 'Null when the time ran out and the terms say that silence means a refund.';
COMMENT ON COLUMN transfer_responses.replacement_id IS 'The move to the trip that the customer chose instead.';

CREATE TABLE ticket_holds (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL UNIQUE REFERENCES bookings,
  passenger_id uuid NOT NULL REFERENCES users,
  token text NOT NULL UNIQUE CHECK (token ~ '^RH-[2-9A-HJ-NP-Z]{4}-[2-9A-HJ-NP-Z]{4}$'),
  value numeric(12,2) NOT NULL CHECK (value > 0),
  refund_percent numeric(5,2) NOT NULL CHECK (refund_percent BETWEEN 0 AND 100),
  rule_id uuid NOT NULL REFERENCES business_rules,
  valid_until timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'HELD' CHECK (status IN ('HELD','USED','REFUNDED')),
  created_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  ended_at timestamptz,
  CHECK (valid_until > created_at),
  CHECK ((status = 'HELD') = (ended_at IS NULL))
);
CREATE INDEX ticket_holds_passenger_idx ON ticket_holds (passenger_id, created_at DESC);
COMMENT ON TABLE ticket_holds IS 'Tickets that wait for another date. The token works once, and only for the passenger who held the ticket.';
COMMENT ON COLUMN ticket_holds.refund_percent IS 'What the passenger would have got back when the ticket was held. An admin who pays the token out follows it.';
COMMENT ON COLUMN ticket_holds.status IS 'A token past valid_until stays HELD until an admin decides about its money.';

CREATE TABLE booking_changes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  kind text NOT NULL CHECK (kind IN ('MOVE','TOKEN')),
  from_booking_id uuid NOT NULL REFERENCES bookings,
  hold_id uuid REFERENCES ticket_holds,
  to_booking_id uuid NOT NULL UNIQUE REFERENCES bookings,
  credit numeric(12,2) NOT NULL CHECK (credit > 0),
  price numeric(12,2) NOT NULL CHECK (price > 0),
  status text NOT NULL DEFAULT 'WAITING' CHECK (status IN ('WAITING','DONE','ENDED')),
  requested_by uuid NOT NULL REFERENCES users,
  requested_as text NOT NULL CHECK (requested_as IN ('CUSTOMER','ADMIN')),
  reason text CHECK (length(reason) <= 300),
  created_at timestamptz NOT NULL DEFAULT now(),
  ended_at timestamptz,
  CHECK (from_booking_id <> to_booking_id),
  CHECK ((kind = 'TOKEN') = (hold_id IS NOT NULL)),
  CHECK ((status = 'WAITING') = (ended_at IS NULL)),
  CHECK (requested_as = 'CUSTOMER' OR reason IS NOT NULL)
);
CREATE UNIQUE INDEX booking_changes_one_idx ON booking_changes (from_booking_id) WHERE status = 'DONE';
CREATE UNIQUE INDEX booking_changes_waiting_idx ON booking_changes (from_booking_id) WHERE status = 'WAITING';
COMMENT ON TABLE booking_changes IS 'A new booking that takes the place of an earlier one. It waits while the passenger still has to pay the rest of a higher price.';
COMMENT ON COLUMN booking_changes.credit IS 'What the earlier booking is worth. More is paid by the passenger, and what is left goes back.';

CREATE FUNCTION booking_sources(of_booking uuid) RETURNS SETOF uuid LANGUAGE sql STABLE AS $$
  WITH RECURSIVE source(id) AS (
    SELECT of_booking UNION SELECT c.from_booking_id FROM booking_changes c JOIN source s ON c.to_booking_id = s.id WHERE c.status = 'DONE')
  SELECT id FROM source
$$;
COMMENT ON FUNCTION booking_sources(uuid) IS 'A booking and those before it whose payments also pay for it.';

CREATE TABLE additional_charges (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES bookings,
  charge_type text NOT NULL CHECK (charge_type IN ('WAITING','EXTRA_STOP','ROUTE_CHANGE','NIGHT','TOLL','PARKING','OTHER')),
  description text NOT NULL,
  amount numeric(12,2) NOT NULL CHECK (amount > 0),
  status text NOT NULL DEFAULT 'PENDING_APPROVAL' CHECK (status IN ('PENDING_APPROVAL','APPROVED','REJECTED','WITHDRAWN','PAID')),
  requested_by uuid NOT NULL REFERENCES users,
  decided_by uuid REFERENCES users,
  decided_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, booking_id),
  CONSTRAINT charge_needs_approval CHECK (status NOT IN ('APPROVED','PAID') OR (decided_by IS NOT NULL AND decided_at IS NOT NULL))
);
CREATE INDEX additional_charges_booking_idx ON additional_charges (booking_id);
COMMENT ON TABLE additional_charges IS 'Extras, payable only after the passenger who made the booking approves them.';

CREATE TABLE idempotency_keys (
  user_id uuid NOT NULL REFERENCES users,
  key text NOT NULL,
  operation text NOT NULL,
  request_hash text NOT NULL,
  response_status smallint, response_body jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, operation, key)
);
CREATE INDEX idempotency_keys_created_idx ON idempotency_keys (created_at);
COMMENT ON TABLE idempotency_keys IS 'Replays the first answer when a client repeats a request. A reused key with a different body is rejected.';

-- ===================================================================== payments, finance
CREATE TABLE gateway_deposits (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  provider text NOT NULL,
  provider_reference text NOT NULL,
  gross_amount numeric(12,2) NOT NULL,
  fee_amount numeric(12,2) NOT NULL CHECK (fee_amount >= 0),
  refund_amount numeric(12,2) NOT NULL DEFAULT 0 CHECK (refund_amount >= 0),
  net_amount numeric(12,2) NOT NULL,
  received_on date NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, provider_reference),
  CHECK (net_amount = gross_amount - fee_amount - refund_amount)
);
COMMENT ON TABLE gateway_deposits IS 'Money the payment gateway sent to the bank account of the platform, matched with the bank statement. Owners are paid only from payments that are in a deposit.';

CREATE TABLE payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES bookings,
  additional_charge_id uuid,
  provider text NOT NULL,
  provider_reference text,
  amount numeric(12,2) NOT NULL CHECK (amount > 0),
  currency char(3) NOT NULL DEFAULT 'LKR' CHECK (currency = 'LKR'),
  status text NOT NULL DEFAULT 'INITIATED'
    CHECK (status IN ('INITIATED','PENDING','SUCCESS','FAILED','EXPIRED','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED')),
  gateway_deposit_id uuid REFERENCES gateway_deposits,
  gateway_fee numeric(12,2) CHECK (gateway_fee >= 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (additional_charge_id, booking_id) REFERENCES additional_charges (id, booking_id),
  UNIQUE (provider, provider_reference)
);
CREATE INDEX payments_booking_idx ON payments (booking_id);
CREATE INDEX payments_charge_idx ON payments (additional_charge_id) WHERE additional_charge_id IS NOT NULL;
COMMENT ON COLUMN payments.additional_charge_id IS 'Set when this pays an extra charge of the booking and not the fare.';
CREATE INDEX payments_deposit_idx ON payments (gateway_deposit_id);
COMMENT ON COLUMN payments.gateway_fee IS 'Its part of the fee of the deposit. The platform pays it out of its commission. It never reduces what the owner earns.';
COMMENT ON TABLE payments IS 'Online payment attempts. Status changes only from a validated provider message or reconciliation.';

CREATE TABLE payment_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  payment_id uuid REFERENCES payments,
  provider text NOT NULL,
  provider_event_id text NOT NULL,
  event_type text NOT NULL,
  payload jsonb NOT NULL,
  received_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, provider_event_id)
);
CREATE INDEX payment_events_payment_idx ON payment_events (payment_id);
COMMENT ON TABLE payment_events IS 'Append-only webhook log. The unique key makes a repeated webhook harmless.';

CREATE TABLE refunds (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  payment_id uuid NOT NULL REFERENCES payments,
  booking_id uuid REFERENCES bookings,
  amount numeric(12,2) NOT NULL CHECK (amount > 0),
  reason text NOT NULL CHECK (reason IN ('PASSENGER_CANCELLED','MOVE_REFUSED','TRIP_CANCELLED','PAID_TWICE','PAID_TOO_LATE','WRONG_AMOUNT','COMPLAINT',
                                         'TEAM_CANCELLED','PRICE_DIFFERENCE','TOKEN_REFUNDED')),
  status text NOT NULL DEFAULT 'REQUESTED' CHECK (status IN ('REQUESTED','APPROVED','SENT','SUCCEEDED','FAILED','REJECTED')),
  provider_reference text,
  requested_by uuid REFERENCES users, approved_by uuid REFERENCES users,
  sent_at timestamptz, finished_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((status = 'SUCCEEDED') = (finished_at IS NOT NULL))
);
CREATE INDEX refunds_payment_idx ON refunds (payment_id);
CREATE INDEX refunds_open_idx ON refunds (created_at) WHERE status NOT IN ('SUCCEEDED','REJECTED');
COMMENT ON TABLE refunds IS 'Full or partial refunds. Together they cannot exceed the payment.';
CREATE INDEX refunds_booking_idx ON refunds (booking_id) WHERE booking_id IS NOT NULL;
COMMENT ON COLUMN refunds.booking_id IS 'The booking that the money comes back from, when the payment was made for an earlier one that it replaced.';
COMMENT ON COLUMN refunds.approved_by IS 'Null when the terms of the booking say what goes back. Then nobody has to approve it.';

CREATE TABLE cash_dues (
  booking_id uuid PRIMARY KEY REFERENCES bookings,
  amount_due numeric(12,2) NOT NULL CHECK (amount_due > 0),
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE cash_dues IS 'Cash a passenger still has to hand over. This is not revenue.';

CREATE TABLE cash_collections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES cash_dues,
  amount_collected numeric(12,2) NOT NULL CHECK (amount_collected > 0),
  collected_by uuid NOT NULL REFERENCES users,
  collected_at timestamptz NOT NULL,
  receipt_reference text NOT NULL UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX cash_collections_booking_idx ON cash_collections (booking_id);
COMMENT ON TABLE cash_collections IS 'Append-only cash actually received, by whom and when.';

CREATE TABLE cash_corrections (
  collection_id uuid PRIMARY KEY REFERENCES cash_collections,
  reason text NOT NULL CHECK (btrim(reason) <> ''),
  corrected_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE cash_corrections IS 'Append-only. A wrong cash record stays readable but no longer counts. The right amount is recorded again.';

CREATE VIEW cash_balances AS
  SELECT d.booking_id, d.amount_due, COALESCE(sum(c.amount_collected), 0) AS amount_collected,
         d.amount_due - COALESCE(sum(c.amount_collected), 0) AS outstanding
  FROM cash_dues d LEFT JOIN (SELECT * FROM cash_collections x WHERE NOT EXISTS (SELECT 1 FROM cash_corrections k WHERE k.collection_id = x.id)) c USING (booking_id)
  GROUP BY d.booking_id, d.amount_due;

CREATE TABLE settlements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  service text NOT NULL DEFAULT 'VAN' CHECK (service IN ('VAN','CAR_SHARING')),
  period daterange NOT NULL CHECK (NOT isempty(period)),
  customer_amount numeric(12,2) NOT NULL DEFAULT 0,
  commission_amount numeric(12,2) NOT NULL DEFAULT 0,
  transferred_amount numeric(12,2) NOT NULL DEFAULT 0,
  cash_amount numeric(12,2) NOT NULL DEFAULT 0,
  carried_from_id uuid UNIQUE REFERENCES settlements,
  carried_amount numeric(12,2) NOT NULL DEFAULT 0,
  net_amount numeric(12,2) GENERATED ALWAYS AS (customer_amount - commission_amount + transferred_amount - cash_amount + carried_amount) STORED,
  status text NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','APPROVED','PAID','CARRIED','CANCELLED')),
  payout_rule_id uuid NOT NULL REFERENCES business_rules, payout_on date NOT NULL,
  approved_by uuid REFERENCES users, paid_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, owner_id),
  CHECK ((carried_from_id IS NULL) = (carried_amount = 0)),
  CHECK (status NOT IN ('APPROVED','PAID') OR net_amount > 0),
  CHECK ((status = 'PAID') = (paid_at IS NOT NULL)),
  EXCLUDE USING gist (owner_id WITH =, service WITH =, period WITH &&) WHERE (status <> 'CANCELLED')
);
COMMENT ON TABLE settlements IS 'The payout statement of one owner for one period. Its amounts are frozen once it leaves DRAFT.';
COMMENT ON COLUMN settlements.service IS 'The two services have their own payout rules and their own statements.';
COMMENT ON COLUMN settlements.transferred_amount IS 'Earnings that came with customers moved to this company, minus those that left with customers moved away.';
COMMENT ON COLUMN settlements.cash_amount IS 'Price of cash bookings in this statement. The owner already has this money.';
COMMENT ON COLUMN settlements.carried_amount IS 'Balance of the earlier CARRIED statement. Negative when the owner owes the platform.';
COMMENT ON COLUMN settlements.status IS 'CARRIED: too small or negative, so it moves to the next statement.';
COMMENT ON COLUMN settlements.approved_by IS 'Null when the payout rule approves automatically.';

CREATE TABLE payout_files (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  transfer_count int NOT NULL CHECK (transfer_count > 0),
  total_amount numeric(12,2) NOT NULL CHECK (total_amount > 0),
  created_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE payout_files IS 'Lists of bank transfers that an admin gives to the bank. Each transfer is in one file, so it cannot be sent twice.';

CREATE TABLE payout_runs (
  service text NOT NULL CHECK (service IN ('VAN','CAR_SHARING')),
  run_on date NOT NULL,
  finished_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (service, run_on)
);
COMMENT ON TABLE payout_runs IS 'Days for which the payout run is complete. A day that was missed is made up for.';

CREATE TABLE payouts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  settlement_id uuid NOT NULL,
  owner_id uuid NOT NULL,
  bank_account_id uuid NOT NULL,
  amount numeric(12,2) NOT NULL CHECK (amount > 0),
  status text NOT NULL DEFAULT 'CREATED' CHECK (status IN ('CREATED','SENT','PAID','RETURNED')),
  channel text NOT NULL,
  reference text NOT NULL UNIQUE,
  bank_reference text,
  failure_reason text,
  sent_at timestamptz, finished_at timestamptz,
  file_id uuid REFERENCES payout_files,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (settlement_id, owner_id) REFERENCES settlements (id, owner_id),
  FOREIGN KEY (bank_account_id, owner_id) REFERENCES owner_bank_accounts (id, owner_id),
  CHECK (status <> 'RETURNED' OR failure_reason IS NOT NULL)
);
CREATE INDEX payouts_settlement_idx ON payouts (settlement_id);
CREATE INDEX payouts_file_idx ON payouts (file_id) WHERE file_id IS NOT NULL;
CREATE UNIQUE INDEX one_live_payout_per_settlement ON payouts (settlement_id) WHERE status <> 'RETURNED';
CREATE INDEX payouts_bank_account_idx ON payouts (bank_account_id);
COMMENT ON TABLE payouts IS 'Bank transfers to owners. A transfer that the bank returns stays on record, and the next attempt is a new row.';

-- An admin stops the payouts of one owner while a report is looked at. Statements are still made, but no money leaves.
CREATE TABLE payout_holds (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  service text NOT NULL CHECK (service IN ('VAN','CAR_SHARING')),
  reason text NOT NULL CHECK (length(btrim(reason)) BETWEEN 3 AND 300),
  placed_by uuid NOT NULL REFERENCES users,
  placed_at timestamptz NOT NULL DEFAULT now(),
  released_by uuid REFERENCES users,
  released_at timestamptz,
  CHECK ((released_by IS NULL) = (released_at IS NULL))
);
CREATE UNIQUE INDEX one_open_payout_hold ON payout_holds (owner_id, service) WHERE released_at IS NULL;
CREATE INDEX payout_holds_owner_idx ON payout_holds (owner_id, placed_at DESC);
COMMENT ON TABLE payout_holds IS 'While one is open, no transfer of this owner and service is prepared or goes into a list for the bank.';
COMMENT ON COLUMN payout_holds.reason IS 'Only for admins. The owner reads that the payout waits, and not why.';

CREATE FUNCTION protect_payout_hold() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    -- Waits for a transfer that is being prepared or sent at this moment, and the next one waits for this.
    PERFORM 1 FROM owners WHERE id = NEW.owner_id FOR NO KEY UPDATE;
    IF NEW.released_at IS NOT NULL THEN
      RAISE EXCEPTION 'a hold starts open' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF TG_OP = 'DELETE' OR OLD.released_at IS NOT NULL
     OR to_jsonb(NEW) - '{released_by,released_at}'::text[] <> to_jsonb(OLD) - '{released_by,released_at}'::text[] THEN
    RAISE EXCEPTION 'holds are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER payout_hold_protected BEFORE INSERT OR UPDATE OR DELETE ON payout_holds
  FOR EACH ROW EXECUTE FUNCTION protect_payout_hold();

CREATE FUNCTION refuse_held_payout() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM 1 FROM owners WHERE id = NEW.owner_id FOR SHARE;
  IF EXISTS (SELECT 1 FROM payout_holds h JOIN settlements s ON s.service = h.service
             WHERE s.id = NEW.settlement_id AND h.owner_id = NEW.owner_id AND h.released_at IS NULL) THEN
    RAISE EXCEPTION 'the payouts of this owner are on hold' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER held_payout_not_prepared BEFORE INSERT ON payouts FOR EACH ROW EXECUTE FUNCTION refuse_held_payout();
CREATE TRIGGER held_payout_not_sent BEFORE UPDATE ON payouts FOR EACH ROW
  WHEN (NEW.status = 'SENT' AND OLD.status <> 'SENT') EXECUTE FUNCTION refuse_held_payout();
COMMENT ON COLUMN payouts.channel IS 'How it was sent, for example a file uploaded to the bank portal or the API of the bank.';
COMMENT ON COLUMN payouts.reference IS 'Our own reference, sent to the bank, so that a repeated request cannot pay twice.';

CREATE TABLE commissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  line_no bigint GENERATED ALWAYS AS IDENTITY,
  booking_id uuid NOT NULL REFERENCES bookings,
  owner_id uuid REFERENCES owners,
  entry text NOT NULL CHECK (entry IN ('BOOKING','TRANSFER_OUT','TRANSFER_IN','DIFFERENCE','DIFFERENCE_SHARE','REFUND','COMPLAINT')),
  booking_transfer_id uuid REFERENCES booking_transfers,
  rule_id uuid NOT NULL REFERENCES business_rules,
  customer_amount numeric(12,2) NOT NULL DEFAULT 0,
  commission_amount numeric(12,2) NOT NULL DEFAULT 0,
  transferred_amount numeric(12,2) NOT NULL DEFAULT 0,
  held_amount numeric(12,2) NOT NULL DEFAULT 0,
  platform_amount numeric(12,2) NOT NULL DEFAULT 0,
  cash_amount numeric(12,2) NOT NULL DEFAULT 0,
  provider_net numeric(12,2) NOT NULL DEFAULT 0,
  settlement_id uuid REFERENCES settlements,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT line_adds_up CHECK (provider_net = CASE WHEN owner_id IS NULL THEN 0 ELSE customer_amount - commission_amount + transferred_amount END),
  CONSTRAINT commission_only_with_customer_money CHECK (entry IN ('BOOKING','REFUND') OR (commission_amount = 0 AND (customer_amount = 0 OR entry = 'COMPLAINT'))),
  CONSTRAINT line_has_its_transfer CHECK ((entry IN ('BOOKING','REFUND','COMPLAINT')) OR booking_transfer_id IS NOT NULL),
  CONSTRAINT line_shape CHECK (CASE entry
    WHEN 'BOOKING' THEN owner_id IS NOT NULL AND transferred_amount = 0 AND held_amount = 0 AND platform_amount = 0
    WHEN 'TRANSFER_OUT' THEN owner_id IS NOT NULL AND transferred_amount <= 0 AND held_amount = 0 AND platform_amount = 0
    WHEN 'TRANSFER_IN' THEN owner_id IS NOT NULL AND transferred_amount >= 0 AND held_amount = 0 AND platform_amount = 0
    WHEN 'DIFFERENCE' THEN owner_id IS NULL AND held_amount <> 0 AND platform_amount = 0
    WHEN 'DIFFERENCE_SHARE' THEN held_amount = 0 AND (owner_id IS NULL) = (platform_amount <> 0)
    WHEN 'COMPLAINT' THEN customer_amount < 0 AND transferred_amount = 0 AND held_amount = 0 AND cash_amount = 0
      AND platform_amount = CASE WHEN owner_id IS NULL THEN customer_amount ELSE 0 END
    ELSE owner_id IS NOT NULL AND customer_amount < 0 AND commission_amount <= 0 AND platform_amount = 0 END)
);
CREATE UNIQUE INDEX one_commission_per_booking ON commissions (booking_id) WHERE entry = 'BOOKING';
CREATE UNIQUE INDEX one_move_per_transfer ON commissions (booking_transfer_id, entry) WHERE entry IN ('TRANSFER_OUT','TRANSFER_IN');
CREATE INDEX commissions_booking_idx ON commissions (booking_id, line_no);
CREATE INDEX commissions_unsettled_idx ON commissions (owner_id) WHERE settlement_id IS NULL;
COMMENT ON TABLE commissions IS 'The money trail of each booking, line by line. BOOKING takes the commission, once. TRANSFER_OUT and TRANSFER_IN move the earnings to the receiving company, DIFFERENCE holds what is left, DIFFERENCE_SHARE gives it out under the policy, REFUND takes back what the customer got back. Lines are never edited.';
COMMENT ON COLUMN commissions.owner_id IS 'The company whose earnings the line changes. Null for lines of the platform.';
COMMENT ON COLUMN commissions.rule_id IS 'The commission rule of the booking, or for DIFFERENCE_SHARE the policy that was applied.';
COMMENT ON COLUMN commissions.held_amount IS 'Change of the difference that is held and belongs to nobody yet.';
COMMENT ON COLUMN commissions.platform_amount IS 'Part of the difference that the platform keeps.';
COMMENT ON COLUMN commissions.provider_net IS 'Change of the earnings of that company.';
COMMENT ON COLUMN commissions.cash_amount IS 'For cash bookings, what that company collects itself.';

CREATE TABLE ledger_entries (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  transaction_id uuid NOT NULL,
  account text NOT NULL CHECK (account IN ('PROVIDER_CLEARING','CUSTOMER_PREPAYMENT','OWNER_PAYABLE','PLATFORM_COMMISSION','PLATFORM_DIFFERENCE','DIFFERENCE_HELD','GATEWAY_FEES','PASSENGER_REFUNDS','CASH_WITH_OWNER','OWNER_RECEIVABLE','BANK','COMPLAINT_COSTS')),
  owner_id uuid REFERENCES owners,
  booking_id uuid REFERENCES bookings,
  amount numeric(12,2) NOT NULL CHECK (amount <> 0),
  description text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ledger_entries_booking_idx ON ledger_entries (booking_id) WHERE booking_id IS NOT NULL;
CREATE INDEX ledger_entries_transaction_idx ON ledger_entries (transaction_id);
CREATE INDEX ledger_entries_owner_idx ON ledger_entries (owner_id, account);
COMMENT ON TABLE ledger_entries IS 'Append-only double-entry ledger. Debits are positive, credits negative, and every transaction sums to zero.';

-- ===================================================================== tickets, tracking
CREATE TABLE tickets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reference text NOT NULL UNIQUE,
  booking_id uuid NOT NULL,
  passenger_id uuid,
  seat_no smallint,
  token_hash text NOT NULL UNIQUE,
  status text NOT NULL DEFAULT 'ISSUED' CHECK (status IN ('ISSUED','BOARDED','CANCELLED','EXPIRED')),
  boarded_at timestamptz, boarded_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (booking_id) REFERENCES bookings,
  FOREIGN KEY (passenger_id, booking_id) REFERENCES booking_passengers (id, booking_id),
  CHECK ((status = 'BOARDED') = (boarded_at IS NOT NULL))
);
CREATE INDEX tickets_booking_idx ON tickets (booking_id);
COMMENT ON TABLE tickets IS 'QR tickets. The QR carries a random token and no personal details; only its hash is stored.';

CREATE TABLE ticket_scans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id uuid REFERENCES tickets,
  trip_id uuid NOT NULL REFERENCES trips,
  scanned_by uuid NOT NULL REFERENCES users,
  method text NOT NULL CHECK (method IN ('SCAN','NUMBER','LIST')),
  result text NOT NULL CHECK (result IN ('BOARDED','ALREADY_BOARDED','WRONG_TRIP','CANCELLED','UNKNOWN','UNDONE')),
  scanned_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((ticket_id IS NULL) = (result = 'UNKNOWN'))
);
CREATE INDEX ticket_scans_trip_idx ON ticket_scans (trip_id, scanned_at);
CREATE INDEX ticket_scans_ticket_idx ON ticket_scans (ticket_id);
COMMENT ON TABLE ticket_scans IS 'Every ticket that was checked at the door, also the refused ones. Append-only.';

CREATE TABLE driver_locations (
  trip_id uuid NOT NULL REFERENCES trips,
  recorded_at timestamptz NOT NULL,
  assignment_id uuid NOT NULL REFERENCES trip_assignments,
  geo geography(Point,4326) NOT NULL,
  accuracy_m real CHECK (accuracy_m >= 0),
  PRIMARY KEY (trip_id, recorded_at)
);
CREATE INDEX driver_locations_age_idx ON driver_locations USING brin (recorded_at);
COMMENT ON TABLE driver_locations IS 'GPS points of trips on the road only. Deleted when they are older than the server setting TRACKING_KEEP_DAYS.';

CREATE TABLE trip_shares (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES bookings,
  token_hash text NOT NULL UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now(),
  revoked_at timestamptz
);
CREATE UNIQUE INDEX trip_shares_one_open ON trip_shares (booking_id) WHERE revoked_at IS NULL;
COMMENT ON TABLE trip_shares IS 'A link with which family and friends see the van of one booking, without a login. It ends with the trip, or when the passenger stops it.';
COMMENT ON COLUMN trip_shares.token_hash IS 'Only a fingerprint, so that a copy of the database opens no link.';

-- ===================================================================== reviews, support, notifications, admin, audit
CREATE TABLE reviews (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL UNIQUE REFERENCES bookings,
  -- The company that made the trip, which is not always the one that sold it.
  owner_id uuid NOT NULL REFERENCES owners,
  rating smallint NOT NULL CHECK (rating BETWEEN 1 AND 5),
  praise text[] NOT NULL DEFAULT '{}' CHECK (praise <@ ARRAY['ON_TIME','CLEAN_VAN','SAFE_DRIVING','HELPFUL_DRIVER']),
  comment text CHECK (length(comment) BETWEEN 1 AND 1000),
  status text NOT NULL DEFAULT 'PUBLISHED' CHECK (status IN ('PUBLISHED','HIDDEN')),
  moderated_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (status = 'PUBLISHED' OR moderated_by IS NOT NULL)
);
CREATE INDEX reviews_owner_idx ON reviews (owner_id, created_at DESC) WHERE status = 'PUBLISHED';
CREATE INDEX reviews_newest_idx ON reviews (created_at DESC);
COMMENT ON TABLE reviews IS 'One review per completed booking. Only an admin can hide one, and nobody can change or delete it.';

CREATE FUNCTION check_review() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'a review cannot be deleted' USING ERRCODE = 'check_violation';
  END IF;
  IF TG_OP = 'UPDATE' THEN
    IF (to_jsonb(NEW) - 'status' - 'moderated_by') <> (to_jsonb(OLD) - 'status' - 'moderated_by') THEN
      RAISE EXCEPTION 'a review cannot be changed' USING ERRCODE = 'check_violation';
    END IF;
  ELSIF NOT EXISTS (SELECT 1 FROM bookings b JOIN trips t ON t.id = b.trip_id
      WHERE b.id = NEW.booking_id AND b.status = 'COMPLETED' AND t.owner_id = NEW.owner_id) THEN
    RAISE EXCEPTION 'only a finished trip can be rated, and only for the company that made it' USING ERRCODE = 'check_violation';
  END IF;
  RETURN CASE TG_OP WHEN 'DELETE' THEN OLD ELSE NEW END;
END $$;
CREATE TRIGGER review_allowed BEFORE INSERT OR UPDATE OR DELETE ON reviews FOR EACH ROW EXECUTE FUNCTION check_review();

CREATE TABLE support_tickets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reference text NOT NULL UNIQUE,
  opened_by uuid NOT NULL REFERENCES users,
  side text NOT NULL CHECK (side IN ('PASSENGER','DRIVER')),
  topic text NOT NULL CHECK (topic IN ('EMERGENCY','BOOKING','PAYMENT','DRIVER_OR_VAN','LOST_ITEM','OTHER','BREAKDOWN','LATE','ROAD_CLOSED','CANNOT_DRIVE')),
  booking_id uuid REFERENCES bookings,
  trip_id uuid REFERENCES trips,
  -- OPEN waits for the team, ANSWERED for the person.
  status text NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','ANSWERED','CLOSED')),
  -- What an admin decided to send back after a complaint.
  refund_id uuid UNIQUE REFERENCES refunds,
  refund_payer text CHECK (refund_payer IN ('COMPANY','PLATFORM')),
  -- An emergency rings until somebody of the team takes it. Alarms counts the rounds of text messages.
  taken_by uuid REFERENCES users,
  taken_at timestamptz,
  alarms smallint NOT NULL DEFAULT 0 CHECK (alarms BETWEEN 0 AND 3),
  alarmed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (booking_id IS NULL OR trip_id IS NOT NULL),
  CHECK (side = 'PASSENGER' OR (trip_id IS NOT NULL AND booking_id IS NULL)),
  CHECK (side = 'DRIVER' OR topic NOT IN ('BREAKDOWN','LATE','ROAD_CLOSED','CANNOT_DRIVE')),
  CONSTRAINT support_tickets_taken CHECK ((taken_by IS NULL) = (taken_at IS NULL) AND (taken_at IS NULL OR topic = 'EMERGENCY')),
  CONSTRAINT support_tickets_alarmed CHECK ((alarms = 0) = (alarmed_at IS NULL)),
  CHECK ((refund_id IS NULL) = (refund_payer IS NULL) AND (refund_id IS NULL OR (booking_id IS NOT NULL AND status = 'CLOSED')))
);
CREATE INDEX support_tickets_queue_idx ON support_tickets (status, created_at);
CREATE INDEX support_tickets_person_idx ON support_tickets (opened_by, created_at DESC);
CREATE INDEX support_tickets_trip_idx ON support_tickets (trip_id);
-- Somebody who presses the button again and again has one emergency.
CREATE UNIQUE INDEX support_tickets_one_emergency ON support_tickets (opened_by) WHERE topic = 'EMERGENCY' AND status <> 'CLOSED';
CREATE INDEX support_tickets_ringing_idx ON support_tickets (alarmed_at) WHERE topic = 'EMERGENCY' AND status = 'OPEN' AND taken_at IS NULL;
COMMENT ON COLUMN support_tickets.taken_by IS 'The admin who takes care of an emergency. Until then it rings on the admin website.';
COMMENT ON COLUMN support_tickets.alarms IS 'How often the phones of the team were told about an emergency that nobody has taken.';
COMMENT ON TABLE support_tickets IS 'What passengers ask, what drivers report on a trip, and emergencies.';

CREATE TABLE emergency_phones (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL CHECK (btrim(name) <> ''),
  phone text NOT NULL UNIQUE CHECK (phone ~ '^\+[1-9][0-9]{7,14}$'),
  locale text NOT NULL DEFAULT 'en' CHECK (locale IN ('en','ta','si')),
  added_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX emergency_phones_added_by_idx ON emergency_phones (added_by);
COMMENT ON TABLE emergency_phones IS 'Phones of the team that get a text message when an emergency arrives.';

CREATE TABLE support_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id uuid NOT NULL REFERENCES support_tickets,
  author_id uuid NOT NULL REFERENCES users,
  staff boolean NOT NULL,
  -- A note that only the team sees.
  internal boolean NOT NULL DEFAULT false,
  -- Written to the company of the trip too, or by it. What the person wrote is never shown to the company.
  company boolean NOT NULL DEFAULT false,
  body text NOT NULL CHECK (length(body) BETWEEN 1 AND 2000),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (staff OR NOT internal),
  CHECK (NOT (company AND internal))
);
CREATE INDEX support_messages_ticket_idx ON support_messages (ticket_id, created_at);
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON support_messages FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON support_messages EXECUTE FUNCTION forbid_change();
COMMENT ON TABLE support_messages IS 'Conversation on a support ticket. Internal notes are visible to staff only.';

CREATE TABLE notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users,
  audience text NOT NULL CHECK (audience IN ('PASSENGER','COMPANY','DRIVER','CAR_OWNER')),
  code text NOT NULL,
  texts jsonb NOT NULL CHECK (texts ?& ARRAY['en','ta','si']),
  link text,
  link_id uuid,
  -- Something that a repeated job tells only once.
  dedupe_key text,
  created_at timestamptz NOT NULL DEFAULT now(),
  read_at timestamptz,
  CHECK (link IS NOT NULL OR link_id IS NULL),
  UNIQUE (user_id, dedupe_key)
);
CREATE INDEX notifications_newest ON notifications (user_id, created_at DESC);
CREATE INDEX notifications_unread ON notifications (user_id) WHERE read_at IS NULL;
COMMENT ON TABLE notifications IS 'What a person sees under Notifications, in three languages. One person can have several places to read them: passenger, company, driver, car owner.';
CREATE TABLE company_alerts (
  user_id uuid PRIMARY KEY REFERENCES users,
  topics text[] NOT NULL CHECK (topics <@ ARRAY['BOOKINGS','FEW_BOOKINGS','HIRE_REQUESTS','PAPERS','REVIEWS']),
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE company_alerts IS 'The notifications that a company has chosen. Without a row: all but new reviews. Messages about money, emergencies, moved passengers and checks are always sent.';
CREATE TABLE device_tokens (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users,
  app text NOT NULL CHECK (app IN ('PASSENGER','DRIVER')),
  token text NOT NULL UNIQUE,
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX device_tokens_user_idx ON device_tokens (user_id);
COMMENT ON TABLE device_tokens IS 'Push tokens of installed mobile apps.';

CREATE TABLE system_settings (
  key text PRIMARY KEY,
  value jsonb NOT NULL,
  updated_by uuid REFERENCES users,
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE system_settings IS 'Admin-editable configuration: technical settings such as hold minutes, GPS interval and retention days. Business terms are in business_rules.';

CREATE TABLE status_history (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  entity_type text NOT NULL CHECK (entity_type IN ('TRIP','BOOKING','PAYMENT','REFUND','SETTLEMENT','PRIVATE_HIRE','CHARGE')),
  entity_id uuid NOT NULL,
  from_status text, to_status text NOT NULL,
  actor_id uuid REFERENCES users, reason text,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX status_history_time_idx ON status_history (created_at DESC, id DESC);
CREATE INDEX status_history_entity_idx ON status_history (entity_type, entity_id, id);
COMMENT ON TABLE status_history IS 'Append-only state changes of trips, bookings, payments and other state machines.';

CREATE TABLE audit_logs (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  actor_id uuid REFERENCES users,
  actor_role text,
  action text NOT NULL,
  entity_type text NOT NULL, entity_id uuid,
  before_state jsonb, after_state jsonb,
  ip inet, request_id text,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX audit_logs_entity_idx ON audit_logs (entity_type, entity_id);
CREATE INDEX audit_logs_time_idx ON audit_logs (created_at DESC, id DESC);
CREATE INDEX audit_logs_actor_idx ON audit_logs (actor_id, created_at);
COMMENT ON TABLE audit_logs IS 'Append-only record of privileged and sensitive actions. Personal data is masked before it is written.';

-- ===================================================================== guards
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['owner_verification_history','driver_verification_history','vehicle_verification_history',
    'driver_assignment_history','trip_seat_changes','trip_mode_overrides','trip_transfers','booking_transfers','difference_decisions','transfer_responses','payment_events','cash_dues','cash_collections','cash_corrections','ledger_entries',
    'ticket_scans','status_history','audit_logs'] LOOP
    EXECUTE format('CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON %I FOR EACH ROW EXECUTE FUNCTION forbid_change()', t);
    EXECUTE format('CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON %I EXECUTE FUNCTION forbid_change()', t);
  END LOOP;
END $$;

-- A trip can be sold or started only with a verified, active vehicle, within
-- its verified capacity, and with a current driver assignment.
CREATE FUNCTION check_trip_operable() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v vehicles;
BEGIN
  IF NEW.status NOT IN ('PUBLISHED','IN_PROGRESS') THEN RETURN NEW; END IF;
  SELECT * INTO v FROM vehicles WHERE id = NEW.vehicle_id FOR SHARE;
  IF NEW.status = 'PUBLISHED' AND (v.verification_status <> 'VERIFIED' OR v.operating_status <> 'ACTIVE') THEN
    RAISE EXCEPTION 'vehicle is not verified and active' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.status = 'PUBLISHED' AND (SELECT car_sharing_only FROM owners WHERE id = NEW.owner_id) THEN
    RAISE EXCEPTION 'the owner is registered only for car sharing' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.passenger_seats > COALESCE(v.verified_passenger_seats, 0) THEN
    RAISE EXCEPTION 'trip exceeds verified vehicle capacity' USING ERRCODE = 'check_violation';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM trip_assignments a WHERE a.trip_id = NEW.id AND a.status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP')) THEN
    RAISE EXCEPTION 'trip has no driver' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trip_operable BEFORE INSERT OR UPDATE OF status, vehicle_id, passenger_seats ON trips
  FOR EACH ROW EXECUTE FUNCTION check_trip_operable();

-- Locks the driver row, so that an assignment and a leave request (or a
-- suspension) for the same driver cannot pass each other.
CREATE FUNCTION check_driver_eligible() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE d drivers;
BEGIN
  IF NEW.status NOT IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP') THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND OLD.driver_id <> NEW.driver_id THEN
    RAISE EXCEPTION 'replace a driver with a new assignment row' USING ERRCODE = 'check_violation';
  END IF;
  SELECT * INTO d FROM drivers WHERE id = NEW.driver_id FOR NO KEY UPDATE;
  IF d.verification_status <> 'VERIFIED' OR d.account_status <> 'ACTIVE' THEN
    RAISE EXCEPTION 'driver is not verified and active' USING ERRCODE = 'check_violation';
  END IF;
  IF d.user_id IS NULL THEN
    RAISE EXCEPTION 'the driver has no login yet' USING ERRCODE = 'check_violation';
  END IF;
  IF d.licence_expires_on < (upper(NEW.occupied) AT TIME ZONE 'Asia/Colombo')::date THEN
    RAISE EXCEPTION 'driving licence expires before the trip ends' USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM driver_unavailability u WHERE u.driver_id = NEW.driver_id AND u.period && NEW.occupied) THEN
    RAISE EXCEPTION 'driver is unavailable in this period' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER driver_eligible BEFORE INSERT OR UPDATE OF driver_id, occupied, status ON trip_assignments
  FOR EACH ROW EXECUTE FUNCTION check_driver_eligible();

CREATE FUNCTION check_unavailability_free() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM 1 FROM drivers WHERE id = NEW.driver_id FOR NO KEY UPDATE;
  IF EXISTS (SELECT 1 FROM trip_assignments a WHERE a.driver_id = NEW.driver_id
             AND a.status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP') AND a.occupied && NEW.period) THEN
    RAISE EXCEPTION 'driver already has a trip in this period' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER unavailability_free BEFORE INSERT OR UPDATE ON driver_unavailability
  FOR EACH ROW EXECUTE FUNCTION check_unavailability_free();

-- The first confirmed booking locks the mode; a conflicting one is refused.
CREATE FUNCTION lock_mode_on_confirm() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE wanted text := CASE NEW.booking_type WHEN 'SEAT' THEN 'SEAT_ONLY' ELSE 'PRIVATE_ONLY' END;
        t trips;
BEGIN
  IF NEW.status <> 'CONFIRMED' OR (TG_OP = 'UPDATE' AND OLD.status = 'CONFIRMED' AND OLD.trip_id = NEW.trip_id) THEN RETURN NEW; END IF;
  SELECT * INTO t FROM trips WHERE id = NEW.trip_id FOR UPDATE;
  IF t.declared_mode NOT IN ('FLEXIBLE', wanted) OR COALESCE(t.locked_mode, wanted) <> wanted THEN
    RAISE EXCEPTION 'trip is not open for this booking type' USING ERRCODE = 'check_violation';
  END IF;
  IF t.locked_mode IS NULL THEN UPDATE trips SET locked_mode = wanted WHERE id = t.id; END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER booking_locks_mode BEFORE INSERT OR UPDATE OF status, trip_id ON bookings
  FOR EACH ROW EXECUTE FUNCTION lock_mode_on_confirm();

CREATE FUNCTION protect_locked_mode() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.locked_mode IS NOT NULL AND NEW.locked_mode IS DISTINCT FROM OLD.locked_mode AND NOT EXISTS (
    SELECT 1 FROM trip_mode_overrides o WHERE o.trip_id = OLD.id AND o.previous_mode = OLD.locked_mode
      AND o.transaction_id = pg_current_xact_id()) THEN
    RAISE EXCEPTION 'booking mode is locked' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER locked_mode_protected BEFORE UPDATE OF locked_mode ON trips
  FOR EACH ROW EXECUTE FUNCTION protect_locked_mode();

CREATE FUNCTION check_refund_total() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE paid numeric; other numeric;
BEGIN
  IF NEW.status IN ('FAILED','REJECTED') THEN RETURN NEW; END IF;
  SELECT amount INTO paid FROM payments WHERE id = NEW.payment_id FOR NO KEY UPDATE;
  SELECT COALESCE(sum(amount), 0) INTO other FROM refunds
    WHERE payment_id = NEW.payment_id AND id <> NEW.id AND status NOT IN ('FAILED','REJECTED');
  IF other + NEW.amount > paid THEN
    RAISE EXCEPTION 'refunds exceed the payment' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER refund_total BEFORE INSERT OR UPDATE ON refunds FOR EACH ROW EXECUTE FUNCTION check_refund_total();

-- The amount never changes, and money that has arrived is never taken back.
CREATE FUNCTION protect_refund() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'refunds are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF (NEW.payment_id, NEW.amount, NEW.reason, NEW.requested_by, NEW.created_at) IS DISTINCT FROM (OLD.payment_id, OLD.amount, OLD.reason, OLD.requested_by, OLD.created_at) THEN
    RAISE EXCEPTION 'a refund cannot be changed' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status <> OLD.status AND (OLD.status, NEW.status) NOT IN (('REQUESTED','APPROVED'),('REQUESTED','REJECTED'),('APPROVED','SENT'),
      ('SENT','SUCCEEDED'),('SENT','FAILED'),('FAILED','APPROVED')) THEN
    RAISE EXCEPTION 'a refund cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER refund_protected BEFORE UPDATE OR DELETE ON refunds FOR EACH ROW EXECUTE FUNCTION protect_refund();

CREATE FUNCTION check_charge_approver() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.status IN ('APPROVED','PAID') AND NEW.decided_by IS DISTINCT FROM (SELECT passenger_id FROM bookings WHERE id = NEW.booking_id) THEN
    RAISE EXCEPTION 'only the passenger can approve a charge' USING ERRCODE = 'check_violation';
  END IF;
  IF TG_OP = 'UPDATE' THEN
    IF (to_jsonb(NEW) - 'status' - 'decided_by' - 'decided_at') IS DISTINCT FROM (to_jsonb(OLD) - 'status' - 'decided_by' - 'decided_at') THEN
      RAISE EXCEPTION 'a charge that was sent cannot change' USING ERRCODE = 'check_violation';
    END IF;
    IF (OLD.status, NEW.status) NOT IN (('PENDING_APPROVAL','APPROVED'), ('PENDING_APPROVAL','REJECTED'), ('PENDING_APPROVAL','WITHDRAWN'),
        ('APPROVED','WITHDRAWN'), ('APPROVED','PAID')) THEN
      RAISE EXCEPTION 'a charge cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER charge_approver BEFORE INSERT OR UPDATE ON additional_charges FOR EACH ROW EXECUTE FUNCTION check_charge_approver();

CREATE FUNCTION check_ledger_balanced() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF (SELECT sum(amount) FROM ledger_entries WHERE transaction_id = NEW.transaction_id) <> 0 THEN
    RAISE EXCEPTION 'ledger transaction does not balance' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER ledger_balanced AFTER INSERT ON ledger_entries DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION check_ledger_balanced();

CREATE FUNCTION check_tracking_allowed() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM trip_assignments a JOIN trips t ON t.id = a.trip_id
    WHERE a.id = NEW.assignment_id AND a.trip_id = NEW.trip_id AND a.status = 'ON_TRIP' AND t.status = 'IN_PROGRESS'
      AND NEW.recorded_at BETWEEN t.actual_started_at AND clock_timestamp()
  ) THEN
    RAISE EXCEPTION 'location sharing is allowed only during an active trip' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER tracking_allowed BEFORE INSERT OR UPDATE ON driver_locations FOR EACH ROW EXECUTE FUNCTION check_tracking_allowed();

-- Rules are history. A running rule can only be given an end, and one that has not started can be removed.
CREATE FUNCTION protect_business_rule() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF lower(OLD.effective) <= now() THEN
      RAISE EXCEPTION 'a rule that has applied cannot be removed' USING ERRCODE = 'restrict_violation';
    END IF;
    RETURN OLD;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF lower(NEW.effective) < now() THEN
      RAISE EXCEPTION 'a rule cannot start in the past' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF to_jsonb(NEW) - 'effective' <> to_jsonb(OLD) - 'effective' OR lower(NEW.effective) <> lower(OLD.effective)
     OR upper(OLD.effective) <= now() OR upper(NEW.effective) < now() THEN
    RAISE EXCEPTION 'only the end of a current rule can change' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER business_rule_protected BEFORE INSERT OR UPDATE OR DELETE ON business_rules
  FOR EACH ROW EXECUTE FUNCTION protect_business_rule();

-- The due is the fare of a cash booking. Cash is taken only once the trip has started, and never more than is due.
CREATE FUNCTION check_cash_due() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM bookings WHERE id = NEW.booking_id AND payment_method = 'CASH' AND fare_amount = NEW.amount_due) THEN
    RAISE EXCEPTION 'the cash due must be the fare of a cash booking' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cash_due_allowed BEFORE INSERT ON cash_dues FOR EACH ROW EXECUTE FUNCTION check_cash_due();
CREATE FUNCTION check_cash_collection() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE due numeric;
BEGIN
  SELECT amount_due INTO due FROM cash_dues WHERE booking_id = NEW.booking_id FOR UPDATE;
  IF NEW.amount_collected + (SELECT amount_collected FROM cash_balances WHERE booking_id = NEW.booking_id) > due THEN
    RAISE EXCEPTION 'more cash than is due' USING ERRCODE = 'check_violation';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM bookings b JOIN trips t ON t.id = b.trip_id WHERE b.id = NEW.booking_id AND b.status IN ('CONFIRMED','COMPLETED')
                 AND t.status IN ('IN_PROGRESS','COMPLETED')) THEN
    RAISE EXCEPTION 'cash is collected on the trip' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cash_collection_allowed BEFORE INSERT ON cash_collections FOR EACH ROW EXECUTE FUNCTION check_cash_collection();
-- Money in a payout statement is closed.
CREATE FUNCTION cash_is_settled(of_booking uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM commissions WHERE booking_id = of_booking AND settlement_id IS NOT NULL)
$$;
CREATE FUNCTION check_cash_correction() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE of_booking uuid;
BEGIN
  SELECT booking_id INTO of_booking FROM cash_collections WHERE id = NEW.collection_id;
  PERFORM 1 FROM cash_dues WHERE booking_id = of_booking FOR UPDATE;
  -- A payout that is being made at this moment comes first or sees the correction.
  PERFORM 1 FROM commissions WHERE booking_id = of_booking ORDER BY id FOR UPDATE;
  IF cash_is_settled(of_booking) THEN
    RAISE EXCEPTION 'this cash is already in a statement' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cash_correction_allowed BEFORE INSERT ON cash_corrections FOR EACH ROW EXECUTE FUNCTION check_cash_correction();

-- The confirmed price and the original booking never change. Only a recorded transfer moves a booking.
CREATE FUNCTION protect_booking() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.original_trip_id <> NEW.trip_id THEN
      RAISE EXCEPTION 'a new booking starts on its original trip' USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.payment_method = 'CASH' AND (SELECT ((business_rule('CASH_PAYMENT', owner_id, product_type, now())).value->>'enabled')::boolean
                                        FROM trips WHERE id = NEW.trip_id) IS NOT TRUE THEN
      RAISE EXCEPTION 'cash is not enabled for this trip' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF (NEW.reference, NEW.original_trip_id, NEW.passenger_id, NEW.booking_type, NEW.fare_amount, NEW.fare_breakdown,
      NEW.commission_rule_id, NEW.cancellation_rule_id)
     IS DISTINCT FROM (OLD.reference, OLD.original_trip_id, OLD.passenger_id, OLD.booking_type, OLD.fare_amount, OLD.fare_breakdown,
      OLD.commission_rule_id, OLD.cancellation_rule_id)
     OR OLD.transfer_notice_version IS NOT NULL AND NEW.transfer_notice_version IS DISTINCT FROM OLD.transfer_notice_version THEN
    RAISE EXCEPTION 'the price and origin of a booking cannot change' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.payment_method <> OLD.payment_method THEN
    IF OLD.confirmed_at IS NOT NULL THEN
      RAISE EXCEPTION 'how a confirmed booking is paid cannot change' USING ERRCODE = 'restrict_violation';
    END IF;
    IF NEW.payment_method = 'CASH' AND (SELECT ((business_rule('CASH_PAYMENT', owner_id, product_type, now())).value->>'enabled')::boolean
                                        FROM trips WHERE id = NEW.trip_id) IS NOT TRUE THEN
      RAISE EXCEPTION 'cash is not enabled for this trip' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  IF NEW.trip_id <> OLD.trip_id AND NOT EXISTS (
    SELECT 1 FROM booking_transfers t WHERE t.booking_id = OLD.id AND t.from_trip_id = OLD.trip_id
      AND t.to_trip_id = NEW.trip_id AND t.transaction_id = pg_current_xact_id()) THEN
    RAISE EXCEPTION 'a booking moves only through a recorded transfer' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER booking_protected BEFORE INSERT OR UPDATE ON bookings FOR EACH ROW EXECUTE FUNCTION protect_booking();

CREATE FUNCTION check_trip_transfer() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE a trips; b trips; d business_rules; r business_rules; hours numeric;
BEGIN
  -- Always in the same order, so that two opposite transfers cannot block each other.
  PERFORM 1 FROM trips WHERE id IN (NEW.from_trip_id, NEW.to_trip_id) ORDER BY id FOR UPDATE;
  SELECT * INTO a FROM trips WHERE id = NEW.from_trip_id;
  SELECT * INTO b FROM trips WHERE id = NEW.to_trip_id;
  IF a.status <> 'PUBLISHED' OR b.status <> 'PUBLISHED' OR NOT b.accepts_transfers THEN
    RAISE EXCEPTION 'both trips must be on sale and the receiving trip open for transfers' USING ERRCODE = 'check_violation';
  END IF;
  IF (a.origin_id, a.destination_id, (a.departs_at AT TIME ZONE 'Asia/Colombo')::date)
     <> (b.origin_id, b.destination_id, (b.departs_at AT TIME ZONE 'Asia/Colombo')::date) THEN
    RAISE EXCEPTION 'the trips differ in route or date' USING ERRCODE = 'check_violation';
  END IF;
  d := business_rule('TRANSFER_DEADLINE', a.owner_id, a.product_type, now());
  r := business_rule('TRANSFER_REFUSAL', a.owner_id, a.product_type, now());
  IF NEW.deadline_rule_id IS DISTINCT FROM d.id OR NEW.refusal_rule_id IS DISTINCT FROM r.id
     OR NEW.difference_rule_id IS DISTINCT FROM (business_rule('TRANSFER_DIFFERENCE', a.owner_id, a.product_type, now())).id THEN
    RAISE EXCEPTION 'the transfer must use the rules in force' USING ERRCODE = 'check_violation';
  END IF;
  hours := (d.value->>'hoursBeforeDeparture')::numeric;
  IF NEW.requested_as = 'CUSTOMER' THEN
    -- Only somebody who was moved to this trip and has not answered yet, under the terms of that move.
    SELECT (q.value->>'answerUntilHours')::numeric INTO hours
      FROM bookings k JOIN booking_transfers m ON m.booking_id = k.id AND m.to_trip_id = k.trip_id
      JOIN trip_transfers o ON o.id = m.transfer_id AND o.requested_as <> 'CUSTOMER' JOIN business_rules q ON q.id = o.refusal_rule_id
      WHERE k.trip_id = a.id AND k.passenger_id = NEW.requested_by AND k.status = 'CONFIRMED' AND (q.value->>'offerOtherTrip')::boolean
        AND NOT EXISTS (SELECT 1 FROM transfer_responses x WHERE x.booking_transfer_id = m.id)
      ORDER BY m.created_at DESC LIMIT 1;
    IF hours IS NULL THEN
      RAISE EXCEPTION 'this customer has no open choice of another trip' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  IF now() > LEAST(a.departs_at, b.departs_at) - make_interval(secs => hours::float8 * 3600) THEN
    RAISE EXCEPTION 'the transfer deadline has passed' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trip_transfer_allowed BEFORE INSERT ON trip_transfers FOR EACH ROW EXECUTE FUNCTION check_trip_transfer();

CREATE FUNCTION check_booking_transfer() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE k bookings; rest numeric; own_price numeric; seats int; first_company uuid; receiver uuid;
BEGIN
  SELECT * INTO k FROM bookings WHERE id = NEW.booking_id FOR UPDATE;
  IF k.trip_id <> NEW.from_trip_id OR k.booking_type <> 'SEAT' OR k.status <> 'CONFIRMED' THEN
    RAISE EXCEPTION 'only a confirmed seat booking of this trip can move' USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM trip_transfers WHERE id = NEW.transfer_id AND requested_as = 'CUSTOMER' AND requested_by <> k.passenger_id) THEN
    RAISE EXCEPTION 'customers can move only their own booking' USING ERRCODE = 'check_violation';
  END IF;
  SELECT count(*) INTO seats FROM booking_seats WHERE booking_id = k.id AND trip_id = NEW.from_trip_id AND released_at IS NULL;
  SELECT sum(customer_amount - commission_amount) INTO rest FROM commissions WHERE booking_id = k.id;
  SELECT owner_id INTO first_company FROM trips WHERE id = k.original_trip_id;
  SELECT owner_id, seat_price * seats INTO receiver, own_price FROM trips WHERE id = NEW.to_trip_id;
  -- A company that moves its own customer to another of its vans keeps its earnings.
  IF NEW.seat_count <> seats OR NEW.customer_amount <> k.fare_amount OR NEW.receiver_list_amount <> own_price
     OR NEW.provider_amount IS DISTINCT FROM (CASE WHEN receiver = first_company THEN rest ELSE LEAST(own_price, rest) END)
     OR NEW.difference_amount <> rest - NEW.provider_amount THEN
    RAISE EXCEPTION 'the amounts do not follow the booking and its one commission' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER booking_transfer_allowed BEFORE INSERT ON booking_transfers FOR EACH ROW EXECUTE FUNCTION check_booking_transfer();

-- A full van hire may take the van from a seat trip only while nobody has a seat on that trip.
CREATE FUNCTION protect_sold_trip() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.status IN ('PAUSED','WITHDRAWN') AND EXISTS (
    SELECT 1 FROM trip_seats s LEFT JOIN seat_holds h ON h.id = s.hold_id
    WHERE s.trip_id = NEW.id AND (s.state = 'BOOKED' OR (s.state = 'HELD' AND h.expires_at > now()))) THEN
    RAISE EXCEPTION 'the trip already has customers' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER sold_trip_protected BEFORE UPDATE OF status ON trips FOR EACH ROW EXECUTE FUNCTION protect_sold_trip();

-- Bank details never change in place, and an owner cannot approve their own account.
CREATE FUNCTION protect_bank_account() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'bank accounts are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'UPDATE' THEN
    IF (NEW.owner_id, NEW.bank_code, NEW.branch_code, NEW.holder_name, NEW.account_number_encrypted, NEW.account_last4)
       IS DISTINCT FROM (OLD.owner_id, OLD.bank_code, OLD.branch_code, OLD.holder_name, OLD.account_number_encrypted, OLD.account_last4) THEN
      RAISE EXCEPTION 'changed bank details need a new row and a new check' USING ERRCODE = 'restrict_violation';
    END IF;
    IF NEW.status <> OLD.status AND (OLD.status, NEW.status) NOT IN (('PENDING','VERIFIED'),('PENDING','REJECTED'),('VERIFIED','REPLACED')) THEN
      RAISE EXCEPTION 'this bank account decision is final' USING ERRCODE = 'restrict_violation';
    END IF;
  ELSIF NEW.status <> 'PENDING' THEN
    RAISE EXCEPTION 'a new bank account starts unchecked' USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM owners WHERE id = NEW.owner_id AND user_id = NEW.verified_by) THEN
    RAISE EXCEPTION 'owners cannot verify their own bank account' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER bank_account_protected BEFORE INSERT OR UPDATE OR DELETE ON owner_bank_accounts
  FOR EACH ROW EXECUTE FUNCTION protect_bank_account();

-- At the end of every transaction the money trail of a booking must match the booking: one commission, the
-- company that drives the customer, and the difference either held or given out under the policy.
CREATE FUNCTION check_money_trail() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE k bookings; m booking_transfers; policy uuid; terms jsonb; now_with uuid; first_company uuid;
        percent numeric; paid numeric; fee numeric; held numeric; kept numeric; shares int;
        rest numeric; earns numeric; difference numeric; to_first numeric;
BEGIN
  SELECT * INTO k FROM bookings WHERE id = NEW.booking_id;
  SELECT (value->>'percent')::numeric INTO percent FROM business_rules WHERE id = k.commission_rule_id;
  SELECT owner_id INTO first_company FROM trips WHERE id = k.original_trip_id;
  SELECT owner_id INTO now_with FROM trips WHERE id = k.trip_id;
  SELECT x.* INTO m FROM booking_transfers x JOIN trip_transfers t ON t.id = x.transfer_id
    JOIN commissions c ON c.booking_transfer_id = x.id AND c.entry = 'TRANSFER_IN' WHERE x.booking_id = k.id ORDER BY c.line_no DESC LIMIT 1;
  IF (SELECT count(*) FROM booking_transfers WHERE booking_id = k.id) * 2 <>
     (SELECT count(*) FROM commissions WHERE booking_id = k.id AND entry IN ('TRANSFER_OUT','TRANSFER_IN')) OR m.to_trip_id <> k.trip_id THEN
    RAISE EXCEPTION 'the earnings did not move with the customer' USING ERRCODE = 'check_violation';
  END IF;
  SELECT sum(customer_amount), sum(commission_amount), sum(held_amount), sum(platform_amount) INTO paid, fee, held, kept
    FROM commissions WHERE booking_id = k.id AND entry <> 'COMPLAINT';
  IF NOT EXISTS (SELECT 1 FROM commissions WHERE booking_id = k.id AND entry = 'BOOKING' AND owner_id = first_company
                 AND customer_amount = k.fare_amount AND commission_amount = round(k.fare_amount * percent / 100, 2))
     OR EXISTS (SELECT 1 FROM commissions WHERE booking_id = k.id AND entry <> 'DIFFERENCE_SHARE' AND rule_id <> k.commission_rule_id)
     OR paid < 0 OR fee <> round(paid * percent / 100, 2) THEN
    RAISE EXCEPTION 'the commission does not follow the booking' USING ERRCODE = 'check_violation';
  END IF;
  rest := paid - fee;
  earns := rest;
  IF m.id IS NOT NULL AND m.difference_amount > 0 THEN
    earns := round(rest * m.provider_amount / (m.provider_amount + m.difference_amount), 2);
  END IF;
  difference := rest - earns;
  to_first := 0;
  IF held <> difference THEN
    -- Given out: only after the trip, in full, and as the policy or the decision of the admin says.
    SELECT t.difference_rule_id INTO policy FROM trip_transfers t WHERE t.id = m.transfer_id;
    policy := COALESCE(policy, (SELECT rule_id FROM commissions WHERE booking_id = k.id AND entry = 'DIFFERENCE_SHARE' ORDER BY line_no DESC LIMIT 1));
    SELECT value INTO terms FROM business_rules WHERE id = policy AND rule_key = 'TRANSFER_DIFFERENCE';
    IF terms->>'method' = 'EACH_TIME' THEN
      SELECT jsonb_build_object('firstCompanyPercent', 100 - platform_percent) INTO terms FROM difference_decisions WHERE booking_transfer_id = m.id;
    END IF;
    to_first := round(difference * (terms->>'firstCompanyPercent')::numeric / 100, 2);
    IF held <> 0 OR to_first IS NULL OR k.status NOT IN ('COMPLETED','NO_SHOW','CANCELLED')
       OR EXISTS (SELECT 1 FROM commissions WHERE booking_id = k.id AND entry = 'DIFFERENCE_SHARE' AND rule_id <> policy) THEN
      RAISE EXCEPTION 'the difference must stay held until the trip is finished and the policy decides' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  IF kept <> (CASE WHEN held = difference THEN 0 ELSE difference - to_first END)
     OR EXISTS (SELECT 1 FROM (SELECT owner_id, sum(provider_net) net, sum(cash_amount) cash FROM commissions
                               WHERE booking_id = k.id AND owner_id IS NOT NULL AND entry <> 'COMPLAINT' GROUP BY 1) o
                WHERE o.net <> (CASE WHEN o.owner_id = now_with THEN earns ELSE 0 END) + (CASE WHEN o.owner_id = first_company THEN to_first ELSE 0 END)
                   OR o.cash <> (CASE WHEN o.owner_id = now_with AND k.payment_method = 'CASH' THEN paid ELSE 0 END)) THEN
    RAISE EXCEPTION 'the money trail does not match the booking' USING ERRCODE = 'check_violation';
  END IF;
  -- What went back after a complaint: exactly those refunds, paid by the company that made the trip or by the platform.
  IF (SELECT COALESCE(-sum(customer_amount), 0) FROM commissions WHERE booking_id = k.id AND entry = 'COMPLAINT')
       <> (SELECT COALESCE(sum(r.amount), 0) FROM refunds r JOIN payments p ON p.id = r.payment_id WHERE COALESCE(r.booking_id, p.booking_id) = k.id AND r.reason = 'COMPLAINT')
     OR EXISTS (SELECT 1 FROM commissions WHERE booking_id = k.id AND entry = 'COMPLAINT' AND owner_id <> now_with) THEN
    RAISE EXCEPTION 'a complaint does not match its refund' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER money_trail_matches AFTER INSERT ON commissions DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION check_money_trail();
CREATE CONSTRAINT TRIGGER transfer_moves_money AFTER INSERT ON booking_transfers DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION check_money_trail();

-- A policy set after the move applies only when none was in force at the move.
CREATE FUNCTION check_difference_share() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE t trip_transfers; a trips;
BEGIN
  SELECT x.* INTO t FROM trip_transfers x JOIN booking_transfers m ON m.transfer_id = x.id WHERE m.id = NEW.booking_transfer_id AND m.booking_id = NEW.booking_id;
  SELECT * INTO a FROM trips WHERE id = t.from_trip_id;
  IF NEW.rule_id IS DISTINCT FROM COALESCE(t.difference_rule_id, (SELECT rule_id FROM commissions WHERE booking_id = NEW.booking_id AND entry = 'DIFFERENCE_SHARE' LIMIT 1),
      (business_rule('TRANSFER_DIFFERENCE', a.owner_id, a.product_type, now())).id) THEN
    RAISE EXCEPTION 'another policy applies to this difference' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER difference_share_allowed BEFORE INSERT ON commissions FOR EACH ROW WHEN (NEW.entry = 'DIFFERENCE_SHARE')
  EXECUTE FUNCTION check_difference_share();

CREATE FUNCTION check_difference_decision() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM booking_transfers m JOIN trip_transfers t ON t.id = m.transfer_id JOIN trips a ON a.id = t.from_trip_id
      JOIN business_rules r ON r.id = COALESCE(t.difference_rule_id, (business_rule('TRANSFER_DIFFERENCE', a.owner_id, a.product_type, now())).id)
      WHERE m.id = NEW.booking_transfer_id AND m.difference_amount > 0 AND r.value->>'method' = 'EACH_TIME') THEN
    RAISE EXCEPTION 'the policy already decides about this difference' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER difference_decision_allowed BEFORE INSERT ON difference_decisions FOR EACH ROW EXECUTE FUNCTION check_difference_decision();

-- A line never changes. It joins one statement, and only when the money is earned and has arrived.
-- One answer for the statement, for the page of the company and for the check below.
-- A ticket boards once, only while its own trip is on the road. Until the trip ends, a mistake can be taken back.
CREATE FUNCTION protect_ticket() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF (NEW.id, NEW.reference, NEW.booking_id, NEW.passenger_id, NEW.seat_no, NEW.token_hash) IS DISTINCT FROM
     (OLD.id, OLD.reference, OLD.booking_id, OLD.passenger_id, OLD.seat_no, OLD.token_hash) THEN
    RAISE EXCEPTION 'a ticket cannot be changed' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status = OLD.status THEN
    IF (NEW.boarded_at, NEW.boarded_by) IS DISTINCT FROM (OLD.boarded_at, OLD.boarded_by) THEN
      RAISE EXCEPTION 'this ticket has already boarded' USING ERRCODE = 'restrict_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF (OLD.status, NEW.status) NOT IN (('ISSUED','BOARDED'),('ISSUED','CANCELLED'),('ISSUED','EXPIRED'),('BOARDED','ISSUED')) THEN
    RAISE EXCEPTION 'a ticket cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  IF 'BOARDED' IN (OLD.status, NEW.status) AND NOT EXISTS (
    SELECT 1 FROM bookings b JOIN trips t ON t.id = b.trip_id WHERE b.id = NEW.booking_id AND b.status = 'CONFIRMED' AND t.status = 'IN_PROGRESS') THEN
    RAISE EXCEPTION 'boarding needs a confirmed booking on a trip that is on the road' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER ticket_protected BEFORE UPDATE ON tickets FOR EACH ROW EXECUTE FUNCTION protect_ticket();

-- Did not come: nobody of the booking boarded and no cash was taken. After the trip this can only be added for a cash booking.
CREATE FUNCTION check_no_show() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE trip_status text;
BEGIN
  SELECT status INTO trip_status FROM trips WHERE id = NEW.trip_id;
  IF OLD.status = 'NO_SHOW' THEN
    IF NEW.status <> 'CONFIRMED' OR trip_status <> 'IN_PROGRESS' THEN
      RAISE EXCEPTION 'did not come can be taken back only during the trip' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF NOT (OLD.status = 'CONFIRMED' AND trip_status = 'IN_PROGRESS'
          OR OLD.status = 'COMPLETED' AND trip_status = 'COMPLETED' AND NEW.payment_method = 'CASH') THEN
    RAISE EXCEPTION 'did not come needs a trip that is on the road' USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM tickets WHERE booking_id = NEW.id AND status = 'BOARDED')
     OR EXISTS (SELECT 1 FROM cash_balances WHERE booking_id = NEW.id AND amount_collected > 0) THEN
    RAISE EXCEPTION 'who boarded or paid the driver did come' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER no_show_allowed BEFORE UPDATE ON bookings FOR EACH ROW
  WHEN (OLD.status <> NEW.status AND 'NO_SHOW' IN (OLD.status, NEW.status)) EXECUTE FUNCTION check_no_show();

CREATE FUNCTION earning_state(of_booking uuid, hours_after_trip numeric, moment timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN EXISTS (SELECT 1 FROM ticket_holds h WHERE h.booking_id = b.id AND h.status = 'HELD')
      OR b.status NOT IN ('COMPLETED','NO_SHOW','CANCELLED') OR (b.status <> 'CANCELLED' AND (t.actual_completed_at IS NULL
      OR t.actual_completed_at + make_interval(secs => hours_after_trip::float8 * 3600) > moment)) THEN 'TRIP_NOT_FINISHED'
    WHEN b.payment_method = 'CASH' AND b.status NOT IN ('CANCELLED','NO_SHOW')
      AND COALESCE((SELECT outstanding FROM cash_balances c WHERE c.booking_id = b.id), 1) > 0 THEN 'CASH_OPEN'
    WHEN EXISTS (SELECT 1 FROM payments p WHERE p.booking_id IN (SELECT booking_sources(b.id)) AND p.gateway_deposit_id IS NULL
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED'))
      OR (b.payment_method = 'ONLINE' AND NOT EXISTS (SELECT 1 FROM payments p WHERE p.booking_id IN (SELECT booking_sources(b.id))
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED'))) THEN 'MONEY_ON_THE_WAY'
    ELSE 'READY' END
  FROM bookings b JOIN trips t ON t.id = b.trip_id WHERE b.id = of_booking
$$;
COMMENT ON FUNCTION earning_state IS 'READY when the trip is over and the money of the customer is in the bank of the platform.';

CREATE FUNCTION protect_commission() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE p settlements; hours numeric;
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.settlement_id IS NOT NULL THEN
      RAISE EXCEPTION 'a line joins a statement later' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF TG_OP = 'DELETE' OR to_jsonb(NEW) - 'settlement_id' <> to_jsonb(OLD) - 'settlement_id' THEN
    RAISE EXCEPTION 'commissions is append-only' USING ERRCODE = 'restrict_violation';
  END IF;
  IF OLD.settlement_id IS NOT NULL THEN
    IF NEW.settlement_id IS NOT NULL OR (SELECT status FROM settlements WHERE id = OLD.settlement_id) <> 'DRAFT' THEN
      RAISE EXCEPTION 'this amount is already in a statement' USING ERRCODE = 'restrict_violation';
    END IF;
    RETURN NEW;
  END IF;
  SELECT * INTO p FROM settlements WHERE id = NEW.settlement_id FOR UPDATE;
  SELECT (value->>'hoursAfterTrip')::numeric INTO hours FROM business_rules WHERE id = p.payout_rule_id;
  IF p.status <> 'DRAFT' OR p.owner_id IS DISTINCT FROM NEW.owner_id OR p.service <> 'VAN' THEN
    RAISE EXCEPTION 'only an open statement of the same owner can take this amount' USING ERRCODE = 'check_violation';
  END IF;
  CASE earning_state(NEW.booking_id, hours, now())
    WHEN 'TRIP_NOT_FINISHED' THEN RAISE EXCEPTION 'the trip is not finished' USING ERRCODE = 'check_violation';
    WHEN 'MONEY_ON_THE_WAY' THEN RAISE EXCEPTION 'the money of the customer has not arrived' USING ERRCODE = 'check_violation';
    WHEN 'CASH_OPEN' THEN RAISE EXCEPTION 'the cash of the customer is not collected' USING ERRCODE = 'check_violation';
    ELSE NULL;
  END CASE;
  RETURN NEW;
END $$;
CREATE TRIGGER commission_protected BEFORE INSERT OR UPDATE OR DELETE ON commissions
  FOR EACH ROW EXECUTE FUNCTION protect_commission();

-- The totals of a statement must equal its lines, and nothing changes after it is closed.
CREATE FUNCTION protect_settlement() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE sums record; before settlements;
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'statements are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'DRAFT' THEN
      RAISE EXCEPTION 'a statement starts as a draft' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF OLD.status <> 'DRAFT' AND to_jsonb(NEW) - '{status,paid_at,net_amount}'::text[] <> to_jsonb(OLD) - '{status,paid_at,net_amount}'::text[] THEN
    RAISE EXCEPTION 'the statement is closed' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status = OLD.status THEN RETURN NEW; END IF;
  IF (OLD.status, NEW.status) NOT IN (('DRAFT','APPROVED'),('DRAFT','CARRIED'),('DRAFT','CANCELLED'),('APPROVED','PAID'),('PAID','APPROVED')) THEN
    RAISE EXCEPTION 'a statement cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status = 'CANCELLED' AND EXISTS (SELECT 1 FROM commissions WHERE settlement_id = NEW.id) THEN
    RAISE EXCEPTION 'release the lines of the statement first' USING ERRCODE = 'check_violation';
  END IF;
  IF OLD.status = 'DRAFT' AND NEW.status <> 'CANCELLED' THEN
    SELECT COALESCE(sum(c.customer_amount), 0) customers, COALESCE(sum(c.transferred_amount), 0) transferred,
           COALESCE(sum(c.commission_amount), 0) commission,
           COALESCE(sum(c.cash_amount), 0) cash
      INTO sums FROM commissions c WHERE c.settlement_id = NEW.id;
    IF (sums.customers, sums.transferred, sums.commission, sums.cash)
       <> (NEW.customer_amount, NEW.transferred_amount, NEW.commission_amount, NEW.cash_amount) THEN
      RAISE EXCEPTION 'the totals differ from the lines' USING ERRCODE = 'check_violation';
    END IF;
    SELECT * INTO before FROM settlements WHERE id = NEW.carried_from_id;
    IF NEW.carried_from_id IS NOT NULL AND (before.owner_id <> NEW.owner_id OR before.service <> NEW.service OR before.status <> 'CARRIED'
       OR before.net_amount <> NEW.carried_amount) THEN
      RAISE EXCEPTION 'the amount brought forward is wrong' USING ERRCODE = 'check_violation';
    END IF;
    IF EXISTS (SELECT 1 FROM settlements o WHERE o.owner_id = NEW.owner_id AND o.service = NEW.service AND o.id <> NEW.id AND o.status = 'CARRIED' AND o.net_amount <> 0
               AND o.id IS DISTINCT FROM NEW.carried_from_id AND NOT EXISTS (SELECT 1 FROM settlements n WHERE n.carried_from_id = o.id)) THEN
      RAISE EXCEPTION 'an earlier balance is missing' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  IF NEW.status = 'PAID' AND NOT EXISTS (SELECT 1 FROM payouts WHERE settlement_id = NEW.id AND status = 'PAID') THEN
    RAISE EXCEPTION 'no bank transfer has been paid' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER settlement_protected BEFORE INSERT OR UPDATE OR DELETE ON settlements
  FOR EACH ROW EXECUTE FUNCTION protect_settlement();

-- Money leaves only for an approved statement, in full, to a verified account of the same owner.
CREATE FUNCTION protect_payout() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE p settlements;
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'payouts are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'INSERT' THEN
    SELECT * INTO p FROM settlements WHERE id = NEW.settlement_id FOR UPDATE;
    IF NEW.status <> 'CREATED' OR p.status <> 'APPROVED' OR p.net_amount <> NEW.amount THEN
      RAISE EXCEPTION 'a payout pays one approved statement in full' USING ERRCODE = 'check_violation';
    END IF;
    IF (SELECT status FROM owner_bank_accounts WHERE id = NEW.bank_account_id FOR SHARE) <> 'VERIFIED' THEN
      RAISE EXCEPTION 'the bank account is not verified' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF (NEW.settlement_id, NEW.owner_id, NEW.bank_account_id, NEW.amount, NEW.reference)
     IS DISTINCT FROM (OLD.settlement_id, OLD.owner_id, OLD.bank_account_id, OLD.amount, OLD.reference) OR OLD.status = 'RETURNED'
     OR (OLD.file_id IS NOT NULL AND NEW.file_id IS DISTINCT FROM OLD.file_id) THEN
    RAISE EXCEPTION 'a payout cannot be changed' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status <> OLD.status AND (OLD.status, NEW.status) NOT IN (('CREATED','SENT'),('CREATED','RETURNED'),('SENT','PAID'),('SENT','RETURNED'),('PAID','RETURNED')) THEN
    RAISE EXCEPTION 'a payout cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER payout_protected BEFORE INSERT OR UPDATE OR DELETE ON payouts FOR EACH ROW EXECUTE FUNCTION protect_payout();

-- An answer counts once, comes from the customer, is in time and follows the terms of the move.
CREATE FUNCTION check_transfer_response() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE m booking_transfers; k bookings; o trip_transfers; terms jsonb; departs timestamptz; too_late boolean;
BEGIN
  SELECT * INTO m FROM booking_transfers WHERE id = NEW.booking_transfer_id;
  SELECT * INTO k FROM bookings WHERE id = m.booking_id FOR UPDATE;
  SELECT * INTO o FROM trip_transfers WHERE id = m.transfer_id;
  SELECT value INTO terms FROM business_rules WHERE id = o.refusal_rule_id;
  SELECT departs_at INTO departs FROM trips WHERE id = m.to_trip_id;
  IF NEW.responded_by IS DISTINCT FROM k.passenger_id AND NOT (NEW.responded_by IS NULL AND NEW.response = 'REFUSED' AND terms->>'withoutAnswer' = 'REFUND') OR o.requested_as = 'CUSTOMER' OR k.status <> 'CONFIRMED' THEN
    RAISE EXCEPTION 'only the moved customer can answer' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.response = 'OTHER_TRIP' THEN
    IF NOT EXISTS (SELECT 1 FROM booking_transfers x JOIN trip_transfers y ON y.id = x.transfer_id WHERE x.id = NEW.replacement_id
                   AND x.booking_id = k.id AND x.from_trip_id = m.to_trip_id AND y.requested_as = 'CUSTOMER') THEN
      RAISE EXCEPTION 'the booking was not moved to the chosen trip' USING ERRCODE = 'check_violation';
    END IF;
  ELSIF k.trip_id <> m.to_trip_id THEN
    RAISE EXCEPTION 'this move is no longer current' USING ERRCODE = 'check_violation';
  END IF;
  too_late := now() > departs - make_interval(secs => (terms->>'answerUntilHours')::numeric::float8 * 3600);
  IF NEW.response = 'REFUSED' THEN
    IF NOT (terms->>'allowed')::boolean THEN
      RAISE EXCEPTION 'refusing is not allowed' USING ERRCODE = 'check_violation';
    END IF;
    IF too_late <> (NEW.responded_by IS NULL) THEN
      RAISE EXCEPTION 'the time to refuse has passed, or has not yet passed for an automatic refund' USING ERRCODE = 'check_violation';
    END IF;
    -- Who wanted to pay the driver has paid nothing yet.
    IF NEW.refund_amount <> (CASE k.payment_method WHEN 'CASH' THEN 0 ELSE round(k.fare_amount * (terms->>'refundPercent')::numeric / 100, 2) END) THEN
      RAISE EXCEPTION 'the refund does not follow the terms of the move' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER transfer_response_allowed BEFORE INSERT ON transfer_responses FOR EACH ROW EXECUTE FUNCTION check_transfer_response();

CREATE TRIGGER refund_cap_fixed BEFORE UPDATE ON bookings FOR EACH ROW WHEN (NEW.refund_cap IS DISTINCT FROM OLD.refund_cap) EXECUTE FUNCTION forbid_change();

CREATE FUNCTION protect_ticket_hold() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE b bookings;
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'held tickets are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'INSERT' THEN
    SELECT * INTO b FROM bookings WHERE id = NEW.booking_id FOR UPDATE;
    IF b.status <> 'CONFIRMED' OR b.booking_type <> 'SEAT' OR b.payment_method <> 'ONLINE' OR b.passenger_id <> NEW.passenger_id
       OR b.fare_amount <> NEW.value OR NEW.status <> 'HELD' OR (SELECT departs_at FROM trips WHERE id = b.trip_id) <= now() THEN
      RAISE EXCEPTION 'only a paid seat booking can be held before its trip leaves' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF OLD.status <> 'HELD' OR to_jsonb(NEW) - 'status' - 'ended_at' <> to_jsonb(OLD) - 'status' - 'ended_at' THEN
    RAISE EXCEPTION 'a held ticket cannot be changed' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER ticket_hold_protected BEFORE INSERT OR UPDATE OR DELETE ON ticket_holds FOR EACH ROW EXECUTE FUNCTION protect_ticket_hold();

CREATE FUNCTION protect_booking_change() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE b bookings; n bookings; h ticket_holds;
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'changes of bookings are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'INSERT' THEN
    SELECT * INTO b FROM bookings WHERE id = NEW.from_booking_id;
    SELECT * INTO n FROM bookings WHERE id = NEW.to_booking_id;
    SELECT * INTO h FROM ticket_holds WHERE id = NEW.hold_id;
    IF NEW.status <> 'WAITING' OR b.passenger_id <> n.passenger_id OR b.booking_type <> 'SEAT' OR n.booking_type <> 'SEAT' OR b.payment_method <> 'ONLINE'
       OR n.status <> 'PENDING_PAYMENT' OR b.trip_id = n.trip_id OR NEW.credit <> b.fare_amount OR NEW.price <> n.fare_amount OR n.refund_cap IS NULL
       OR (NEW.kind = 'MOVE' AND b.status <> 'CONFIRMED') OR (NEW.kind = 'TOKEN' AND (h.booking_id <> b.id OR h.status <> 'HELD' OR h.valid_until <= now())) THEN
      RAISE EXCEPTION 'this booking cannot take the place of the other' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF OLD.status <> 'WAITING' OR to_jsonb(NEW) - 'status' - 'ended_at' <> to_jsonb(OLD) - 'status' - 'ended_at' THEN
    RAISE EXCEPTION 'a change of a booking cannot be changed' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER booking_change_protected BEFORE INSERT OR UPDATE OR DELETE ON booking_changes FOR EACH ROW EXECUTE FUNCTION protect_booking_change();

-- The value of a ticket is used once: either by the first booking, by its token or by the new booking.
CREATE FUNCTION check_booking_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM bookings b JOIN bookings n ON n.id = NEW.to_booking_id WHERE b.id = NEW.from_booking_id AND b.status = 'CANCELLED' AND n.confirmed_at IS NOT NULL)
     OR (NEW.hold_id IS NOT NULL AND (SELECT status FROM ticket_holds WHERE id = NEW.hold_id) <> 'USED') THEN
    RAISE EXCEPTION 'the earlier booking must end when the new one starts' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER booking_change_complete AFTER UPDATE ON booking_changes DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW WHEN (NEW.status = 'DONE') EXECUTE FUNCTION check_booking_change();
