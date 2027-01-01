-- An admin decides a complaint about a shared car: what goes back, and whether the owner or the platform pays for it.
-- Follows docs/database/design/car-sharing.sql.

ALTER TABLE cs_money_lines DROP CONSTRAINT cs_money_lines_entry_check, DROP CONSTRAINT cs_money_lines_check;
ALTER TABLE cs_money_lines
  ADD CONSTRAINT cs_money_lines_entry_check CHECK (entry IN ('BOOKING','REFUND','COMPLAINT')),
  ADD CONSTRAINT cs_money_lines_check CHECK (CASE entry
    WHEN 'BOOKING' THEN customer_amount > 0 AND commission_amount >= 0 AND fee_amount >= 0 AND refund_id IS NULL
    WHEN 'REFUND' THEN customer_amount < 0 AND commission_amount <= 0 AND fee_amount <= 0 AND refund_id IS NOT NULL
    ELSE customer_amount < 0 AND commission_amount = 0 AND fee_amount IN (0, customer_amount) AND refund_id IS NOT NULL END);
COMMENT ON COLUMN cs_money_lines.fee_amount IS 'The part of customer_amount that is the service fee. It belongs to the platform. In a COMPLAINT line: everything when the platform pays, 0 when the owner does.';

CREATE OR REPLACE FUNCTION cs_check_money() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE k cs_bookings; percent numeric; fare numeric; fee numeric; commission numeric;
BEGIN
  SELECT * INTO k FROM cs_bookings WHERE id = NEW.booking_id;
  SELECT (value->>'percent')::numeric INTO percent FROM business_rules WHERE id = k.commission_rule_id;
  SELECT sum(customer_amount - fee_amount), sum(fee_amount), sum(commission_amount) INTO fare, fee, commission
    FROM cs_money_lines WHERE booking_id = k.id AND entry <> 'COMPLAINT';
  IF NEW.owner_id <> (SELECT owner_id FROM cs_trips WHERE id = k.trip_id) OR fare < 0 OR fee < 0 OR commission <> round(fare * percent / 100, 2)
     OR NOT EXISTS (SELECT 1 FROM cs_money_lines WHERE booking_id = k.id AND entry = 'BOOKING' AND fee_amount = k.passenger_fee AND customer_amount = k.fare_amount + k.passenger_fee)
     OR (NEW.entry <> 'BOOKING' AND NOT EXISTS (SELECT 1 FROM refunds r JOIN payments p ON p.id = r.payment_id
         WHERE r.id = NEW.refund_id AND p.cs_booking_id = k.id AND r.amount = -NEW.customer_amount AND (r.reason = 'COMPLAINT') = (NEW.entry = 'COMPLAINT'))) THEN
    RAISE EXCEPTION 'the money lines do not match the booking' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;

ALTER TABLE support_tickets DROP CONSTRAINT support_tickets_check1;
ALTER TABLE support_tickets ADD CONSTRAINT support_tickets_refund_check CHECK ((refund_id IS NULL) = (refund_payer IS NULL)
  AND (refund_id IS NULL OR (status = 'CLOSED' AND (booking_id IS NOT NULL OR (cs_booking_id IS NOT NULL AND side = 'PASSENGER')))));
COMMENT ON COLUMN support_tickets.refund_payer IS 'COMPANY: the company of the van, or the owner of the shared car.';
