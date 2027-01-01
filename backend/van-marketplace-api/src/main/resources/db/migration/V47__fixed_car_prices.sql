-- Seats in shared cars have a fixed price: passengers book at the published price, or not at all.
-- The old price offers stay as a closed record, because bookings and money that were made with them point to them. The app does not read them.

-- Offers that were still open end now. One that a booking uses stays as it was agreed.
DROP TRIGGER cs_step ON cs_offer_steps;
DROP TRIGGER cs_offer_protected ON cs_offers;
WITH ended AS (
  UPDATE cs_offers o SET status = 'EXPIRED'
  WHERE o.status IN ('SENT','COUNTERED','ACCEPTED')
    AND NOT EXISTS (SELECT 1 FROM cs_bookings b WHERE b.offer_id = o.id AND b.status IN ('PENDING_PAYMENT','CONFIRMED','COMPLETED','NO_SHOW'))
  RETURNING o.id)
INSERT INTO cs_offer_steps (offer_id, step_no, action)
  SELECT id, (SELECT count(*) + 1 FROM cs_offer_steps s WHERE s.offer_id = ended.id), 'EXPIRE' FROM ended;
DROP FUNCTION cs_take_step();
DROP FUNCTION cs_protect_offer();
DROP INDEX cs_offers_expiry_idx;
DROP INDEX cs_offers_passenger_idx;
-- A payment that comes late for an old booking is accepted like any other, as long as the seats are free.
DROP INDEX one_booking_per_offer;

CREATE FUNCTION cs_price_is_fixed() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'the price of a seat is fixed, and the old offers are a closed record' USING ERRCODE = 'restrict_violation';
END $$;
CREATE TRIGGER closed_record BEFORE INSERT OR UPDATE OR DELETE ON cs_offers FOR EACH ROW EXECUTE FUNCTION cs_price_is_fixed();
CREATE TRIGGER closed_record_truncate BEFORE TRUNCATE ON cs_offers EXECUTE FUNCTION cs_price_is_fixed();
CREATE TRIGGER closed_record BEFORE INSERT ON cs_offer_steps FOR EACH ROW EXECUTE FUNCTION cs_price_is_fixed();
COMMENT ON TABLE cs_offers IS 'Closed record. Until V47 passengers could offer a lower price. Nothing can be added or changed.';
COMMENT ON COLUMN cs_offers.status IS 'As it was when price offers ended.';
COMMENT ON TABLE cs_offer_steps IS 'Closed record of every move of the old price offers. Nothing can be added or changed.';
COMMENT ON COLUMN cs_bookings.offer_id IS 'Only on old bookings: the price offer that they used. New bookings never have one.';

COMMENT ON TABLE cs_withdrawn_trips IS 'The team has stopped new bookings for these trips. Passengers who have booked keep their seats, unless the trip is cancelled too.';

-- No longer read. Old trips keep what their owner chose.
ALTER TABLE cs_trips ALTER COLUMN negotiable SET DEFAULT false;
COMMENT ON COLUMN cs_trips.negotiable IS 'Not used since V47, because the price of a seat is fixed.';

-- The setting for price offers ends. Settings are history, so its rows stay.
UPDATE business_rules SET effective = tstzrange(lower(effective), now())
  WHERE rule_key = 'CS_NEGOTIATION' AND lower(effective) < now() AND (upper(effective) IS NULL OR upper(effective) > now());

CREATE FUNCTION cs_trip_has_requests(trip uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM cs_bookings WHERE trip_id = trip) OR EXISTS (SELECT 1 FROM cs_offers WHERE trip_id = trip)
$$;
COMMENT ON FUNCTION cs_trip_has_requests IS 'Whether records point to this trip, so that it cannot become a draft again. Also those that have ended.';

-- As before, but always at the published price.
CREATE OR REPLACE FUNCTION cs_check_booking() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE t cs_trips;
BEGIN
  SELECT * INTO t FROM cs_trips WHERE id = NEW.trip_id FOR UPDATE;
  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'PENDING_PAYMENT' OR t.status <> 'PUBLISHED' OR t.departs_at <= now() OR NOT cs_open(t.departs_at) THEN
      RAISE EXCEPTION 'the trip is not on sale' USING ERRCODE = 'check_violation';
    END IF;
    IF NOT cs_may_travel(t, NEW.passenger_id) THEN
      RAISE EXCEPTION 'this passenger cannot book this trip' USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.offer_id IS NOT NULL OR NEW.seat_price <> t.seat_price THEN
      RAISE EXCEPTION 'a seat costs exactly the published price' USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.passenger_fee <> (cs_rule('CS_PASSENGER_FEE', t.owner_id)->>'amount')::numeric THEN
      RAISE EXCEPTION 'the service fee is not the one in force' USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.hold_expires_at > now() + make_interval(secs => (cs_rule('CS_SEAT_HOLD', t.owner_id)->>'minutes')::float8 * 60) THEN
      RAISE EXCEPTION 'the seats are held for too long' USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.commission_rule_id IS DISTINCT FROM (business_rule('COMMISSION', t.owner_id, 'CAR_SHARING', now())).id
       OR NEW.cancellation_rule_id IS DISTINCT FROM (business_rule('CANCELLATION', t.owner_id, 'CAR_SHARING', now())).id THEN
      RAISE EXCEPTION 'the booking must use the rules in force' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF (NEW.reference, NEW.trip_id, NEW.passenger_id, NEW.offer_id, NEW.seat_count, NEW.seat_price, NEW.fare_amount, NEW.passenger_fee, NEW.commission_rule_id, NEW.cancellation_rule_id, NEW.hold_expires_at)
     IS DISTINCT FROM (OLD.reference, OLD.trip_id, OLD.passenger_id, OLD.offer_id, OLD.seat_count, OLD.seat_price, OLD.fare_amount, OLD.passenger_fee, OLD.commission_rule_id, OLD.cancellation_rule_id, OLD.hold_expires_at) THEN
    RAISE EXCEPTION 'the price and terms of a booking cannot change' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status = OLD.status THEN RETURN NEW; END IF;
  IF (OLD.status, NEW.status) NOT IN (('PENDING_PAYMENT','CONFIRMED'),('PENDING_PAYMENT','EXPIRED'),('PENDING_PAYMENT','CANCELLED'),('EXPIRED','CONFIRMED'),
     ('CONFIRMED','COMPLETED'),('CONFIRMED','CANCELLED'),('CONFIRMED','NO_SHOW')) THEN
    RAISE EXCEPTION 'a booking cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status = 'CONFIRMED' AND (t.status <> 'PUBLISHED'
     OR NOT EXISTS (SELECT 1 FROM payments WHERE cs_booking_id = NEW.id AND status = 'SUCCESS' AND amount = NEW.fare_amount + NEW.passenger_fee)
     OR (SELECT count(*) FROM cs_trip_seats WHERE booking_id = NEW.id) <> NEW.seat_count) THEN
    RAISE EXCEPTION 'a booking needs its payment and all its seats' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.status IN ('COMPLETED','NO_SHOW') AND t.status <> 'COMPLETED' THEN
    RAISE EXCEPTION 'the trip is not finished' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
