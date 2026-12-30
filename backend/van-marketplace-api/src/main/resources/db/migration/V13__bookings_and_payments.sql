-- Payments and tickets for bookings of the van services.
-- Refunds, deposits, cash and the ledger follow with the finance phase.

CREATE TABLE payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id uuid NOT NULL REFERENCES bookings,
  provider text NOT NULL,
  provider_reference text,
  amount numeric(12,2) NOT NULL CHECK (amount > 0),
  currency char(3) NOT NULL DEFAULT 'LKR' CHECK (currency = 'LKR'),
  status text NOT NULL DEFAULT 'INITIATED'
    CHECK (status IN ('INITIATED','PENDING','SUCCESS','FAILED','EXPIRED','REFUND_PENDING','PARTIALLY_REFUNDED','REFUNDED')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, provider_reference)
);
CREATE INDEX payments_booking_idx ON payments (booking_id);
COMMENT ON TABLE payments IS 'One attempt to pay. Only a verified message of the provider makes it SUCCESS, never the app of the passenger.';

CREATE TABLE payment_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  payment_id uuid REFERENCES payments,
  provider text NOT NULL,
  provider_event_id text NOT NULL,
  event_type text NOT NULL,
  payload jsonb NOT NULL,
  received_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, provider_event_id)
);
CREATE INDEX payment_events_payment_idx ON payment_events (payment_id);
COMMENT ON TABLE payment_events IS 'Every verified message of a provider, once. A repeated message finds its row here and changes nothing.';
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON payment_events FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON payment_events EXECUTE FUNCTION forbid_change();

CREATE TABLE tickets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reference text NOT NULL UNIQUE,
  booking_id uuid NOT NULL REFERENCES bookings,
  passenger_id uuid,
  seat_no smallint,
  token_hash text NOT NULL UNIQUE,
  status text NOT NULL DEFAULT 'ISSUED' CHECK (status IN ('ISSUED','BOARDED','CANCELLED','EXPIRED')),
  boarded_at timestamptz, boarded_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (passenger_id, booking_id) REFERENCES booking_passengers (id, booking_id),
  CHECK ((status = 'BOARDED') = (boarded_at IS NOT NULL))
);
CREATE INDEX tickets_booking_idx ON tickets (booking_id);
COMMENT ON TABLE tickets IS 'QR tickets. The QR carries a token without personal details, which only the server can make; only its hash is stored.';
