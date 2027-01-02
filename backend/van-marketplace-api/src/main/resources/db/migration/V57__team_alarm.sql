-- An emergency rings until somebody of the team takes it. Follows docs/database/design/schema.sql.
ALTER TABLE support_tickets
  ADD COLUMN taken_by uuid REFERENCES users,
  ADD COLUMN taken_at timestamptz,
  ADD COLUMN alarms smallint NOT NULL DEFAULT 0 CHECK (alarms BETWEEN 0 AND 3),
  ADD COLUMN alarmed_at timestamptz,
  ADD CONSTRAINT support_tickets_taken CHECK ((taken_by IS NULL) = (taken_at IS NULL) AND (taken_at IS NULL OR topic = 'EMERGENCY')),
  ADD CONSTRAINT support_tickets_alarmed CHECK ((alarms = 0) = (alarmed_at IS NULL));
-- Nobody gets a text message about an emergency from before.
UPDATE support_tickets SET alarms = 3, alarmed_at = now() WHERE topic = 'EMERGENCY';
CREATE INDEX support_tickets_ringing_idx ON support_tickets (alarmed_at) WHERE topic = 'EMERGENCY' AND status = 'OPEN' AND taken_at IS NULL;
COMMENT ON COLUMN support_tickets.taken_by IS 'The admin who takes care of an emergency. Until then it rings on the admin website.';
COMMENT ON COLUMN support_tickets.alarms IS 'How often the phones of the team were told about an emergency that nobody has taken.';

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
