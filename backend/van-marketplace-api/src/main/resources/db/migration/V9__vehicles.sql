-- Vehicles with their papers, photos, seats, drivers and checks.
-- Tables follow docs/database/design/schema.sql.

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

CREATE TRIGGER vehicle_verification_history_append_only BEFORE UPDATE OR DELETE ON vehicle_verification_history
  FOR EACH ROW EXECUTE FUNCTION forbid_change();
