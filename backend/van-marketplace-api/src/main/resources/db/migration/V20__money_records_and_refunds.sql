-- Where the money of each booking goes: the one commission, the earnings of the company, moves and refunds.
-- Follows docs/database/design/schema.sql. Cash, deposits of the gateway, payouts and giving out the price difference follow later.

CREATE TABLE commissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  line_no bigint GENERATED ALWAYS AS IDENTITY,
  booking_id uuid NOT NULL REFERENCES bookings,
  owner_id uuid REFERENCES owners,
  entry text NOT NULL CHECK (entry IN ('BOOKING','TRANSFER_OUT','TRANSFER_IN','DIFFERENCE','DIFFERENCE_SHARE','REFUND')),
  booking_transfer_id uuid REFERENCES booking_transfers,
  rule_id uuid NOT NULL REFERENCES business_rules,
  customer_amount numeric(12,2) NOT NULL DEFAULT 0,
  commission_amount numeric(12,2) NOT NULL DEFAULT 0,
  transferred_amount numeric(12,2) NOT NULL DEFAULT 0,
  held_amount numeric(12,2) NOT NULL DEFAULT 0,
  platform_amount numeric(12,2) NOT NULL DEFAULT 0,
  cash_amount numeric(12,2) NOT NULL DEFAULT 0,
  provider_net numeric(12,2) NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT line_adds_up CHECK (provider_net = customer_amount - commission_amount + transferred_amount),
  CONSTRAINT commission_only_with_customer_money CHECK (entry IN ('BOOKING','REFUND') OR (customer_amount = 0 AND commission_amount = 0)),
  CONSTRAINT line_has_its_transfer CHECK ((entry IN ('BOOKING','REFUND')) OR booking_transfer_id IS NOT NULL),
  CONSTRAINT line_shape CHECK (CASE entry
    WHEN 'BOOKING' THEN owner_id IS NOT NULL AND transferred_amount = 0 AND held_amount = 0 AND platform_amount = 0
    WHEN 'TRANSFER_OUT' THEN owner_id IS NOT NULL AND transferred_amount <= 0 AND held_amount = 0 AND platform_amount = 0
    WHEN 'TRANSFER_IN' THEN owner_id IS NOT NULL AND transferred_amount >= 0 AND held_amount = 0 AND platform_amount = 0
    WHEN 'DIFFERENCE' THEN owner_id IS NULL AND held_amount <> 0 AND platform_amount = 0
    WHEN 'DIFFERENCE_SHARE' THEN held_amount = 0 AND (owner_id IS NULL) = (platform_amount <> 0)
    ELSE owner_id IS NOT NULL AND customer_amount < 0 AND commission_amount <= 0 AND platform_amount = 0 END)
);
CREATE UNIQUE INDEX one_commission_per_booking ON commissions (booking_id) WHERE entry = 'BOOKING';
CREATE UNIQUE INDEX one_move_per_transfer ON commissions (booking_transfer_id, entry) WHERE entry IN ('TRANSFER_OUT','TRANSFER_IN');
CREATE INDEX commissions_owner_idx ON commissions (owner_id);
CREATE INDEX commissions_booking_idx ON commissions (booking_id, line_no);
COMMENT ON TABLE commissions IS 'The money trail of each booking, line by line. BOOKING takes the commission, once. TRANSFER_OUT and TRANSFER_IN move the earnings to the receiving company, DIFFERENCE holds what is left, DIFFERENCE_SHARE gives it out under the policy, REFUND takes back what the customer got back. Lines are never edited.';
COMMENT ON COLUMN commissions.owner_id IS 'The company whose earnings the line changes. Null for lines of the platform.';
COMMENT ON COLUMN commissions.rule_id IS 'The commission rule of the booking, or for DIFFERENCE_SHARE the policy that was applied.';
COMMENT ON COLUMN commissions.held_amount IS 'Change of the difference that is held and belongs to nobody yet.';
COMMENT ON COLUMN commissions.platform_amount IS 'Part of the difference that the platform keeps.';
COMMENT ON COLUMN commissions.provider_net IS 'Change of the earnings of that company.';
COMMENT ON COLUMN commissions.cash_amount IS 'For cash bookings, what that company collects itself.';

CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON commissions FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON commissions EXECUTE FUNCTION forbid_change();

CREATE TABLE ledger_entries (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  transaction_id uuid NOT NULL,
  account text NOT NULL CHECK (account IN ('PROVIDER_CLEARING','CUSTOMER_PREPAYMENT','OWNER_PAYABLE','PLATFORM_COMMISSION','PLATFORM_DIFFERENCE','DIFFERENCE_HELD','GATEWAY_FEES','PASSENGER_REFUNDS','CASH_WITH_OWNER','OWNER_RECEIVABLE','BANK')),
  owner_id uuid REFERENCES owners,
  booking_id uuid REFERENCES bookings,
  amount numeric(12,2) NOT NULL CHECK (amount <> 0),
  description text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ledger_entries_transaction_idx ON ledger_entries (transaction_id);
CREATE INDEX ledger_entries_owner_idx ON ledger_entries (owner_id, account);
COMMENT ON TABLE ledger_entries IS 'Append-only double-entry ledger. Debits are positive, credits negative, and every transaction sums to zero.';

CREATE FUNCTION check_ledger_balanced() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF (SELECT sum(amount) FROM ledger_entries WHERE transaction_id = NEW.transaction_id) <> 0 THEN
    RAISE EXCEPTION 'ledger transaction does not balance' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER ledger_balanced AFTER INSERT ON ledger_entries DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION check_ledger_balanced();
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON ledger_entries FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON ledger_entries EXECUTE FUNCTION forbid_change();

CREATE TABLE refunds (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  payment_id uuid NOT NULL REFERENCES payments,
  amount numeric(12,2) NOT NULL CHECK (amount > 0),
  reason text NOT NULL CHECK (reason IN ('PASSENGER_CANCELLED','MOVE_REFUSED','TRIP_CANCELLED','PAID_TWICE','PAID_TOO_LATE','WRONG_AMOUNT')),
  status text NOT NULL DEFAULT 'REQUESTED' CHECK (status IN ('REQUESTED','APPROVED','SENT','SUCCEEDED','FAILED','REJECTED')),
  provider_reference text,
  requested_by uuid REFERENCES users, approved_by uuid REFERENCES users,
  sent_at timestamptz, finished_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((status = 'SUCCEEDED') = (finished_at IS NOT NULL))
);
CREATE INDEX refunds_payment_idx ON refunds (payment_id);
CREATE INDEX refunds_open_idx ON refunds (created_at) WHERE status NOT IN ('SUCCEEDED','REJECTED');
COMMENT ON TABLE refunds IS 'Full or partial refunds. Together they cannot exceed the payment.';
COMMENT ON COLUMN refunds.approved_by IS 'Null when the terms of the booking say what goes back. Then nobody has to approve it.';

CREATE FUNCTION check_refund_total() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE paid numeric; other numeric;
BEGIN
  IF NEW.status IN ('FAILED','REJECTED') THEN RETURN NEW; END IF;
  SELECT amount INTO paid FROM payments WHERE id = NEW.payment_id FOR NO KEY UPDATE;
  SELECT COALESCE(sum(amount), 0) INTO other FROM refunds
    WHERE payment_id = NEW.payment_id AND id <> NEW.id AND status NOT IN ('FAILED','REJECTED');
  IF other + NEW.amount > paid THEN
    RAISE EXCEPTION 'refunds exceed the payment' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER refund_total BEFORE INSERT OR UPDATE ON refunds FOR EACH ROW EXECUTE FUNCTION check_refund_total();

-- The amount never changes, and money that has arrived is never taken back.
CREATE FUNCTION protect_refund() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'refunds are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF (NEW.payment_id, NEW.amount, NEW.reason, NEW.requested_by, NEW.created_at) IS DISTINCT FROM (OLD.payment_id, OLD.amount, OLD.reason, OLD.requested_by, OLD.created_at) THEN
    RAISE EXCEPTION 'a refund cannot be changed' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.status <> OLD.status AND (OLD.status, NEW.status) NOT IN (('REQUESTED','APPROVED'),('REQUESTED','REJECTED'),('APPROVED','SENT'),
      ('SENT','SUCCEEDED'),('SENT','FAILED'),('FAILED','APPROVED')) THEN
    RAISE EXCEPTION 'a refund cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER refund_protected BEFORE UPDATE OR DELETE ON refunds FOR EACH ROW EXECUTE FUNCTION protect_refund();

-- What a moved booking leaves for the new company is read from its money lines now.
CREATE OR REPLACE FUNCTION check_booking_transfer() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE k bookings; rest numeric; own_price numeric; seats int; first_company uuid; receiver uuid;
BEGIN
  SELECT * INTO k FROM bookings WHERE id = NEW.booking_id FOR UPDATE;
  IF k.trip_id <> NEW.from_trip_id OR k.booking_type <> 'SEAT' OR k.status <> 'CONFIRMED' THEN
    RAISE EXCEPTION 'only a confirmed seat booking of this trip can move' USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM trip_transfers WHERE id = NEW.transfer_id AND requested_as = 'CUSTOMER' AND requested_by <> k.passenger_id) THEN
    RAISE EXCEPTION 'customers can move only their own booking' USING ERRCODE = 'check_violation';
  END IF;
  SELECT count(*) INTO seats FROM booking_seats WHERE booking_id = k.id AND trip_id = NEW.from_trip_id AND released_at IS NULL;
  SELECT sum(customer_amount - commission_amount) INTO rest FROM commissions WHERE booking_id = k.id;
  SELECT owner_id INTO first_company FROM trips WHERE id = k.original_trip_id;
  SELECT owner_id, seat_price * seats INTO receiver, own_price FROM trips WHERE id = NEW.to_trip_id;
  -- A company that moves its own customer to another of its vans keeps its earnings.
  IF NEW.seat_count <> seats OR NEW.customer_amount <> k.fare_amount OR NEW.receiver_list_amount <> own_price
     OR NEW.provider_amount IS DISTINCT FROM (CASE WHEN receiver = first_company THEN rest ELSE LEAST(own_price, rest) END)
     OR NEW.difference_amount <> rest - NEW.provider_amount THEN
    RAISE EXCEPTION 'the amounts do not follow the booking and its one commission' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;

-- At the end of every transaction the lines of a booking must add up to the booking.
CREATE FUNCTION check_money_trail() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE k bookings; m booking_transfers; now_with uuid; first_company uuid;
        percent numeric; paid numeric; fee numeric; held numeric; kept numeric;
        rest numeric; earns numeric; difference numeric;
BEGIN
  SELECT * INTO k FROM bookings WHERE id = NEW.booking_id;
  SELECT (value->>'percent')::numeric INTO percent FROM business_rules WHERE id = k.commission_rule_id;
  SELECT owner_id INTO first_company FROM trips WHERE id = k.original_trip_id;
  SELECT owner_id INTO now_with FROM trips WHERE id = k.trip_id;
  SELECT x.* INTO m FROM booking_transfers x JOIN trip_transfers t ON t.id = x.transfer_id
    JOIN commissions c ON c.booking_transfer_id = x.id AND c.entry = 'TRANSFER_IN' WHERE x.booking_id = k.id ORDER BY c.line_no DESC LIMIT 1;
  IF (SELECT count(*) FROM booking_transfers WHERE booking_id = k.id) * 2 <>
     (SELECT count(*) FROM commissions WHERE booking_id = k.id AND entry IN ('TRANSFER_OUT','TRANSFER_IN')) OR m.to_trip_id <> k.trip_id THEN
    RAISE EXCEPTION 'the earnings did not move with the customer' USING ERRCODE = 'check_violation';
  END IF;
  SELECT sum(customer_amount), sum(commission_amount), sum(held_amount), sum(platform_amount) INTO paid, fee, held, kept
    FROM commissions WHERE booking_id = k.id;
  IF NOT EXISTS (SELECT 1 FROM commissions WHERE booking_id = k.id AND entry = 'BOOKING' AND owner_id = first_company
                 AND customer_amount = k.fare_amount AND commission_amount = round(k.fare_amount * percent / 100, 2))
     OR EXISTS (SELECT 1 FROM commissions WHERE booking_id = k.id AND entry <> 'DIFFERENCE_SHARE' AND rule_id <> k.commission_rule_id)
     OR paid < 0 OR fee <> round(paid * percent / 100, 2) THEN
    RAISE EXCEPTION 'the commission does not follow the booking' USING ERRCODE = 'check_violation';
  END IF;
  rest := paid - fee;
  earns := rest;
  IF m.id IS NOT NULL AND m.difference_amount > 0 THEN
    earns := round(rest * m.provider_amount / (m.provider_amount + m.difference_amount), 2);
  END IF;
  difference := rest - earns;
  IF held <> difference OR kept <> 0 THEN
    -- The payout migration adds how it is given out.
    RAISE EXCEPTION 'the difference must stay held until the trip is finished and the policy decides' USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM (SELECT owner_id, sum(provider_net) net, sum(cash_amount) cash FROM commissions
                               WHERE booking_id = k.id AND owner_id IS NOT NULL GROUP BY 1) o
                WHERE o.net <> (CASE WHEN o.owner_id = now_with THEN earns ELSE 0 END)
                   OR o.cash <> (CASE WHEN o.owner_id = now_with AND k.payment_method = 'CASH' THEN paid ELSE 0 END)) THEN
    RAISE EXCEPTION 'the money trail does not match the booking' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;

-- Bookings that were paid before this table existed. Moving passengers was switched off, so none of them has moved.
INSERT INTO commissions (booking_id, owner_id, entry, rule_id, customer_amount, commission_amount, provider_net)
SELECT k.id, t.owner_id, 'BOOKING', k.commission_rule_id, k.fare_amount, x.fee, k.fare_amount - x.fee
FROM bookings k JOIN trips t ON t.id = k.original_trip_id JOIN business_rules r ON r.id = k.commission_rule_id
CROSS JOIN LATERAL (SELECT round(k.fare_amount * (r.value->>'percent')::numeric / 100, 2) AS fee) x
WHERE k.status IN ('CONFIRMED','COMPLETED','NO_SHOW') AND NOT EXISTS (SELECT 1 FROM booking_transfers m WHERE m.booking_id = k.id);

CREATE CONSTRAINT TRIGGER money_trail_matches AFTER INSERT ON commissions DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION check_money_trail();
CREATE CONSTRAINT TRIGGER transfer_moves_money AFTER INSERT ON booking_transfers DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION check_money_trail();
