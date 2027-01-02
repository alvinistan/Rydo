-- Passengers move their own seats to another date and van, or hold a ticket and use its token later.
-- Both end the first booking and start a new one that is paid with the value of the first. Follows docs/database/design/schema.sql.

CREATE FUNCTION valid_passenger_changes(value jsonb) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_typeof(value->'moveAllowed') = 'boolean' AND jsonb_typeof(value->'holdAllowed') = 'boolean'
     AND (value->>'moveUntilHours')::int BETWEEN 0 AND 168 AND (value->>'holdUntilHours')::int BETWEEN 0 AND 168
     AND (value->>'tokenMonths')::int BETWEEN 1 AND 36
$$;
COMMENT ON FUNCTION valid_passenger_changes(jsonb) IS 'Whether passengers may move their seats or hold a ticket, until how many hours before the departure, and how many months a token is valid.';

ALTER TABLE business_rules DROP CONSTRAINT rule_value_valid;
ALTER TABLE business_rules ADD CONSTRAINT rule_value_valid CHECK (COALESCE(CASE rule_key
    WHEN 'COMMISSION' THEN (value->>'percent')::numeric BETWEEN 0 AND 100
    WHEN 'CANCELLATION' THEN valid_refund_steps(value)
    WHEN 'EXTRA_CHARGES' THEN valid_extra_charges(value)
    WHEN 'PASSENGER_CHANGES' THEN valid_passenger_changes(value)
    WHEN 'PAYOUT' THEN (value->>'frequency' = 'DAILY'
                     OR (value->>'frequency' IN ('WEEKLY','FORTNIGHTLY') AND (value->>'weekday')::int BETWEEN 1 AND 7)
                     OR (value->>'frequency' = 'MONTHLY' AND (value->>'dayOfMonth')::int BETWEEN 1 AND 28))
                    AND (value->>'minimumAmount')::numeric >= 0 AND (value->>'hoursAfterTrip')::numeric >= 0
                    AND jsonb_typeof(value->'automatic') = 'boolean'
    WHEN 'CASH_PAYMENT' THEN jsonb_typeof(value->'enabled') = 'boolean'
    WHEN 'TRANSFER_DEADLINE' THEN (value->>'hoursBeforeDeparture')::numeric >= 0
    WHEN 'TRANSFER_DIFFERENCE' THEN value->>'method' = 'EACH_TIME'
                                OR (value->>'method' = 'SHARE' AND (value->>'platformPercent')::numeric >= 0 AND (value->>'firstCompanyPercent')::numeric >= 0
                                    AND (value->>'platformPercent')::numeric + (value->>'firstCompanyPercent')::numeric = 100)
    WHEN 'TRANSFER_REFUSAL' THEN jsonb_typeof(value->'allowed') = 'boolean' AND jsonb_typeof(value->'offerOtherTrip') = 'boolean'
                             AND (value->>'refundPercent')::numeric BETWEEN 0 AND 100 AND (value->>'answerUntilHours')::numeric >= 0
                             AND value->>'withoutAnswer' IN ('ACCEPT','REFUND')
    WHEN 'CS_SEAT_PRICE' THEN COALESCE((value->>'minimum')::numeric, 1) > 0
                          AND COALESCE((value->>'maximum')::numeric, 'Infinity') >= COALESCE((value->>'minimum')::numeric, 1)
    WHEN 'CS_PASSENGER_FEE' THEN (value->>'amount')::numeric >= 0
    WHEN 'CS_NEGOTIATION' THEN jsonb_typeof(value->'enabled') = 'boolean' AND (value->>'lowestOfferPercent')::numeric BETWEEN 0 AND 100
                           AND (value->>'maxCounterOffers')::int >= 0 AND (value->>'answerHours')::numeric > 0
    WHEN 'CS_SEAT_HOLD' THEN (value->>'minutes')::numeric BETWEEN 1 AND 60
    WHEN 'CS_DETOUR' THEN (value->>'maxKm')::numeric >= 0
  END, false));

INSERT INTO business_rules (rule_key, value, effective, reason)
  VALUES ('PASSENGER_CHANGES', '{"moveAllowed": true, "moveUntilHours": 3, "holdAllowed": true, "holdUntilHours": 3, "tokenMonths": 6}', tstzrange(now(), NULL), 'Decided on 2 January 2027');

ALTER TABLE bookings ADD COLUMN refund_cap numeric(5,2) CHECK (refund_cap BETWEEN 0 AND 100);
COMMENT ON COLUMN bookings.refund_cap IS 'Most percent that comes back after cancelling. Set for a booking that replaces an earlier one, so that moving never raises the refund.';
CREATE TRIGGER refund_cap_fixed BEFORE UPDATE ON bookings FOR EACH ROW WHEN (NEW.refund_cap IS DISTINCT FROM OLD.refund_cap) EXECUTE FUNCTION forbid_change();

CREATE TABLE ticket_holds (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL UNIQUE REFERENCES bookings,
  passenger_id uuid NOT NULL REFERENCES users,
  token text NOT NULL UNIQUE CHECK (token ~ '^RH-[2-9A-HJ-NP-Z]{4}-[2-9A-HJ-NP-Z]{4}$'),
  value numeric(12,2) NOT NULL CHECK (value > 0),
  refund_percent numeric(5,2) NOT NULL CHECK (refund_percent BETWEEN 0 AND 100),
  rule_id uuid NOT NULL REFERENCES business_rules,
  valid_until timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'HELD' CHECK (status IN ('HELD','USED','REFUNDED')),
  created_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  ended_at timestamptz,
  CHECK (valid_until > created_at),
  CHECK ((status = 'HELD') = (ended_at IS NULL))
);
CREATE INDEX ticket_holds_passenger_idx ON ticket_holds (passenger_id, created_at DESC);
COMMENT ON TABLE ticket_holds IS 'Tickets that wait for another date. The token works once, and only for the passenger who held the ticket.';
COMMENT ON COLUMN ticket_holds.refund_percent IS 'What the passenger would have got back when the ticket was held. An admin who pays the token out follows it.';
COMMENT ON COLUMN ticket_holds.status IS 'A token past valid_until stays HELD until an admin decides about its money.';

CREATE TABLE booking_changes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  kind text NOT NULL CHECK (kind IN ('MOVE','TOKEN')),
  from_booking_id uuid NOT NULL REFERENCES bookings,
  hold_id uuid REFERENCES ticket_holds,
  to_booking_id uuid NOT NULL UNIQUE REFERENCES bookings,
  credit numeric(12,2) NOT NULL CHECK (credit > 0),
  price numeric(12,2) NOT NULL CHECK (price > 0),
  status text NOT NULL DEFAULT 'WAITING' CHECK (status IN ('WAITING','DONE','ENDED')),
  requested_by uuid NOT NULL REFERENCES users,
  requested_as text NOT NULL CHECK (requested_as IN ('CUSTOMER','ADMIN')),
  reason text CHECK (length(reason) <= 300),
  created_at timestamptz NOT NULL DEFAULT now(),
  ended_at timestamptz,
  CHECK (from_booking_id <> to_booking_id),
  CHECK ((kind = 'TOKEN') = (hold_id IS NOT NULL)),
  CHECK ((status = 'WAITING') = (ended_at IS NULL)),
  CHECK (requested_as = 'CUSTOMER' OR reason IS NOT NULL)
);
CREATE UNIQUE INDEX booking_changes_one_idx ON booking_changes (from_booking_id) WHERE status = 'DONE';
CREATE UNIQUE INDEX booking_changes_waiting_idx ON booking_changes (from_booking_id) WHERE status = 'WAITING';
COMMENT ON TABLE booking_changes IS 'A new booking that takes the place of an earlier one. It waits while the passenger still has to pay the rest of a higher price.';
COMMENT ON COLUMN booking_changes.credit IS 'What the earlier booking is worth. More is paid by the passenger, and what is left goes back.';

CREATE FUNCTION protect_ticket_hold() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE b bookings;
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'held tickets are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'INSERT' THEN
    SELECT * INTO b FROM bookings WHERE id = NEW.booking_id FOR UPDATE;
    IF b.status <> 'CONFIRMED' OR b.booking_type <> 'SEAT' OR b.payment_method <> 'ONLINE' OR b.passenger_id <> NEW.passenger_id
       OR b.fare_amount <> NEW.value OR NEW.status <> 'HELD' OR (SELECT departs_at FROM trips WHERE id = b.trip_id) <= now() THEN
      RAISE EXCEPTION 'only a paid seat booking can be held before its trip leaves' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF OLD.status <> 'HELD' OR to_jsonb(NEW) - 'status' - 'ended_at' <> to_jsonb(OLD) - 'status' - 'ended_at' THEN
    RAISE EXCEPTION 'a held ticket cannot be changed' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER ticket_hold_protected BEFORE INSERT OR UPDATE OR DELETE ON ticket_holds FOR EACH ROW EXECUTE FUNCTION protect_ticket_hold();

CREATE FUNCTION protect_booking_change() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE b bookings; n bookings; h ticket_holds;
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'changes of bookings are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'INSERT' THEN
    SELECT * INTO b FROM bookings WHERE id = NEW.from_booking_id;
    SELECT * INTO n FROM bookings WHERE id = NEW.to_booking_id;
    SELECT * INTO h FROM ticket_holds WHERE id = NEW.hold_id;
    IF NEW.status <> 'WAITING' OR b.passenger_id <> n.passenger_id OR b.booking_type <> 'SEAT' OR n.booking_type <> 'SEAT' OR b.payment_method <> 'ONLINE'
       OR n.status <> 'PENDING_PAYMENT' OR b.trip_id = n.trip_id OR NEW.credit <> b.fare_amount OR NEW.price <> n.fare_amount OR n.refund_cap IS NULL
       OR (NEW.kind = 'MOVE' AND b.status <> 'CONFIRMED') OR (NEW.kind = 'TOKEN' AND (h.booking_id <> b.id OR h.status <> 'HELD' OR h.valid_until <= now())) THEN
      RAISE EXCEPTION 'this booking cannot take the place of the other' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF OLD.status <> 'WAITING' OR to_jsonb(NEW) - 'status' - 'ended_at' <> to_jsonb(OLD) - 'status' - 'ended_at' THEN
    RAISE EXCEPTION 'a change of a booking cannot be changed' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER booking_change_protected BEFORE INSERT OR UPDATE OR DELETE ON booking_changes FOR EACH ROW EXECUTE FUNCTION protect_booking_change();

-- The value of a ticket is used once: either by the first booking, by its token or by the new booking.
CREATE FUNCTION check_booking_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM bookings b JOIN bookings n ON n.id = NEW.to_booking_id WHERE b.id = NEW.from_booking_id AND b.status = 'CANCELLED' AND n.confirmed_at IS NOT NULL)
     OR (NEW.hold_id IS NOT NULL AND (SELECT status FROM ticket_holds WHERE id = NEW.hold_id) <> 'USED') THEN
    RAISE EXCEPTION 'the earlier booking must end when the new one starts' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER booking_change_complete AFTER UPDATE ON booking_changes DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW WHEN (NEW.status = 'DONE') EXECUTE FUNCTION check_booking_change();

CREATE FUNCTION booking_sources(of_booking uuid) RETURNS SETOF uuid LANGUAGE sql STABLE AS $$
  WITH RECURSIVE source(id) AS (
    SELECT of_booking UNION SELECT c.from_booking_id FROM booking_changes c JOIN source s ON c.to_booking_id = s.id WHERE c.status = 'DONE')
  SELECT id FROM source
$$;
COMMENT ON FUNCTION booking_sources(uuid) IS 'A booking and those before it whose payments also pay for it.';

ALTER TABLE refunds ADD COLUMN booking_id uuid REFERENCES bookings;
COMMENT ON COLUMN refunds.booking_id IS 'The booking that the money comes back from, when the payment was made for an earlier one that it replaced.';
CREATE INDEX refunds_booking_idx ON refunds (booking_id) WHERE booking_id IS NOT NULL;
ALTER TABLE refunds DROP CONSTRAINT refunds_reason_check;
ALTER TABLE refunds ADD CONSTRAINT refunds_reason_check CHECK (reason IN
  ('PASSENGER_CANCELLED','MOVE_REFUSED','TRIP_CANCELLED','PAID_TWICE','PAID_TOO_LATE','WRONG_AMOUNT','COMPLAINT','TEAM_CANCELLED','PRICE_DIFFERENCE','TOKEN_REFUNDED'));

-- Nobody earns anything from a ticket that is held, and a booking can be paid by the payments of the one before it.
CREATE OR REPLACE FUNCTION earning_state(of_booking uuid, hours_after_trip numeric, moment timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN EXISTS (SELECT 1 FROM ticket_holds h WHERE h.booking_id = b.id AND h.status = 'HELD')
      OR b.status NOT IN ('COMPLETED','NO_SHOW','CANCELLED') OR (b.status <> 'CANCELLED' AND (t.actual_completed_at IS NULL
      OR t.actual_completed_at + make_interval(secs => hours_after_trip::float8 * 3600) > moment)) THEN 'TRIP_NOT_FINISHED'
    WHEN b.payment_method = 'CASH' AND b.status NOT IN ('CANCELLED','NO_SHOW')
      AND COALESCE((SELECT outstanding FROM cash_balances c WHERE c.booking_id = b.id), 1) > 0 THEN 'CASH_OPEN'
    WHEN EXISTS (SELECT 1 FROM payments p WHERE p.booking_id IN (SELECT booking_sources(b.id)) AND p.gateway_deposit_id IS NULL
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED'))
      OR (b.payment_method = 'ONLINE' AND NOT EXISTS (SELECT 1 FROM payments p WHERE p.booking_id IN (SELECT booking_sources(b.id))
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED'))) THEN 'MONEY_ON_THE_WAY'
    ELSE 'READY' END
  FROM bookings b JOIN trips t ON t.id = b.trip_id WHERE b.id = of_booking
$$;

-- As before, but a refund after a complaint can come from the payment of an earlier booking.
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
       <> (SELECT COALESCE(sum(r.amount), 0) FROM refunds r JOIN payments p ON p.id = r.payment_id WHERE COALESCE(r.booking_id, p.booking_id) = k.id AND r.reason = 'COMPLAINT')
     OR EXISTS (SELECT 1 FROM commissions WHERE booking_id = k.id AND entry = 'COMPLAINT' AND owner_id <> now_with) THEN
    RAISE EXCEPTION 'a complaint does not match its refund' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
