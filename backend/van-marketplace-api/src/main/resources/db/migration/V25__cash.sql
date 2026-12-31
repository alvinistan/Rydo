-- Cash to the driver: what is due, what was collected, and payouts that wait for it. Follows docs/database/design/schema.sql.

CREATE TABLE cash_dues (
  booking_id uuid PRIMARY KEY REFERENCES bookings,
  amount_due numeric(12,2) NOT NULL CHECK (amount_due > 0),
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE cash_dues IS 'Cash a passenger still has to hand over. This is not revenue.';

CREATE TABLE cash_collections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES cash_dues,
  amount_collected numeric(12,2) NOT NULL CHECK (amount_collected > 0),
  collected_by uuid NOT NULL REFERENCES users,
  collected_at timestamptz NOT NULL,
  receipt_reference text NOT NULL UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX cash_collections_booking_idx ON cash_collections (booking_id);
COMMENT ON TABLE cash_collections IS 'Append-only cash actually received, by whom and when.';

CREATE VIEW cash_balances AS
  SELECT d.booking_id, d.amount_due, COALESCE(sum(c.amount_collected), 0) AS amount_collected,
         d.amount_due - COALESCE(sum(c.amount_collected), 0) AS outstanding
  FROM cash_dues d LEFT JOIN cash_collections c USING (booking_id)
  GROUP BY d.booking_id, d.amount_due;

-- The due is the fare of a cash booking. Cash is taken only once the trip has started, and never more than is due.
CREATE FUNCTION check_cash_due() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM bookings WHERE id = NEW.booking_id AND payment_method = 'CASH' AND fare_amount = NEW.amount_due) THEN
    RAISE EXCEPTION 'the cash due must be the fare of a cash booking' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cash_due_allowed BEFORE INSERT ON cash_dues FOR EACH ROW EXECUTE FUNCTION check_cash_due();
CREATE FUNCTION check_cash_collection() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE due numeric;
BEGIN
  SELECT amount_due INTO due FROM cash_dues WHERE booking_id = NEW.booking_id FOR UPDATE;
  IF NEW.amount_collected + (SELECT COALESCE(sum(amount_collected), 0) FROM cash_collections WHERE booking_id = NEW.booking_id) > due THEN
    RAISE EXCEPTION 'more cash than is due' USING ERRCODE = 'check_violation';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM bookings b JOIN trips t ON t.id = b.trip_id WHERE b.id = NEW.booking_id AND b.status IN ('CONFIRMED','COMPLETED')
                 AND t.status IN ('IN_PROGRESS','COMPLETED')) THEN
    RAISE EXCEPTION 'cash is collected on the trip' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cash_collection_allowed BEFORE INSERT ON cash_collections FOR EACH ROW EXECUTE FUNCTION check_cash_collection();
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON cash_dues FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON cash_dues EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON cash_collections FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON cash_collections EXECUTE FUNCTION forbid_change();

-- Paying the driver can be chosen until the booking is confirmed, and only while the rule allows it.
CREATE OR REPLACE FUNCTION protect_booking() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.original_trip_id <> NEW.trip_id THEN
      RAISE EXCEPTION 'a new booking starts on its original trip' USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.payment_method = 'CASH' AND (SELECT ((business_rule('CASH_PAYMENT', owner_id, product_type, now())).value->>'enabled')::boolean
                                        FROM trips WHERE id = NEW.trip_id) IS NOT TRUE THEN
      RAISE EXCEPTION 'cash is not enabled for this trip' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF (NEW.reference, NEW.original_trip_id, NEW.passenger_id, NEW.booking_type, NEW.fare_amount, NEW.fare_breakdown,
      NEW.commission_rule_id, NEW.cancellation_rule_id)
     IS DISTINCT FROM (OLD.reference, OLD.original_trip_id, OLD.passenger_id, OLD.booking_type, OLD.fare_amount, OLD.fare_breakdown,
      OLD.commission_rule_id, OLD.cancellation_rule_id)
     OR OLD.transfer_notice_version IS NOT NULL AND NEW.transfer_notice_version IS DISTINCT FROM OLD.transfer_notice_version THEN
    RAISE EXCEPTION 'the price and origin of a booking cannot change' USING ERRCODE = 'restrict_violation';
  END IF;
  IF NEW.payment_method <> OLD.payment_method THEN
    IF OLD.confirmed_at IS NOT NULL THEN
      RAISE EXCEPTION 'how a confirmed booking is paid cannot change' USING ERRCODE = 'restrict_violation';
    END IF;
    IF NEW.payment_method = 'CASH' AND (SELECT ((business_rule('CASH_PAYMENT', owner_id, product_type, now())).value->>'enabled')::boolean
                                        FROM trips WHERE id = NEW.trip_id) IS NOT TRUE THEN
      RAISE EXCEPTION 'cash is not enabled for this trip' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  IF NEW.trip_id <> OLD.trip_id AND NOT EXISTS (
    SELECT 1 FROM booking_transfers t WHERE t.booking_id = OLD.id AND t.from_trip_id = OLD.trip_id
      AND t.to_trip_id = NEW.trip_id AND t.transaction_id = pg_current_xact_id()) THEN
    RAISE EXCEPTION 'a booking moves only through a recorded transfer' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION check_transfer_response() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE m booking_transfers; k bookings; o trip_transfers; terms jsonb; departs timestamptz; too_late boolean;
BEGIN
  SELECT * INTO m FROM booking_transfers WHERE id = NEW.booking_transfer_id;
  SELECT * INTO k FROM bookings WHERE id = m.booking_id FOR UPDATE;
  SELECT * INTO o FROM trip_transfers WHERE id = m.transfer_id;
  SELECT value INTO terms FROM business_rules WHERE id = o.refusal_rule_id;
  SELECT departs_at INTO departs FROM trips WHERE id = m.to_trip_id;
  IF NEW.responded_by IS DISTINCT FROM k.passenger_id AND NOT (NEW.responded_by IS NULL AND NEW.response = 'REFUSED' AND terms->>'withoutAnswer' = 'REFUND') OR o.requested_as = 'CUSTOMER' OR k.status <> 'CONFIRMED' THEN
    RAISE EXCEPTION 'only the moved customer can answer' USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.response = 'OTHER_TRIP' THEN
    IF NOT EXISTS (SELECT 1 FROM booking_transfers x JOIN trip_transfers y ON y.id = x.transfer_id WHERE x.id = NEW.replacement_id
                   AND x.booking_id = k.id AND x.from_trip_id = m.to_trip_id AND y.requested_as = 'CUSTOMER') THEN
      RAISE EXCEPTION 'the booking was not moved to the chosen trip' USING ERRCODE = 'check_violation';
    END IF;
  ELSIF k.trip_id <> m.to_trip_id THEN
    RAISE EXCEPTION 'this move is no longer current' USING ERRCODE = 'check_violation';
  END IF;
  too_late := now() > departs - make_interval(secs => (terms->>'answerUntilHours')::numeric::float8 * 3600);
  IF NEW.response = 'REFUSED' THEN
    IF NOT (terms->>'allowed')::boolean THEN
      RAISE EXCEPTION 'refusing is not allowed' USING ERRCODE = 'check_violation';
    END IF;
    IF too_late <> (NEW.responded_by IS NULL) THEN
      RAISE EXCEPTION 'the time to refuse has passed, or has not yet passed for an automatic refund' USING ERRCODE = 'check_violation';
    END IF;
    -- Who wanted to pay the driver has paid nothing yet.
    IF NEW.refund_amount <> (CASE k.payment_method WHEN 'CASH' THEN 0 ELSE round(k.fare_amount * (terms->>'refundPercent')::numeric / 100, 2) END) THEN
      RAISE EXCEPTION 'the refund does not follow the terms of the move' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  RETURN NEW;
END $$;

-- A cash booking joins a statement when all of its cash is collected.
CREATE OR REPLACE FUNCTION earning_state(of_booking uuid, hours_after_trip numeric, moment timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN b.status NOT IN ('COMPLETED','NO_SHOW','CANCELLED') OR (b.status <> 'CANCELLED' AND (t.actual_completed_at IS NULL
      OR t.actual_completed_at + make_interval(secs => hours_after_trip::float8 * 3600) > moment)) THEN 'TRIP_NOT_FINISHED'
    WHEN b.payment_method = 'CASH' AND b.status <> 'CANCELLED'
      AND COALESCE((SELECT outstanding FROM cash_balances c WHERE c.booking_id = b.id), 1) > 0 THEN 'CASH_OPEN'
    WHEN EXISTS (SELECT 1 FROM payments p WHERE p.booking_id = b.id AND p.gateway_deposit_id IS NULL
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED'))
      OR (b.payment_method = 'ONLINE' AND NOT EXISTS (SELECT 1 FROM payments p WHERE p.booking_id = b.id
                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED'))) THEN 'MONEY_ON_THE_WAY'
    ELSE 'READY' END
  FROM bookings b JOIN trips t ON t.id = b.trip_id WHERE b.id = of_booking
$$;

CREATE OR REPLACE FUNCTION protect_commission() RETURNS trigger LANGUAGE plpgsql AS $$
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
    WHEN 'CASH_OPEN' THEN RAISE EXCEPTION 'the cash of the customer is not collected' USING ERRCODE = 'check_violation';
    ELSE NULL;
  END CASE;
  RETURN NEW;
END $$;
