-- Drivers of a company, their papers and leave. The state of a driver is worked out from these tables when it is asked for.
-- Tables follow docs/database/design/schema.sql.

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

CREATE TRIGGER driver_verification_history_append_only BEFORE UPDATE OR DELETE ON driver_verification_history
  FOR EACH ROW EXECUTE FUNCTION forbid_change();
