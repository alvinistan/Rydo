-- Trips of vans, their stops, drivers and seats, daily services, and the tables of bookings that seats point to.
-- The rules that must hold whatever the code does are at the end: capacity, overlaps, booking mode and frozen prices.
-- Tables follow docs/database/design/schema.sql, the calendar docs/database/design/car-sharing.sql.

CREATE TABLE scheduled_services (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  route_id uuid NOT NULL REFERENCES routes,
  default_vehicle_id uuid NOT NULL,
  default_driver_id uuid,
  departure_local_time time NOT NULL,
  weekdays smallint[] NOT NULL CHECK (weekdays <@ ARRAY[1,2,3,4,5,6,7]::smallint[] AND cardinality(weekdays) > 0),
  starts_on date NOT NULL, ends_on date,
  duration_minutes int NOT NULL CHECK (duration_minutes BETWEEN 1 AND 2160),
  seat_price numeric(12,2) NOT NULL CHECK (seat_price > 0),
  accepts_transfers boolean NOT NULL DEFAULT true,
  status text NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','ACTIVE','PAUSED','ENDED')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (default_vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  FOREIGN KEY (default_driver_id, owner_id) REFERENCES drivers (id, owner_id),
  CHECK (ends_on IS NULL OR ends_on >= starts_on)
);
CREATE INDEX scheduled_services_owner_idx ON scheduled_services (owner_id);
COMMENT ON TABLE scheduled_services IS 'Recurring service definition. It holds no inventory; each generated trip has its own.';
COMMENT ON COLUMN scheduled_services.departure_local_time IS 'Asia/Colombo wall-clock time.';
COMMENT ON COLUMN scheduled_services.weekdays IS 'ISO weekdays, 1 = Monday. Daily is all seven.';
CREATE TABLE scheduled_service_stops (
  service_id uuid NOT NULL REFERENCES scheduled_services,
  stop_no smallint NOT NULL,
  location_id uuid NOT NULL REFERENCES locations,
  allows_pickup boolean NOT NULL, allows_dropoff boolean NOT NULL,
  after_minutes int NOT NULL CHECK (after_minutes >= 0),
  PRIMARY KEY (service_id, stop_no),
  CHECK (allows_pickup OR allows_dropoff)
);
COMMENT ON TABLE scheduled_service_stops IS 'Stops of a recurring service, in minutes after departure. Without rows people get on at the start and off at the end.';

CREATE TABLE trips (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reference text NOT NULL UNIQUE,
  owner_id uuid NOT NULL,
  vehicle_id uuid NOT NULL,
  route_id uuid REFERENCES routes,
  origin_id uuid NOT NULL REFERENCES locations,
  destination_id uuid NOT NULL REFERENCES locations,
  product_type text NOT NULL CHECK (product_type IN ('RETURN_TRIP','SCHEDULED','PRIVATE_HIRE')),
  scheduled_service_id uuid REFERENCES scheduled_services,
  service_date date,
  departs_at timestamptz NOT NULL,
  arrives_at timestamptz NOT NULL,
  turnaround interval NOT NULL DEFAULT interval '30 minutes' CHECK (turnaround >= interval '0'),
  occupied tstzrange NOT NULL,
  declared_mode text NOT NULL CHECK (declared_mode IN ('SEAT_ONLY','PRIVATE_ONLY','FLEXIBLE')),
  locked_mode text CHECK (locked_mode IN ('SEAT_ONLY','PRIVATE_ONLY')),
  passenger_seats smallint NOT NULL CHECK (passenger_seats > 0),
  layout_id uuid REFERENCES vehicle_seat_layouts,
  seat_price numeric(12,2) CHECK (seat_price > 0),
  whole_vehicle_price numeric(12,2) CHECK (whole_vehicle_price > 0),
  luggage_note text, description text,
  status text NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','PUBLISHED','PAUSED','WITHDRAWN','IN_PROGRESS','COMPLETED','CANCELLED')),
  paused_for_trip_id uuid REFERENCES trips,
  accepts_transfers boolean NOT NULL DEFAULT true,
  actual_started_at timestamptz, actual_completed_at timestamptz,
  created_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  UNIQUE (id, owner_id), UNIQUE (id, occupied), UNIQUE (id, passenger_seats),
  UNIQUE (scheduled_service_id, service_date),
  CHECK (origin_id <> destination_id),
  CHECK (arrives_at > departs_at),
  CHECK (lower(occupied) <= departs_at AND upper(occupied) >= arrives_at),
  CHECK (declared_mode = 'FLEXIBLE' OR locked_mode IS NULL OR locked_mode = declared_mode),
  CHECK (declared_mode = 'PRIVATE_ONLY' OR seat_price IS NOT NULL),
  CHECK (declared_mode = 'SEAT_ONLY' OR whole_vehicle_price IS NOT NULL),
  CHECK ((product_type = 'SCHEDULED') = (scheduled_service_id IS NOT NULL)),
  CHECK (scheduled_service_id IS NULL OR service_date IS NOT NULL),
  CHECK (status <> 'PAUSED' OR paused_for_trip_id IS NOT NULL),
  CONSTRAINT vehicle_not_double_scheduled EXCLUDE USING gist (vehicle_id WITH =, occupied WITH &&) WHERE (status IN ('PUBLISHED','IN_PROGRESS'))
);
CREATE UNIQUE INDEX vehicle_one_trip_in_progress ON trips (vehicle_id) WHERE status = 'IN_PROGRESS';
CREATE INDEX trips_search_idx ON trips (origin_id, destination_id, departs_at) WHERE status = 'PUBLISHED';
CREATE INDEX trips_owner_idx ON trips (owner_id, departs_at);
COMMENT ON TABLE trips IS 'One dated journey of one vehicle, for all three products. The row is also the lock that serializes booking-mode decisions.';
COMMENT ON COLUMN trips.occupied IS 'Period the vehicle and driver are reserved: departure to arrival plus turnaround. Widened when a trip runs late.';
COMMENT ON COLUMN trips.declared_mode IS 'What the owner offered.';
COMMENT ON COLUMN trips.locked_mode IS 'Set by the first confirmed booking and kept after cancellation. Clearing it needs a trip_mode_overrides row.';
COMMENT ON COLUMN trips.status IS 'PAUSED: not on sale while a customer pays for a full van hire of the same van. WITHDRAWN: that hire was confirmed.';
COMMENT ON COLUMN trips.accepts_transfers IS 'Whether customers of other companies may be moved to this trip.';
COMMENT ON COLUMN trips.passenger_seats IS 'Seats on sale, copied from the verified capacity or lower.';

CREATE TABLE trip_mode_overrides (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL REFERENCES trips,
  previous_mode text NOT NULL,
  reason text NOT NULL CHECK (length(trim(reason)) >= 10),
  authorized_by uuid NOT NULL REFERENCES users,
  transaction_id xid8 NOT NULL DEFAULT pg_current_xact_id(),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX trip_mode_overrides_trip_idx ON trip_mode_overrides (trip_id);
COMMENT ON TABLE trip_mode_overrides IS 'Authorization for the rare case of reopening a locked mode. It must be written in the same transaction as the change.';

CREATE TABLE trip_stops (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL REFERENCES trips,
  stop_no smallint NOT NULL,
  location_id uuid NOT NULL REFERENCES locations,
  allows_pickup boolean NOT NULL, allows_dropoff boolean NOT NULL,
  planned_at timestamptz, arrived_at timestamptz,
  UNIQUE (trip_id, stop_no), UNIQUE (id, trip_id),
  CHECK (allows_pickup OR allows_dropoff)
);
COMMENT ON TABLE trip_stops IS 'Pickup and drop-off points of one trip, copied from the route so later route edits do not move sold stops.';

CREATE TABLE trip_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL,
  owner_id uuid NOT NULL,
  driver_id uuid NOT NULL,
  occupied tstzrange NOT NULL,
  status text NOT NULL DEFAULT 'ASSIGNED'
    CHECK (status IN ('ASSIGNED','ACKNOWLEDGED','PAUSED','ON_TRIP','COMPLETED','REPLACED','RELEASED')),
  assigned_by uuid NOT NULL REFERENCES users,
  assigned_at timestamptz NOT NULL DEFAULT now(),
  acknowledged_at timestamptz, ended_at timestamptz,
  FOREIGN KEY (trip_id, owner_id) REFERENCES trips (id, owner_id),
  FOREIGN KEY (trip_id, occupied) REFERENCES trips (id, occupied) ON UPDATE CASCADE,
  FOREIGN KEY (driver_id, owner_id) REFERENCES drivers (id, owner_id),
  CONSTRAINT driver_not_double_assigned EXCLUDE USING gist (driver_id WITH =, occupied WITH &&) WHERE (status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP'))
);
CREATE UNIQUE INDEX trip_one_active_driver ON trip_assignments (trip_id) WHERE status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP');
CREATE UNIQUE INDEX driver_one_trip_in_progress ON trip_assignments (driver_id) WHERE status = 'ON_TRIP';
COMMENT ON TABLE trip_assignments IS 'The actual driver of each trip. The vehicle is on the trip row.';
COMMENT ON COLUMN trip_assignments.occupied IS 'Follows trips.occupied through the cascading foreign key, so rescheduling a trip re-checks the driver for overlaps.';
COMMENT ON COLUMN trip_assignments.owner_id IS 'Forces trip, vehicle and driver to belong to one company.';

CREATE TABLE driver_assignment_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid REFERENCES trips,
  vehicle_id uuid REFERENCES vehicles,
  action text NOT NULL CHECK (action IN ('ASSIGN','REPLACE','RELEASE','SET_PRIMARY','ADD_BACKUP','REMOVE')),
  previous_driver_id uuid REFERENCES drivers,
  new_driver_id uuid REFERENCES drivers,
  reason text,
  performed_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (trip_id IS NOT NULL OR vehicle_id IS NOT NULL),
  CHECK (action <> 'REPLACE' OR (previous_driver_id IS NOT NULL AND new_driver_id IS NOT NULL AND reason IS NOT NULL))
);
CREATE INDEX driver_assignment_history_trip_idx ON driver_assignment_history (trip_id);
CREATE INDEX driver_assignment_history_vehicle_idx ON driver_assignment_history (vehicle_id);
COMMENT ON TABLE driver_assignment_history IS 'Append-only record of vehicle-level and trip-level driver changes.';

CREATE TABLE bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reference text NOT NULL UNIQUE,
  trip_id uuid NOT NULL REFERENCES trips,
  original_trip_id uuid NOT NULL REFERENCES trips,
  passenger_id uuid NOT NULL REFERENCES users,
  booking_type text NOT NULL CHECK (booking_type IN ('SEAT','WHOLE_VEHICLE')),
  payment_method text NOT NULL CHECK (payment_method IN ('ONLINE','CASH')),
  pickup_stop_id uuid, dropoff_stop_id uuid,
  fare_amount numeric(12,2) NOT NULL CHECK (fare_amount > 0),
  fare_breakdown jsonb NOT NULL,
  commission_rule_id uuid NOT NULL REFERENCES business_rules,
  cancellation_rule_id uuid NOT NULL REFERENCES business_rules,
  transfer_notice_version text,
  status text NOT NULL DEFAULT 'PENDING_PAYMENT'
    CHECK (status IN ('PENDING_PAYMENT','CONFIRMED','COMPLETED','CANCELLED','EXPIRED','NO_SHOW')),
  confirmed_at timestamptz, cancelled_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, trip_id),
  CONSTRAINT transfer_notice_accepted CHECK (booking_type <> 'SEAT' OR status IN ('PENDING_PAYMENT','CANCELLED','EXPIRED') OR transfer_notice_version IS NOT NULL),
  FOREIGN KEY (pickup_stop_id, trip_id) REFERENCES trip_stops (id, trip_id),
  FOREIGN KEY (dropoff_stop_id, trip_id) REFERENCES trip_stops (id, trip_id)
);
CREATE INDEX bookings_trip_idx ON bookings (trip_id);
CREATE INDEX bookings_passenger_idx ON bookings (passenger_id, created_at DESC);
CREATE UNIQUE INDEX one_whole_vehicle_booking ON bookings (trip_id) WHERE booking_type = 'WHOLE_VEHICLE' AND status IN ('CONFIRMED','COMPLETED');
COMMENT ON TABLE bookings IS 'Seat and whole-vehicle bookings. Fare is calculated by the server and frozen when the booking is created.';
COMMENT ON COLUMN bookings.trip_id IS 'The trip the customer will travel on. A transfer changes it.';
COMMENT ON COLUMN bookings.transfer_notice_version IS 'Which wording of "your booking may be transferred" the customer accepted, before paying. A seat cannot be confirmed without it.';
COMMENT ON COLUMN bookings.original_trip_id IS 'The trip that was booked. Never changes.';
COMMENT ON COLUMN bookings.commission_rule_id IS 'The rule in force when the booking was made. Later rule changes do not affect the booking.';

CREATE TABLE seat_holds (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid NOT NULL REFERENCES trips,
  user_id uuid NOT NULL REFERENCES users,
  booking_id uuid,
  hold_type text NOT NULL CHECK (hold_type IN ('SEAT','WHOLE_VEHICLE')),
  status text NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','CONVERTED','EXPIRED','RELEASED')),
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, trip_id),
  FOREIGN KEY (booking_id) REFERENCES bookings (id)
);
CREATE INDEX seat_holds_expiry_idx ON seat_holds (expires_at) WHERE status = 'ACTIVE';
CREATE INDEX seat_holds_trip_idx ON seat_holds (trip_id) WHERE status = 'ACTIVE';
COMMENT ON TABLE seat_holds IS 'Short reservations while a passenger pays. Default length is 8 minutes, from configuration.';

CREATE TABLE trip_seats (
  trip_id uuid NOT NULL,
  seat_no smallint NOT NULL CHECK (seat_no >= 1),
  passenger_seats smallint NOT NULL,
  label text NOT NULL,
  ladies_designated boolean NOT NULL DEFAULT false,
  state text NOT NULL DEFAULT 'AVAILABLE' CHECK (state IN ('AVAILABLE','HELD','BOOKED','BLOCKED')),
  hold_id uuid, booking_id uuid,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (trip_id, seat_no),
  UNIQUE (trip_id, label),
  FOREIGN KEY (trip_id, passenger_seats) REFERENCES trips (id, passenger_seats),
  FOREIGN KEY (hold_id, trip_id) REFERENCES seat_holds (id, trip_id),
  FOREIGN KEY (booking_id, trip_id) REFERENCES bookings (id, trip_id),
  CONSTRAINT seat_within_capacity CHECK (seat_no <= passenger_seats),
  CONSTRAINT seat_has_one_holder CHECK (
    (state = 'HELD') = (hold_id IS NOT NULL) AND (state = 'BOOKED') = (booking_id IS NOT NULL))
);
CREATE INDEX trip_seats_hold_idx ON trip_seats (hold_id) WHERE hold_id IS NOT NULL;
CREATE INDEX trip_seats_booking_idx ON trip_seats (booking_id) WHERE booking_id IS NOT NULL;
COMMENT ON TABLE trip_seats IS 'The inventory. One row per seat with room for one holder, so a seat cannot be sold twice.';
COMMENT ON COLUMN trip_seats.passenger_seats IS 'Repeated from the trip so that a plain CHECK can stop seats beyond capacity.';
COMMENT ON COLUMN trip_seats.ladies_designated IS 'A policy attribute, separate from the inventory state.';

CREATE TABLE booking_passengers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES bookings,
  full_name text NOT NULL,
  phone text,
  gender text CHECK (gender IN ('FEMALE','MALE','OTHER','UNDISCLOSED')),
  UNIQUE (id, booking_id)
);
CREATE INDEX booking_passengers_booking_idx ON booking_passengers (booking_id);
COMMENT ON TABLE booking_passengers IS 'People travelling. Gender is asked only when a ladies-designated seat is chosen.';

CREATE TABLE booking_seats (
  booking_id uuid NOT NULL REFERENCES bookings,
  trip_id uuid NOT NULL,
  seat_no smallint NOT NULL,
  passenger_id uuid,
  seat_fare numeric(12,2) NOT NULL CHECK (seat_fare >= 0),
  released_at timestamptz,
  PRIMARY KEY (booking_id, trip_id, seat_no),
  FOREIGN KEY (trip_id, seat_no) REFERENCES trip_seats (trip_id, seat_no),
  FOREIGN KEY (passenger_id, booking_id) REFERENCES booking_passengers (id, booking_id)
);
COMMENT ON TABLE booking_seats IS 'Every seat a booking has had, kept after cancellation and transfer. Live occupancy is in trip_seats.';

CREATE TABLE status_history (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  entity_type text NOT NULL CHECK (entity_type IN ('TRIP','BOOKING','PAYMENT','REFUND','SETTLEMENT','PRIVATE_HIRE','CHARGE')),
  entity_id uuid NOT NULL,
  from_status text, to_status text NOT NULL,
  actor_id uuid REFERENCES users, reason text,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX status_history_entity_idx ON status_history (entity_type, entity_id, id);
COMMENT ON TABLE status_history IS 'Append-only state changes of trips, bookings, payments and other state machines.';

-- ---- rules
-- A trip can be sold or started only with a verified, active vehicle, within
-- its verified capacity, and with a current driver assignment.
CREATE FUNCTION check_trip_operable() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v vehicles;
BEGIN
  IF NEW.status NOT IN ('PUBLISHED','IN_PROGRESS') THEN RETURN NEW; END IF;
  SELECT * INTO v FROM vehicles WHERE id = NEW.vehicle_id FOR SHARE;
  IF NEW.status = 'PUBLISHED' AND (v.verification_status <> 'VERIFIED' OR v.operating_status <> 'ACTIVE') THEN
    RAISE EXCEPTION 'vehicle is not verified and active' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.passenger_seats > COALESCE(v.verified_passenger_seats, 0) THEN
    RAISE EXCEPTION 'trip exceeds verified vehicle capacity' USING ERRCODE = 'check_violation';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM trip_assignments a WHERE a.trip_id = NEW.id AND a.status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP')) THEN
    RAISE EXCEPTION 'trip has no driver' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trip_operable BEFORE INSERT OR UPDATE OF status, vehicle_id, passenger_seats ON trips
  FOR EACH ROW EXECUTE FUNCTION check_trip_operable();

-- Locks the driver row, so that an assignment and a leave request (or a
-- suspension) for the same driver cannot pass each other.
CREATE FUNCTION check_driver_eligible() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE d drivers;
BEGIN
  IF NEW.status NOT IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP') THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND OLD.driver_id <> NEW.driver_id THEN
    RAISE EXCEPTION 'replace a driver with a new assignment row' USING ERRCODE = 'check_violation';
  END IF;
  SELECT * INTO d FROM drivers WHERE id = NEW.driver_id FOR NO KEY UPDATE;
  IF d.verification_status <> 'VERIFIED' OR d.account_status <> 'ACTIVE' THEN
    RAISE EXCEPTION 'driver is not verified and active' USING ERRCODE = 'check_violation';
  END IF;
  IF d.user_id IS NULL THEN
    RAISE EXCEPTION 'the driver has no login yet' USING ERRCODE = 'check_violation';
  END IF;
  IF d.licence_expires_on < (upper(NEW.occupied) AT TIME ZONE 'Asia/Colombo')::date THEN
    RAISE EXCEPTION 'driving licence expires before the trip ends' USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM driver_unavailability u WHERE u.driver_id = NEW.driver_id AND u.period && NEW.occupied) THEN
    RAISE EXCEPTION 'driver is unavailable in this period' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER driver_eligible BEFORE INSERT OR UPDATE OF driver_id, occupied, status ON trip_assignments
  FOR EACH ROW EXECUTE FUNCTION check_driver_eligible();

CREATE FUNCTION check_unavailability_free() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM 1 FROM drivers WHERE id = NEW.driver_id FOR NO KEY UPDATE;
  IF EXISTS (SELECT 1 FROM trip_assignments a WHERE a.driver_id = NEW.driver_id
             AND a.status IN ('ASSIGNED','ACKNOWLEDGED','ON_TRIP') AND a.occupied && NEW.period) THEN
    RAISE EXCEPTION 'driver already has a trip in this period' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER unavailability_free BEFORE INSERT OR UPDATE ON driver_unavailability
  FOR EACH ROW EXECUTE FUNCTION check_unavailability_free();

-- The first confirmed booking locks the mode; a conflicting one is refused.
CREATE FUNCTION lock_mode_on_confirm() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE wanted text := CASE NEW.booking_type WHEN 'SEAT' THEN 'SEAT_ONLY' ELSE 'PRIVATE_ONLY' END;
        t trips;
BEGIN
  IF NEW.status <> 'CONFIRMED' OR (TG_OP = 'UPDATE' AND OLD.status = 'CONFIRMED' AND OLD.trip_id = NEW.trip_id) THEN RETURN NEW; END IF;
  SELECT * INTO t FROM trips WHERE id = NEW.trip_id FOR UPDATE;
  IF t.declared_mode NOT IN ('FLEXIBLE', wanted) OR COALESCE(t.locked_mode, wanted) <> wanted THEN
    RAISE EXCEPTION 'trip is not open for this booking type' USING ERRCODE = 'check_violation';
  END IF;
  IF t.locked_mode IS NULL THEN UPDATE trips SET locked_mode = wanted WHERE id = t.id; END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER booking_locks_mode BEFORE INSERT OR UPDATE OF status, trip_id ON bookings
  FOR EACH ROW EXECUTE FUNCTION lock_mode_on_confirm();

CREATE FUNCTION protect_locked_mode() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.locked_mode IS NOT NULL AND NEW.locked_mode IS DISTINCT FROM OLD.locked_mode AND NOT EXISTS (
    SELECT 1 FROM trip_mode_overrides o WHERE o.trip_id = OLD.id AND o.previous_mode = OLD.locked_mode
      AND o.transaction_id = pg_current_xact_id()) THEN
    RAISE EXCEPTION 'booking mode is locked' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER locked_mode_protected BEFORE UPDATE OF locked_mode ON trips
  FOR EACH ROW EXECUTE FUNCTION protect_locked_mode();

-- The confirmed price and the original booking never change. Only a recorded transfer moves a booking.
CREATE FUNCTION protect_booking() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.original_trip_id <> NEW.trip_id THEN
      RAISE EXCEPTION 'a new booking starts on its original trip' USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.payment_method = 'CASH' AND (SELECT ((business_rule('CASH_PAYMENT', owner_id, product_type, now())).value->>'enabled')::boolean
                                        FROM trips WHERE id = NEW.trip_id) IS NOT TRUE THEN
      RAISE EXCEPTION 'cash is not enabled for this trip' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF (NEW.reference, NEW.original_trip_id, NEW.passenger_id, NEW.booking_type, NEW.fare_amount, NEW.fare_breakdown,
      NEW.commission_rule_id, NEW.cancellation_rule_id)
     IS DISTINCT FROM (OLD.reference, OLD.original_trip_id, OLD.passenger_id, OLD.booking_type, OLD.fare_amount, OLD.fare_breakdown,
      OLD.commission_rule_id, OLD.cancellation_rule_id)
     OR OLD.transfer_notice_version IS NOT NULL AND NEW.transfer_notice_version IS DISTINCT FROM OLD.transfer_notice_version THEN
    RAISE EXCEPTION 'the price and origin of a booking cannot change' USING ERRCODE = 'restrict_violation';
  END IF;
  -- Moving customers comes with its own table later. That migration replaces this check.
  IF NEW.trip_id <> OLD.trip_id THEN
    RAISE EXCEPTION 'a booking moves only through a recorded transfer' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER booking_protected BEFORE INSERT OR UPDATE ON bookings FOR EACH ROW EXECUTE FUNCTION protect_booking();

-- A full van hire may take the van from a seat trip only while nobody has a seat on that trip.
CREATE FUNCTION protect_sold_trip() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.status IN ('PAUSED','WITHDRAWN') AND EXISTS (
    SELECT 1 FROM trip_seats s LEFT JOIN seat_holds h ON h.id = s.hold_id
    WHERE s.trip_id = NEW.id AND (s.state = 'BOOKED' OR (s.state = 'HELD' AND h.expires_at > now()))) THEN
    RAISE EXCEPTION 'the trip already has customers' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER sold_trip_protected BEFORE UPDATE OF status ON trips FOR EACH ROW EXECUTE FUNCTION protect_sold_trip();

CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON trip_mode_overrides FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON trip_mode_overrides EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON driver_assignment_history FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON driver_assignment_history EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON status_history FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON status_history EXECUTE FUNCTION forbid_change();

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
