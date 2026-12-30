-- Trips start and finish, and the price difference of a moved booking is given out afterwards. Follows docs/database/design/schema.sql.

ALTER TABLE trips ADD CONSTRAINT trip_times_follow_status CHECK (
  (status NOT IN ('IN_PROGRESS','COMPLETED') OR actual_started_at IS NOT NULL) AND (status = 'COMPLETED') = (actual_completed_at IS NOT NULL)) NOT VALID;

CREATE TABLE difference_decisions (
  booking_transfer_id uuid PRIMARY KEY REFERENCES booking_transfers,
  platform_percent numeric(5,2) NOT NULL CHECK (platform_percent BETWEEN 0 AND 100),
  decided_by uuid NOT NULL REFERENCES users,
  reason text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE difference_decisions IS 'What an admin decided about one difference when the policy is EACH_TIME. The first company gets the rest. Append-only.';
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON difference_decisions FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON difference_decisions EXECUTE FUNCTION forbid_change();

-- The money lines of a booking may now also give out its difference.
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
                               WHERE booking_id = k.id AND owner_id IS NOT NULL GROUP BY 1) o
                WHERE o.net <> (CASE WHEN o.owner_id = now_with THEN earns ELSE 0 END) + (CASE WHEN o.owner_id = first_company THEN to_first ELSE 0 END)
                   OR o.cash <> (CASE WHEN o.owner_id = now_with AND k.payment_method = 'CASH' THEN paid ELSE 0 END)) THEN
    RAISE EXCEPTION 'the money trail does not match the booking' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;

CREATE FUNCTION check_difference_share() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE t trip_transfers; a trips;
BEGIN
  SELECT x.* INTO t FROM trip_transfers x JOIN booking_transfers m ON m.transfer_id = x.id WHERE m.id = NEW.booking_transfer_id AND m.booking_id = NEW.booking_id;
  SELECT * INTO a FROM trips WHERE id = t.from_trip_id;
  IF NEW.rule_id IS DISTINCT FROM COALESCE(t.difference_rule_id, (SELECT rule_id FROM commissions WHERE booking_id = NEW.booking_id AND entry = 'DIFFERENCE_SHARE' LIMIT 1),
      (business_rule('TRANSFER_DIFFERENCE', a.owner_id, a.product_type, now())).id) THEN
    RAISE EXCEPTION 'another policy applies to this difference' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER difference_share_allowed BEFORE INSERT ON commissions FOR EACH ROW WHEN (NEW.entry = 'DIFFERENCE_SHARE')
  EXECUTE FUNCTION check_difference_share();

CREATE FUNCTION check_difference_decision() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM booking_transfers m JOIN trip_transfers t ON t.id = m.transfer_id JOIN trips a ON a.id = t.from_trip_id
      JOIN business_rules r ON r.id = COALESCE(t.difference_rule_id, (business_rule('TRANSFER_DIFFERENCE', a.owner_id, a.product_type, now())).id)
      WHERE m.id = NEW.booking_transfer_id AND m.difference_amount > 0 AND r.value->>'method' = 'EACH_TIME') THEN
    RAISE EXCEPTION 'the policy already decides about this difference' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER difference_decision_allowed BEFORE INSERT ON difference_decisions FOR EACH ROW EXECUTE FUNCTION check_difference_decision();
