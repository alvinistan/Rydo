-- Where a shared car is while its trip is on the road, and links for family and friends who follow it.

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
