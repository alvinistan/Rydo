-- A passenger asks the owner of a shared car for another place to get on or off, before booking.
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
