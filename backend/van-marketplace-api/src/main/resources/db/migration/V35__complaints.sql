-- An admin decides a complaint: what goes back to the passenger, and whether the company or the platform pays for it.
-- Follows docs/database/design/schema.sql.

ALTER TABLE refunds DROP CONSTRAINT refunds_reason_check;
ALTER TABLE refunds ADD CONSTRAINT refunds_reason_check CHECK (reason IN
  ('PASSENGER_CANCELLED','MOVE_REFUSED','TRIP_CANCELLED','PAID_TWICE','PAID_TOO_LATE','WRONG_AMOUNT','COMPLAINT'));

ALTER TABLE ledger_entries DROP CONSTRAINT ledger_entries_account_check;
ALTER TABLE ledger_entries ADD CONSTRAINT ledger_entries_account_check CHECK (account IN ('PROVIDER_CLEARING','CUSTOMER_PREPAYMENT','OWNER_PAYABLE',
  'PLATFORM_COMMISSION','PLATFORM_DIFFERENCE','DIFFERENCE_HELD','GATEWAY_FEES','PASSENGER_REFUNDS','CASH_WITH_OWNER','OWNER_RECEIVABLE','BANK','SERVICE_FEES','COMPLAINT_COSTS'));

ALTER TABLE support_tickets ADD COLUMN refund_id uuid UNIQUE REFERENCES refunds, ADD COLUMN refund_payer text CHECK (refund_payer IN ('COMPANY','PLATFORM'));
ALTER TABLE support_tickets ADD CHECK ((refund_id IS NULL) = (refund_payer IS NULL) AND (refund_id IS NULL OR (booking_id IS NOT NULL AND status = 'CLOSED')));
COMMENT ON COLUMN support_tickets.refund_id IS 'What an admin decided to send back after a complaint.';
ALTER TABLE support_messages ADD COLUMN company boolean NOT NULL DEFAULT false;
ALTER TABLE support_messages ADD CHECK (NOT (company AND internal));
COMMENT ON COLUMN support_messages.company IS 'Written to the company of the trip too, or by it. What the person wrote is never shown to the company.';

ALTER TABLE commissions DROP CONSTRAINT commissions_entry_check, DROP CONSTRAINT line_adds_up, DROP CONSTRAINT commission_only_with_customer_money,
  DROP CONSTRAINT line_has_its_transfer, DROP CONSTRAINT line_shape;
ALTER TABLE commissions
  ADD CONSTRAINT commissions_entry_check CHECK (entry IN ('BOOKING','TRANSFER_OUT','TRANSFER_IN','DIFFERENCE','DIFFERENCE_SHARE','REFUND','COMPLAINT')),
  ADD CONSTRAINT line_adds_up CHECK (provider_net = CASE WHEN owner_id IS NULL THEN 0 ELSE customer_amount - commission_amount + transferred_amount END),
  ADD CONSTRAINT commission_only_with_customer_money CHECK (entry IN ('BOOKING','REFUND') OR (commission_amount = 0 AND (customer_amount = 0 OR entry = 'COMPLAINT'))),
  ADD CONSTRAINT line_has_its_transfer CHECK ((entry IN ('BOOKING','REFUND','COMPLAINT')) OR booking_transfer_id IS NOT NULL),
  ADD CONSTRAINT line_shape CHECK (CASE entry
    WHEN 'BOOKING' THEN owner_id IS NOT NULL AND transferred_amount = 0 AND held_amount = 0 AND platform_amount = 0
    WHEN 'TRANSFER_OUT' THEN owner_id IS NOT NULL AND transferred_amount <= 0 AND held_amount = 0 AND platform_amount = 0
    WHEN 'TRANSFER_IN' THEN owner_id IS NOT NULL AND transferred_amount >= 0 AND held_amount = 0 AND platform_amount = 0
    WHEN 'DIFFERENCE' THEN owner_id IS NULL AND held_amount <> 0 AND platform_amount = 0
    WHEN 'DIFFERENCE_SHARE' THEN held_amount = 0 AND (owner_id IS NULL) = (platform_amount <> 0)
    WHEN 'COMPLAINT' THEN customer_amount < 0 AND transferred_amount = 0 AND held_amount = 0 AND cash_amount = 0
      AND platform_amount = CASE WHEN owner_id IS NULL THEN customer_amount ELSE 0 END
    ELSE owner_id IS NOT NULL AND customer_amount < 0 AND commission_amount <= 0 AND platform_amount = 0 END);

CREATE OR REPLACE FUNCTION check_money_trail() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE k bookings; m booking_transfers; policy uuid; terms jsonb; now_with uuid; first_company uuid;
        percent numeric; paid numeric; fee numeric; held numeric; kept numeric; shares int;
        rest numeric; earns numeric; difference numeric; to_first numeric;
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
    FROM commissions WHERE booking_id = k.id AND entry <> 'COMPLAINT';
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
  to_first := 0;
  IF held <> difference THEN
    -- Given out: only after the trip, in full, and as the policy or the decision of the admin says.
    SELECT t.difference_rule_id INTO policy FROM trip_transfers t WHERE t.id = m.transfer_id;
    policy := COALESCE(policy, (SELECT rule_id FROM commissions WHERE booking_id = k.id AND entry = 'DIFFERENCE_SHARE' ORDER BY line_no DESC LIMIT 1));
    SELECT value INTO terms FROM business_rules WHERE id = policy AND rule_key = 'TRANSFER_DIFFERENCE';
    IF terms->>'method' = 'EACH_TIME' THEN
      SELECT jsonb_build_object('firstCompanyPercent', 100 - platform_percent) INTO terms FROM difference_decisions WHERE booking_transfer_id = m.id;
    END IF;
    to_first := round(difference * (terms->>'firstCompanyPercent')::numeric / 100, 2);
    IF held <> 0 OR to_first IS NULL OR k.status NOT IN ('COMPLETED','NO_SHOW','CANCELLED')
       OR EXISTS (SELECT 1 FROM commissions WHERE booking_id = k.id AND entry = 'DIFFERENCE_SHARE' AND rule_id <> policy) THEN
      RAISE EXCEPTION 'the difference must stay held until the trip is finished and the policy decides' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  IF kept <> (CASE WHEN held = difference THEN 0 ELSE difference - to_first END)
     OR EXISTS (SELECT 1 FROM (SELECT owner_id, sum(provider_net) net, sum(cash_amount) cash FROM commissions
                               WHERE booking_id = k.id AND owner_id IS NOT NULL AND entry <> 'COMPLAINT' GROUP BY 1) o
                WHERE o.net <> (CASE WHEN o.owner_id = now_with THEN earns ELSE 0 END) + (CASE WHEN o.owner_id = first_company THEN to_first ELSE 0 END)
                   OR o.cash <> (CASE WHEN o.owner_id = now_with AND k.payment_method = 'CASH' THEN paid ELSE 0 END)) THEN
    RAISE EXCEPTION 'the money trail does not match the booking' USING ERRCODE = 'check_violation';
  END IF;
  -- What went back after a complaint: exactly those refunds, paid by the company that made the trip or by the platform.
  IF (SELECT COALESCE(-sum(customer_amount), 0) FROM commissions WHERE booking_id = k.id AND entry = 'COMPLAINT')
       <> (SELECT COALESCE(sum(r.amount), 0) FROM refunds r JOIN payments p ON p.id = r.payment_id WHERE p.booking_id = k.id AND r.reason = 'COMPLAINT')
     OR EXISTS (SELECT 1 FROM commissions WHERE booking_id = k.id AND entry = 'COMPLAINT' AND owner_id <> now_with) THEN
    RAISE EXCEPTION 'a complaint does not match its refund' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
