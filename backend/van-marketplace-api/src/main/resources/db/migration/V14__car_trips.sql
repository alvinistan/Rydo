-- Car Sharing phase 3: trips of private cars, their stops and seats, and trips that repeat every week.
-- Bookings and price offers come later and add their own checks to cs_check_trip and cs_trip_seats.

CREATE FUNCTION cs_rule(wanted_key text, for_owner uuid) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE r business_rules := business_rule(wanted_key, for_owner, 'CAR_SHARING', now());
BEGIN
  IF r.id IS NULL THEN
    RAISE EXCEPTION 'the rule % is not set', wanted_key USING ERRCODE = 'check_violation';
  END IF;
  RETURN r.value;
END $$;

CREATE TABLE cs_trip_plans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL, vehicle_id uuid NOT NULL, driver_id uuid NOT NULL,
  origin_id uuid NOT NULL REFERENCES locations, destination_id uuid NOT NULL REFERENCES locations,
  weekdays smallint[] NOT NULL CHECK (weekdays <@ ARRAY[1,2,3,4,5,6,7]::smallint[] AND cardinality(weekdays) > 0),
  departure_local_time time NOT NULL,
  duration interval NOT NULL CHECK (duration > interval '0'),
  starts_on date NOT NULL, ends_on date,
  template jsonb NOT NULL,
  status text NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','PAUSED','ENDED')),
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  FOREIGN KEY (driver_id, owner_id) REFERENCES drivers (id, owner_id),
  CHECK (origin_id <> destination_id),
  CHECK (ends_on IS NULL OR ends_on >= starts_on)
);
CREATE INDEX cs_trip_plans_owner_idx ON cs_trip_plans (owner_id);
COMMENT ON TABLE cs_trip_plans IS 'A journey that repeats every week. It holds no seats; each date becomes its own trip.';
COMMENT ON COLUMN cs_trip_plans.weekdays IS 'ISO weekdays, 1 = Monday.';
COMMENT ON COLUMN cs_trip_plans.departure_local_time IS 'Asia/Colombo wall-clock time.';
COMMENT ON COLUMN cs_trip_plans.template IS 'Seats, price, stops and preferences copied to each new trip. The trip is checked like any other when it is published.';

CREATE TABLE cs_trips (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reference text NOT NULL UNIQUE,
  owner_id uuid NOT NULL, vehicle_id uuid NOT NULL, driver_id uuid NOT NULL,
  origin_id uuid NOT NULL REFERENCES locations, destination_id uuid NOT NULL REFERENCES locations,
  plan_id uuid REFERENCES cs_trip_plans, service_date date,
  return_of_id uuid UNIQUE REFERENCES cs_trips,
  departs_at timestamptz NOT NULL, arrives_at timestamptz NOT NULL,
  distance_m integer CHECK (distance_m > 0),
  path geography(LineString,4326),
  shared_seats smallint NOT NULL CHECK (shared_seats > 0),
  seat_price numeric(12,2) NOT NULL CHECK (seat_price > 0),
  negotiable boolean NOT NULL DEFAULT true,
  max_detour_km numeric(5,1) NOT NULL DEFAULT 0 CHECK (max_detour_km >= 0),
  luggage_per_passenger smallint CHECK (luggage_per_passenger >= 0),
  luggage_kg smallint CHECK (luggage_kg > 0),
  preferences jsonb NOT NULL DEFAULT '{}',
  status text NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','PUBLISHED','IN_PROGRESS','COMPLETED','CANCELLED')),
  started_at timestamptz, completed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, shared_seats),
  UNIQUE (plan_id, service_date),
  FOREIGN KEY (vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  FOREIGN KEY (driver_id, owner_id) REFERENCES drivers (id, owner_id),
  CHECK (origin_id <> destination_id AND arrives_at > departs_at),
  CHECK ((plan_id IS NULL) = (service_date IS NULL))
);
CREATE INDEX cs_trips_search_idx ON cs_trips (origin_id, destination_id, departs_at) WHERE status = 'PUBLISHED';
CREATE INDEX cs_trips_owner_idx ON cs_trips (owner_id, departs_at);
COMMENT ON TABLE cs_trips IS 'One dated journey of one private car. Locking this row serializes bookings of the trip.';
COMMENT ON COLUMN cs_trips.shared_seats IS 'Passenger seats that the car may share. The owner keeps some of them back by blocking them in cs_trip_seats, also while the trip is on sale.';
COMMENT ON COLUMN cs_trips.luggage_kg IS 'The most that one bag may weigh.';
COMMENT ON COLUMN cs_trips.seat_price IS 'What the owner asks for each seat. The owner decides it.';
COMMENT ON COLUMN cs_trips.return_of_id IS 'The outward trip, when this is the way back.';

CREATE TABLE cs_trip_stops (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL REFERENCES cs_trips,
  stop_no smallint NOT NULL,
  label text NOT NULL,
  location_id uuid REFERENCES locations,
  geo geography(Point,4326) NOT NULL,
  allows_pickup boolean NOT NULL, allows_dropoff boolean NOT NULL,
  planned_at timestamptz, arrived_at timestamptz,
  UNIQUE (trip_id, stop_no), UNIQUE (id, trip_id)
);
CREATE INDEX cs_trip_stops_geo_idx ON cs_trip_stops USING gist (geo);
COMMENT ON TABLE cs_trip_stops IS 'Pickup, drop-off and passing points in driving order. A point that allows neither is only on the way.';

CREATE TABLE cs_trip_seats (
  trip_id uuid NOT NULL,
  seat_no smallint NOT NULL,
  shared_seats smallint NOT NULL,
  label text NOT NULL,
  blocked boolean NOT NULL DEFAULT false,
  PRIMARY KEY (trip_id, seat_no),
  UNIQUE (trip_id, label),
  FOREIGN KEY (trip_id, shared_seats) REFERENCES cs_trips (id, shared_seats) ON UPDATE CASCADE,
  CHECK (seat_no BETWEEN 1 AND shared_seats)
);
COMMENT ON TABLE cs_trip_seats IS 'One row per seat with room for one booking, so a seat cannot be sold twice.';

CREATE FUNCTION cs_check_trip() RETURNS trigger LANGUAGE plpgsql AS $$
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
  IF OLD.status <> 'DRAFT' AND ((NEW.owner_id, NEW.vehicle_id, NEW.driver_id, NEW.origin_id, NEW.destination_id, NEW.shared_seats, NEW.distance_m)
     IS DISTINCT FROM (OLD.owner_id, OLD.vehicle_id, OLD.driver_id, OLD.origin_id, OLD.destination_id, OLD.shared_seats, OLD.distance_m) OR (OLD.status <> 'PUBLISHED' AND NEW.seat_price <> OLD.seat_price)) THEN
    RAISE EXCEPTION 'after publishing only the price can change, until the trip starts' USING ERRCODE = 'restrict_violation';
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
CREATE TRIGGER cs_trip_checked BEFORE INSERT OR UPDATE ON cs_trips FOR EACH ROW EXECUTE FUNCTION cs_check_trip();

CREATE FUNCTION cs_trip_occupies() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_occupancy('VEHICLE', NEW.vehicle_id, 'CAR_SHARING', NEW.id, NEW.status IN ('PUBLISHED','IN_PROGRESS'), tstzrange(NEW.departs_at, NEW.arrives_at));
  PERFORM set_occupancy('DRIVER', NEW.driver_id, 'CAR_SHARING', NEW.id, NEW.status IN ('PUBLISHED','IN_PROGRESS'), tstzrange(NEW.departs_at, NEW.arrives_at));
  RETURN NULL;
END $$;
CREATE TRIGGER cs_trip_busy AFTER INSERT OR UPDATE ON cs_trips FOR EACH ROW EXECUTE FUNCTION cs_trip_occupies();

-- Leave cannot be booked over a shared trip either.
CREATE FUNCTION cs_check_leave() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM 1 FROM drivers WHERE id = NEW.driver_id FOR NO KEY UPDATE;
  IF EXISTS (SELECT 1 FROM occupancies WHERE resource_type = 'DRIVER' AND resource_id = NEW.driver_id AND service = 'CAR_SHARING' AND period && NEW.period) THEN
    RAISE EXCEPTION 'driver already has a shared trip in this period' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_leave_free BEFORE INSERT OR UPDATE ON driver_unavailability FOR EACH ROW EXECUTE FUNCTION cs_check_leave();
