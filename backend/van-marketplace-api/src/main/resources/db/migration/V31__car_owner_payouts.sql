-- Payouts to car owners. Follows docs/database/design/car-sharing.sql.

DROP TRIGGER append_only ON cs_money_lines;
-- Car owners are paid like the companies: same statements and transfers, but with their own rule, run and list for the bank.
ALTER TABLE cs_money_lines ADD COLUMN settlement_id uuid REFERENCES settlements;
CREATE INDEX cs_money_lines_settlement_idx ON cs_money_lines (settlement_id);
CREATE INDEX cs_money_lines_open_idx ON cs_money_lines (owner_id) WHERE settlement_id IS NULL;
COMMENT ON COLUMN cs_money_lines.settlement_id IS 'The payout statement that holds this line. Everything else of a line never changes.';

ALTER TABLE payout_files ADD COLUMN service text NOT NULL DEFAULT 'VAN' CHECK (service IN ('VAN','CAR_SHARING'));
COMMENT ON COLUMN payout_files.service IS 'Transfers to companies and to car owners are never in the same list.';

CREATE FUNCTION cs_earning_state(of_booking uuid, hours_after_trip numeric, moment timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN b.status NOT IN ('COMPLETED','NO_SHOW','CANCELLED') OR (b.status <> 'CANCELLED' AND (t.completed_at IS NULL
      OR t.completed_at + make_interval(secs => hours_after_trip::float8 * 3600) > moment)) THEN 'TRIP_NOT_FINISHED'
    WHEN EXISTS (SELECT 1 FROM payments p WHERE p.cs_booking_id = b.id AND p.gateway_deposit_id IS NULL
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED'))
      OR NOT EXISTS (SELECT 1 FROM payments p WHERE p.cs_booking_id = b.id
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED')) THEN 'MONEY_ON_THE_WAY'
    ELSE 'READY' END
  FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id WHERE b.id = of_booking
$$;
COMMENT ON FUNCTION cs_earning_state IS 'READY when the shared trip is over and the money of the passenger is in the bank of the platform.';

CREATE FUNCTION cs_protect_money_line() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE p settlements; hours numeric;
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.settlement_id IS NOT NULL THEN
      RAISE EXCEPTION 'a line joins a statement later' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF TG_OP = 'DELETE' OR to_jsonb(NEW) - '{settlement_id,owner_amount}'::text[] <> to_jsonb(OLD) - '{settlement_id,owner_amount}'::text[] THEN
    RAISE EXCEPTION 'cs_money_lines is append-only' USING ERRCODE = 'restrict_violation';
  END IF;
  IF OLD.settlement_id IS NOT NULL THEN
    IF NEW.settlement_id IS NOT NULL OR (SELECT status FROM settlements WHERE id = OLD.settlement_id) <> 'DRAFT' THEN
      RAISE EXCEPTION 'this amount is already in a statement' USING ERRCODE = 'restrict_violation';
    END IF;
    RETURN NEW;
  END IF;
  SELECT * INTO p FROM settlements WHERE id = NEW.settlement_id FOR UPDATE;
  SELECT (value->>'hoursAfterTrip')::numeric INTO hours FROM business_rules WHERE id = p.payout_rule_id;
  IF p.status <> 'DRAFT' OR p.owner_id <> NEW.owner_id OR p.service <> 'CAR_SHARING' THEN
    RAISE EXCEPTION 'only an open statement of the same owner can take this amount' USING ERRCODE = 'check_violation';
  END IF;
  CASE cs_earning_state(NEW.booking_id, hours, now())
    WHEN 'TRIP_NOT_FINISHED' THEN RAISE EXCEPTION 'the trip is not finished' USING ERRCODE = 'check_violation';
    WHEN 'MONEY_ON_THE_WAY' THEN RAISE EXCEPTION 'the money of the passenger has not arrived' USING ERRCODE = 'check_violation';
    ELSE NULL;
  END CASE;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_money_line_protected BEFORE INSERT OR UPDATE OR DELETE ON cs_money_lines
  FOR EACH ROW EXECUTE FUNCTION cs_protect_money_line();

-- As for the vans, with the lines of both services. A line joins only a statement of its own service.
CREATE OR REPLACE FUNCTION protect_settlement() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE sums record; before settlements;
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'statements are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'DRAFT' THEN
      RAISE EXCEPTION 'a statement starts as a draft' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF OLD.status <> 'DRAFT' AND to_jsonb(NEW) - '{status,paid_at,net_amount}'::text[] <> to_jsonb(OLD) - '{status,paid_at,net_amount}'::text[] THEN
    RAISE EXCEPTION 'the statement is closed' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status = OLD.status THEN RETURN NEW; END IF;
  IF (OLD.status, NEW.status) NOT IN (('DRAFT','APPROVED'),('DRAFT','CARRIED'),('DRAFT','CANCELLED'),('APPROVED','PAID'),('PAID','APPROVED')) THEN
    RAISE EXCEPTION 'a statement cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status = 'CANCELLED' AND (EXISTS (SELECT 1 FROM commissions WHERE settlement_id = NEW.id) OR EXISTS (SELECT 1 FROM cs_money_lines WHERE settlement_id = NEW.id)) THEN
    RAISE EXCEPTION 'release the lines of the statement first' USING ERRCODE = 'check_violation';
  END IF;
  IF OLD.status = 'DRAFT' AND NEW.status <> 'CANCELLED' THEN
    SELECT COALESCE(sum(c.customer_amount), 0) customers, COALESCE(sum(c.transferred_amount), 0) transferred,
           COALESCE(sum(c.commission_amount), 0) commission,
           COALESCE(sum(c.cash_amount), 0) cash
      INTO sums FROM (SELECT customer_amount, transferred_amount, commission_amount, cash_amount FROM commissions WHERE settlement_id = NEW.id
        UNION ALL SELECT customer_amount - fee_amount, 0, commission_amount, 0 FROM cs_money_lines WHERE settlement_id = NEW.id) c;
    IF (sums.customers, sums.transferred, sums.commission, sums.cash)
       <> (NEW.customer_amount, NEW.transferred_amount, NEW.commission_amount, NEW.cash_amount) THEN
      RAISE EXCEPTION 'the totals differ from the lines' USING ERRCODE = 'check_violation';
    END IF;
    SELECT * INTO before FROM settlements WHERE id = NEW.carried_from_id;
    IF NEW.carried_from_id IS NOT NULL AND (before.owner_id <> NEW.owner_id OR before.service <> NEW.service OR before.status <> 'CARRIED'
       OR before.net_amount <> NEW.carried_amount) THEN
      RAISE EXCEPTION 'the amount brought forward is wrong' USING ERRCODE = 'check_violation';
    END IF;
    IF EXISTS (SELECT 1 FROM settlements o WHERE o.owner_id = NEW.owner_id AND o.service = NEW.service AND o.id <> NEW.id AND o.status = 'CARRIED' AND o.net_amount <> 0
               AND o.id IS DISTINCT FROM NEW.carried_from_id AND NOT EXISTS (SELECT 1 FROM settlements n WHERE n.carried_from_id = o.id)) THEN
      RAISE EXCEPTION 'an earlier balance is missing' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  IF NEW.status = 'PAID' AND NOT EXISTS (SELECT 1 FROM payouts WHERE settlement_id = NEW.id AND status = 'PAID') THEN
    RAISE EXCEPTION 'no bank transfer has been paid' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION protect_payout() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE p settlements;
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'payouts are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'INSERT' THEN
    SELECT * INTO p FROM settlements WHERE id = NEW.settlement_id FOR UPDATE;
    IF NEW.status <> 'CREATED' OR p.status <> 'APPROVED' OR p.net_amount <> NEW.amount THEN
      RAISE EXCEPTION 'a payout pays one approved statement in full' USING ERRCODE = 'check_violation';
    END IF;
    IF (SELECT status FROM owner_bank_accounts WHERE id = NEW.bank_account_id FOR SHARE) <> 'VERIFIED' THEN
      RAISE EXCEPTION 'the bank account is not verified' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF (NEW.settlement_id, NEW.owner_id, NEW.bank_account_id, NEW.amount, NEW.reference)
     IS DISTINCT FROM (OLD.settlement_id, OLD.owner_id, OLD.bank_account_id, OLD.amount, OLD.reference) OR OLD.status = 'RETURNED'
     OR (OLD.file_id IS NOT NULL AND NEW.file_id IS DISTINCT FROM OLD.file_id) THEN
    RAISE EXCEPTION 'a payout cannot be changed' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.file_id IS DISTINCT FROM OLD.file_id
     AND (SELECT service FROM payout_files WHERE id = NEW.file_id) <> (SELECT service FROM settlements WHERE id = NEW.settlement_id) THEN
    RAISE EXCEPTION 'a list for the bank holds one service' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.status <> OLD.status AND (OLD.status, NEW.status) NOT IN (('CREATED','SENT'),('CREATED','RETURNED'),('SENT','PAID'),('SENT','RETURNED'),('PAID','RETURNED')) THEN
    RAISE EXCEPTION 'a payout cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
