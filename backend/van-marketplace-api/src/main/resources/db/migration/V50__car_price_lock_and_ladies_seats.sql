-- The price of a shared trip is fixed once it was on sale, and an owner can keep seats for women.
-- Follows docs/database/design/car-sharing.sql.

ALTER TABLE cs_trips ADD COLUMN first_published_at timestamptz;
ALTER TABLE cs_trip_seats ADD COLUMN ladies boolean NOT NULL DEFAULT false;
-- Cancelled drafts count as published here. That changes nothing, because they never go on sale again.
ALTER TABLE cs_trips DISABLE TRIGGER USER;
UPDATE cs_trips t SET first_published_at = created_at WHERE status <> 'DRAFT'
  OR EXISTS (SELECT 1 FROM audit_logs a WHERE a.entity_type = 'CAR_TRIP' AND a.entity_id = t.id AND a.action = 'PUBLISH');
ALTER TABLE cs_trips ENABLE TRIGGER USER;
COMMENT ON COLUMN cs_trips.seat_price IS 'What the owner asks for each seat. The owner decides it before the trip is published for the first time. After that it never changes.';
COMMENT ON COLUMN cs_trips.first_published_at IS 'Set by cs_check_trip. It stays when the trip is taken off sale, and from then on the price is fixed.';
COMMENT ON COLUMN cs_trip_seats.ladies IS 'The owner keeps this seat for women. It says nothing about who has booked it.';

CREATE OR REPLACE FUNCTION cs_check_trip() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v vehicles; d drivers; a cs_vehicle_approvals; limits jsonb; last_day date := (NEW.arrives_at AT TIME ZONE 'Asia/Colombo')::date;
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'DRAFT' THEN
      RAISE EXCEPTION 'a trip starts as a draft' USING ERRCODE = 'check_violation';
    END IF;
    NEW.first_published_at := NULL;
    RETURN NEW;
  END IF;
  NEW.first_published_at := COALESCE(OLD.first_published_at, CASE WHEN NEW.status = 'PUBLISHED' THEN now() END);
  IF OLD.first_published_at IS NOT NULL AND NEW.seat_price <> OLD.seat_price THEN
    RAISE EXCEPTION 'the price of a published trip is fixed' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status <> OLD.status AND (OLD.status, NEW.status) NOT IN (('DRAFT','PUBLISHED'),('DRAFT','CANCELLED'),('PUBLISHED','DRAFT'),
     ('PUBLISHED','IN_PROGRESS'),('PUBLISHED','CANCELLED'),('IN_PROGRESS','COMPLETED')) THEN
    RAISE EXCEPTION 'a trip cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  IF OLD.status = 'PUBLISHED' AND NEW.status = 'DRAFT' AND cs_trip_has_requests(NEW.id) THEN
    RAISE EXCEPTION 'somebody has already asked for this trip' USING ERRCODE = 'restrict_violation';
  END IF;
  IF OLD.status <> 'DRAFT' AND (NEW.owner_id, NEW.vehicle_id, NEW.driver_id, NEW.origin_id, NEW.destination_id, NEW.shared_seats, NEW.distance_m)
     IS DISTINCT FROM (OLD.owner_id, OLD.vehicle_id, OLD.driver_id, OLD.origin_id, OLD.destination_id, OLD.shared_seats, OLD.distance_m) THEN
    RAISE EXCEPTION 'the seats, the car and the route of a published trip are fixed' USING ERRCODE = 'restrict_violation';
  END IF;
  IF (NEW.departs_at, NEW.arrives_at) IS DISTINCT FROM (OLD.departs_at, OLD.arrives_at) AND EXISTS (
    SELECT 1 FROM cs_bookings WHERE trip_id = NEW.id AND (status = 'CONFIRMED' OR (status = 'PENDING_PAYMENT' AND hold_expires_at > now()))) THEN
    RAISE EXCEPTION 'the time cannot change while passengers have a seat' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status <> 'PUBLISHED' THEN RETURN NEW; END IF;

  IF NEW.departs_at <= now() THEN
    RAISE EXCEPTION 'the departure is in the past' USING ERRCODE = 'check_violation';
  END IF;
  IF NOT cs_open(NEW.departs_at) THEN
    RAISE EXCEPTION 'Car Sharing is not open for this day' USING ERRCODE = 'check_violation';
  END IF;
  IF (SELECT status FROM cs_owner_profiles WHERE owner_id = NEW.owner_id FOR SHARE) IS DISTINCT FROM 'VERIFIED' THEN
    RAISE EXCEPTION 'the owner is not approved for car sharing' USING ERRCODE = 'check_violation';
  END IF;
  IF (SELECT verification_status FROM owners WHERE id = NEW.owner_id FOR SHARE) IS DISTINCT FROM 'VERIFIED' THEN
    RAISE EXCEPTION 'the identity of the owner is not verified' USING ERRCODE = 'check_violation';
  END IF;
  SELECT * INTO a FROM cs_vehicle_approvals WHERE vehicle_id = NEW.vehicle_id FOR SHARE;
  SELECT * INTO v FROM vehicles WHERE id = NEW.vehicle_id FOR SHARE;
  IF a.status IS DISTINCT FROM 'VERIFIED' OR v.verification_status <> 'VERIFIED' OR v.operating_status <> 'ACTIVE' THEN
    RAISE EXCEPTION 'the car is not approved for car sharing' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.shared_seats > LEAST(a.max_shared_seats, v.verified_passenger_seats) THEN
    RAISE EXCEPTION 'more seats than the car is approved for' USING ERRCODE = 'check_violation';
  END IF;
  IF (SELECT count(DISTINCT document_type) FROM vehicle_documents WHERE vehicle_id = v.id AND status = 'ACCEPTED'
      AND (document_type = 'REGISTRATION' OR (document_type IN ('INSURANCE','REVENUE_LICENCE') AND expires_on >= last_day))) < 3 THEN
    RAISE EXCEPTION 'registration, insurance and revenue licence must be valid until the trip ends' USING ERRCODE = 'check_violation';
  END IF;
  -- The same lock as van assignments and leave, so that neither can pass this check.
  SELECT * INTO d FROM drivers WHERE id = NEW.driver_id FOR NO KEY UPDATE;
  IF d.verification_status <> 'VERIFIED' OR d.account_status <> 'ACTIVE' OR d.user_id IS NULL OR d.licence_expires_on < last_day THEN
    RAISE EXCEPTION 'the driver is not verified and active, or the licence expires too early' USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM driver_unavailability u WHERE u.driver_id = d.id AND u.period && tstzrange(NEW.departs_at, NEW.arrives_at)) THEN
    RAISE EXCEPTION 'the driver is unavailable in this period' USING ERRCODE = 'check_violation';
  END IF;
  IF (SELECT count(*) FROM cs_trip_seats WHERE trip_id = NEW.id) <> NEW.shared_seats THEN
    RAISE EXCEPTION 'the seats of the trip are missing' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.max_detour_km > (cs_rule('CS_DETOUR', NEW.owner_id)->>'maxKm')::numeric THEN
    RAISE EXCEPTION 'the detour is longer than allowed' USING ERRCODE = 'check_violation';
  END IF;
  limits := cs_rule('CS_SEAT_PRICE', NEW.owner_id);
  IF NEW.seat_price < (limits->>'minimum')::numeric OR NEW.seat_price > (limits->>'maximum')::numeric THEN
    RAISE EXCEPTION 'the seat price is outside the allowed range' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;

CREATE FUNCTION cs_check_ladies_seat() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.gender IS DISTINCT FROM 'FEMALE' AND EXISTS (
    SELECT 1 FROM cs_trip_seats s JOIN cs_bookings b ON b.trip_id = s.trip_id WHERE b.id = NEW.booking_id AND s.seat_no = NEW.seat_no AND s.ladies) THEN
    RAISE EXCEPTION 'this seat is kept for women' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER ladies_seat_kept BEFORE INSERT ON cs_booking_passengers FOR EACH ROW EXECUTE FUNCTION cs_check_ladies_seat();
