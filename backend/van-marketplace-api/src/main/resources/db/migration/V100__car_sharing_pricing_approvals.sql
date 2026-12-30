-- Car Sharing, first table: the approvals without which nobody can charge for a seat.
-- Follows docs/database/design/car-sharing.sql. Takes the next free number when it is merged.

CREATE TABLE cs_pricing_approvals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  pricing_method text NOT NULL CHECK (pricing_method IN ('COST_SHARING','FIXED_PRICE')),
  kind text NOT NULL CHECK (kind IN ('LEGAL','INSURANCE')),
  approved_by text NOT NULL CHECK (length(trim(approved_by)) >= 3),
  document text NOT NULL CHECK (length(trim(document)) >= 10),
  valid_from date NOT NULL,
  valid_until date NOT NULL,
  recorded_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  ended_at timestamptz,
  ended_by uuid REFERENCES users,
  end_reason text CHECK (length(trim(end_reason)) >= 3),
  CHECK (valid_until >= valid_from),
  CHECK (num_nonnulls(ended_at, ended_by, end_reason) IN (0, 3)),
  CONSTRAINT one_approval_at_a_time EXCLUDE USING gist (pricing_method WITH =, kind WITH =, daterange(valid_from, valid_until, '[]') WITH &&)
    WHERE (ended_at IS NULL)
);
COMMENT ON TABLE cs_pricing_approvals IS 'Written confirmation that private car owners may take money in this way: one row from a lawyer or authority and one from an insurer. Without both, no trip with that pricing method can be published or booked. Empty at the start.';
COMMENT ON COLUMN cs_pricing_approvals.approved_by IS 'The lawyer, authority or insurance company that confirmed it.';
COMMENT ON COLUMN cs_pricing_approvals.document IS 'Which signed document says so and where it is kept, for example the number and date of a letter.';
COMMENT ON COLUMN cs_pricing_approvals.valid_until IS 'The last day it counts, Asia/Colombo.';
COMMENT ON COLUMN cs_pricing_approvals.ended_at IS 'Withdrawn early by an admin. The row stays as history.';

CREATE FUNCTION cs_pricing_approvals_history() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.ended_at IS NULL
     AND to_jsonb(NEW) - '{ended_at,ended_by,end_reason}'::text[] = to_jsonb(OLD) - '{ended_at,ended_by,end_reason}'::text[] THEN
    RETURN NEW;
  END IF;
  RAISE EXCEPTION 'an approval can only be ended, once' USING ERRCODE = 'restrict_violation';
END $$;
CREATE TRIGGER only_ending BEFORE UPDATE OR DELETE ON cs_pricing_approvals FOR EACH ROW EXECUTE FUNCTION cs_pricing_approvals_history();
CREATE TRIGGER never_emptied BEFORE TRUNCATE ON cs_pricing_approvals EXECUTE FUNCTION forbid_change();

CREATE FUNCTION cs_pricing_open(method text, moment timestamptz) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT count(DISTINCT kind) = 2 FROM cs_pricing_approvals
  WHERE pricing_method = method AND ended_at IS NULL
    AND (moment AT TIME ZONE 'Asia/Colombo')::date BETWEEN valid_from AND valid_until
    AND (now() AT TIME ZONE 'Asia/Colombo')::date BETWEEN valid_from AND valid_until
$$;
