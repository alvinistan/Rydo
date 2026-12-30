-- Car Sharing phase 4: bookings, their seats, passengers and tickets, and payments for them.
-- Price offers come later and add their own checks to cs_check_booking.

CREATE FUNCTION cs_may_travel(trip cs_trips, person uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT NOT EXISTS (SELECT 1 FROM (SELECT user_id u FROM owners WHERE id = trip.owner_id UNION SELECT user_id FROM drivers WHERE id = trip.driver_id) host
    WHERE host.u = person)
$$;
COMMENT ON FUNCTION cs_may_travel IS 'The owner and the driver do not book seats of their own trip. People who blocked each other are added with the safety features.';

CREATE TABLE cs_bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reference text NOT NULL UNIQUE,
  trip_id uuid NOT NULL REFERENCES cs_trips,
  passenger_id uuid NOT NULL REFERENCES users,
  seat_count smallint NOT NULL CHECK (seat_count > 0),
  seat_price numeric(12,2) NOT NULL CHECK (seat_price > 0),
  fare_amount numeric(12,2) NOT NULL,
  passenger_fee numeric(12,2) NOT NULL DEFAULT 0 CHECK (passenger_fee >= 0),
  pickup_stop_id uuid, dropoff_stop_id uuid,
  commission_rule_id uuid NOT NULL REFERENCES business_rules,
  cancellation_rule_id uuid NOT NULL REFERENCES business_rules,
  status text NOT NULL DEFAULT 'PENDING_PAYMENT'
    CHECK (status IN ('PENDING_PAYMENT','CONFIRMED','COMPLETED','CANCELLED','EXPIRED','NO_SHOW')),
  hold_expires_at timestamptz NOT NULL,
  confirmed_at timestamptz, cancelled_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, trip_id),
  FOREIGN KEY (pickup_stop_id, trip_id) REFERENCES cs_trip_stops (id, trip_id),
  FOREIGN KEY (dropoff_stop_id, trip_id) REFERENCES cs_trip_stops (id, trip_id),
  CHECK (fare_amount = seat_price * seat_count)
);
CREATE INDEX cs_bookings_trip_idx ON cs_bookings (trip_id);
CREATE INDEX cs_bookings_passenger_idx ON cs_bookings (passenger_id, created_at DESC);
CREATE INDEX cs_bookings_expiry_idx ON cs_bookings (hold_expires_at) WHERE status = 'PENDING_PAYMENT';
COMMENT ON COLUMN cs_bookings.passenger_fee IS 'Service fee of the platform for this booking, on top of the fare. The owner and the commission are not affected.';
COMMENT ON TABLE cs_bookings IS 'Seats of one passenger account on one shared trip. While PENDING_PAYMENT it holds its seats until hold_expires_at.';

-- True while the seats of this booking are not free for others.
CREATE FUNCTION cs_keeps_seats(b cs_bookings) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT b.status IN ('CONFIRMED','COMPLETED','NO_SHOW') OR (b.status = 'PENDING_PAYMENT' AND b.hold_expires_at > now())
$$;

ALTER TABLE cs_trip_seats ADD COLUMN booking_id uuid;
ALTER TABLE cs_trip_seats ADD FOREIGN KEY (booking_id, trip_id) REFERENCES cs_bookings (id, trip_id);
ALTER TABLE cs_trip_seats ADD CONSTRAINT kept_seats_are_not_sold CHECK (NOT (blocked AND booking_id IS NOT NULL));
CREATE INDEX cs_trip_seats_booking_idx ON cs_trip_seats (booking_id) WHERE booking_id IS NOT NULL;
COMMENT ON TABLE cs_trip_seats IS 'One row per seat with room for one booking, so a seat cannot be sold twice. A seat whose booking has run out of time counts as free at once.';

CREATE TABLE cs_booking_passengers (
  booking_id uuid NOT NULL REFERENCES cs_bookings,
  seat_no smallint NOT NULL,
  full_name text NOT NULL,
  phone text,
  PRIMARY KEY (booking_id, seat_no)
);
COMMENT ON TABLE cs_booking_passengers IS 'Who travels on which seat. Kept after a cancellation. The owner sees phone numbers only from confirmation until the trip is finished.';

CREATE TABLE cs_tickets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL UNIQUE REFERENCES cs_bookings,
  token_hash text NOT NULL UNIQUE,
  status text NOT NULL DEFAULT 'ISSUED' CHECK (status IN ('ISSUED','BOARDED','CANCELLED')),
  boarded_at timestamptz,
  CHECK ((status = 'BOARDED') = (boarded_at IS NOT NULL))
);
COMMENT ON TABLE cs_tickets IS 'One QR ticket for all seats of a booking. The QR carries a token without personal details, which only the server can make; only its hash is stored.';

-- Money of Car Sharing uses the shared payment tables, but always names its own booking.
ALTER TABLE payments ALTER COLUMN booking_id DROP NOT NULL;
ALTER TABLE payments ADD COLUMN cs_booking_id uuid REFERENCES cs_bookings;
ALTER TABLE payments ADD CONSTRAINT payment_of_one_service CHECK (num_nonnulls(booking_id, cs_booking_id) = 1);
ALTER TABLE payments ADD CONSTRAINT charge_belongs_to_van_booking CHECK (additional_charge_id IS NULL OR booking_id IS NOT NULL);
CREATE INDEX payments_cs_booking_idx ON payments (cs_booking_id) WHERE cs_booking_id IS NOT NULL;
COMMENT ON COLUMN payments.cs_booking_id IS 'Set instead of booking_id when the payment is for Car Sharing.';
ALTER TABLE ledger_entries ADD COLUMN cs_booking_id uuid REFERENCES cs_bookings;
ALTER TABLE ledger_entries ADD CONSTRAINT entry_of_one_service CHECK (num_nonnulls(booking_id, cs_booking_id) <= 1);
CREATE INDEX ledger_entries_cs_booking_idx ON ledger_entries (cs_booking_id) WHERE cs_booking_id IS NOT NULL;
COMMENT ON COLUMN ledger_entries.cs_booking_id IS 'Set instead of booking_id for Car Sharing, so that both services can be reported apart.';

ALTER TABLE status_history DROP CONSTRAINT status_history_entity_type_check;
ALTER TABLE status_history ADD CONSTRAINT status_history_entity_type_check
  CHECK (entity_type IN ('TRIP','BOOKING','PAYMENT','REFUND','SETTLEMENT','PRIVATE_HIRE','CHARGE','CAR_BOOKING'));

CREATE FUNCTION cs_check_booking() RETURNS trigger LANGUAGE plpgsql AS $$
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
    IF NEW.seat_price <> t.seat_price THEN
      RAISE EXCEPTION 'the price is not the asked one' USING ERRCODE = 'check_violation';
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
  IF (NEW.reference, NEW.trip_id, NEW.passenger_id, NEW.seat_count, NEW.seat_price, NEW.fare_amount, NEW.passenger_fee, NEW.commission_rule_id, NEW.cancellation_rule_id, NEW.hold_expires_at)
     IS DISTINCT FROM (OLD.reference, OLD.trip_id, OLD.passenger_id, OLD.seat_count, OLD.seat_price, OLD.fare_amount, OLD.passenger_fee, OLD.commission_rule_id, OLD.cancellation_rule_id, OLD.hold_expires_at) THEN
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
CREATE TRIGGER cs_booking_checked BEFORE INSERT OR UPDATE ON cs_bookings FOR EACH ROW EXECUTE FUNCTION cs_check_booking();

CREATE FUNCTION cs_protect_seat() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.booking_id IS NOT NULL AND (TG_OP = 'DELETE' OR NEW.booking_id IS DISTINCT FROM OLD.booking_id) AND EXISTS (
    SELECT 1 FROM cs_bookings WHERE id = OLD.booking_id
      AND (status IN ('CONFIRMED','COMPLETED','NO_SHOW') OR (status = 'PENDING_PAYMENT' AND hold_expires_at > now()))) THEN
    RAISE EXCEPTION 'the seat is taken' USING ERRCODE = 'check_violation';
  END IF;
  RETURN CASE TG_OP WHEN 'DELETE' THEN OLD ELSE NEW END;
END $$;
CREATE TRIGGER cs_seat_protected BEFORE UPDATE OR DELETE ON cs_trip_seats FOR EACH ROW EXECUTE FUNCTION cs_protect_seat();

-- When a trip is cancelled, its bookings must be cancelled (and refunded) in the same transaction.
CREATE FUNCTION cs_check_cancelled_trip() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM cs_bookings WHERE trip_id = NEW.id AND status IN ('PENDING_PAYMENT','CONFIRMED')) THEN
    RAISE EXCEPTION 'passengers still have a booking on this trip' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER cs_cancelled_trip_is_empty AFTER UPDATE ON cs_trips DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW WHEN (NEW.status = 'CANCELLED') EXECUTE FUNCTION cs_check_cancelled_trip();

-- As before, and a trip that somebody has booked keeps its time and stays on sale.
CREATE OR REPLACE FUNCTION cs_check_trip() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v vehicles; d drivers; a cs_vehicle_approvals; limits jsonb; last_day date := (NEW.arrives_at AT TIME ZONE 'Asia/Colombo')::date;
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'DRAFT' THEN
      RAISE EXCEPTION 'a trip starts as a draft' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF NEW.status <> OLD.status AND (OLD.status, NEW.status) NOT IN (('DRAFT','PUBLISHED'),('DRAFT','CANCELLED'),('PUBLISHED','DRAFT'),
     ('PUBLISHED','IN_PROGRESS'),('PUBLISHED','CANCELLED'),('IN_PROGRESS','COMPLETED')) THEN
    RAISE EXCEPTION 'a trip cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  IF OLD.status = 'PUBLISHED' AND NEW.status = 'DRAFT' AND EXISTS (SELECT 1 FROM cs_bookings WHERE trip_id = NEW.id) THEN
    RAISE EXCEPTION 'somebody has already asked for this trip' USING ERRCODE = 'restrict_violation';
  END IF;
  IF OLD.status <> 'DRAFT' AND ((NEW.owner_id, NEW.vehicle_id, NEW.driver_id, NEW.origin_id, NEW.destination_id, NEW.shared_seats, NEW.distance_m)
     IS DISTINCT FROM (OLD.owner_id, OLD.vehicle_id, OLD.driver_id, OLD.origin_id, OLD.destination_id, OLD.shared_seats, OLD.distance_m) OR (OLD.status <> 'PUBLISHED' AND NEW.seat_price <> OLD.seat_price)) THEN
    RAISE EXCEPTION 'after publishing only the price can change, until the trip starts' USING ERRCODE = 'restrict_violation';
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
