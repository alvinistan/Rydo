-- Roles, SMS codes, sessions and the second factor of staff.
-- Tables follow docs/database/design/schema.sql.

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

CREATE TABLE rate_limits (
  bucket text PRIMARY KEY,
  hits integer NOT NULL,
  resets_at timestamptz NOT NULL
);
CREATE INDEX rate_limits_resets_idx ON rate_limits (resets_at);
COMMENT ON TABLE rate_limits IS 'Counters that limit SMS codes and logins. Kept here so that the limits also hold when Redis is away. Buckets hold a hash, never a phone number or address.';
