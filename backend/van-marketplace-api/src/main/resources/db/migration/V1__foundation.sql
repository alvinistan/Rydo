-- Foundation: accounts that other rows refer to, settings, audit and idempotency.
-- Tables follow docs/database/design/schema.sql.

CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE FUNCTION forbid_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = 'restrict_violation';
END $$;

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

CREATE TABLE system_settings (
  key text PRIMARY KEY,
  value jsonb NOT NULL,
  updated_by uuid REFERENCES users,
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE system_settings IS 'Admin-editable configuration: brand name, hold minutes, GPS interval, retention days.';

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

CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON audit_logs FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON audit_logs EXECUTE FUNCTION forbid_change();
