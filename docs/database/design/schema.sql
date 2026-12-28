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
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (phone IS NOT NULL OR email IS NOT NULL)
);
CREATE UNIQUE INDEX users_email_key ON users (lower(email));
COMMENT ON TABLE users IS 'One account per person, whatever roles they hold.';
COMMENT ON COLUMN users.phone IS 'E.164 format, for example +94771234567.';
COMMENT ON COLUMN users.password_hash IS 'Argon2id or bcrypt. Null for accounts that only use OTP.';

CREATE TABLE roles (
  code text PRIMARY KEY,
  description text NOT NULL
);
COMMENT ON TABLE roles IS 'PASSENGER, OWNER, DRIVER, SUPPORT, FINANCE, ADMIN.';
INSERT INTO roles VALUES
  ('PASSENGER','Books trips'),('OWNER','Operates vehicles'),('DRIVER','Drives assigned trips'),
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
COMMENT ON TABLE otp_challenges IS 'One-time codes, stored hashed. Rate limits run in Redis; this table is the audit record.';

CREATE TABLE refresh_tokens (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users,
  family_id uuid NOT NULL,
  token_hash text NOT NULL UNIQUE,
  device_label text,
  expires_at timestamptz NOT NULL,
  rotated_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX refresh_tokens_family_idx ON refresh_tokens (family_id);
CREATE INDEX refresh_tokens_user_idx ON refresh_tokens (user_id);
COMMENT ON TABLE refresh_tokens IS 'Rotating refresh tokens. Reuse of a rotated token revokes its whole family.';

-- ===================================================================== owners
CREATE TABLE owners (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_type text NOT NULL CHECK (owner_type IN ('INDIVIDUAL','BUSINESS')),
  display_name text NOT NULL,
  legal_name text NOT NULL,
  business_registration_no text,
  contact_phone text NOT NULL,
  address text,
  verification_status text NOT NULL DEFAULT 'PENDING'
    CHECK (verification_status IN ('PENDING','MORE_INFO','VERIFIED','REJECTED','SUSPENDED')),
  cash_enabled boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE owners IS 'A vehicle-owning person or business. Tenancy boundary for vehicles, drivers and trips.';
COMMENT ON COLUMN owners.cash_enabled IS 'Whether this owner may accept cash bookings.';

CREATE TABLE owner_members (
  owner_id uuid NOT NULL REFERENCES owners,
  user_id uuid NOT NULL REFERENCES users,
  member_role text NOT NULL CHECK (member_role IN ('PRINCIPAL','MANAGER')),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (owner_id, user_id)
);
CREATE INDEX owner_members_user_idx ON owner_members (user_id);
COMMENT ON TABLE owner_members IS 'Which users may act for an owner. Resource-level authorization starts here.';

CREATE TABLE owner_documents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  document_type text NOT NULL,
  storage_key text NOT NULL UNIQUE,
  content_type text NOT NULL,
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

-- ===================================================================== drivers
CREATE TABLE drivers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  user_id uuid UNIQUE REFERENCES users,
  full_name text NOT NULL,
  phone text NOT NULL,
  email text,
  address text,
  identity_document_ref text,
  licence_number text NOT NULL UNIQUE,
  licence_class text NOT NULL,
  licence_expires_on date NOT NULL,
  profile_photo_key text,
  verification_status text NOT NULL DEFAULT 'PENDING'
    CHECK (verification_status IN ('PENDING','MORE_INFO','VERIFIED','REJECTED')),
  account_status text NOT NULL DEFAULT 'ACTIVE' CHECK (account_status IN ('ACTIVE','SUSPENDED','INACTIVE')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, owner_id)
);
CREATE INDEX drivers_owner_idx ON drivers (owner_id);
COMMENT ON TABLE drivers IS 'A driver working for one owner. Suspension is separate from verification so that lifting it restores the earlier decision.';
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
  name text NOT NULL UNIQUE,
  active boolean NOT NULL DEFAULT true
);
COMMENT ON TABLE vehicle_brands IS 'Manufacturers, for example Toyota.';

CREATE TABLE vehicle_categories (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL UNIQUE,
  name text NOT NULL,
  min_passenger_seats smallint NOT NULL,
  max_passenger_seats smallint NOT NULL,
  sort_order smallint NOT NULL DEFAULT 0,
  CHECK (min_passenger_seats > 0 AND max_passenger_seats >= min_passenger_seats)
);
COMMENT ON TABLE vehicle_categories IS 'Marketplace search classes, not manufacturer specifications. Ranges overlap on purpose, so a category is chosen and never derived from the seat count.';

CREATE TABLE vehicle_models (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES vehicle_brands,
  name text NOT NULL,
  local_aliases text[] NOT NULL DEFAULT '{}',
  active boolean NOT NULL DEFAULT true,
  UNIQUE (brand_id, name)
);
COMMENT ON TABLE vehicle_models IS 'Models under a brand.';
COMMENT ON COLUMN vehicle_models.local_aliases IS 'Names people search for in Sri Lanka, such as "Dolphin" or "KDH".';

CREATE TABLE vehicle_variants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  model_id uuid NOT NULL REFERENCES vehicle_models,
  model_code text,
  name text NOT NULL,
  body_type text,
  roof_type text,
  suggested_category_id uuid REFERENCES vehicle_categories,
  reference_passenger_seats smallint CHECK (reference_passenger_seats > 0),
  capacity_status text NOT NULL DEFAULT 'UNKNOWN' CHECK (capacity_status IN ('UNKNOWN','REQUIRES_VERIFICATION','REFERENCE_ONLY')),
  code_verified boolean NOT NULL DEFAULT false,
  source_note text,
  active boolean NOT NULL DEFAULT true,
  UNIQUE NULLS NOT DISTINCT (model_id, model_code, name),
  CHECK ((capacity_status = 'REFERENCE_ONLY') = (reference_passenger_seats IS NOT NULL))
);
COMMENT ON TABLE vehicle_variants IS 'Model codes and variants. A capacity here is a hint only and is never copied to a vehicle.';

CREATE TABLE vehicle_features (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL UNIQUE,
  feature_group text NOT NULL CHECK (feature_group IN ('CLIMATE','COMFORT','SAFETY','DRIVING','CONNECTIVITY','PASSENGER')),
  name text NOT NULL,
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
  registration_number text NOT NULL UNIQUE,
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
  operating_status text NOT NULL DEFAULT 'ACTIVE' CHECK (operating_status IN ('ACTIVE','UNAVAILABLE','SUSPENDED','RETIRED')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, owner_id),
  CHECK (verification_status <> 'VERIFIED' OR (verified_passenger_seats IS NOT NULL AND document_passenger_seats IS NOT NULL)),
  CHECK (verified_passenger_seats <= document_passenger_seats)
);
CREATE INDEX vehicles_owner_idx ON vehicles (owner_id);
CREATE INDEX vehicles_search_idx ON vehicles (category_id, variant_id) WHERE verification_status = 'VERIFIED' AND operating_status = 'ACTIVE';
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
  UNIQUE (layout_id, label),
  UNIQUE (layout_id, row_no, column_no)
);
COMMENT ON TABLE vehicle_seats IS 'Passenger seats only. The driver seat is drawn by the UI and has no row here.';

CREATE TABLE vehicle_images (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  vehicle_id uuid NOT NULL REFERENCES vehicles,
  storage_key text NOT NULL UNIQUE,
  view_type text NOT NULL,
  sort_order smallint NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX vehicle_images_vehicle_idx ON vehicle_images (vehicle_id);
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
  CONSTRAINT one_role_per_driver_at_a_time EXCLUDE USING gist (vehicle_id WITH =, driver_id WITH =, effective WITH &&)
);
CREATE INDEX vehicle_driver_assignments_driver_idx ON vehicle_driver_assignments (driver_id);
COMMENT ON TABLE vehicle_driver_assignments IS 'Primary and backup drivers of a vehicle. This is a preference list and does not reserve anyone for a trip.';

-- ===================================================================== locations, routes
CREATE TABLE locations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  parent_id uuid REFERENCES locations,
  owner_id uuid REFERENCES owners,
  location_type text NOT NULL CHECK (location_type IN ('PROVINCE','DISTRICT','TOWN','AIRPORT','BUS_STAND','LANDMARK','STOP')),
  name_en text NOT NULL, name_ta text, name_si text,
  geo geography(Point,4326),
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (location_type IN ('PROVINCE','DISTRICT') OR geo IS NOT NULL)
);
CREATE INDEX locations_geo_idx ON locations USING gist (geo);
CREATE INDEX locations_parent_idx ON locations (parent_id);
COMMENT ON TABLE locations IS 'Province, district, town and stop hierarchy with names in three languages.';
COMMENT ON COLUMN locations.owner_id IS 'Set only for stops that an operator defined for itself.';

CREATE TABLE routes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  origin_id uuid NOT NULL REFERENCES locations,
  destination_id uuid NOT NULL REFERENCES locations,
  name text NOT NULL,
  distance_m integer CHECK (distance_m > 0),
  duration_s integer CHECK (duration_s > 0),
  path geography(LineString,4326),
  distance_source text,
  active boolean NOT NULL DEFAULT true,
  CHECK (origin_id <> destination_id)
);
CREATE INDEX routes_pair_idx ON routes (origin_id, destination_id);
COMMENT ON TABLE routes IS 'Reusable routes. distance_source records the map provider or manual entry.';

CREATE TABLE route_stops (
  route_id uuid NOT NULL REFERENCES routes,
  stop_no smallint NOT NULL,
  location_id uuid NOT NULL REFERENCES locations,
  offset_minutes integer NOT NULL CHECK (offset_minutes >= 0),
  PRIMARY KEY (route_id, stop_no)
);
COMMENT ON TABLE route_stops IS 'Ordered default stops of a route.';

-- ===================================================================== scheduled services
CREATE TABLE cancellation_policies (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL, version integer NOT NULL,
  rules jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (code, version)
);
COMMENT ON TABLE cancellation_policies IS 'Versioned refund rules. A booking keeps the version it was sold under.';

CREATE TABLE scheduled_services (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  route_id uuid NOT NULL REFERENCES routes,
  default_vehicle_id uuid NOT NULL,
  default_driver_id uuid,
  departure_local_time time NOT NULL,
  weekdays smallint[] NOT NULL CHECK (weekdays <@ ARRAY[1,2,3,4,5,6,7]::smallint[] AND cardinality(weekdays) > 0),
  starts_on date NOT NULL, ends_on date,
  seat_price numeric(12,2) NOT NULL CHECK (seat_price > 0),
  status text NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','ACTIVE','PAUSED','ENDED')),
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (default_vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  FOREIGN KEY (default_driver_id, owner_id) REFERENCES drivers (id, owner_id),
  CHECK (ends_on IS NULL OR ends_on >= starts_on)
);
CREATE INDEX scheduled_services_owner_idx ON scheduled_services (owner_id);
COMMENT ON TABLE scheduled_services IS 'Recurring service definition. It holds no inventory; each generated trip has its own.';
COMMENT ON COLUMN scheduled_services.departure_local_time IS 'Asia/Colombo wall-clock time.';
COMMENT ON COLUMN scheduled_services.weekdays IS 'ISO weekdays, 1 = Monday. Daily is all seven.';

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
  seat_price numeric(12,2) CHECK (seat_price > 0),
  whole_vehicle_price numeric(12,2) CHECK (whole_vehicle_price > 0),
  cancellation_policy_id uuid REFERENCES cancellation_policies,
  luggage_note text, description text,
  status text NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','PUBLISHED','IN_PROGRESS','COMPLETED','CANCELLED')),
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
  CONSTRAINT vehicle_not_double_scheduled EXCLUDE USING gist (vehicle_id WITH =, occupied WITH &&) WHERE (status IN ('PUBLISHED','IN_PROGRESS'))
);
CREATE UNIQUE INDEX vehicle_one_trip_in_progress ON trips (vehicle_id) WHERE status = 'IN_PROGRESS';
CREATE INDEX trips_search_idx ON trips (origin_id, destination_id, departs_at) WHERE status = 'PUBLISHED';
CREATE INDEX trips_owner_idx ON trips (owner_id, departs_at);
COMMENT ON TABLE trips IS 'One dated journey of one vehicle, for all three products. The row is also the lock that serializes booking-mode decisions.';
COMMENT ON COLUMN trips.occupied IS 'Period the vehicle and driver are reserved: departure to arrival plus turnaround. Widened when a trip runs late.';
COMMENT ON COLUMN trips.declared_mode IS 'What the owner offered.';
COMMENT ON COLUMN trips.locked_mode IS 'Set by the first confirmed booking and kept after cancellation. Clearing it needs a trip_mode_overrides row.';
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
COMMENT ON TABLE trip_stops IS 'Pickup and drop-off points of one trip, copied from the route so later route edits do not move sold stops.';

CREATE TABLE trip_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL,
  owner_id uuid NOT NULL,
  driver_id uuid NOT NULL,
  occupied tstzrange NOT NULL,
  status text NOT NULL DEFAULT 'ASSIGNED'
    CHECK (status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP','COMPLETED','REPLACED','RELEASED')),
  assigned_by uuid NOT NULL REFERENCES users,
  assigned_at timestamptz NOT NULL DEFAULT now(),
  acknowledged_at timestamptz, ended_at timestamptz,
  FOREIGN KEY (trip_id, owner_id) REFERENCES trips (id, owner_id),
  FOREIGN KEY (trip_id, occupied) REFERENCES trips (id, occupied) ON UPDATE CASCADE,
  FOREIGN KEY (driver_id, owner_id) REFERENCES drivers (id, owner_id),
  CONSTRAINT driver_not_double_assigned EXCLUDE USING gist (driver_id WITH =, occupied WITH &&) WHERE (status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP'))
);
CREATE UNIQUE INDEX trip_one_active_driver ON trip_assignments (trip_id) WHERE status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP');
CREATE UNIQUE INDEX driver_one_trip_in_progress ON trip_assignments (driver_id) WHERE status = 'ON_TRIP';
COMMENT ON TABLE trip_assignments IS 'The actual driver of each trip. The vehicle is on the trip row.';
COMMENT ON COLUMN trip_assignments.occupied IS 'Follows trips.occupied through the cascading foreign key, so rescheduling a trip re-checks the driver for overlaps.';
COMMENT ON COLUMN trip_assignments.owner_id IS 'Forces trip, vehicle and driver to share one owner. Cross-owner lending is not supported at launch.';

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
  pickup_label text NOT NULL, pickup_geo geography(Point,4326) NOT NULL,
  destination_label text NOT NULL, destination_geo geography(Point,4326) NOT NULL,
  departs_at timestamptz NOT NULL, returns_at timestamptz,
  passenger_count smallint NOT NULL CHECK (passenger_count > 0),
  luggage_note text,
  category_id uuid REFERENCES vehicle_categories,
  air_conditioned boolean,
  preferences jsonb NOT NULL DEFAULT '{}',
  status text NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','QUOTED','ACCEPTED','EXPIRED','CANCELLED')),
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX private_hire_requests_pickup_idx ON private_hire_requests USING gist (pickup_geo);
CREATE INDEX private_hire_requests_passenger_idx ON private_hire_requests (passenger_id);
COMMENT ON TABLE private_hire_requests IS 'A passenger asking for a whole vehicle.';

CREATE TABLE fare_quotes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL REFERENCES private_hire_requests,
  owner_id uuid NOT NULL,
  vehicle_id uuid NOT NULL,
  pricing_type text NOT NULL CHECK (pricing_type IN ('FIXED','PER_KM')),
  total_amount numeric(12,2) NOT NULL CHECK (total_amount > 0),
  per_km_rate numeric(12,2), minimum_fare numeric(12,2), waiting_rate_per_hour numeric(12,2),
  breakdown jsonb NOT NULL,
  status text NOT NULL DEFAULT 'OFFERED' CHECK (status IN ('OFFERED','ACCEPTED','DECLINED','EXPIRED','WITHDRAWN')),
  valid_until timestamptz NOT NULL,
  trip_id uuid UNIQUE REFERENCES trips,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  CHECK (pricing_type <> 'PER_KM' OR per_km_rate IS NOT NULL)
);
CREATE UNIQUE INDEX one_accepted_quote_per_request ON fare_quotes (request_id) WHERE status = 'ACCEPTED';
CREATE INDEX fare_quotes_owner_idx ON fare_quotes (owner_id);
COMMENT ON TABLE fare_quotes IS 'Owner offers. Accepting one creates a PRIVATE_HIRE trip and its whole-vehicle booking.';

-- ===================================================================== bookings
CREATE TABLE bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reference text NOT NULL UNIQUE,
  trip_id uuid NOT NULL REFERENCES trips,
  passenger_id uuid NOT NULL REFERENCES users,
  booking_type text NOT NULL CHECK (booking_type IN ('SEAT','WHOLE_VEHICLE')),
  payment_method text NOT NULL CHECK (payment_method IN ('ONLINE','CASH')),
  pickup_stop_id uuid, dropoff_stop_id uuid,
  fare_amount numeric(12,2) NOT NULL CHECK (fare_amount > 0),
  fare_breakdown jsonb NOT NULL,
  cancellation_policy_id uuid REFERENCES cancellation_policies,
  status text NOT NULL DEFAULT 'PENDING_PAYMENT'
    CHECK (status IN ('PENDING_PAYMENT','CONFIRMED','COMPLETED','CANCELLED','EXPIRED','NO_SHOW')),
  confirmed_at timestamptz, cancelled_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, trip_id),
  FOREIGN KEY (pickup_stop_id, trip_id) REFERENCES trip_stops (id, trip_id),
  FOREIGN KEY (dropoff_stop_id, trip_id) REFERENCES trip_stops (id, trip_id)
);
CREATE INDEX bookings_trip_idx ON bookings (trip_id);
CREATE INDEX bookings_passenger_idx ON bookings (passenger_id, created_at DESC);
CREATE UNIQUE INDEX one_whole_vehicle_booking ON bookings (trip_id) WHERE booking_type = 'WHOLE_VEHICLE' AND status IN ('CONFIRMED','COMPLETED');
COMMENT ON TABLE bookings IS 'Seat and whole-vehicle bookings. Fare is calculated by the server and frozen when the booking is created.';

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
  FOREIGN KEY (booking_id, trip_id) REFERENCES bookings (id, trip_id)
);
CREATE INDEX seat_holds_expiry_idx ON seat_holds (expires_at) WHERE status = 'ACTIVE';
CREATE INDEX seat_holds_trip_idx ON seat_holds (trip_id) WHERE status = 'ACTIVE';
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

CREATE TABLE booking_passengers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES bookings,
  full_name text NOT NULL,
  phone text,
  gender text CHECK (gender IN ('FEMALE','MALE','OTHER','UNDISCLOSED')),
  UNIQUE (id, booking_id)
);
CREATE INDEX booking_passengers_booking_idx ON booking_passengers (booking_id);
COMMENT ON TABLE booking_passengers IS 'People travelling. Gender is asked only when a ladies-designated seat is chosen.';

CREATE TABLE booking_seats (
  booking_id uuid NOT NULL REFERENCES bookings,
  trip_id uuid NOT NULL,
  seat_no smallint NOT NULL,
  passenger_id uuid,
  seat_fare numeric(12,2) NOT NULL CHECK (seat_fare >= 0),
  PRIMARY KEY (booking_id, seat_no),
  FOREIGN KEY (booking_id, trip_id) REFERENCES bookings (id, trip_id),
  FOREIGN KEY (trip_id, seat_no) REFERENCES trip_seats (trip_id, seat_no),
  FOREIGN KEY (passenger_id, booking_id) REFERENCES booking_passengers (id, booking_id)
);
COMMENT ON TABLE booking_seats IS 'What each booking bought, kept after cancellation. Live occupancy is in trip_seats.';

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
CREATE TABLE payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES bookings,
  additional_charge_id uuid REFERENCES additional_charges,
  provider text NOT NULL,
  provider_reference text,
  amount numeric(12,2) NOT NULL CHECK (amount > 0),
  currency char(3) NOT NULL DEFAULT 'LKR' CHECK (currency = 'LKR'),
  status text NOT NULL DEFAULT 'INITIATED'
    CHECK (status IN ('INITIATED','PENDING','SUCCESS','FAILED','EXPIRED','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, provider_reference)
);
CREATE INDEX payments_booking_idx ON payments (booking_id);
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
  amount numeric(12,2) NOT NULL CHECK (amount > 0),
  reason text NOT NULL,
  status text NOT NULL DEFAULT 'REQUESTED' CHECK (status IN ('REQUESTED','APPROVED','SENT','SUCCEEDED','FAILED','REJECTED')),
  provider_reference text,
  requested_by uuid REFERENCES users, approved_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX refunds_payment_idx ON refunds (payment_id);
COMMENT ON TABLE refunds IS 'Full or partial refunds. Together they cannot exceed the payment.';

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

CREATE VIEW cash_balances AS
  SELECT d.booking_id, d.amount_due, COALESCE(sum(c.amount_collected), 0) AS amount_collected,
         d.amount_due - COALESCE(sum(c.amount_collected), 0) AS outstanding
  FROM cash_dues d LEFT JOIN cash_collections c USING (booking_id)
  GROUP BY d.booking_id, d.amount_due;

CREATE TABLE commission_rules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid REFERENCES owners,
  product_type text CHECK (product_type IN ('RETURN_TRIP','SCHEDULED','PRIVATE_HIRE')),
  rate_percent numeric(5,2) NOT NULL CHECK (rate_percent BETWEEN 0 AND 100),
  effective tstzrange NOT NULL,
  created_by uuid NOT NULL REFERENCES users
);
COMMENT ON TABLE commission_rules IS 'Commission rates by period. An owner-specific rule wins over a general one.';

CREATE TABLE settlements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  period daterange NOT NULL,
  gross_amount numeric(12,2) NOT NULL, commission_amount numeric(12,2) NOT NULL,
  refund_amount numeric(12,2) NOT NULL, cash_offset_amount numeric(12,2) NOT NULL,
  net_amount numeric(12,2) NOT NULL,
  status text NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','APPROVED','PAID','CANCELLED')),
  payout_reference text, approved_by uuid REFERENCES users, paid_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (net_amount = gross_amount - commission_amount - refund_amount - cash_offset_amount),
  EXCLUDE USING gist (owner_id WITH =, period WITH &&) WHERE (status <> 'CANCELLED')
);
COMMENT ON TABLE settlements IS 'What the platform pays an owner for a period. A negative net means the owner owes commission on cash trips.';

CREATE TABLE commissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES bookings,
  owner_id uuid NOT NULL REFERENCES owners,
  rule_id uuid REFERENCES commission_rules,
  base_amount numeric(12,2) NOT NULL, rate_percent numeric(5,2) NOT NULL,
  commission_amount numeric(12,2) NOT NULL,
  settlement_id uuid REFERENCES settlements,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX commissions_booking_idx ON commissions (booking_id);
CREATE INDEX commissions_unsettled_idx ON commissions (owner_id) WHERE settlement_id IS NULL;
COMMENT ON TABLE commissions IS 'Commission earned per booking. Adjustments are new rows with a negative amount.';

CREATE TABLE ledger_entries (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  transaction_id uuid NOT NULL,
  account text NOT NULL CHECK (account IN ('PROVIDER_CLEARING','OWNER_PAYABLE','PLATFORM_COMMISSION','PASSENGER_REFUNDS','CASH_WITH_OWNER','OWNER_RECEIVABLE','BANK')),
  owner_id uuid REFERENCES owners,
  booking_id uuid REFERENCES bookings,
  amount numeric(12,2) NOT NULL CHECK (amount <> 0),
  description text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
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
  result text NOT NULL CHECK (result IN ('BOARDED','ALREADY_BOARDED','WRONG_TRIP','CANCELLED','UNKNOWN')),
  scanned_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ticket_scans_trip_idx ON ticket_scans (trip_id);
COMMENT ON TABLE ticket_scans IS 'Append-only record of every scan, including rejected ones.';

CREATE TABLE driver_locations (
  assignment_id uuid NOT NULL REFERENCES trip_assignments,
  recorded_at timestamptz NOT NULL,
  geo geography(Point,4326) NOT NULL,
  accuracy_m real CHECK (accuracy_m >= 0),
  speed_mps real, heading_deg real,
  received_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (assignment_id, recorded_at)
) PARTITION BY RANGE (recorded_at);
CREATE TABLE driver_locations_default PARTITION OF driver_locations DEFAULT;
COMMENT ON TABLE driver_locations IS 'GPS points of active trips only. Partitioned by month so that the retention policy is a cheap partition drop. The latest point is also in Redis.';
COMMENT ON TABLE driver_locations_default IS 'Catches points outside the prepared months. Monitoring alerts when it is not empty.';

-- ===================================================================== reviews, support, notifications, admin, audit
CREATE TABLE reviews (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL UNIQUE REFERENCES bookings,
  owner_id uuid NOT NULL REFERENCES owners,
  rating smallint NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment text,
  status text NOT NULL DEFAULT 'PUBLISHED' CHECK (status IN ('PUBLISHED','HIDDEN')),
  moderated_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX reviews_owner_idx ON reviews (owner_id) WHERE status = 'PUBLISHED';
COMMENT ON TABLE reviews IS 'One review per completed booking.';

CREATE TABLE support_tickets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reference text NOT NULL UNIQUE,
  opened_by uuid NOT NULL REFERENCES users,
  booking_id uuid REFERENCES bookings,
  trip_id uuid REFERENCES trips,
  kind text NOT NULL CHECK (kind IN ('QUESTION','DISPUTE','TRIP_ISSUE','EMERGENCY')),
  subject text NOT NULL,
  status text NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','IN_PROGRESS','WAITING_USER','RESOLVED','CLOSED')),
  assigned_to uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX support_tickets_queue_idx ON support_tickets (status, created_at);
COMMENT ON TABLE support_tickets IS 'Customer support, disputes and driver-reported issues.';

CREATE TABLE support_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id uuid NOT NULL REFERENCES support_tickets,
  author_id uuid NOT NULL REFERENCES users,
  body text NOT NULL,
  internal boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX support_messages_ticket_idx ON support_messages (ticket_id, created_at);
COMMENT ON TABLE support_messages IS 'Conversation on a support ticket. Internal notes are visible to staff only.';

CREATE TABLE notification_templates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL,
  channel text NOT NULL CHECK (channel IN ('IN_APP','PUSH','EMAIL','SMS')),
  locale text NOT NULL CHECK (locale IN ('ta','si','en')),
  subject text, body text NOT NULL,
  UNIQUE (code, channel, locale)
);
COMMENT ON TABLE notification_templates IS 'Message texts. A test fails when a customer-facing code lacks one of the three languages.';

CREATE TABLE notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users,
  template_code text NOT NULL,
  channel text NOT NULL CHECK (channel IN ('IN_APP','PUSH','EMAIL','SMS')),
  dedupe_key text NOT NULL,
  payload jsonb NOT NULL,
  status text NOT NULL DEFAULT 'QUEUED' CHECK (status IN ('QUEUED','SENT','FAILED','READ')),
  attempts smallint NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(), sent_at timestamptz, read_at timestamptz,
  UNIQUE (user_id, channel, dedupe_key)
);
CREATE INDEX notifications_queue_idx ON notifications (created_at) WHERE status = 'QUEUED';
COMMENT ON TABLE notifications IS 'Messages to send and the in-app inbox. The dedupe key stops a retried event from notifying twice.';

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
COMMENT ON TABLE system_settings IS 'Admin-editable configuration: brand name, hold minutes, GPS interval, retention days.';

CREATE TABLE status_history (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  entity_type text NOT NULL CHECK (entity_type IN ('TRIP','BOOKING','PAYMENT','REFUND','SETTLEMENT','PRIVATE_HIRE','CHARGE')),
  entity_id uuid NOT NULL,
  from_status text, to_status text NOT NULL,
  actor_id uuid REFERENCES users, reason text,
  created_at timestamptz NOT NULL DEFAULT now()
);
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
CREATE INDEX audit_logs_actor_idx ON audit_logs (actor_id, created_at);
COMMENT ON TABLE audit_logs IS 'Append-only record of privileged and sensitive actions. Personal data is masked before it is written.';

-- ===================================================================== guards
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['owner_verification_history','driver_verification_history','vehicle_verification_history',
    'driver_assignment_history','trip_mode_overrides','payment_events','cash_collections','ledger_entries',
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
  IF NEW.status <> 'CONFIRMED' OR (TG_OP = 'UPDATE' AND OLD.status = 'CONFIRMED') THEN RETURN NEW; END IF;
  SELECT * INTO t FROM trips WHERE id = NEW.trip_id FOR UPDATE;
  IF t.declared_mode NOT IN ('FLEXIBLE', wanted) OR COALESCE(t.locked_mode, wanted) <> wanted THEN
    RAISE EXCEPTION 'trip is not open for this booking type' USING ERRCODE = 'check_violation';
  END IF;
  IF t.locked_mode IS NULL THEN UPDATE trips SET locked_mode = wanted WHERE id = t.id; END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER booking_locks_mode BEFORE INSERT OR UPDATE OF status ON bookings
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

CREATE FUNCTION check_charge_approver() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.status IN ('APPROVED','PAID') AND NEW.decided_by IS DISTINCT FROM (SELECT passenger_id FROM bookings WHERE id = NEW.booking_id) THEN
    RAISE EXCEPTION 'only the passenger can approve a charge' USING ERRCODE = 'check_violation';
  END IF;
  IF TG_OP = 'UPDATE' AND NEW.amount <> OLD.amount THEN
    RAISE EXCEPTION 'charge amount cannot change' USING ERRCODE = 'check_violation';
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
  IF NOT EXISTS (SELECT 1 FROM trip_assignments WHERE id = NEW.assignment_id AND status = 'ON_TRIP') THEN
    RAISE EXCEPTION 'location sharing is allowed only during an active trip' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER tracking_allowed BEFORE INSERT ON driver_locations FOR EACH ROW EXECUTE FUNCTION check_tracking_allowed();
