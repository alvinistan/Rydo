-- "Contact the owner": the two people of a paid booking write to each other until the trip is over.
CREATE TABLE cs_messages (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  booking_id uuid NOT NULL REFERENCES cs_bookings,
  sender_id uuid NOT NULL REFERENCES users,
  text text NOT NULL CHECK (length(btrim(text)) > 0 AND length(text) <= 500),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX cs_messages_booking_idx ON cs_messages (booking_id, id);
CREATE INDEX cs_messages_sender_idx ON cs_messages (sender_id);
COMMENT ON TABLE cs_messages IS 'Messages between the passenger and the owner of one paid booking. Append-only.';

CREATE FUNCTION cs_check_message() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id JOIN owners o ON o.id = t.owner_id
      WHERE b.id = NEW.booking_id AND b.status = 'CONFIRMED' AND t.status IN ('PUBLISHED','IN_PROGRESS')
        AND NEW.sender_id IN (b.passenger_id, o.user_id) AND NOT cs_blocked(b.passenger_id, o.user_id)) THEN
    RAISE EXCEPTION 'only the two people of a paid booking write to each other, until the trip is over' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_message_allowed BEFORE INSERT ON cs_messages FOR EACH ROW EXECUTE FUNCTION cs_check_message();
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON cs_messages FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON cs_messages EXECUTE FUNCTION forbid_change();
