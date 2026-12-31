-- Safety between people in shared cars: blocking somebody, reports about a person, and emergencies.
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

CREATE OR REPLACE FUNCTION cs_may_travel(trip cs_trips, person uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT NOT EXISTS (
    SELECT 1 FROM (SELECT user_id u FROM owners WHERE id = trip.owner_id UNION SELECT user_id FROM drivers WHERE id = trip.driver_id) host
    WHERE host.u = person OR cs_blocked(host.u, person))
$$;
COMMENT ON FUNCTION cs_may_travel IS 'Not the owner or the driver of the trip, and nobody who blocked them or was blocked by them.';

-- Reports about people in shared cars and emergencies there use the same list of the team as the vans.
ALTER TABLE support_tickets
  ADD COLUMN cs_booking_id uuid REFERENCES cs_bookings,
  ADD COLUMN cs_trip_id uuid REFERENCES cs_trips,
  -- The person that a report is about. Only the team sees who wrote it.
  ADD COLUMN about_user_id uuid REFERENCES users,
  DROP CONSTRAINT support_tickets_side_check,
  DROP CONSTRAINT support_tickets_topic_check,
  DROP CONSTRAINT support_tickets_check1,
  ADD CONSTRAINT support_tickets_side_check CHECK (side IN ('PASSENGER','DRIVER','CAR_OWNER')),
  ADD CONSTRAINT support_tickets_topic_check CHECK (topic IN ('EMERGENCY','BOOKING','PAYMENT','DRIVER_OR_VAN','LOST_ITEM','OTHER','BREAKDOWN','LATE','ROAD_CLOSED',
    'CANNOT_DRIVE','UNSAFE_DRIVING','RUDE','DIFFERENT_CAR','MORE_MONEY')),
  ADD CONSTRAINT support_tickets_driver_check CHECK (side <> 'DRIVER' OR (trip_id IS NOT NULL AND booking_id IS NULL)),
  ADD CONSTRAINT support_tickets_car_owner_check CHECK (side <> 'CAR_OWNER' OR cs_trip_id IS NOT NULL),
  ADD CONSTRAINT support_tickets_one_service CHECK (cs_trip_id IS NULL OR (trip_id IS NULL AND side <> 'DRIVER')),
  ADD CONSTRAINT support_tickets_shared_check CHECK (cs_booking_id IS NULL OR cs_trip_id IS NOT NULL),
  ADD CONSTRAINT support_tickets_about_check CHECK (about_user_id IS NULL OR (cs_booking_id IS NOT NULL AND about_user_id <> opened_by)),
  ADD CONSTRAINT support_tickets_report_check CHECK (topic NOT IN ('UNSAFE_DRIVING','RUDE','DIFFERENT_CAR','MORE_MONEY') OR about_user_id IS NOT NULL);
CREATE INDEX support_tickets_about_idx ON support_tickets (about_user_id) WHERE about_user_id IS NOT NULL;
CREATE INDEX support_tickets_shared_trip_idx ON support_tickets (cs_trip_id) WHERE cs_trip_id IS NOT NULL;
