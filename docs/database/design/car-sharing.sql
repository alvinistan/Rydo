-- Car Sharing: target database design. Loaded after schema.sql, and executable for the same reason.
--
-- Private car owners offer the free seats of a journey they make anyway. Everything here is separate from
-- Seat Reservation and Full Van Hire. Part 1 lists the only changes to shared tables; all of them add
-- something and none changes how the van services work.

-- ===================================================================== 1. shared tables
ALTER TABLE business_rules DROP CONSTRAINT rule_value_valid;
ALTER TABLE business_rules ADD CONSTRAINT rule_value_valid CHECK (COALESCE(CASE rule_key
    WHEN 'COMMISSION' THEN (value->>'percent')::numeric BETWEEN 0 AND 100
    WHEN 'CANCELLATION' THEN (value->>'freeUntilHours')::numeric >= 0 AND (value->>'lateRefundPercent')::numeric BETWEEN 0 AND 100
    WHEN 'PAYOUT' THEN (value->>'frequency' = 'DAILY'
                     OR (value->>'frequency' IN ('WEEKLY','FORTNIGHTLY') AND (value->>'weekday')::int BETWEEN 1 AND 7)
                     OR (value->>'frequency' = 'MONTHLY' AND (value->>'dayOfMonth')::int BETWEEN 1 AND 28))
                    AND (value->>'minimumAmount')::numeric >= 0 AND (value->>'hoursAfterTrip')::numeric >= 0
                    AND jsonb_typeof(value->'automatic') = 'boolean'
    WHEN 'CASH_PAYMENT' THEN jsonb_typeof(value->'enabled') = 'boolean'
    WHEN 'TRANSFER_DEADLINE' THEN (value->>'hoursBeforeDeparture')::numeric >= 0
    WHEN 'TRANSFER_DIFFERENCE' THEN value->>'method' = 'EACH_TIME'
                                OR (value->>'method' = 'SHARE' AND (value->>'platformPercent')::numeric >= 0 AND (value->>'firstCompanyPercent')::numeric >= 0
                                    AND (value->>'platformPercent')::numeric + (value->>'firstCompanyPercent')::numeric = 100)
    WHEN 'TRANSFER_REFUSAL' THEN jsonb_typeof(value->'allowed') = 'boolean' AND jsonb_typeof(value->'offerOtherTrip') = 'boolean'
                             AND (value->>'refundPercent')::numeric BETWEEN 0 AND 100 AND (value->>'answerUntilHours')::numeric >= 0
                             AND value->>'withoutAnswer' IN ('ACCEPT','REFUND')
    WHEN 'CS_SEAT_PRICE' THEN COALESCE((value->>'minimum')::numeric, 1) > 0
                          AND COALESCE((value->>'maximum')::numeric, 'Infinity') >= COALESCE((value->>'minimum')::numeric, 1)
    WHEN 'CS_PASSENGER_FEE' THEN (value->>'amount')::numeric >= 0
    WHEN 'CS_NEGOTIATION' THEN jsonb_typeof(value->'enabled') = 'boolean' AND (value->>'lowestOfferPercent')::numeric BETWEEN 0 AND 100
                           AND (value->>'maxCounterOffers')::int >= 0 AND (value->>'answerHours')::numeric > 0
    WHEN 'CS_SEAT_HOLD' THEN (value->>'minutes')::numeric BETWEEN 1 AND 60
    WHEN 'CS_DETOUR' THEN (value->>'maxKm')::numeric >= 0
  END, false));

-- Owners set their own seat price, so its limits start empty. The other values are suggested start values.
INSERT INTO business_rules (rule_key, product_type, value, effective, reason) VALUES
  ('CS_SEAT_PRICE', 'CAR_SHARING', '{}', tstzrange(now(), NULL), 'Default: car owners decide'),
  ('CS_PASSENGER_FEE', 'CAR_SHARING', '{"amount": 0}', tstzrange(now(), NULL), 'Suggested: no fee'),
  ('CS_NEGOTIATION', 'CAR_SHARING', '{"enabled": true, "lowestOfferPercent": 70, "maxCounterOffers": 3, "answerHours": 12}', tstzrange(now(), NULL), 'Suggested'),
  ('CS_SEAT_HOLD', 'CAR_SHARING', '{"minutes": 8}', tstzrange(now(), NULL), 'Suggested'),
  ('CS_DETOUR', 'CAR_SHARING', '{"maxKm": 20}', tstzrange(now(), NULL), 'Suggested');

CREATE FUNCTION cs_rule(wanted_key text, for_owner uuid) RETURNS jsonb LANGUAGE plpgsql STABLE AS $$
DECLARE r business_rules := business_rule(wanted_key, for_owner, 'CAR_SHARING', now());
BEGIN
  IF r.id IS NULL THEN
    RAISE EXCEPTION 'the rule % is not set', wanted_key USING ERRCODE = 'check_violation';
  END IF;
  RETURN r.value;
END $$;

-- One calendar for every vehicle and driver, whichever service the trip belongs to. Filled by triggers only.
CREATE TABLE occupancies (
  resource_type text NOT NULL CHECK (resource_type IN ('VEHICLE','DRIVER')),
  resource_id uuid NOT NULL,
  service text NOT NULL CHECK (service IN ('VAN','CAR_SHARING')),
  trip_id uuid NOT NULL,
  period tstzrange NOT NULL CHECK (NOT isempty(period)),
  PRIMARY KEY (resource_type, trip_id),
  CONSTRAINT busy_in_one_service_at_a_time EXCLUDE USING gist (resource_type WITH =, resource_id WITH =, period WITH &&)
);
COMMENT ON TABLE occupancies IS 'When each vehicle and driver is busy, across van trips and shared car trips. Triggers on the trip tables keep it up to date; no service writes to it.';
COMMENT ON COLUMN occupancies.trip_id IS 'A row of trips or of cs_trips, depending on service.';

CREATE FUNCTION set_occupancy(kind text, resource uuid, svc text, trip uuid, busy boolean, during tstzrange) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF NOT busy THEN
    DELETE FROM occupancies WHERE resource_type = kind AND trip_id = trip AND resource_id = resource;
  ELSE
    INSERT INTO occupancies VALUES (kind, resource, svc, trip, during)
      ON CONFLICT (resource_type, trip_id) DO UPDATE SET resource_id = EXCLUDED.resource_id, period = EXCLUDED.period;
  END IF;
END $$;
CREATE FUNCTION van_trip_occupies() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_TABLE_NAME = 'trips' THEN
    PERFORM set_occupancy('VEHICLE', NEW.vehicle_id, 'VAN', NEW.id, NEW.status IN ('PUBLISHED','IN_PROGRESS'), NEW.occupied);
  ELSE
    PERFORM set_occupancy('DRIVER', NEW.driver_id, 'VAN', NEW.trip_id, NEW.status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP'), NEW.occupied);
  END IF;
  RETURN NULL;
END $$;
CREATE TRIGGER trip_occupies_vehicle AFTER INSERT OR UPDATE ON trips FOR EACH ROW EXECUTE FUNCTION van_trip_occupies();
CREATE TRIGGER assignment_occupies_driver AFTER INSERT OR UPDATE ON trip_assignments FOR EACH ROW EXECUTE FUNCTION van_trip_occupies();

-- ===================================================================== 2. approval and opening
CREATE TABLE cs_approvals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  kind text NOT NULL CHECK (kind IN ('LEGAL','INSURANCE')),
  approved_by text NOT NULL CHECK (length(trim(approved_by)) >= 3),
  document text NOT NULL CHECK (length(trim(document)) >= 10),
  valid_from date NOT NULL,
  valid_until date NOT NULL,
  recorded_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  ended_at timestamptz,
  ended_by uuid REFERENCES users,
  end_reason text CHECK (length(trim(end_reason)) >= 3),
  CHECK (valid_until >= valid_from),
  CHECK (num_nonnulls(ended_at, ended_by, end_reason) IN (0, 3)),
  CONSTRAINT one_approval_at_a_time EXCLUDE USING gist (kind WITH =, daterange(valid_from, valid_until, '[]') WITH &&)
    WHERE (ended_at IS NULL)
);
COMMENT ON TABLE cs_approvals IS 'Written confirmation that private car owners may take money from passengers: one from a lawyer or authority and one from an insurer. Without both, Car Sharing cannot open. Empty at the start.';
COMMENT ON COLUMN cs_approvals.approved_by IS 'The lawyer, authority or insurance company that confirmed it.';
COMMENT ON COLUMN cs_approvals.document IS 'Which signed document says so and where it is kept, for example the number and date of a letter.';
COMMENT ON COLUMN cs_approvals.valid_until IS 'The last day it counts, Asia/Colombo.';
COMMENT ON COLUMN cs_approvals.ended_at IS 'Withdrawn early by an admin. The row stays as history.';

CREATE FUNCTION cs_approvals_history() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.ended_at IS NULL
     AND to_jsonb(NEW) - '{ended_at,ended_by,end_reason}'::text[] = to_jsonb(OLD) - '{ended_at,ended_by,end_reason}'::text[] THEN
    RETURN NEW;
  END IF;
  RAISE EXCEPTION 'an approval can only be ended, once' USING ERRCODE = 'restrict_violation';
END $$;
CREATE TRIGGER only_ending BEFORE UPDATE OR DELETE ON cs_approvals FOR EACH ROW EXECUTE FUNCTION cs_approvals_history();
CREATE TRIGGER never_emptied BEFORE TRUNCATE ON cs_approvals EXECUTE FUNCTION forbid_change();

CREATE FUNCTION cs_approved(moment timestamptz) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT count(DISTINCT kind) = 2 FROM cs_approvals
  WHERE ended_at IS NULL
    AND (moment AT TIME ZONE 'Asia/Colombo')::date BETWEEN valid_from AND valid_until
    AND (now() AT TIME ZONE 'Asia/Colombo')::date BETWEEN valid_from AND valid_until
$$;

CREATE TABLE cs_openings (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  open boolean NOT NULL,
  changed_by uuid NOT NULL REFERENCES users,
  changed_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE cs_openings IS 'Each time an admin opened or closed Car Sharing. The newest row counts, and without a row it is closed. Append-only.';

CREATE FUNCTION cs_check_opening() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.open AND NOT cs_approved(now()) THEN
    RAISE EXCEPTION 'both approvals are needed before Car Sharing opens' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER needs_approval BEFORE INSERT ON cs_openings FOR EACH ROW EXECUTE FUNCTION cs_check_opening();
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON cs_openings FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON cs_openings EXECUTE FUNCTION forbid_change();

-- For a trip that departs at this moment.
CREATE FUNCTION cs_open(moment timestamptz) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT cs_approved(moment) AND COALESCE((SELECT open FROM cs_openings ORDER BY id DESC LIMIT 1), false)
$$;

-- ===================================================================== 3. car owners and cars
CREATE TABLE cs_owner_profiles (
  owner_id uuid PRIMARY KEY REFERENCES owners,
  status text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','MORE_INFO','VERIFIED','REJECTED','SUSPENDED')),
  reason text, decided_by uuid REFERENCES users, decided_at timestamptz,
  submitted_at timestamptz NOT NULL DEFAULT now(),
  CHECK (status = 'PENDING' OR (decided_by IS NOT NULL AND decided_at IS NOT NULL)),
  CHECK (status IN ('PENDING','VERIFIED') OR reason IS NOT NULL)
);
COMMENT ON TABLE cs_owner_profiles IS 'Permission of one owner to offer shared cars. Identity, licence, photo and bank account are checked once, in owners, drivers and owner_bank_accounts.';

CREATE TABLE cs_vehicle_approvals (
  vehicle_id uuid PRIMARY KEY,
  owner_id uuid NOT NULL,
  status text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','MORE_INFO','VERIFIED','REJECTED','SUSPENDED')),
  max_shared_seats smallint CHECK (max_shared_seats > 0),
  reason text, decided_by uuid REFERENCES users, decided_at timestamptz,
  submitted_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  CHECK (status = 'PENDING' OR (decided_by IS NOT NULL AND decided_at IS NOT NULL)),
  CHECK (status IN ('PENDING','VERIFIED') OR reason IS NOT NULL),
  CONSTRAINT shared_seats_decided CHECK (status <> 'VERIFIED' OR max_shared_seats IS NOT NULL)
);
COMMENT ON TABLE cs_vehicle_approvals IS 'Permission of one car for Car Sharing, on top of the normal vehicle check. The normal vehicle insurance is enough; no extra passenger cover is asked for.';

CREATE TABLE cs_check_history (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  owner_id uuid NOT NULL REFERENCES owners,
  vehicle_id uuid,
  from_status text, to_status text NOT NULL,
  reason text, decided_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (vehicle_id, owner_id) REFERENCES vehicles (id, owner_id)
);
CREATE INDEX cs_check_history_idx ON cs_check_history (owner_id, vehicle_id);
COMMENT ON TABLE cs_check_history IS 'Every step of the checks for Car Sharing. Without a vehicle, the row is about the owner. Append-only.';
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON cs_check_history FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON cs_check_history EXECUTE FUNCTION forbid_change();

CREATE TABLE cs_model_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users,
  model text NOT NULL CHECK (length(model) BETWEEN 2 AND 100),
  status text NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','ADDED','REFUSED')),
  decided_by uuid REFERENCES users, decided_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((status = 'OPEN') = (decided_by IS NULL) AND (decided_by IS NULL) = (decided_at IS NULL))
);
CREATE INDEX cs_model_requests_user_idx ON cs_model_requests (user_id);
COMMENT ON TABLE cs_model_requests IS 'Car models that an owner did not find in the list. An admin adds them to the vehicle catalogue, and then the owner can choose them.';

CREATE FUNCTION cs_check_owner_approval() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE o owners;
BEGIN
  IF NEW.status <> 'VERIFIED' THEN RETURN NEW; END IF;
  SELECT * INTO o FROM owners WHERE id = NEW.owner_id;
  IF NEW.decided_by = o.user_id THEN
    RAISE EXCEPTION 'owners cannot approve themselves' USING ERRCODE = 'check_violation';
  END IF;
  IF TG_TABLE_NAME = 'cs_owner_profiles' AND (o.verification_status <> 'VERIFIED'
     OR NOT EXISTS (SELECT 1 FROM drivers WHERE owner_id = o.id AND user_id = o.user_id AND verification_status = 'VERIFIED')
     OR NOT EXISTS (SELECT 1 FROM owner_bank_accounts WHERE owner_id = o.id AND status = 'VERIFIED')) THEN
    RAISE EXCEPTION 'identity, driving licence and bank account must be verified first' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_owner_approval BEFORE INSERT OR UPDATE ON cs_owner_profiles FOR EACH ROW EXECUTE FUNCTION cs_check_owner_approval();
CREATE TRIGGER cs_vehicle_approval BEFORE INSERT OR UPDATE ON cs_vehicle_approvals FOR EACH ROW EXECUTE FUNCTION cs_check_owner_approval();

-- ===================================================================== 4. trips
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
  -- The owner cancelled it although passengers had paid.
  let_down boolean NOT NULL DEFAULT false,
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
CREATE INDEX cs_trip_stops_pickup_idx ON cs_trip_stops (location_id, planned_at) WHERE allows_pickup;
COMMENT ON TABLE cs_trip_stops IS 'Pickup, drop-off and passing points in driving order. A point that allows neither is only on the way.';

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

-- ===================================================================== 5. safety between people
CREATE TABLE cs_blocks (
  blocker_id uuid NOT NULL REFERENCES users,
  blocked_id uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (blocker_id, blocked_id),
  CHECK (blocker_id <> blocked_id)
);
CREATE INDEX cs_blocks_blocked_idx ON cs_blocks (blocked_id);
COMMENT ON TABLE cs_blocks IS 'People who do not want to travel together. It works in both directions, and the other person is not told.';

CREATE FUNCTION cs_blocked(one uuid, other uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM cs_blocks WHERE (blocker_id, blocked_id) IN ((one, other), (other, one)))
$$;

CREATE FUNCTION cs_may_travel(trip cs_trips, person uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT NOT EXISTS (
    SELECT 1 FROM (SELECT user_id u FROM owners WHERE id = trip.owner_id UNION SELECT user_id FROM drivers WHERE id = trip.driver_id) host
    WHERE host.u = person OR cs_blocked(host.u, person))
$$;

-- ===================================================================== 6. price offers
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
CREATE INDEX cs_offers_passenger_idx ON cs_offers (passenger_id, created_at DESC);
CREATE INDEX cs_offers_trip_idx ON cs_offers (trip_id);
CREATE INDEX cs_offers_expiry_idx ON cs_offers (valid_until) WHERE status IN ('SENT','COUNTERED','ACCEPTED');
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

-- ===================================================================== 7. bookings and seats
CREATE TABLE cs_bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reference text NOT NULL UNIQUE,
  trip_id uuid NOT NULL REFERENCES cs_trips,
  passenger_id uuid NOT NULL REFERENCES users,
  offer_id uuid,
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
  FOREIGN KEY (offer_id, trip_id, passenger_id, seat_count) REFERENCES cs_offers (id, trip_id, passenger_id, seat_count),
  FOREIGN KEY (pickup_stop_id, trip_id) REFERENCES cs_trip_stops (id, trip_id),
  FOREIGN KEY (dropoff_stop_id, trip_id) REFERENCES cs_trip_stops (id, trip_id),
  CHECK (fare_amount = seat_price * seat_count)
);
CREATE INDEX cs_bookings_trip_idx ON cs_bookings (trip_id);
CREATE INDEX cs_bookings_passenger_idx ON cs_bookings (passenger_id, created_at DESC);
CREATE INDEX cs_bookings_expiry_idx ON cs_bookings (hold_expires_at) WHERE status = 'PENDING_PAYMENT';
CREATE UNIQUE INDEX one_booking_per_offer ON cs_bookings (offer_id) WHERE status IN ('PENDING_PAYMENT','CONFIRMED','COMPLETED','NO_SHOW');
COMMENT ON COLUMN cs_bookings.passenger_fee IS 'Service fee of the platform for this booking, on top of the fare. The owner and the commission are not affected.';
COMMENT ON TABLE cs_bookings IS 'Seats of one passenger account on one shared trip. While PENDING_PAYMENT it holds its seats until hold_expires_at.';

CREATE TABLE cs_trip_seats (
  trip_id uuid NOT NULL,
  seat_no smallint NOT NULL,
  shared_seats smallint NOT NULL,
  label text NOT NULL,
  blocked boolean NOT NULL DEFAULT false,
  booking_id uuid,
  PRIMARY KEY (trip_id, seat_no),
  UNIQUE (trip_id, label),
  FOREIGN KEY (trip_id, shared_seats) REFERENCES cs_trips (id, shared_seats) ON UPDATE CASCADE,
  FOREIGN KEY (booking_id, trip_id) REFERENCES cs_bookings (id, trip_id),
  CHECK (seat_no BETWEEN 1 AND shared_seats),
  CHECK (NOT (blocked AND booking_id IS NOT NULL))
);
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

CREATE FUNCTION cs_check_booking() RETURNS trigger LANGUAGE plpgsql AS $$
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
CREATE TRIGGER cs_booking_checked BEFORE INSERT OR UPDATE ON cs_bookings FOR EACH ROW EXECUTE FUNCTION cs_check_booking();
CREATE TRIGGER cs_trip_checked BEFORE INSERT OR UPDATE ON cs_trips FOR EACH ROW EXECUTE FUNCTION cs_check_trip();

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

-- ===================================================================== 8. money
-- The service fee of the passenger has its own account in the shared ledger.
ALTER TABLE ledger_entries DROP CONSTRAINT ledger_entries_account_check;
ALTER TABLE ledger_entries ADD CONSTRAINT ledger_entries_account_check CHECK (account IN ('PROVIDER_CLEARING','CUSTOMER_PREPAYMENT','OWNER_PAYABLE',
  'PLATFORM_COMMISSION','PLATFORM_DIFFERENCE','DIFFERENCE_HELD','GATEWAY_FEES','PASSENGER_REFUNDS','CASH_WITH_OWNER','OWNER_RECEIVABLE','BANK','SERVICE_FEES'));

CREATE TABLE cs_money_lines (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES cs_bookings,
  owner_id uuid NOT NULL REFERENCES owners,
  entry text NOT NULL CHECK (entry IN ('BOOKING','REFUND','COMPLAINT')),
  refund_id uuid UNIQUE REFERENCES refunds,
  customer_amount numeric(12,2) NOT NULL,
  fee_amount numeric(12,2) NOT NULL DEFAULT 0,
  commission_amount numeric(12,2) NOT NULL,
  owner_amount numeric(12,2) GENERATED ALWAYS AS (customer_amount - fee_amount - commission_amount) STORED,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (CASE entry
    WHEN 'BOOKING' THEN customer_amount > 0 AND commission_amount >= 0 AND fee_amount >= 0 AND refund_id IS NULL
    WHEN 'REFUND' THEN customer_amount < 0 AND commission_amount <= 0 AND fee_amount <= 0 AND refund_id IS NOT NULL
    ELSE customer_amount < 0 AND commission_amount = 0 AND fee_amount IN (0, customer_amount) AND refund_id IS NOT NULL END)
);
CREATE UNIQUE INDEX cs_one_commission_per_booking ON cs_money_lines (booking_id) WHERE entry = 'BOOKING';
CREATE INDEX cs_money_lines_owner_idx ON cs_money_lines (owner_id);
CREATE INDEX cs_money_lines_booking_idx ON cs_money_lines (booking_id);
COMMENT ON COLUMN cs_money_lines.fee_amount IS 'The part of customer_amount that is the service fee. It belongs to the platform. In a COMPLAINT line: everything when the platform pays, 0 when the owner does.';
COMMENT ON TABLE cs_money_lines IS 'What each booking brings to the owner and the platform. Kept apart from the commissions of the van services. Append-only.';

CREATE FUNCTION cs_check_money() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE k cs_bookings; percent numeric; fare numeric; fee numeric; commission numeric;
BEGIN
  SELECT * INTO k FROM cs_bookings WHERE id = NEW.booking_id;
  SELECT (value->>'percent')::numeric INTO percent FROM business_rules WHERE id = k.commission_rule_id;
  SELECT sum(customer_amount - fee_amount), sum(fee_amount), sum(commission_amount) INTO fare, fee, commission
    FROM cs_money_lines WHERE booking_id = k.id AND entry <> 'COMPLAINT';
  IF NEW.owner_id <> (SELECT owner_id FROM cs_trips WHERE id = k.trip_id) OR fare < 0 OR fee < 0 OR commission <> round(fare * percent / 100, 2)
     OR NOT EXISTS (SELECT 1 FROM cs_money_lines WHERE booking_id = k.id AND entry = 'BOOKING' AND fee_amount = k.passenger_fee AND customer_amount = k.fare_amount + k.passenger_fee)
     OR (NEW.entry <> 'BOOKING' AND NOT EXISTS (SELECT 1 FROM refunds r JOIN payments p ON p.id = r.payment_id
         WHERE r.id = NEW.refund_id AND p.cs_booking_id = k.id AND r.amount = -NEW.customer_amount AND (r.reason = 'COMPLAINT') = (NEW.entry = 'COMPLAINT'))) THEN
    RAISE EXCEPTION 'the money lines do not match the booking' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER cs_money_matches AFTER INSERT ON cs_money_lines DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION cs_check_money();

-- Car owners are paid like the companies: same statements and transfers, but with their own rule, run and list for the bank.
ALTER TABLE cs_money_lines ADD COLUMN settlement_id uuid REFERENCES settlements;
CREATE INDEX cs_money_lines_settlement_idx ON cs_money_lines (settlement_id);
CREATE INDEX cs_money_lines_open_idx ON cs_money_lines (owner_id) WHERE settlement_id IS NULL;
COMMENT ON COLUMN cs_money_lines.settlement_id IS 'The payout statement that holds this line. Everything else of a line never changes.';

ALTER TABLE payout_files ADD COLUMN service text NOT NULL DEFAULT 'VAN' CHECK (service IN ('VAN','CAR_SHARING'));
COMMENT ON COLUMN payout_files.service IS 'Transfers to companies and to car owners are never in the same list.';

CREATE FUNCTION cs_earning_state(of_booking uuid, hours_after_trip numeric, moment timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN b.status NOT IN ('COMPLETED','NO_SHOW','CANCELLED') OR (b.status <> 'CANCELLED' AND (t.completed_at IS NULL
      OR t.completed_at + make_interval(secs => hours_after_trip::float8 * 3600) > moment)) THEN 'TRIP_NOT_FINISHED'
    WHEN EXISTS (SELECT 1 FROM payments p WHERE p.cs_booking_id = b.id AND p.gateway_deposit_id IS NULL
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED'))
      OR NOT EXISTS (SELECT 1 FROM payments p WHERE p.cs_booking_id = b.id
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED')) THEN 'MONEY_ON_THE_WAY'
    ELSE 'READY' END
  FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id WHERE b.id = of_booking
$$;
COMMENT ON FUNCTION cs_earning_state IS 'READY when the shared trip is over and the money of the passenger is in the bank of the platform.';

CREATE FUNCTION cs_protect_money_line() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE p settlements; hours numeric;
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.settlement_id IS NOT NULL THEN
      RAISE EXCEPTION 'a line joins a statement later' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF TG_OP = 'DELETE' OR to_jsonb(NEW) - '{settlement_id,owner_amount}'::text[] <> to_jsonb(OLD) - '{settlement_id,owner_amount}'::text[] THEN
    RAISE EXCEPTION 'cs_money_lines is append-only' USING ERRCODE = 'restrict_violation';
  END IF;
  IF OLD.settlement_id IS NOT NULL THEN
    IF NEW.settlement_id IS NOT NULL OR (SELECT status FROM settlements WHERE id = OLD.settlement_id) <> 'DRAFT' THEN
      RAISE EXCEPTION 'this amount is already in a statement' USING ERRCODE = 'restrict_violation';
    END IF;
    RETURN NEW;
  END IF;
  SELECT * INTO p FROM settlements WHERE id = NEW.settlement_id FOR UPDATE;
  SELECT (value->>'hoursAfterTrip')::numeric INTO hours FROM business_rules WHERE id = p.payout_rule_id;
  IF p.status <> 'DRAFT' OR p.owner_id <> NEW.owner_id OR p.service <> 'CAR_SHARING' THEN
    RAISE EXCEPTION 'only an open statement of the same owner can take this amount' USING ERRCODE = 'check_violation';
  END IF;
  CASE cs_earning_state(NEW.booking_id, hours, now())
    WHEN 'TRIP_NOT_FINISHED' THEN RAISE EXCEPTION 'the trip is not finished' USING ERRCODE = 'check_violation';
    WHEN 'MONEY_ON_THE_WAY' THEN RAISE EXCEPTION 'the money of the passenger has not arrived' USING ERRCODE = 'check_violation';
    ELSE NULL;
  END CASE;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_money_line_protected BEFORE INSERT OR UPDATE OR DELETE ON cs_money_lines
  FOR EACH ROW EXECUTE FUNCTION cs_protect_money_line();

-- As for the vans, with the lines of both services. A line joins only a statement of its own service.
CREATE OR REPLACE FUNCTION protect_settlement() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE sums record; before settlements;
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'statements are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'DRAFT' THEN
      RAISE EXCEPTION 'a statement starts as a draft' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF OLD.status <> 'DRAFT' AND to_jsonb(NEW) - '{status,paid_at,net_amount}'::text[] <> to_jsonb(OLD) - '{status,paid_at,net_amount}'::text[] THEN
    RAISE EXCEPTION 'the statement is closed' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status = OLD.status THEN RETURN NEW; END IF;
  IF (OLD.status, NEW.status) NOT IN (('DRAFT','APPROVED'),('DRAFT','CARRIED'),('DRAFT','CANCELLED'),('APPROVED','PAID'),('PAID','APPROVED')) THEN
    RAISE EXCEPTION 'a statement cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status = 'CANCELLED' AND (EXISTS (SELECT 1 FROM commissions WHERE settlement_id = NEW.id) OR EXISTS (SELECT 1 FROM cs_money_lines WHERE settlement_id = NEW.id)) THEN
    RAISE EXCEPTION 'release the lines of the statement first' USING ERRCODE = 'check_violation';
  END IF;
  IF OLD.status = 'DRAFT' AND NEW.status <> 'CANCELLED' THEN
    SELECT COALESCE(sum(c.customer_amount), 0) customers, COALESCE(sum(c.transferred_amount), 0) transferred,
           COALESCE(sum(c.commission_amount), 0) commission,
           COALESCE(sum(c.cash_amount), 0) cash
      INTO sums FROM (SELECT customer_amount, transferred_amount, commission_amount, cash_amount FROM commissions WHERE settlement_id = NEW.id
        UNION ALL SELECT customer_amount - fee_amount, 0, commission_amount, 0 FROM cs_money_lines WHERE settlement_id = NEW.id) c;
    IF (sums.customers, sums.transferred, sums.commission, sums.cash)
       <> (NEW.customer_amount, NEW.transferred_amount, NEW.commission_amount, NEW.cash_amount) THEN
      RAISE EXCEPTION 'the totals differ from the lines' USING ERRCODE = 'check_violation';
    END IF;
    SELECT * INTO before FROM settlements WHERE id = NEW.carried_from_id;
    IF NEW.carried_from_id IS NOT NULL AND (before.owner_id <> NEW.owner_id OR before.service <> NEW.service OR before.status <> 'CARRIED'
       OR before.net_amount <> NEW.carried_amount) THEN
      RAISE EXCEPTION 'the amount brought forward is wrong' USING ERRCODE = 'check_violation';
    END IF;
    IF EXISTS (SELECT 1 FROM settlements o WHERE o.owner_id = NEW.owner_id AND o.service = NEW.service AND o.id <> NEW.id AND o.status = 'CARRIED' AND o.net_amount <> 0
               AND o.id IS DISTINCT FROM NEW.carried_from_id AND NOT EXISTS (SELECT 1 FROM settlements n WHERE n.carried_from_id = o.id)) THEN
      RAISE EXCEPTION 'an earlier balance is missing' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  IF NEW.status = 'PAID' AND NOT EXISTS (SELECT 1 FROM payouts WHERE settlement_id = NEW.id AND status = 'PAID') THEN
    RAISE EXCEPTION 'no bank transfer has been paid' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION protect_payout() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE p settlements;
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'payouts are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'INSERT' THEN
    SELECT * INTO p FROM settlements WHERE id = NEW.settlement_id FOR UPDATE;
    IF NEW.status <> 'CREATED' OR p.status <> 'APPROVED' OR p.net_amount <> NEW.amount THEN
      RAISE EXCEPTION 'a payout pays one approved statement in full' USING ERRCODE = 'check_violation';
    END IF;
    IF (SELECT status FROM owner_bank_accounts WHERE id = NEW.bank_account_id FOR SHARE) <> 'VERIFIED' THEN
      RAISE EXCEPTION 'the bank account is not verified' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF (NEW.settlement_id, NEW.owner_id, NEW.bank_account_id, NEW.amount, NEW.reference)
     IS DISTINCT FROM (OLD.settlement_id, OLD.owner_id, OLD.bank_account_id, OLD.amount, OLD.reference) OR OLD.status = 'RETURNED'
     OR (OLD.file_id IS NOT NULL AND NEW.file_id IS DISTINCT FROM OLD.file_id) THEN
    RAISE EXCEPTION 'a payout cannot be changed' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.file_id IS DISTINCT FROM OLD.file_id
     AND (SELECT service FROM payout_files WHERE id = NEW.file_id) <> (SELECT service FROM settlements WHERE id = NEW.settlement_id) THEN
    RAISE EXCEPTION 'a list for the bank holds one service' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.status <> OLD.status AND (OLD.status, NEW.status) NOT IN (('CREATED','SENT'),('CREATED','RETURNED'),('SENT','PAID'),('SENT','RETURNED'),('PAID','RETURNED')) THEN
    RAISE EXCEPTION 'a payout cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;

-- ===================================================================== 9. tracking and safety
CREATE TABLE cs_locations (
  trip_id uuid NOT NULL REFERENCES cs_trips,
  recorded_at timestamptz NOT NULL,
  geo geography(Point,4326) NOT NULL,
  accuracy_m real CHECK (accuracy_m >= 0),
  PRIMARY KEY (trip_id, recorded_at)
);
CREATE INDEX cs_locations_age_idx ON cs_locations USING brin (recorded_at);
COMMENT ON TABLE cs_locations IS 'GPS points of shared trips on the road only. Deleted when they are older than the server setting TRACKING_KEEP_DAYS.';

CREATE FUNCTION cs_check_tracking() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM cs_trips WHERE id = NEW.trip_id AND status = 'IN_PROGRESS' AND NEW.recorded_at BETWEEN started_at AND clock_timestamp()
  ) THEN
    RAISE EXCEPTION 'location sharing is allowed only during an active trip' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_tracking_allowed BEFORE INSERT OR UPDATE ON cs_locations FOR EACH ROW EXECUTE FUNCTION cs_check_tracking();

CREATE TABLE cs_share_links (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES cs_bookings,
  token_hash text NOT NULL UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now(),
  revoked_at timestamptz
);
CREATE UNIQUE INDEX cs_share_links_one_open ON cs_share_links (booking_id) WHERE revoked_at IS NULL;
COMMENT ON TABLE cs_share_links IS 'A link with which family and friends see the car of one booking, without a login. It ends with the trip, or when the passenger stops it.';
COMMENT ON COLUMN cs_share_links.token_hash IS 'Only a fingerprint, so that a copy of the database opens no link.';

CREATE TABLE cs_emergency_contacts (
  user_id uuid PRIMARY KEY REFERENCES users,
  full_name text,
  phone text NOT NULL CHECK (phone ~ '^\+[1-9][0-9]{7,14}$'),
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE cs_emergency_contacts IS 'Whom to inform in an emergency. Never shown to other travellers.';

-- Reports about people in shared cars and emergencies there use the same list of the team as the vans.
ALTER TABLE support_tickets
  ADD COLUMN cs_booking_id uuid REFERENCES cs_bookings,
  ADD COLUMN cs_trip_id uuid REFERENCES cs_trips,
  -- The person that a report is about. Only the team sees who wrote it.
  ADD COLUMN about_user_id uuid REFERENCES users,
  DROP CONSTRAINT support_tickets_side_check,
  DROP CONSTRAINT support_tickets_topic_check,
  DROP CONSTRAINT support_tickets_check1,
  DROP CONSTRAINT support_tickets_check3,
  ADD CONSTRAINT support_tickets_side_check CHECK (side IN ('PASSENGER','DRIVER','CAR_OWNER')),
  ADD CONSTRAINT support_tickets_topic_check CHECK (topic IN ('EMERGENCY','BOOKING','PAYMENT','DRIVER_OR_VAN','LOST_ITEM','OTHER','BREAKDOWN','LATE','ROAD_CLOSED',
    'CANNOT_DRIVE','UNSAFE_DRIVING','RUDE','DIFFERENT_CAR','MORE_MONEY')),
  ADD CONSTRAINT support_tickets_driver_check CHECK (side <> 'DRIVER' OR (trip_id IS NOT NULL AND booking_id IS NULL)),
  ADD CONSTRAINT support_tickets_car_owner_check CHECK (side <> 'CAR_OWNER' OR cs_trip_id IS NOT NULL),
  ADD CONSTRAINT support_tickets_one_service CHECK (cs_trip_id IS NULL OR (trip_id IS NULL AND side <> 'DRIVER')),
  ADD CONSTRAINT support_tickets_shared_check CHECK (cs_booking_id IS NULL OR cs_trip_id IS NOT NULL),
  ADD CONSTRAINT support_tickets_about_check CHECK (about_user_id IS NULL OR (cs_booking_id IS NOT NULL AND about_user_id <> opened_by)),
  ADD CONSTRAINT support_tickets_report_check CHECK (topic NOT IN ('UNSAFE_DRIVING','RUDE','DIFFERENT_CAR','MORE_MONEY') OR about_user_id IS NOT NULL),
  ADD CONSTRAINT support_tickets_refund_check CHECK ((refund_id IS NULL) = (refund_payer IS NULL)
    AND (refund_id IS NULL OR (status = 'CLOSED' AND (booking_id IS NOT NULL OR (cs_booking_id IS NOT NULL AND side = 'PASSENGER')))));
COMMENT ON COLUMN support_tickets.refund_payer IS 'COMPANY: the company of the van, or the owner of the shared car.';
CREATE INDEX support_tickets_about_idx ON support_tickets (about_user_id) WHERE about_user_id IS NOT NULL;
CREATE INDEX support_tickets_shared_trip_idx ON support_tickets (cs_trip_id) WHERE cs_trip_id IS NOT NULL;

-- After a shared trip the passenger rates the owner and the owner rates the passenger.
CREATE TABLE cs_reviews (
  id uuid NOT NULL UNIQUE DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES cs_bookings,
  about text NOT NULL CHECK (about IN ('OWNER','PASSENGER')),
  author_id uuid NOT NULL REFERENCES users,
  rating smallint NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment text CHECK (length(comment) BETWEEN 1 AND 1000),
  -- Why the team took it off the pages. The words stay for the team.
  hidden_reason text CHECK (length(hidden_reason) BETWEEN 1 AND 500),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (booking_id, about)
);
CREATE INDEX cs_reviews_newest_idx ON cs_reviews (created_at DESC);
COMMENT ON TABLE cs_reviews IS 'After a finished trip the passenger rates the owner and the owner rates the passenger, once each. What was written never changes.';

-- One time for both: until then people can write, and from then on everybody sees what was written. So nobody can answer a bad review with another one.
CREATE FUNCTION cs_review_time() RETURNS interval LANGUAGE sql IMMUTABLE AS $$ SELECT interval '7 days' $$;

CREATE FUNCTION cs_check_review() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF (NEW.id, NEW.booking_id, NEW.about, NEW.author_id, NEW.rating, NEW.created_at) IS DISTINCT FROM (OLD.id, OLD.booking_id, OLD.about, OLD.author_id, OLD.rating, OLD.created_at)
       OR NEW.comment IS DISTINCT FROM OLD.comment THEN
      RAISE EXCEPTION 'a review never changes' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id JOIN owners o ON o.id = t.owner_id
      WHERE b.id = NEW.booking_id AND b.status = 'COMPLETED' AND t.completed_at + cs_review_time() > now()
        AND NEW.author_id = CASE NEW.about WHEN 'OWNER' THEN b.passenger_id ELSE o.user_id END) THEN
    RAISE EXCEPTION 'only people who travelled together can rate each other, for a limited time' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_review_allowed BEFORE INSERT OR UPDATE ON cs_reviews FOR EACH ROW EXECUTE FUNCTION cs_check_review();

CREATE VIEW cs_known_reviews AS
SELECT r.id, r.booking_id, r.about, r.author_id, CASE r.about WHEN 'OWNER' THEN o.user_id ELSE b.passenger_id END AS subject_id, r.rating, r.comment, r.created_at
FROM cs_reviews r JOIN cs_bookings b ON b.id = r.booking_id JOIN cs_trips t ON t.id = b.trip_id JOIN owners o ON o.id = t.owner_id
WHERE r.hidden_reason IS NULL
  AND (t.completed_at + cs_review_time() <= now() OR EXISTS (SELECT 1 FROM cs_reviews other WHERE other.booking_id = r.booking_id AND other.about <> r.about));
COMMENT ON VIEW cs_known_reviews IS 'What people can see: after both have written, or when the time for writing is over. Never what the team has hidden.';

CREATE TABLE cs_status_history (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  entity_type text NOT NULL CHECK (entity_type IN ('OWNER','VEHICLE','TRIP','BOOKING','REPORT','SOS')),
  entity_id uuid NOT NULL,
  from_status text, to_status text NOT NULL,
  actor_id uuid REFERENCES users, reason text,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX cs_status_history_entity_idx ON cs_status_history (entity_type, entity_id, id);
COMMENT ON TABLE cs_status_history IS 'Append-only state changes of Car Sharing records, with who and why.';

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['cs_offer_steps','cs_status_history'] LOOP
    EXECUTE format('CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON %I FOR EACH ROW EXECUTE FUNCTION forbid_change()', t);
    EXECUTE format('CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON %I EXECUTE FUNCTION forbid_change()', t);
  END LOOP;
END $$;
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON cs_money_lines EXECUTE FUNCTION forbid_change();

-- "Contact the owner": the two people of a paid booking write to each other until the trip is over.
CREATE TABLE cs_place_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL REFERENCES cs_trips ON DELETE CASCADE,
  passenger_id uuid NOT NULL REFERENCES users,
  location_id uuid NOT NULL REFERENCES locations,
  pickup boolean NOT NULL,
  extra_m integer NOT NULL CHECK (extra_m >= 0),
  extra_minutes integer NOT NULL CHECK (extra_minutes >= 0),
  status text NOT NULL DEFAULT 'SENT' CHECK (status IN ('SENT','ACCEPTED','REFUSED')),
  created_at timestamptz NOT NULL DEFAULT now(),
  answered_at timestamptz,
  CHECK ((status = 'SENT') = (answered_at IS NULL)),
  UNIQUE (trip_id, passenger_id, location_id, pickup)
);
CREATE INDEX cs_place_requests_passenger_idx ON cs_place_requests (passenger_id);
CREATE INDEX cs_place_requests_location_idx ON cs_place_requests (location_id);
COMMENT ON TABLE cs_place_requests IS 'Another pickup or drop-off place that a passenger asked for. When the owner agrees, it becomes a stop of the trip.';
COMMENT ON COLUMN cs_place_requests.extra_m IS 'How much longer the way gets, by estimate.';

CREATE FUNCTION cs_check_place_request() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE t cs_trips;
BEGIN
  IF TG_OP = 'UPDATE' AND (OLD.status <> 'SENT' OR NEW.status = 'SENT' OR (NEW.trip_id, NEW.passenger_id, NEW.location_id, NEW.pickup, NEW.extra_m, NEW.extra_minutes)
     IS DISTINCT FROM (OLD.trip_id, OLD.passenger_id, OLD.location_id, OLD.pickup, OLD.extra_m, OLD.extra_minutes)) THEN
    RAISE EXCEPTION 'a request for a place is answered once and does not change' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'INSERT' AND NEW.status <> 'SENT' THEN
    RAISE EXCEPTION 'a request for a place starts without an answer' USING ERRCODE = 'check_violation';
  END IF;
  -- The lock lets one answer after the other count the detours.
  SELECT * INTO t FROM cs_trips WHERE id = NEW.trip_id FOR UPDATE;
  IF NEW.status <> 'REFUSED' AND (t.status <> 'PUBLISHED' OR t.departs_at <= now()) THEN
    RAISE EXCEPTION 'places can be asked for only while the trip is on sale' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.status <> 'REFUSED' AND NEW.extra_m + (SELECT coalesce(sum(extra_m), 0) FROM cs_place_requests WHERE trip_id = t.id AND status = 'ACCEPTED') > t.max_detour_km * 1000 THEN
    RAISE EXCEPTION 'the detours are longer than the owner allows' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_place_request_checked BEFORE INSERT OR UPDATE ON cs_place_requests FOR EACH ROW EXECUTE FUNCTION cs_check_place_request();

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

-- Trips that the team has taken off sale or cancelled, with the reason that the owner reads.
CREATE TABLE cs_withdrawn_trips (
  trip_id uuid PRIMARY KEY REFERENCES cs_trips ON DELETE CASCADE,
  reason text NOT NULL CHECK (length(reason) BETWEEN 1 AND 200),
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE cs_withdrawn_trips IS 'The team has stopped new bookings and price offers for these trips. Passengers who have booked keep their seats, unless the trip is cancelled too.';

-- After reports the team warns people, and stops passengers from booking.
CREATE TABLE cs_warnings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users,
  -- Whether the person was warned as the owner of a car or as a passenger.
  as_owner boolean NOT NULL,
  body text NOT NULL CHECK (length(body) BETWEEN 1 AND 500),
  warned_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (user_id <> warned_by)
);
CREATE INDEX cs_warnings_user_idx ON cs_warnings (user_id, created_at DESC);
COMMENT ON TABLE cs_warnings IS 'What the team wrote to somebody after reports. Append-only.';
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON cs_warnings FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON cs_warnings EXECUTE FUNCTION forbid_change();

CREATE TABLE cs_barred_passengers (
  user_id uuid PRIMARY KEY REFERENCES users,
  reason text NOT NULL CHECK (length(reason) BETWEEN 1 AND 500),
  barred_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (user_id <> barred_by)
);
COMMENT ON TABLE cs_barred_passengers IS 'People who cannot ask for seats in shared cars. Seats that are paid stay paid. Owners are suspended in their registration instead. The audit log keeps what was before.';

CREATE OR REPLACE FUNCTION cs_may_travel(trip cs_trips, person uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT NOT EXISTS (SELECT 1 FROM cs_withdrawn_trips w WHERE w.trip_id = trip.id) AND NOT EXISTS (SELECT 1 FROM cs_barred_passengers p WHERE p.user_id = person)
    AND NOT EXISTS (
    SELECT 1 FROM (SELECT user_id u FROM owners WHERE id = trip.owner_id UNION SELECT user_id FROM drivers WHERE id = trip.driver_id) host
    WHERE host.u = person OR cs_blocked(host.u, person))
$$;
COMMENT ON FUNCTION cs_may_travel IS 'Whether this person may ask for seats: the team has stopped neither the trip nor the person, and the person is not its owner or driver and not blocked by them or blocking them.';
