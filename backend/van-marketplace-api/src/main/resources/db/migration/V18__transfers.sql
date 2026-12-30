-- Moving passengers of a trip with few bookings to another trip on the same route and day, and their answers.
-- Follows docs/database/design/schema.sql. The money trail and the decisions about the difference come with the finance phase.

CREATE TABLE trip_transfers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  from_trip_id uuid NOT NULL REFERENCES trips,
  to_trip_id uuid NOT NULL REFERENCES trips,
  requested_by uuid NOT NULL REFERENCES users,
  requested_as text NOT NULL CHECK (requested_as IN ('OWNER','ADMIN','CUSTOMER')),
  reason text NOT NULL,
  deadline_rule_id uuid NOT NULL REFERENCES business_rules,
  refusal_rule_id uuid NOT NULL REFERENCES business_rules,
  difference_rule_id uuid REFERENCES business_rules,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, from_trip_id, to_trip_id),
  CHECK (from_trip_id <> to_trip_id)
);
CREATE INDEX trip_transfers_from_idx ON trip_transfers (from_trip_id);
CREATE INDEX trip_transfers_to_idx ON trip_transfers (to_trip_id);
COMMENT ON COLUMN trip_transfers.requested_as IS 'CUSTOMER: somebody who was moved chose another trip instead.';
COMMENT ON COLUMN trip_transfers.refusal_rule_id IS 'The refusal terms the customers were told. Later rule changes do not affect them.';
COMMENT ON COLUMN trip_transfers.difference_rule_id IS 'The policy for the difference in force at the move. Null when none was set.';
COMMENT ON TABLE trip_transfers IS 'One decision to move customers from a trip with few bookings to another trip on the same route and day. Append-only.';

CREATE TABLE booking_transfers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  transfer_id uuid NOT NULL,
  booking_id uuid NOT NULL REFERENCES bookings,
  from_trip_id uuid NOT NULL,
  to_trip_id uuid NOT NULL,
  seat_count smallint NOT NULL CHECK (seat_count > 0),
  customer_amount numeric(12,2) NOT NULL CHECK (customer_amount > 0),
  receiver_list_amount numeric(12,2) NOT NULL CHECK (receiver_list_amount > 0),
  provider_amount numeric(12,2) NOT NULL CHECK (provider_amount >= 0),
  difference_amount numeric(12,2) NOT NULL CHECK (difference_amount >= 0),
  transaction_id xid8 NOT NULL DEFAULT pg_current_xact_id(),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (transfer_id, booking_id),
  FOREIGN KEY (transfer_id, from_trip_id, to_trip_id) REFERENCES trip_transfers (id, from_trip_id, to_trip_id)
);
CREATE INDEX booking_transfers_booking_idx ON booking_transfers (booking_id);
COMMENT ON TABLE booking_transfers IS 'One moved booking. Its price and its commission stay the same; only the company that earns the rest changes. Append-only.';
COMMENT ON COLUMN booking_transfers.customer_amount IS 'The confirmed price of the booking. The customer never pays more or less because of a transfer.';
COMMENT ON COLUMN booking_transfers.receiver_list_amount IS 'The own price of the receiving company for the same number of seats.';
COMMENT ON COLUMN booking_transfers.provider_amount IS 'What the receiving company earns: its own price, but never more than what is left after the one commission.';
COMMENT ON COLUMN booking_transfers.difference_amount IS 'What is left after that. It is held until the policy says who gets it.';

CREATE TABLE transfer_responses (
  booking_transfer_id uuid PRIMARY KEY REFERENCES booking_transfers,
  response text NOT NULL CHECK (response IN ('ACCEPTED','OTHER_TRIP','REFUSED')),
  replacement_id uuid UNIQUE REFERENCES booking_transfers,
  refund_amount numeric(12,2) CHECK (refund_amount >= 0),
  responded_by uuid REFERENCES users,
  responded_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((response = 'OTHER_TRIP') = (replacement_id IS NOT NULL)),
  CHECK ((response = 'REFUSED') = (refund_amount IS NOT NULL))
);
COMMENT ON TABLE transfer_responses IS 'The customer answer to a transfer: agree, travel on another trip, or refuse and get a refund. No row means the customer has not answered.';
COMMENT ON COLUMN transfer_responses.responded_by IS 'Null when the time ran out and the terms say that silence means a refund.';
COMMENT ON COLUMN transfer_responses.replacement_id IS 'The move to the trip that the customer chose instead.';

-- The confirmed price and the original booking never change. Only a recorded transfer moves a booking.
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
  IF NEW.trip_id <> OLD.trip_id AND NOT EXISTS (
    SELECT 1 FROM booking_transfers t WHERE t.booking_id = OLD.id AND t.from_trip_id = OLD.trip_id
      AND t.to_trip_id = NEW.trip_id AND t.transaction_id = pg_current_xact_id()) THEN
    RAISE EXCEPTION 'a booking moves only through a recorded transfer' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;

CREATE FUNCTION check_trip_transfer() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE a trips; b trips; d business_rules; r business_rules; hours numeric;
BEGIN
  -- Always in the same order, so that two opposite transfers cannot block each other.
  PERFORM 1 FROM trips WHERE id IN (NEW.from_trip_id, NEW.to_trip_id) ORDER BY id FOR UPDATE;
  SELECT * INTO a FROM trips WHERE id = NEW.from_trip_id;
  SELECT * INTO b FROM trips WHERE id = NEW.to_trip_id;
  IF a.status <> 'PUBLISHED' OR b.status <> 'PUBLISHED' OR NOT b.accepts_transfers THEN
    RAISE EXCEPTION 'both trips must be on sale and the receiving trip open for transfers' USING ERRCODE = 'check_violation';
  END IF;
  IF (a.origin_id, a.destination_id, (a.departs_at AT TIME ZONE 'Asia/Colombo')::date)
     <> (b.origin_id, b.destination_id, (b.departs_at AT TIME ZONE 'Asia/Colombo')::date) THEN
    RAISE EXCEPTION 'the trips differ in route or date' USING ERRCODE = 'check_violation';
  END IF;
  d := business_rule('TRANSFER_DEADLINE', a.owner_id, a.product_type, now());
  r := business_rule('TRANSFER_REFUSAL', a.owner_id, a.product_type, now());
  IF NEW.deadline_rule_id IS DISTINCT FROM d.id OR NEW.refusal_rule_id IS DISTINCT FROM r.id
     OR NEW.difference_rule_id IS DISTINCT FROM (business_rule('TRANSFER_DIFFERENCE', a.owner_id, a.product_type, now())).id THEN
    RAISE EXCEPTION 'the transfer must use the rules in force' USING ERRCODE = 'check_violation';
  END IF;
  hours := (d.value->>'hoursBeforeDeparture')::numeric;
  IF NEW.requested_as = 'CUSTOMER' THEN
    -- Only somebody who was moved to this trip and has not answered yet, under the terms of that move.
    SELECT (q.value->>'answerUntilHours')::numeric INTO hours
      FROM bookings k JOIN booking_transfers m ON m.booking_id = k.id AND m.to_trip_id = k.trip_id
      JOIN trip_transfers o ON o.id = m.transfer_id AND o.requested_as <> 'CUSTOMER' JOIN business_rules q ON q.id = o.refusal_rule_id
      WHERE k.trip_id = a.id AND k.passenger_id = NEW.requested_by AND k.status = 'CONFIRMED' AND (q.value->>'offerOtherTrip')::boolean
        AND NOT EXISTS (SELECT 1 FROM transfer_responses x WHERE x.booking_transfer_id = m.id)
      ORDER BY m.created_at DESC LIMIT 1;
    IF hours IS NULL THEN
      RAISE EXCEPTION 'this customer has no open choice of another trip' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  IF now() > LEAST(a.departs_at, b.departs_at) - make_interval(secs => hours::float8 * 3600) THEN
    RAISE EXCEPTION 'the transfer deadline has passed' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trip_transfer_allowed BEFORE INSERT ON trip_transfers FOR EACH ROW EXECUTE FUNCTION check_trip_transfer();

CREATE FUNCTION check_booking_transfer() RETURNS trigger LANGUAGE plpgsql AS $$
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
  -- The finance phase reads this from the commission line of the booking.
  SELECT k.fare_amount - round(k.fare_amount * (value->>'percent')::numeric / 100, 2) INTO rest FROM business_rules WHERE id = k.commission_rule_id;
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
CREATE TRIGGER booking_transfer_allowed BEFORE INSERT ON booking_transfers FOR EACH ROW EXECUTE FUNCTION check_booking_transfer();

-- An answer counts once, comes from the customer, is in time and follows the terms of the move.
CREATE FUNCTION check_transfer_response() RETURNS trigger LANGUAGE plpgsql AS $$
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
    IF NEW.refund_amount <> round(k.fare_amount * (terms->>'refundPercent')::numeric / 100, 2) THEN
      RAISE EXCEPTION 'the refund does not follow the terms of the move' USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER transfer_response_allowed BEFORE INSERT ON transfer_responses FOR EACH ROW EXECUTE FUNCTION check_transfer_response();

CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON trip_transfers FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON trip_transfers EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON booking_transfers FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON booking_transfers EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON transfer_responses FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON transfer_responses EXECUTE FUNCTION forbid_change();
