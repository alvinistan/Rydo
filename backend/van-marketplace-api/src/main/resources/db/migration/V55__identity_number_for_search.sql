-- A passenger can store the number of the identity card, so that an admin finds the bookings by it. Follows docs/database/design/schema.sql.

ALTER TABLE users ADD COLUMN nic_sealed text, ADD COLUMN nic_fingerprint text, ADD COLUMN nic_ending text CHECK (length(nic_ending) = 4);
ALTER TABLE users ADD CONSTRAINT nic_complete CHECK (num_nonnulls(nic_sealed, nic_fingerprint, nic_ending) IN (0, 3));
CREATE INDEX users_nic_idx ON users (nic_fingerprint) WHERE nic_fingerprint IS NOT NULL;
COMMENT ON COLUMN users.nic_sealed IS 'Number of the identity card, encrypted by the server. Optional.';
COMMENT ON COLUMN users.nic_fingerprint IS 'Finds the number without storing it in clear. The old and the new form of one number have the same fingerprint. Not unique, because a number can be mistyped.';
COMMENT ON COLUMN users.nic_ending IS 'The last four characters. Nothing more of the number is ever shown.';
