-- An admin stops the payouts of one owner while a report is looked at. Statements are still made, but no money leaves.
CREATE TABLE payout_holds (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  service text NOT NULL CHECK (service IN ('VAN','CAR_SHARING')),
  reason text NOT NULL CHECK (length(btrim(reason)) BETWEEN 3 AND 300),
  placed_by uuid NOT NULL REFERENCES users,
  placed_at timestamptz NOT NULL DEFAULT now(),
  released_by uuid REFERENCES users,
  released_at timestamptz,
  CHECK ((released_by IS NULL) = (released_at IS NULL))
);
CREATE UNIQUE INDEX one_open_payout_hold ON payout_holds (owner_id, service) WHERE released_at IS NULL;
CREATE INDEX payout_holds_owner_idx ON payout_holds (owner_id, placed_at DESC);
COMMENT ON TABLE payout_holds IS 'While one is open, no transfer of this owner and service is prepared or goes into a list for the bank.';
COMMENT ON COLUMN payout_holds.reason IS 'Only for admins. The owner reads that the payout waits, and not why.';

CREATE FUNCTION protect_payout_hold() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    -- Waits for a transfer that is being prepared or sent at this moment, and the next one waits for this.
    PERFORM 1 FROM owners WHERE id = NEW.owner_id FOR NO KEY UPDATE;
    IF NEW.released_at IS NOT NULL THEN
      RAISE EXCEPTION 'a hold starts open' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF TG_OP = 'DELETE' OR OLD.released_at IS NOT NULL
     OR to_jsonb(NEW) - '{released_by,released_at}'::text[] <> to_jsonb(OLD) - '{released_by,released_at}'::text[] THEN
    RAISE EXCEPTION 'holds are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER payout_hold_protected BEFORE INSERT OR UPDATE OR DELETE ON payout_holds
  FOR EACH ROW EXECUTE FUNCTION protect_payout_hold();

CREATE FUNCTION refuse_held_payout() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM 1 FROM owners WHERE id = NEW.owner_id FOR SHARE;
  IF EXISTS (SELECT 1 FROM payout_holds h JOIN settlements s ON s.service = h.service
             WHERE s.id = NEW.settlement_id AND h.owner_id = NEW.owner_id AND h.released_at IS NULL) THEN
    RAISE EXCEPTION 'the payouts of this owner are on hold' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER held_payout_not_prepared BEFORE INSERT ON payouts FOR EACH ROW EXECUTE FUNCTION refuse_held_payout();
CREATE TRIGGER held_payout_not_sent BEFORE UPDATE ON payouts FOR EACH ROW
  WHEN (NEW.status = 'SENT' AND OLD.status <> 'SENT') EXECUTE FUNCTION refuse_held_payout();
