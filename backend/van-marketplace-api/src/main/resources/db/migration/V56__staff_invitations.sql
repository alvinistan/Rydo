-- Admins invite colleagues on the staff page. Follows docs/database/design/schema.sql.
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
