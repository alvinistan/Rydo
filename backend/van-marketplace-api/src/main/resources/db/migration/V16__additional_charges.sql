-- Extra charges of a full van hire. The passenger approves each one before it can be paid.

CREATE TABLE additional_charges (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES bookings,
  charge_type text NOT NULL CHECK (charge_type IN ('WAITING','EXTRA_STOP','ROUTE_CHANGE','NIGHT','TOLL','PARKING','OTHER')),
  description text NOT NULL,
  amount numeric(12,2) NOT NULL CHECK (amount > 0),
  status text NOT NULL DEFAULT 'PENDING_APPROVAL' CHECK (status IN ('PENDING_APPROVAL','APPROVED','REJECTED','WITHDRAWN','PAID')),
  requested_by uuid NOT NULL REFERENCES users,
  decided_by uuid REFERENCES users,
  decided_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, booking_id),
  CONSTRAINT charge_needs_approval CHECK (status NOT IN ('APPROVED','PAID') OR (decided_by IS NOT NULL AND decided_at IS NOT NULL))
);
CREATE INDEX additional_charges_booking_idx ON additional_charges (booking_id);
COMMENT ON TABLE additional_charges IS 'Extras, payable only after the passenger who made the booking approves them.';

CREATE FUNCTION check_charge_approver() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.status IN ('APPROVED','PAID') AND NEW.decided_by IS DISTINCT FROM (SELECT passenger_id FROM bookings WHERE id = NEW.booking_id) THEN
    RAISE EXCEPTION 'only the passenger can approve a charge' USING ERRCODE = 'check_violation';
  END IF;
  IF TG_OP = 'UPDATE' THEN
    IF (to_jsonb(NEW) - 'status' - 'decided_by' - 'decided_at') IS DISTINCT FROM (to_jsonb(OLD) - 'status' - 'decided_by' - 'decided_at') THEN
      RAISE EXCEPTION 'a charge that was sent cannot change' USING ERRCODE = 'check_violation';
    END IF;
    IF (OLD.status, NEW.status) NOT IN (('PENDING_APPROVAL','APPROVED'), ('PENDING_APPROVAL','REJECTED'), ('PENDING_APPROVAL','WITHDRAWN'),
        ('APPROVED','WITHDRAWN'), ('APPROVED','PAID')) THEN
      RAISE EXCEPTION 'a charge cannot go from % to %', OLD.status, NEW.status USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER charge_approver BEFORE INSERT OR UPDATE ON additional_charges FOR EACH ROW EXECUTE FUNCTION check_charge_approver();

ALTER TABLE payments ADD COLUMN additional_charge_id uuid;
ALTER TABLE payments ADD FOREIGN KEY (additional_charge_id, booking_id) REFERENCES additional_charges (id, booking_id);
CREATE INDEX payments_charge_idx ON payments (additional_charge_id) WHERE additional_charge_id IS NOT NULL;
COMMENT ON COLUMN payments.additional_charge_id IS 'Set when this pays an extra charge of the booking and not the fare.';
