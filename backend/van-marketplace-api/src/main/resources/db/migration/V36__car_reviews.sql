-- After a shared trip the passenger rates the owner and the owner rates the passenger.
CREATE TABLE cs_reviews (
  id uuid NOT NULL UNIQUE DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES cs_bookings,
  about text NOT NULL CHECK (about IN ('OWNER','PASSENGER')),
  author_id uuid NOT NULL REFERENCES users,
  rating smallint NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment text CHECK (length(comment) BETWEEN 1 AND 1000),
  -- Why the team took it off the pages. The words stay for the team.
  hidden_reason text CHECK (length(hidden_reason) BETWEEN 1 AND 500),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (booking_id, about)
);
CREATE INDEX cs_reviews_newest_idx ON cs_reviews (created_at DESC);
COMMENT ON TABLE cs_reviews IS 'After a finished trip the passenger rates the owner and the owner rates the passenger, once each. What was written never changes.';

-- One time for both: until then people can write, and from then on everybody sees what was written. So nobody can answer a bad review with another one.
CREATE FUNCTION cs_review_time() RETURNS interval LANGUAGE sql IMMUTABLE AS $$ SELECT interval '7 days' $$;

CREATE FUNCTION cs_check_review() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF (NEW.id, NEW.booking_id, NEW.about, NEW.author_id, NEW.rating, NEW.created_at) IS DISTINCT FROM (OLD.id, OLD.booking_id, OLD.about, OLD.author_id, OLD.rating, OLD.created_at)
       OR NEW.comment IS DISTINCT FROM OLD.comment THEN
      RAISE EXCEPTION 'a review never changes' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id JOIN owners o ON o.id = t.owner_id
      WHERE b.id = NEW.booking_id AND b.status = 'COMPLETED' AND t.completed_at + cs_review_time() > now()
        AND NEW.author_id = CASE NEW.about WHEN 'OWNER' THEN b.passenger_id ELSE o.user_id END) THEN
    RAISE EXCEPTION 'only people who travelled together can rate each other, for a limited time' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_review_allowed BEFORE INSERT OR UPDATE ON cs_reviews FOR EACH ROW EXECUTE FUNCTION cs_check_review();

CREATE VIEW cs_known_reviews AS
SELECT r.id, r.booking_id, r.about, r.author_id, CASE r.about WHEN 'OWNER' THEN o.user_id ELSE b.passenger_id END AS subject_id, r.rating, r.comment, r.created_at
FROM cs_reviews r JOIN cs_bookings b ON b.id = r.booking_id JOIN cs_trips t ON t.id = b.trip_id JOIN owners o ON o.id = t.owner_id
WHERE r.hidden_reason IS NULL
  AND (t.completed_at + cs_review_time() <= now() OR EXISTS (SELECT 1 FROM cs_reviews other WHERE other.booking_id = r.booking_id AND other.about <> r.about));
COMMENT ON VIEW cs_known_reviews IS 'What people can see: after both have written, or when the time for writing is over. Never what the team has hidden.';

-- For the page of the owner. A trip that nobody had paid for lets nobody down.
ALTER TABLE cs_trips ADD COLUMN let_down boolean NOT NULL DEFAULT false, ADD CONSTRAINT cs_trips_let_down_check CHECK (NOT let_down OR status = 'CANCELLED');
COMMENT ON COLUMN cs_trips.let_down IS 'The owner cancelled it although passengers had paid.';
