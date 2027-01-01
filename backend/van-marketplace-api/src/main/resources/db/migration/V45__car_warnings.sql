-- After reports the team warns people of shared cars, and stops passengers from booking.
-- Follows docs/database/design/car-sharing.sql.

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
