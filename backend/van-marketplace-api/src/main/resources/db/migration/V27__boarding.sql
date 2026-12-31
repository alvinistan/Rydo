-- Boarding with the ticket, and passengers who did not come. V26 belongs to Car Sharing.
-- Follows docs/database/design/schema.sql.

CREATE TABLE ticket_scans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id uuid REFERENCES tickets,
  trip_id uuid NOT NULL REFERENCES trips,
  scanned_by uuid NOT NULL REFERENCES users,
  method text NOT NULL CHECK (method IN ('SCAN','NUMBER','LIST')),
  result text NOT NULL CHECK (result IN ('BOARDED','ALREADY_BOARDED','WRONG_TRIP','CANCELLED','UNKNOWN','UNDONE')),
  scanned_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((ticket_id IS NULL) = (result = 'UNKNOWN'))
);
CREATE INDEX ticket_scans_trip_idx ON ticket_scans (trip_id, scanned_at);
CREATE INDEX ticket_scans_ticket_idx ON ticket_scans (ticket_id);
COMMENT ON TABLE ticket_scans IS 'Every ticket that was checked at the door, also the refused ones. Append-only.';
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON ticket_scans FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON ticket_scans EXECUTE FUNCTION forbid_change();

-- A ticket boards once, only while its own trip is on the road. Until the trip ends, a mistake can be taken back.
CREATE FUNCTION protect_ticket() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF (NEW.id, NEW.reference, NEW.booking_id, NEW.passenger_id, NEW.seat_no, NEW.token_hash) IS DISTINCT FROM
     (OLD.id, OLD.reference, OLD.booking_id, OLD.passenger_id, OLD.seat_no, OLD.token_hash) THEN
    RAISE EXCEPTION 'a ticket cannot be changed' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status = OLD.status THEN
    IF (NEW.boarded_at, NEW.boarded_by) IS DISTINCT FROM (OLD.boarded_at, OLD.boarded_by) THEN
      RAISE EXCEPTION 'this ticket has already boarded' USING ERRCODE = 'restrict_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF (OLD.status, NEW.status) NOT IN (('ISSUED','BOARDED'),('ISSUED','CANCELLED'),('ISSUED','EXPIRED'),('BOARDED','ISSUED')) THEN
    RAISE EXCEPTION 'a ticket cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  IF 'BOARDED' IN (OLD.status, NEW.status) AND NOT EXISTS (
    SELECT 1 FROM bookings b JOIN trips t ON t.id = b.trip_id WHERE b.id = NEW.booking_id AND b.status = 'CONFIRMED' AND t.status = 'IN_PROGRESS') THEN
    RAISE EXCEPTION 'boarding needs a confirmed booking on a trip that is on the road' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER ticket_protected BEFORE UPDATE ON tickets FOR EACH ROW EXECUTE FUNCTION protect_ticket();

-- Did not come: nobody of the booking boarded and no cash was taken. After the trip this can only be added for a cash booking.
CREATE FUNCTION check_no_show() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE trip_status text;
BEGIN
  SELECT status INTO trip_status FROM trips WHERE id = NEW.trip_id;
  IF OLD.status = 'NO_SHOW' THEN
    IF NEW.status <> 'CONFIRMED' OR trip_status <> 'IN_PROGRESS' THEN
      RAISE EXCEPTION 'did not come can be taken back only during the trip' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF NOT (OLD.status = 'CONFIRMED' AND trip_status = 'IN_PROGRESS'
          OR OLD.status = 'COMPLETED' AND trip_status = 'COMPLETED' AND NEW.payment_method = 'CASH') THEN
    RAISE EXCEPTION 'did not come needs a trip that is on the road' USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM tickets WHERE booking_id = NEW.id AND status = 'BOARDED')
     OR EXISTS (SELECT 1 FROM cash_collections WHERE booking_id = NEW.id) THEN
    RAISE EXCEPTION 'who boarded or paid the driver did come' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER no_show_allowed BEFORE UPDATE ON bookings FOR EACH ROW
  WHEN (OLD.status <> NEW.status AND 'NO_SHOW' IN (OLD.status, NEW.status)) EXECUTE FUNCTION check_no_show();

-- Nobody waits for the cash of a passenger who did not come.
CREATE OR REPLACE FUNCTION earning_state(of_booking uuid, hours_after_trip numeric, moment timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN b.status NOT IN ('COMPLETED','NO_SHOW','CANCELLED') OR (b.status <> 'CANCELLED' AND (t.actual_completed_at IS NULL
      OR t.actual_completed_at + make_interval(secs => hours_after_trip::float8 * 3600) > moment)) THEN 'TRIP_NOT_FINISHED'
    WHEN b.payment_method = 'CASH' AND b.status NOT IN ('CANCELLED','NO_SHOW')
      AND COALESCE((SELECT outstanding FROM cash_balances c WHERE c.booking_id = b.id), 1) > 0 THEN 'CASH_OPEN'
    WHEN EXISTS (SELECT 1 FROM payments p WHERE p.booking_id = b.id AND p.gateway_deposit_id IS NULL
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED'))
      OR (b.payment_method = 'ONLINE' AND NOT EXISTS (SELECT 1 FROM payments p WHERE p.booking_id = b.id
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED'))) THEN 'MONEY_ON_THE_WAY'
    ELSE 'READY' END
  FROM bookings b JOIN trips t ON t.id = b.trip_id WHERE b.id = of_booking
$$;
