-- Which seats of a van are on sale for one trip. The layout of the van itself stays as it is.
ALTER TABLE trips ADD COLUMN closed_seats text[] NOT NULL DEFAULT '{}';
ALTER TABLE trips ADD COLUMN own_seats boolean NOT NULL DEFAULT false;
COMMENT ON COLUMN trips.closed_seats IS 'Labels of the seats in the layout of the trip that are not for sale.';
COMMENT ON COLUMN trips.own_seats IS 'True when the company chose the seats for this trip. Otherwise they follow the van until the trip goes on sale.';

UPDATE trips t SET closed_seats = x.labels FROM (
  SELECT t.id, array_agg(s.label ORDER BY s.row_no, s.column_no) AS labels
  FROM trips t JOIN vehicle_seats s ON s.layout_id = t.layout_id AND s.closed GROUP BY t.id) x WHERE x.id = t.id;

CREATE TABLE trip_seat_changes (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  trip_id uuid NOT NULL REFERENCES trips,
  closed_before text[],
  closed_after text[] NOT NULL,
  on_sale boolean NOT NULL,
  changed_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX trip_seat_changes_trip_idx ON trip_seat_changes (trip_id, created_at);
COMMENT ON TABLE trip_seat_changes IS 'Append-only history of the seats that a company put on and off sale for one trip.';
COMMENT ON COLUMN trip_seat_changes.closed_before IS 'Empty when the trip was written with its own seats.';
COMMENT ON COLUMN trip_seat_changes.on_sale IS 'Whether passengers could already book the trip.';
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON trip_seat_changes FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON trip_seat_changes EXECUTE FUNCTION forbid_change();

-- The last line of defence for seats that are not for sale, whatever the program does.
CREATE FUNCTION protect_blocked_seat() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.state = 'BLOCKED' AND NEW.state IN ('HELD','BOOKED') THEN
    RAISE EXCEPTION 'Seat % is not for sale on this trip', OLD.label USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.state = 'BLOCKED' AND (OLD.state = 'BOOKED' OR OLD.state = 'HELD' AND EXISTS (
       SELECT 1 FROM seat_holds h WHERE h.id = OLD.hold_id AND h.status = 'ACTIVE' AND h.expires_at > now())) THEN
    RAISE EXCEPTION 'Seat % has a passenger', OLD.label USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER blocked_seat_protected BEFORE UPDATE OF state ON trip_seats FOR EACH ROW EXECUTE FUNCTION protect_blocked_seat();

-- A van that is booked as a whole has the seats that are for sale, not the closed ones.
CREATE OR REPLACE VIEW trip_passenger_counts AS
  SELECT b.trip_id, count(*)::int AS bookings, sum(CASE WHEN b.booking_type = 'SEAT' THEN p.people ELSE t.passenger_seats - cardinality(t.closed_seats) END)::int AS seats,
         sum(COALESCE(b.passenger_count, p.people))::int AS passengers,
         sum(CASE WHEN b.booking_type = 'SEAT' THEN p.women ELSE COALESCE(b.women_count, 0) END)::int AS women,
         sum(CASE WHEN b.booking_type = 'SEAT' THEN p.men ELSE COALESCE(b.men_count, 0) END)::int AS men
  FROM bookings b JOIN trips t ON t.id = b.trip_id
  CROSS JOIN LATERAL (SELECT count(*) AS people, count(*) FILTER (WHERE gender = 'FEMALE') AS women, count(*) FILTER (WHERE gender = 'MALE') AS men
                      FROM booking_passengers WHERE booking_id = b.id) p
  WHERE b.status IN ('CONFIRMED','COMPLETED','NO_SHOW') GROUP BY b.trip_id;
