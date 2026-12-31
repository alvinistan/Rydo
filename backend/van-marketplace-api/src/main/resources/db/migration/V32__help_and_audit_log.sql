-- Questions, problems on a trip and emergencies, with the answers of the team.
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
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (booking_id IS NULL OR trip_id IS NOT NULL),
  CHECK (side = 'PASSENGER' OR (trip_id IS NOT NULL AND booking_id IS NULL)),
  CHECK (side = 'DRIVER' OR topic NOT IN ('BREAKDOWN','LATE','ROAD_CLOSED','CANNOT_DRIVE'))
);
CREATE INDEX support_tickets_queue_idx ON support_tickets (status, created_at);
CREATE INDEX support_tickets_person_idx ON support_tickets (opened_by, created_at DESC);
CREATE INDEX support_tickets_trip_idx ON support_tickets (trip_id);
-- Somebody who presses the button again and again has one emergency.
CREATE UNIQUE INDEX support_tickets_one_emergency ON support_tickets (opened_by) WHERE topic = 'EMERGENCY' AND status <> 'CLOSED';

CREATE TABLE support_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id uuid NOT NULL REFERENCES support_tickets,
  author_id uuid NOT NULL REFERENCES users,
  staff boolean NOT NULL,
  -- A note that only the team sees.
  internal boolean NOT NULL DEFAULT false,
  body text NOT NULL CHECK (length(body) BETWEEN 1 AND 2000),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (staff OR NOT internal)
);
CREATE INDEX support_messages_ticket_idx ON support_messages (ticket_id, created_at);
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON support_messages FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON support_messages EXECUTE FUNCTION forbid_change();

-- The page with the audit log reads the newest entries first, whatever they are about.
CREATE INDEX audit_logs_time_idx ON audit_logs (created_at DESC, id DESC);
CREATE INDEX status_history_time_idx ON status_history (created_at DESC, id DESC);
