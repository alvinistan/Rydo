-- Car Sharing, first tables: the approvals without which it cannot open, and the switch that opens it.
-- Follows docs/database/design/car-sharing.sql. Takes the next free number when it is merged.

CREATE TABLE cs_approvals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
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
  CONSTRAINT one_approval_at_a_time EXCLUDE USING gist (kind WITH =, daterange(valid_from, valid_until, '[]') WITH &&)
    WHERE (ended_at IS NULL)
);
COMMENT ON TABLE cs_approvals IS 'Written confirmation that private car owners may take money from passengers: one from a lawyer or authority and one from an insurer. Without both, Car Sharing cannot open. Empty at the start.';
COMMENT ON COLUMN cs_approvals.approved_by IS 'The lawyer, authority or insurance company that confirmed it.';
COMMENT ON COLUMN cs_approvals.document IS 'Which signed document says so and where it is kept, for example the number and date of a letter.';
COMMENT ON COLUMN cs_approvals.valid_until IS 'The last day it counts, Asia/Colombo.';
COMMENT ON COLUMN cs_approvals.ended_at IS 'Withdrawn early by an admin. The row stays as history.';

CREATE FUNCTION cs_approvals_history() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.ended_at IS NULL
     AND to_jsonb(NEW) - '{ended_at,ended_by,end_reason}'::text[] = to_jsonb(OLD) - '{ended_at,ended_by,end_reason}'::text[] THEN
    RETURN NEW;
  END IF;
  RAISE EXCEPTION 'an approval can only be ended, once' USING ERRCODE = 'restrict_violation';
END $$;
CREATE TRIGGER only_ending BEFORE UPDATE OR DELETE ON cs_approvals FOR EACH ROW EXECUTE FUNCTION cs_approvals_history();
CREATE TRIGGER never_emptied BEFORE TRUNCATE ON cs_approvals EXECUTE FUNCTION forbid_change();

CREATE FUNCTION cs_approved(moment timestamptz) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT count(DISTINCT kind) = 2 FROM cs_approvals
  WHERE ended_at IS NULL
    AND (moment AT TIME ZONE 'Asia/Colombo')::date BETWEEN valid_from AND valid_until
    AND (now() AT TIME ZONE 'Asia/Colombo')::date BETWEEN valid_from AND valid_until
$$;

CREATE TABLE cs_openings (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  open boolean NOT NULL,
  changed_by uuid NOT NULL REFERENCES users,
  changed_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE cs_openings IS 'Each time an admin opened or closed Car Sharing. The newest row counts, and without a row it is closed. Append-only.';

CREATE FUNCTION cs_check_opening() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.open AND NOT cs_approved(now()) THEN
    RAISE EXCEPTION 'both approvals are needed before Car Sharing opens' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER needs_approval BEFORE INSERT ON cs_openings FOR EACH ROW EXECUTE FUNCTION cs_check_opening();
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON cs_openings FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON cs_openings EXECUTE FUNCTION forbid_change();

-- For a trip that departs at this moment.
CREATE FUNCTION cs_open(moment timestamptz) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT cs_approved(moment) AND COALESCE((SELECT open FROM cs_openings ORDER BY id DESC LIMIT 1), false)
$$;
