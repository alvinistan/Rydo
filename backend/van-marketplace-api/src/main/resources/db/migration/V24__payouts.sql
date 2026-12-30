-- Money that arrives from the payment company, payout statements and bank transfers to companies.
-- Follows docs/database/design/schema.sql. Cash follows later.

CREATE TABLE gateway_deposits (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  provider text NOT NULL,
  provider_reference text NOT NULL,
  gross_amount numeric(12,2) NOT NULL,
  fee_amount numeric(12,2) NOT NULL CHECK (fee_amount >= 0),
  refund_amount numeric(12,2) NOT NULL DEFAULT 0 CHECK (refund_amount >= 0),
  net_amount numeric(12,2) NOT NULL,
  received_on date NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, provider_reference),
  CHECK (net_amount = gross_amount - fee_amount - refund_amount)
);
COMMENT ON TABLE gateway_deposits IS 'Money the payment gateway sent to the bank account of the platform, matched with the bank statement. Owners are paid only from payments that are in a deposit.';

ALTER TABLE payments ADD COLUMN gateway_deposit_id uuid REFERENCES gateway_deposits;
ALTER TABLE payments ADD COLUMN gateway_fee numeric(12,2) CHECK (gateway_fee >= 0);
CREATE INDEX payments_deposit_idx ON payments (gateway_deposit_id);
CREATE INDEX payments_without_deposit_idx ON payments (created_at) WHERE gateway_deposit_id IS NULL;
COMMENT ON COLUMN payments.gateway_fee IS 'Its part of the fee of the deposit. The platform pays it from its commission.';

-- A deposit is what it says: exactly these payments, less the fee and the refunds.
CREATE FUNCTION check_deposit_total() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF (SELECT COALESCE(sum(amount), 0) FROM payments WHERE gateway_deposit_id = NEW.id) <> NEW.gross_amount THEN
    RAISE EXCEPTION 'the payments do not add up to the deposit' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER deposit_adds_up AFTER INSERT ON gateway_deposits DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION check_deposit_total();
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON gateway_deposits FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON gateway_deposits EXECUTE FUNCTION forbid_change();

CREATE FUNCTION protect_payment_deposit() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.gateway_deposit_id IS NOT NULL OR NEW.status NOT IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED')
     OR NEW.provider <> (SELECT provider FROM gateway_deposits WHERE id = NEW.gateway_deposit_id)
     OR EXISTS (SELECT 1 FROM gateway_deposits WHERE id = NEW.gateway_deposit_id AND created_at < now()) THEN
    RAISE EXCEPTION 'this payment cannot join this deposit' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER payment_deposit_protected BEFORE UPDATE OF gateway_deposit_id ON payments
  FOR EACH ROW WHEN (NEW.gateway_deposit_id IS DISTINCT FROM OLD.gateway_deposit_id) EXECUTE FUNCTION protect_payment_deposit();

CREATE TABLE settlements (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  service text NOT NULL DEFAULT 'VAN' CHECK (service IN ('VAN','CAR_SHARING')),
  period daterange NOT NULL CHECK (NOT isempty(period)),
  customer_amount numeric(12,2) NOT NULL DEFAULT 0,
  commission_amount numeric(12,2) NOT NULL DEFAULT 0,
  transferred_amount numeric(12,2) NOT NULL DEFAULT 0,
  cash_amount numeric(12,2) NOT NULL DEFAULT 0,
  carried_from_id uuid UNIQUE REFERENCES settlements,
  carried_amount numeric(12,2) NOT NULL DEFAULT 0,
  net_amount numeric(12,2) GENERATED ALWAYS AS (customer_amount - commission_amount + transferred_amount - cash_amount + carried_amount) STORED,
  status text NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','APPROVED','PAID','CARRIED','CANCELLED')),
  payout_rule_id uuid NOT NULL REFERENCES business_rules, payout_on date NOT NULL,
  approved_by uuid REFERENCES users, paid_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, owner_id),
  CHECK ((carried_from_id IS NULL) = (carried_amount = 0)),
  CHECK (status NOT IN ('APPROVED','PAID') OR net_amount > 0),
  CHECK ((status = 'PAID') = (paid_at IS NOT NULL)),
  EXCLUDE USING gist (owner_id WITH =, service WITH =, period WITH &&) WHERE (status <> 'CANCELLED')
);
COMMENT ON TABLE settlements IS 'The payout statement of one owner for one period. Its amounts are frozen once it leaves DRAFT.';
COMMENT ON COLUMN settlements.service IS 'The two services have their own payout rules and their own statements.';
COMMENT ON COLUMN settlements.transferred_amount IS 'Earnings that came with customers moved to this company, minus those that left with customers moved away.';
COMMENT ON COLUMN settlements.cash_amount IS 'Price of cash bookings in this statement. The owner already has this money.';
COMMENT ON COLUMN settlements.carried_amount IS 'Balance of the earlier CARRIED statement. Negative when the owner owes the platform.';
COMMENT ON COLUMN settlements.status IS 'CARRIED: too small or negative, so it moves to the next statement.';
COMMENT ON COLUMN settlements.approved_by IS 'Null when the payout rule approves automatically.';

CREATE TABLE payout_files (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  transfer_count int NOT NULL CHECK (transfer_count > 0),
  total_amount numeric(12,2) NOT NULL CHECK (total_amount > 0),
  created_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE payout_files IS 'Lists of bank transfers that an admin gives to the bank. Each transfer is in one file, so it cannot be sent twice.';

CREATE TABLE payout_runs (
  service text NOT NULL CHECK (service IN ('VAN','CAR_SHARING')),
  run_on date NOT NULL,
  finished_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (service, run_on)
);
COMMENT ON TABLE payout_runs IS 'Days for which the payout run is complete. A day that was missed is made up for.';

CREATE TABLE payouts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  settlement_id uuid NOT NULL,
  owner_id uuid NOT NULL,
  bank_account_id uuid NOT NULL,
  amount numeric(12,2) NOT NULL CHECK (amount > 0),
  status text NOT NULL DEFAULT 'CREATED' CHECK (status IN ('CREATED','SENT','PAID','RETURNED')),
  channel text NOT NULL,
  reference text NOT NULL UNIQUE,
  bank_reference text,
  failure_reason text,
  sent_at timestamptz, finished_at timestamptz,
  file_id uuid REFERENCES payout_files,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (settlement_id, owner_id) REFERENCES settlements (id, owner_id),
  FOREIGN KEY (bank_account_id, owner_id) REFERENCES owner_bank_accounts (id, owner_id),
  CHECK (status <> 'RETURNED' OR failure_reason IS NOT NULL)
);
CREATE UNIQUE INDEX one_live_payout_per_settlement ON payouts (settlement_id) WHERE status <> 'RETURNED';
CREATE INDEX payouts_bank_account_idx ON payouts (bank_account_id);
COMMENT ON TABLE payouts IS 'Bank transfers to owners. A transfer that the bank returns stays on record, and the next attempt is a new row.';

ALTER TABLE commissions ADD COLUMN settlement_id uuid REFERENCES settlements;
CREATE INDEX commissions_settlement_idx ON commissions (settlement_id);
CREATE INDEX commissions_open_idx ON commissions (owner_id) WHERE settlement_id IS NULL;
COMMENT ON COLUMN commissions.settlement_id IS 'The payout statement that holds this line. Everything else of a line never changes.';

-- One answer for the statement, for the page of the company and for the check below.
CREATE FUNCTION earning_state(of_booking uuid, hours_after_trip numeric, moment timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN b.status NOT IN ('COMPLETED','NO_SHOW','CANCELLED') OR (b.status <> 'CANCELLED' AND (t.actual_completed_at IS NULL
      OR t.actual_completed_at + make_interval(secs => hours_after_trip::float8 * 3600) > moment)) THEN 'TRIP_NOT_FINISHED'
    WHEN EXISTS (SELECT 1 FROM payments p WHERE p.booking_id = b.id AND p.gateway_deposit_id IS NULL
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED'))
      OR (b.payment_method = 'ONLINE' AND NOT EXISTS (SELECT 1 FROM payments p WHERE p.booking_id = b.id
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED'))) THEN 'MONEY_ON_THE_WAY'
    ELSE 'READY' END
  FROM bookings b JOIN trips t ON t.id = b.trip_id WHERE b.id = of_booking
$$;
COMMENT ON FUNCTION earning_state IS 'READY when the trip is over and the money of the customer is in the bank of the platform.';

DROP TRIGGER append_only ON commissions;
CREATE FUNCTION protect_commission() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE p settlements; hours numeric;
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.settlement_id IS NOT NULL THEN
      RAISE EXCEPTION 'a line joins a statement later' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF TG_OP = 'DELETE' OR to_jsonb(NEW) - 'settlement_id' <> to_jsonb(OLD) - 'settlement_id' THEN
    RAISE EXCEPTION 'commissions is append-only' USING ERRCODE = 'restrict_violation';
  END IF;
  IF OLD.settlement_id IS NOT NULL THEN
    IF NEW.settlement_id IS NOT NULL OR (SELECT status FROM settlements WHERE id = OLD.settlement_id) <> 'DRAFT' THEN
      RAISE EXCEPTION 'this amount is already in a statement' USING ERRCODE = 'restrict_violation';
    END IF;
    RETURN NEW;
  END IF;
  SELECT * INTO p FROM settlements WHERE id = NEW.settlement_id FOR UPDATE;
  SELECT (value->>'hoursAfterTrip')::numeric INTO hours FROM business_rules WHERE id = p.payout_rule_id;
  IF p.status <> 'DRAFT' OR p.owner_id IS DISTINCT FROM NEW.owner_id OR p.service <> 'VAN' THEN
    RAISE EXCEPTION 'only an open statement of the same owner can take this amount' USING ERRCODE = 'check_violation';
  END IF;
  CASE earning_state(NEW.booking_id, hours, now())
    WHEN 'TRIP_NOT_FINISHED' THEN RAISE EXCEPTION 'the trip is not finished' USING ERRCODE = 'check_violation';
    WHEN 'MONEY_ON_THE_WAY' THEN RAISE EXCEPTION 'the money of the customer has not arrived' USING ERRCODE = 'check_violation';
    ELSE NULL;
  END CASE;
  RETURN NEW;
END $$;
CREATE TRIGGER commission_protected BEFORE INSERT OR UPDATE OR DELETE ON commissions
  FOR EACH ROW EXECUTE FUNCTION protect_commission();

-- The totals of a statement must equal its lines, and nothing changes after it is closed.
CREATE FUNCTION protect_settlement() RETURNS trigger LANGUAGE plpgsql AS $$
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
  IF NEW.status = 'CANCELLED' AND EXISTS (SELECT 1 FROM commissions WHERE settlement_id = NEW.id) THEN
    RAISE EXCEPTION 'release the lines of the statement first' USING ERRCODE = 'check_violation';
  END IF;
  IF OLD.status = 'DRAFT' AND NEW.status <> 'CANCELLED' THEN
    SELECT COALESCE(sum(c.customer_amount), 0) customers, COALESCE(sum(c.transferred_amount), 0) transferred,
           COALESCE(sum(c.commission_amount), 0) commission,
           COALESCE(sum(c.cash_amount), 0) cash
      INTO sums FROM commissions c WHERE c.settlement_id = NEW.id;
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
CREATE TRIGGER settlement_protected BEFORE INSERT OR UPDATE OR DELETE ON settlements
  FOR EACH ROW EXECUTE FUNCTION protect_settlement();

-- Money leaves only for an approved statement, in full, to a verified account of the same owner.
CREATE FUNCTION protect_payout() RETURNS trigger LANGUAGE plpgsql AS $$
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
  IF NEW.status <> OLD.status AND (OLD.status, NEW.status) NOT IN (('CREATED','SENT'),('CREATED','RETURNED'),('SENT','PAID'),('SENT','RETURNED'),('PAID','RETURNED')) THEN
    RAISE EXCEPTION 'a payout cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER payout_protected BEFORE INSERT OR UPDATE OR DELETE ON payouts FOR EACH ROW EXECUTE FUNCTION protect_payout();
