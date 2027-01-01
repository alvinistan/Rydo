-- A company takes back a wrong cash record. Nothing is changed or deleted. Follows docs/database/design/schema.sql.

CREATE TABLE cash_corrections (
  collection_id uuid PRIMARY KEY REFERENCES cash_collections,
  reason text NOT NULL CHECK (btrim(reason) <> ''),
  corrected_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE cash_corrections IS 'Append-only. A wrong cash record stays readable but no longer counts. The right amount is recorded again.';
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON cash_corrections FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON cash_corrections EXECUTE FUNCTION forbid_change();

CREATE OR REPLACE VIEW cash_balances AS
  SELECT d.booking_id, d.amount_due, COALESCE(sum(c.amount_collected), 0) AS amount_collected,
         d.amount_due - COALESCE(sum(c.amount_collected), 0) AS outstanding
  FROM cash_dues d LEFT JOIN (SELECT * FROM cash_collections x WHERE NOT EXISTS (SELECT 1 FROM cash_corrections k WHERE k.collection_id = x.id)) c USING (booking_id)
  GROUP BY d.booking_id, d.amount_due;

-- Money in a payout statement is closed.
CREATE FUNCTION cash_is_settled(of_booking uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM commissions WHERE booking_id = of_booking AND settlement_id IS NOT NULL)
$$;
CREATE FUNCTION check_cash_correction() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE of_booking uuid;
BEGIN
  SELECT booking_id INTO of_booking FROM cash_collections WHERE id = NEW.collection_id;
  PERFORM 1 FROM cash_dues WHERE booking_id = of_booking FOR UPDATE;
  -- A payout that is being made at this moment comes first or sees the correction.
  PERFORM 1 FROM commissions WHERE booking_id = of_booking ORDER BY id FOR UPDATE;
  IF cash_is_settled(of_booking) THEN
    RAISE EXCEPTION 'this cash is already in a statement' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cash_correction_allowed BEFORE INSERT ON cash_corrections FOR EACH ROW EXECUTE FUNCTION check_cash_correction();

CREATE OR REPLACE FUNCTION check_cash_collection() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE due numeric;
BEGIN
  SELECT amount_due INTO due FROM cash_dues WHERE booking_id = NEW.booking_id FOR UPDATE;
  IF NEW.amount_collected + (SELECT amount_collected FROM cash_balances WHERE booking_id = NEW.booking_id) > due THEN
    RAISE EXCEPTION 'more cash than is due' USING ERRCODE = 'check_violation';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM bookings b JOIN trips t ON t.id = b.trip_id WHERE b.id = NEW.booking_id AND b.status IN ('CONFIRMED','COMPLETED')
                 AND t.status IN ('IN_PROGRESS','COMPLETED')) THEN
    RAISE EXCEPTION 'cash is collected on the trip' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION check_no_show() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE trip_status text;
BEGIN
  SELECT status INTO trip_status FROM trips WHERE id = NEW.trip_id;
  IF OLD.status = 'NO_SHOW' THEN
    IF NEW.status <> 'CONFIRMED' OR trip_status <> 'IN_PROGRESS' THEN
      RAISE EXCEPTION 'did not come can be taken back only during the trip' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF NOT (OLD.status = 'CONFIRMED' AND trip_status = 'IN_PROGRESS'
          OR OLD.status = 'COMPLETED' AND trip_status = 'COMPLETED' AND NEW.payment_method = 'CASH') THEN
    RAISE EXCEPTION 'did not come needs a trip that is on the road' USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM tickets WHERE booking_id = NEW.id AND status = 'BOARDED')
     OR EXISTS (SELECT 1 FROM cash_balances WHERE booking_id = NEW.id AND amount_collected > 0) THEN
    RAISE EXCEPTION 'who boarded or paid the driver did come' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
