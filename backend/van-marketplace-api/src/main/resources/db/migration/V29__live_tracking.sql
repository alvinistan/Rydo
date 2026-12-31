-- Where a van is while its trip is on the road, and links for family and friends who follow it.

CREATE TABLE driver_locations (
  trip_id uuid NOT NULL REFERENCES trips,
  recorded_at timestamptz NOT NULL,
  assignment_id uuid NOT NULL REFERENCES trip_assignments,
  geo geography(Point,4326) NOT NULL,
  accuracy_m real CHECK (accuracy_m >= 0),
  PRIMARY KEY (trip_id, recorded_at)
);
CREATE INDEX driver_locations_age_idx ON driver_locations USING brin (recorded_at);
COMMENT ON TABLE driver_locations IS 'GPS points of trips on the road only. Deleted when they are older than the server setting TRACKING_KEEP_DAYS.';

CREATE FUNCTION check_tracking_allowed() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM trip_assignments a JOIN trips t ON t.id = a.trip_id
    WHERE a.id = NEW.assignment_id AND a.trip_id = NEW.trip_id AND a.status = 'ON_TRIP' AND t.status = 'IN_PROGRESS'
      AND NEW.recorded_at BETWEEN t.actual_started_at AND clock_timestamp()
  ) THEN
    RAISE EXCEPTION 'location sharing is allowed only during an active trip' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER tracking_allowed BEFORE INSERT OR UPDATE ON driver_locations FOR EACH ROW EXECUTE FUNCTION check_tracking_allowed();

CREATE TABLE trip_shares (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES bookings,
  token_hash text NOT NULL UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now(),
  revoked_at timestamptz
);
CREATE UNIQUE INDEX trip_shares_one_open ON trip_shares (booking_id) WHERE revoked_at IS NULL;
COMMENT ON TABLE trip_shares IS 'A link with which family and friends see the van of one booking, without a login. It ends with the trip, or when the passenger stops it.';
COMMENT ON COLUMN trip_shares.token_hash IS 'Only a fingerprint, so that a copy of the database opens no link.';
