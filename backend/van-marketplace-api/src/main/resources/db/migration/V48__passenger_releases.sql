-- Owners and drivers see who travels only after a release: by an admin, or automatically some hours before the departure.
-- Nothing that exists is changed. Follows docs/database/design/schema.sql and car-sharing.sql.

COMMENT ON TABLE booking_passengers IS 'People travelling.';
COMMENT ON COLUMN booking_passengers.gender IS 'Needed for the numbers of women and men that the company sees. Empty or UNDISCLOSED when it was not stated.';
ALTER TABLE cs_booking_passengers ADD COLUMN gender text CHECK (gender IN ('FEMALE','MALE','OTHER','UNDISCLOSED'));
COMMENT ON COLUMN cs_booking_passengers.gender IS 'Needed for the numbers of women and men that the company sees. Empty or UNDISCLOSED when it was not stated.';
COMMENT ON TABLE cs_booking_passengers IS 'Who travels on which seat. Kept after a cancellation. The owner sees names only after a release in passenger_releases, and phone numbers then until the trip is finished.';
ALTER TABLE bookings ADD COLUMN women_count smallint CHECK (women_count >= 0), ADD COLUMN men_count smallint CHECK (men_count >= 0);
ALTER TABLE bookings ADD CONSTRAINT group_fits_count CHECK (COALESCE(women_count, 0) + COALESCE(men_count, 0) <= COALESCE(passenger_count, 0));
COMMENT ON COLUMN bookings.women_count IS 'Only for a van that is booked as a whole. What is missing to passenger_count was not stated.';

CREATE TABLE passenger_release_settings (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  automatic boolean NOT NULL,
  hours_before smallint NOT NULL CHECK (hours_before BETWEEN 1 AND 168),
  changed_by uuid REFERENCES users,
  changed_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE passenger_release_settings IS 'Append-only. The newest row counts: whether passenger details are released automatically, and how many hours before the departure.';
COMMENT ON COLUMN passenger_release_settings.changed_by IS 'Empty only for the start values.';
INSERT INTO passenger_release_settings (automatic, hours_before) VALUES (true, 4);
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON passenger_release_settings FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON passenger_release_settings EXECUTE FUNCTION forbid_change();

CREATE TABLE passenger_releases (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id uuid UNIQUE REFERENCES trips,
  cs_trip_id uuid UNIQUE REFERENCES cs_trips,
  method text NOT NULL CHECK (method IN ('MANUAL','AUTOMATIC')),
  released_by uuid REFERENCES users,
  scheduled_for timestamptz,
  released_at timestamptz NOT NULL DEFAULT now(),
  CHECK (num_nonnulls(trip_id, cs_trip_id) = 1),
  CHECK ((method = 'MANUAL') = (released_by IS NOT NULL)),
  CHECK (method = 'MANUAL' OR scheduled_for <= released_at)
);
CREATE INDEX passenger_releases_newest_idx ON passenger_releases (released_at DESC);
COMMENT ON TABLE passenger_releases IS 'Append-only. Since when the owner and the driver of a trip may see who travels. Without a row they see only numbers. One row for a trip, so it is never released twice.';
COMMENT ON COLUMN passenger_releases.scheduled_for IS 'When the automatic release was due. Empty when it was switched off. Before a release this time is not stored, because it follows the departure and the setting.';
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON passenger_releases FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON passenger_releases EXECUTE FUNCTION forbid_change();

CREATE FUNCTION check_passenger_release() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM trips WHERE id = NEW.trip_id AND status IN ('PUBLISHED','IN_PROGRESS'))
     AND NOT EXISTS (SELECT 1 FROM cs_trips WHERE id = NEW.cs_trip_id AND status IN ('PUBLISHED','IN_PROGRESS')) THEN
    RAISE EXCEPTION 'only a trip that is planned or on the road is released' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER passenger_release_allowed BEFORE INSERT ON passenger_releases FOR EACH ROW EXECUTE FUNCTION check_passenger_release();

CREATE VIEW trip_passenger_counts AS
  SELECT b.trip_id, count(*)::int AS bookings, sum(CASE WHEN b.booking_type = 'SEAT' THEN p.people ELSE t.passenger_seats END)::int AS seats,
         sum(COALESCE(b.passenger_count, p.people))::int AS passengers,
         sum(CASE WHEN b.booking_type = 'SEAT' THEN p.women ELSE COALESCE(b.women_count, 0) END)::int AS women,
         sum(CASE WHEN b.booking_type = 'SEAT' THEN p.men ELSE COALESCE(b.men_count, 0) END)::int AS men
  FROM bookings b JOIN trips t ON t.id = b.trip_id
  CROSS JOIN LATERAL (SELECT count(*) AS people, count(*) FILTER (WHERE gender = 'FEMALE') AS women, count(*) FILTER (WHERE gender = 'MALE') AS men
                      FROM booking_passengers WHERE booking_id = b.id) p
  WHERE b.status IN ('CONFIRMED','COMPLETED','NO_SHOW') GROUP BY b.trip_id;
COMMENT ON VIEW trip_passenger_counts IS 'The numbers that the company and the driver may always see. They name nobody.';

CREATE VIEW cs_trip_passenger_counts AS
  SELECT b.trip_id, count(DISTINCT b.id)::int AS bookings, count(*)::int AS seats, count(*)::int AS passengers,
         count(*) FILTER (WHERE p.gender = 'FEMALE')::int AS women, count(*) FILTER (WHERE p.gender = 'MALE')::int AS men
  FROM cs_bookings b JOIN cs_booking_passengers p ON p.booking_id = b.id
  WHERE b.status IN ('CONFIRMED','COMPLETED','NO_SHOW') GROUP BY b.trip_id;
COMMENT ON VIEW cs_trip_passenger_counts IS 'The numbers that the owner of a shared car may always see. They name nobody.';
