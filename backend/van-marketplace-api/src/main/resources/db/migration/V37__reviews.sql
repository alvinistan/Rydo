-- Passengers rate a finished van trip.

CREATE TABLE reviews (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL UNIQUE REFERENCES bookings,
  -- The company that made the trip, which is not always the one that sold it.
  owner_id uuid NOT NULL REFERENCES owners,
  rating smallint NOT NULL CHECK (rating BETWEEN 1 AND 5),
  praise text[] NOT NULL DEFAULT '{}' CHECK (praise <@ ARRAY['ON_TIME','CLEAN_VAN','SAFE_DRIVING','HELPFUL_DRIVER']),
  comment text CHECK (length(comment) BETWEEN 1 AND 1000),
  status text NOT NULL DEFAULT 'PUBLISHED' CHECK (status IN ('PUBLISHED','HIDDEN')),
  moderated_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (status = 'PUBLISHED' OR moderated_by IS NOT NULL)
);
CREATE INDEX reviews_owner_idx ON reviews (owner_id, created_at DESC) WHERE status = 'PUBLISHED';
CREATE INDEX reviews_newest_idx ON reviews (created_at DESC);
COMMENT ON TABLE reviews IS 'One review per completed booking. Only an admin can hide one, and nobody can change or delete it.';

CREATE FUNCTION check_review() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'a review cannot be deleted' USING ERRCODE = 'check_violation';
  END IF;
  IF TG_OP = 'UPDATE' THEN
    IF (to_jsonb(NEW) - 'status' - 'moderated_by') <> (to_jsonb(OLD) - 'status' - 'moderated_by') THEN
      RAISE EXCEPTION 'a review cannot be changed' USING ERRCODE = 'check_violation';
    END IF;
  ELSIF NOT EXISTS (SELECT 1 FROM bookings b JOIN trips t ON t.id = b.trip_id
      WHERE b.id = NEW.booking_id AND b.status = 'COMPLETED' AND t.owner_id = NEW.owner_id) THEN
    RAISE EXCEPTION 'only a finished trip can be rated, and only for the company that made it' USING ERRCODE = 'check_violation';
  END IF;
  RETURN CASE TG_OP WHEN 'DELETE' THEN OLD ELSE NEW END;
END $$;
CREATE TRIGGER review_allowed BEFORE INSERT OR UPDATE OR DELETE ON reviews FOR EACH ROW EXECUTE FUNCTION check_review();
