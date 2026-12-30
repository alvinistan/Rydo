-- Full Van Hire: passengers ask for a van, companies send a price, and one of them is accepted.
-- Extra charges follow with their own migration.

CREATE TABLE private_hire_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  passenger_id uuid NOT NULL REFERENCES users,
  origin_id uuid NOT NULL REFERENCES locations,
  destination_id uuid NOT NULL REFERENCES locations,
  departs_at timestamptz NOT NULL,
  arrives_at timestamptz NOT NULL,
  passenger_count smallint NOT NULL CHECK (passenger_count > 0),
  large_bags smallint NOT NULL DEFAULT 0 CHECK (large_bags >= 0),
  category_id uuid REFERENCES vehicle_categories,
  air_conditioned boolean NOT NULL DEFAULT false,
  note text,
  status text NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','ACCEPTED','EXPIRED','CANCELLED')),
  answers_until timestamptz NOT NULL,
  prices_until timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (origin_id <> destination_id),
  CHECK (arrives_at > departs_at),
  CHECK (answers_until <= prices_until AND prices_until <= departs_at)
);
CREATE INDEX private_hire_requests_open_idx ON private_hire_requests (answers_until) WHERE status = 'OPEN';
CREATE INDEX private_hire_requests_passenger_idx ON private_hire_requests (passenger_id, created_at DESC);
COMMENT ON TABLE private_hire_requests IS 'A passenger asking for a whole vehicle.';
COMMENT ON COLUMN private_hire_requests.arrives_at IS 'Estimated from the route. The van and the driver are reserved until then.';
COMMENT ON COLUMN private_hire_requests.answers_until IS 'Companies can send a price until then. The passenger can accept one until prices_until.';

CREATE TABLE fare_quotes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL REFERENCES private_hire_requests,
  owner_id uuid NOT NULL,
  vehicle_id uuid NOT NULL,
  driver_id uuid NOT NULL,
  total_amount numeric(12,2) NOT NULL CHECK (total_amount > 0),
  fuel_included boolean NOT NULL,
  tolls_included boolean NOT NULL,
  parking_included boolean NOT NULL,
  waiting_hours_included smallint NOT NULL DEFAULT 0 CHECK (waiting_hours_included BETWEEN 0 AND 48),
  extra_hour_price numeric(12,2) CHECK (extra_hour_price > 0),
  status text NOT NULL DEFAULT 'OFFERED' CHECK (status IN ('OFFERED','ACCEPTED','DECLINED','EXPIRED','WITHDRAWN')),
  trip_id uuid UNIQUE REFERENCES trips,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  FOREIGN KEY (driver_id, owner_id) REFERENCES drivers (id, owner_id),
  CHECK ((status = 'ACCEPTED') = (trip_id IS NOT NULL))
);
CREATE UNIQUE INDEX one_accepted_quote_per_request ON fare_quotes (request_id) WHERE status = 'ACCEPTED';
CREATE UNIQUE INDEX one_open_quote_per_company ON fare_quotes (request_id, owner_id) WHERE status IN ('OFFERED','ACCEPTED');
CREATE INDEX fare_quotes_owner_idx ON fare_quotes (owner_id);
COMMENT ON TABLE fare_quotes IS 'Prices of companies. Accepting one creates a PRIVATE_HIRE trip and its whole-vehicle booking, which the passenger then pays.';
COMMENT ON COLUMN fare_quotes.status IS 'ACCEPTED from the moment the passenger starts to pay. It goes back to OFFERED when the payment does not come.';

-- The price that a passenger saw never changes. A company withdraws it and sends another one.
CREATE FUNCTION protect_quote() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF (to_jsonb(NEW) - 'status' - 'trip_id') IS DISTINCT FROM (to_jsonb(OLD) - 'status' - 'trip_id') THEN
    RAISE EXCEPTION 'a price that was sent cannot change' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER quote_protected BEFORE UPDATE ON fare_quotes FOR EACH ROW EXECUTE FUNCTION protect_quote();

CREATE TABLE private_hire_dismissals (
  request_id uuid NOT NULL REFERENCES private_hire_requests,
  owner_id uuid NOT NULL REFERENCES owners,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (request_id, owner_id)
);
COMMENT ON TABLE private_hire_dismissals IS 'Requests that a company does not want to answer. They leave its list.';

ALTER TABLE bookings ADD COLUMN passenger_count smallint CHECK (passenger_count > 0);
ALTER TABLE bookings ADD CONSTRAINT whole_vehicle_has_count CHECK (booking_type = 'SEAT' OR passenger_count IS NOT NULL);
COMMENT ON COLUMN bookings.passenger_count IS 'How many travel in a van that is booked as a whole. Its seats have no names.';
