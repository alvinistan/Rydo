-- Shared car trips start and finish, and tickets are checked. Follows docs/database/design/car-sharing.sql.

ALTER TABLE cs_trips ADD CONSTRAINT cs_trip_times_follow_status CHECK (
  (status NOT IN ('IN_PROGRESS','COMPLETED') OR started_at IS NOT NULL) AND (status = 'COMPLETED') = (completed_at IS NOT NULL));

CREATE FUNCTION cs_check_boarding() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF (OLD.status, NEW.status) NOT IN (('ISSUED','BOARDED'),('BOARDED','ISSUED')) OR NOT EXISTS (SELECT 1 FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id
      WHERE b.id = NEW.booking_id AND b.status = 'CONFIRMED' AND t.status IN ('PUBLISHED','IN_PROGRESS')) THEN
    RAISE EXCEPTION 'this ticket is not valid for a trip now' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_boarding_allowed BEFORE UPDATE ON cs_tickets FOR EACH ROW WHEN (NEW.status <> OLD.status AND 'BOARDED' IN (OLD.status, NEW.status))
  EXECUTE FUNCTION cs_check_boarding();

-- Whoever has got on has travelled.
CREATE FUNCTION cs_check_no_show() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM cs_tickets WHERE booking_id = NEW.id AND status = 'BOARDED') THEN
    RAISE EXCEPTION 'this passenger has got on' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_no_show_allowed BEFORE UPDATE ON cs_bookings FOR EACH ROW WHEN (NEW.status = 'NO_SHOW' AND OLD.status <> 'NO_SHOW')
  EXECUTE FUNCTION cs_check_no_show();

-- A finished trip leaves no booking open.
CREATE FUNCTION cs_check_finished_trip() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM cs_bookings WHERE trip_id = NEW.id AND status IN ('PENDING_PAYMENT','CONFIRMED')) THEN
    RAISE EXCEPTION 'a booking of this trip is still open' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER cs_finished_trip_is_closed AFTER UPDATE ON cs_trips DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW WHEN (NEW.status = 'COMPLETED' AND OLD.status <> 'COMPLETED') EXECUTE FUNCTION cs_check_finished_trip();
