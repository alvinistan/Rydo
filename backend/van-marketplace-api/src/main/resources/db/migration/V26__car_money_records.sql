-- Commission and earnings of each booking of a shared car. Follows docs/database/design/car-sharing.sql.

ALTER TABLE ledger_entries DROP CONSTRAINT ledger_entries_account_check;
ALTER TABLE ledger_entries ADD CONSTRAINT ledger_entries_account_check CHECK (account IN ('PROVIDER_CLEARING','CUSTOMER_PREPAYMENT','OWNER_PAYABLE',
  'PLATFORM_COMMISSION','PLATFORM_DIFFERENCE','DIFFERENCE_HELD','GATEWAY_FEES','PASSENGER_REFUNDS','CASH_WITH_OWNER','OWNER_RECEIVABLE','BANK','SERVICE_FEES'));

CREATE TABLE cs_money_lines (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES cs_bookings,
  owner_id uuid NOT NULL REFERENCES owners,
  entry text NOT NULL CHECK (entry IN ('BOOKING','REFUND')),
  refund_id uuid UNIQUE REFERENCES refunds,
  customer_amount numeric(12,2) NOT NULL,
  fee_amount numeric(12,2) NOT NULL DEFAULT 0,
  commission_amount numeric(12,2) NOT NULL,
  owner_amount numeric(12,2) GENERATED ALWAYS AS (customer_amount - fee_amount - commission_amount) STORED,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (CASE entry WHEN 'BOOKING' THEN customer_amount > 0 AND commission_amount >= 0 AND fee_amount >= 0 AND refund_id IS NULL
                    ELSE customer_amount < 0 AND commission_amount <= 0 AND fee_amount <= 0 AND refund_id IS NOT NULL END)
);
CREATE UNIQUE INDEX cs_one_commission_per_booking ON cs_money_lines (booking_id) WHERE entry = 'BOOKING';
CREATE INDEX cs_money_lines_owner_idx ON cs_money_lines (owner_id);
COMMENT ON COLUMN cs_money_lines.fee_amount IS 'The part of customer_amount that is the service fee. It belongs to the platform.';
COMMENT ON TABLE cs_money_lines IS 'What each booking brings to the owner and the platform. Kept apart from the commissions of the van services. Append-only.';

CREATE FUNCTION cs_check_money() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE k cs_bookings; percent numeric; fare numeric; fee numeric; commission numeric;
BEGIN
  SELECT * INTO k FROM cs_bookings WHERE id = NEW.booking_id;
  SELECT (value->>'percent')::numeric INTO percent FROM business_rules WHERE id = k.commission_rule_id;
  SELECT sum(customer_amount - fee_amount), sum(fee_amount), sum(commission_amount) INTO fare, fee, commission FROM cs_money_lines WHERE booking_id = k.id;
  IF NEW.owner_id <> (SELECT owner_id FROM cs_trips WHERE id = k.trip_id) OR fare < 0 OR fee < 0 OR commission <> round(fare * percent / 100, 2)
     OR NOT EXISTS (SELECT 1 FROM cs_money_lines WHERE booking_id = k.id AND entry = 'BOOKING' AND fee_amount = k.passenger_fee AND customer_amount = k.fare_amount + k.passenger_fee)
     OR (NEW.entry = 'REFUND' AND NOT EXISTS (SELECT 1 FROM refunds r JOIN payments p ON p.id = r.payment_id
         WHERE r.id = NEW.refund_id AND p.cs_booking_id = k.id AND r.amount = -NEW.customer_amount)) THEN
    RAISE EXCEPTION 'the money lines do not match the booking' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
-- Bookings that were paid before this table existed. None of them could be cancelled.
INSERT INTO cs_money_lines (booking_id, owner_id, entry, customer_amount, fee_amount, commission_amount)
SELECT b.id, t.owner_id, 'BOOKING', b.fare_amount + b.passenger_fee, b.passenger_fee, round(b.fare_amount * (r.value->>'percent')::numeric / 100, 2)
FROM cs_bookings b JOIN cs_trips t ON t.id = b.trip_id JOIN business_rules r ON r.id = b.commission_rule_id
WHERE b.status IN ('CONFIRMED','COMPLETED','NO_SHOW');

CREATE CONSTRAINT TRIGGER cs_money_matches AFTER INSERT ON cs_money_lines DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION cs_check_money();
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON cs_money_lines FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON cs_money_lines EXECUTE FUNCTION forbid_change();
