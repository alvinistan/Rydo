-- Car Sharing phase 5: a passenger offers a lower price, and both sides answer in turn until one accepts or refuses.

CREATE TABLE cs_offers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL REFERENCES cs_trips,
  passenger_id uuid NOT NULL REFERENCES users,
  seat_count smallint NOT NULL CHECK (seat_count > 0),
  status text NOT NULL DEFAULT 'NEW' CHECK (status IN ('NEW','SENT','COUNTERED','ACCEPTED','REFUSED','WITHDRAWN','EXPIRED')),
  seat_price numeric(12,2) CHECK (seat_price > 0),
  counter_offers smallint NOT NULL DEFAULT 0,
  valid_until timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, trip_id, passenger_id, seat_count),
  CHECK (status = 'NEW' OR (seat_price IS NOT NULL AND valid_until IS NOT NULL))
);
CREATE UNIQUE INDEX one_open_offer ON cs_offers (trip_id, passenger_id) WHERE status IN ('NEW','SENT','COUNTERED','ACCEPTED');
COMMENT ON TABLE cs_offers IS 'One negotiation between a passenger and an owner. It holds no seats. Only cs_offer_steps changes it.';
COMMENT ON COLUMN cs_offers.status IS 'SENT: the owner has to answer. COUNTERED: the passenger has to answer. ACCEPTED: can be booked at seat_price until valid_until.';

CREATE TABLE cs_offer_steps (
  offer_id uuid NOT NULL REFERENCES cs_offers,
  step_no smallint NOT NULL,
  action text NOT NULL CHECK (action IN ('OFFER','COUNTER','ACCEPT','REFUSE','WITHDRAW','EXPIRE')),
  actor_id uuid REFERENCES users,
  seat_price numeric(12,2) CHECK (seat_price > 0),
  message text CHECK (length(message) <= 300),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (offer_id, step_no),
  CHECK ((action IN ('OFFER','COUNTER')) = (seat_price IS NOT NULL)),
  CHECK ((action = 'EXPIRE') = (actor_id IS NULL))
);
COMMENT ON TABLE cs_offer_steps IS 'Every move of a negotiation, in order. Append-only.';

CREATE FUNCTION cs_take_step() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE f cs_offers; t cs_trips; terms jsonb; limits jsonb; by_passenger boolean; next_status text;
BEGIN
  SELECT * INTO f FROM cs_offers WHERE id = NEW.offer_id FOR UPDATE;
  SELECT * INTO t FROM cs_trips WHERE id = f.trip_id;
  terms := cs_rule('CS_NEGOTIATION', t.owner_id);
  by_passenger := NEW.actor_id = f.passenger_id;
  IF NEW.step_no <> (SELECT count(*) + 1 FROM cs_offer_steps WHERE offer_id = f.id) THEN
    RAISE EXCEPTION 'somebody else has already answered' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.action = 'EXPIRE' THEN
    IF f.status NOT IN ('SENT','COUNTERED','ACCEPTED') OR (f.valid_until > now() AND t.status = 'PUBLISHED') OR EXISTS (
       SELECT 1 FROM cs_bookings WHERE offer_id = f.id AND status IN ('PENDING_PAYMENT','CONFIRMED','COMPLETED','NO_SHOW')) THEN
      RAISE EXCEPTION 'the offer is still open or already booked' USING ERRCODE = 'check_violation';
    END IF;
    UPDATE cs_offers SET status = 'EXPIRED' WHERE id = f.id;
    RETURN NEW;
  END IF;
  IF NOT by_passenger AND NEW.actor_id IS DISTINCT FROM (SELECT user_id FROM owners WHERE id = t.owner_id) THEN
    RAISE EXCEPTION 'only the passenger and the owner can negotiate' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.action = 'WITHDRAW' THEN
    IF NOT by_passenger OR f.status NOT IN ('SENT','COUNTERED','ACCEPTED') OR EXISTS (
       SELECT 1 FROM cs_bookings WHERE offer_id = f.id AND status IN ('PENDING_PAYMENT','CONFIRMED','COMPLETED','NO_SHOW')) THEN
      RAISE EXCEPTION 'this offer cannot be withdrawn' USING ERRCODE = 'check_violation';
    END IF;
    UPDATE cs_offers SET status = 'WITHDRAWN' WHERE id = f.id;
    RETURN NEW;
  END IF;
  IF f.status NOT IN ('NEW','SENT','COUNTERED') OR (NEW.action = 'OFFER') <> (f.status = 'NEW')
     OR by_passenger <> (f.status IN ('NEW','COUNTERED')) THEN
    RAISE EXCEPTION 'it is not your turn, or the offer is closed' USING ERRCODE = 'check_violation';
  END IF;
  IF f.valid_until <= now() THEN
    RAISE EXCEPTION 'the time to answer has passed' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.action <> 'REFUSE' AND (t.status <> 'PUBLISHED' OR t.departs_at <= now()) THEN
    RAISE EXCEPTION 'the trip is not on sale' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.action IN ('OFFER','COUNTER') THEN
    limits := cs_rule('CS_SEAT_PRICE', t.owner_id);
    IF NOT (t.negotiable AND (terms->>'enabled')::boolean) OR NOT cs_may_travel(t, f.passenger_id) OR f.seat_count > t.shared_seats THEN
      RAISE EXCEPTION 'this trip takes no offer from you' USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.seat_price > t.seat_price OR NEW.seat_price < GREATEST((limits->>'minimum')::numeric, t.seat_price * (terms->>'lowestOfferPercent')::numeric / 100) THEN
      RAISE EXCEPTION 'the offer is outside the allowed range' USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.action = 'COUNTER' AND f.counter_offers >= (terms->>'maxCounterOffers')::int THEN
      RAISE EXCEPTION 'no more counter-offers, only yes or no' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  next_status := CASE NEW.action WHEN 'ACCEPT' THEN 'ACCEPTED' WHEN 'REFUSE' THEN 'REFUSED' ELSE CASE WHEN by_passenger THEN 'SENT' ELSE 'COUNTERED' END END;
  UPDATE cs_offers SET status = next_status, seat_price = COALESCE(NEW.seat_price, f.seat_price),
      counter_offers = f.counter_offers + (NEW.action = 'COUNTER')::int,
      valid_until = LEAST(now() + make_interval(secs => (terms->>'answerHours')::float8 * 3600), t.departs_at)
    WHERE id = f.id;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_step BEFORE INSERT ON cs_offer_steps FOR EACH ROW EXECUTE FUNCTION cs_take_step();

CREATE FUNCTION cs_protect_offer() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' AND (NEW.status, NEW.counter_offers) = ('NEW', 0) AND NEW.seat_price IS NULL THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND pg_trigger_depth() > 1 THEN RETURN NEW; END IF;
  RAISE EXCEPTION 'an offer changes only through its steps' USING ERRCODE = 'restrict_violation';
END $$;
CREATE TRIGGER cs_offer_protected BEFORE INSERT OR UPDATE OR DELETE ON cs_offers FOR EACH ROW EXECUTE FUNCTION cs_protect_offer();
CREATE INDEX cs_offers_passenger_idx ON cs_offers (passenger_id, created_at DESC);
CREATE INDEX cs_offers_expiry_idx ON cs_offers (valid_until) WHERE status IN ('SENT','COUNTERED','ACCEPTED');
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON cs_offer_steps FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON cs_offer_steps EXECUTE FUNCTION forbid_change();

ALTER TABLE cs_bookings ADD COLUMN offer_id uuid;
ALTER TABLE cs_bookings ADD FOREIGN KEY (offer_id, trip_id, passenger_id, seat_count) REFERENCES cs_offers (id, trip_id, passenger_id, seat_count);
CREATE UNIQUE INDEX one_booking_per_offer ON cs_bookings (offer_id) WHERE status IN ('PENDING_PAYMENT','CONFIRMED','COMPLETED','NO_SHOW');
COMMENT ON COLUMN cs_bookings.offer_id IS 'The accepted price offer that this booking uses. Empty when the passenger pays the asked price.';

-- As before, and an accepted offer gives the price.
CREATE OR REPLACE FUNCTION cs_check_booking() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE t cs_trips; f cs_offers;
BEGIN
  SELECT * INTO t FROM cs_trips WHERE id = NEW.trip_id FOR UPDATE;
  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'PENDING_PAYMENT' OR t.status <> 'PUBLISHED' OR t.departs_at <= now() OR NOT cs_open(t.departs_at) THEN
      RAISE EXCEPTION 'the trip is not on sale' USING ERRCODE = 'check_violation';
    END IF;
    IF NOT cs_may_travel(t, NEW.passenger_id) THEN
      RAISE EXCEPTION 'this passenger cannot book this trip' USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.offer_id IS NOT NULL THEN
      SELECT * INTO f FROM cs_offers WHERE id = NEW.offer_id FOR UPDATE;
      IF f.status <> 'ACCEPTED' OR f.valid_until <= now() THEN
        RAISE EXCEPTION 'the offer is not agreed, or no longer valid' USING ERRCODE = 'check_violation';
      END IF;
    END IF;
    IF NEW.seat_price <> COALESCE(f.seat_price, t.seat_price) THEN
      RAISE EXCEPTION 'the price is neither the asked nor the agreed one' USING ERRCODE = 'check_violation';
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

-- As before, and a trip with offers stays on sale.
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
  IF OLD.status = 'PUBLISHED' AND NEW.status = 'DRAFT' AND (EXISTS (SELECT 1 FROM cs_bookings WHERE trip_id = NEW.id) OR EXISTS (SELECT 1 FROM cs_offers WHERE trip_id = NEW.id)) THEN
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
