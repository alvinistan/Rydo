-- What the apps tell a person. The words are kept as they were sent, in the three languages, so that a later change of a text
-- does not change what somebody was told.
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

ALTER TABLE bookings ADD COLUMN reminded_at timestamptz;
CREATE INDEX bookings_to_remind ON bookings (trip_id) WHERE status = 'CONFIRMED' AND reminded_at IS NULL;
-- Nobody is reminded of the past.
UPDATE bookings SET reminded_at = now() WHERE status = 'CONFIRMED' AND trip_id IN (SELECT id FROM trips WHERE departs_at < now());
