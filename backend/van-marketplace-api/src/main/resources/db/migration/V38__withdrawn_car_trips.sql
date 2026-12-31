-- Trips that the team has taken off sale or cancelled, with the reason that the owner reads.
CREATE TABLE cs_withdrawn_trips (
  trip_id uuid PRIMARY KEY REFERENCES cs_trips ON DELETE CASCADE,
  reason text NOT NULL CHECK (length(reason) BETWEEN 1 AND 200),
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE cs_withdrawn_trips IS 'The team has stopped new bookings and price offers for these trips. Passengers who have booked keep their seats, unless the trip is cancelled too.';

CREATE OR REPLACE FUNCTION cs_may_travel(trip cs_trips, person uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT NOT EXISTS (SELECT 1 FROM cs_withdrawn_trips w WHERE w.trip_id = trip.id) AND NOT EXISTS (
    SELECT 1 FROM (SELECT user_id u FROM owners WHERE id = trip.owner_id UNION SELECT user_id FROM drivers WHERE id = trip.driver_id) host
    WHERE host.u = person OR cs_blocked(host.u, person))
$$;
COMMENT ON FUNCTION cs_may_travel IS 'Whether this person may ask for seats: the team has not stopped the trip, and the person is not its owner or driver and not blocked by them or blocking them.';
