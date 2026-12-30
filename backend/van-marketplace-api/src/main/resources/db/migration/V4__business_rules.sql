-- Commission, cancellation, payout, cash and transfer rules, with their dates.
-- Follows docs/database/design/schema.sql.

CREATE TABLE business_rules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  rule_key text NOT NULL,
  owner_id uuid, -- the reference to owners follows with that table in Phase 4
  product_type text CHECK (product_type IN ('RETURN_TRIP','SCHEDULED','PRIVATE_HIRE','CAR_SHARING')),
  value jsonb NOT NULL,
  effective tstzrange NOT NULL CHECK (NOT isempty(effective) AND lower(effective) IS NOT NULL),
  reason text,
  created_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT rule_value_valid CHECK (COALESCE(CASE rule_key
    WHEN 'COMMISSION' THEN (value->>'percent')::numeric BETWEEN 0 AND 100
    WHEN 'CANCELLATION' THEN (value->>'freeUntilHours')::numeric >= 0 AND (value->>'lateRefundPercent')::numeric BETWEEN 0 AND 100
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
  END, false)),
  CONSTRAINT one_rule_at_a_time EXCLUDE USING gist (
    rule_key WITH =,
    (COALESCE(owner_id, '00000000-0000-0000-0000-000000000000'::uuid)) WITH =,
    (COALESCE(product_type, '*')) WITH =,
    effective WITH &&)
);
COMMENT ON TABLE business_rules IS 'Percentages, fees, deadlines and schedules that admins change. Each change is a new row with its own dates, so bookings and money records can keep pointing at the rule they were made under.';
COMMENT ON COLUMN business_rules.owner_id IS 'Set when the rule is for one company only. It wins over a general rule.';
COMMENT ON COLUMN business_rules.product_type IS 'Set when the rule is for one product only.';
COMMENT ON COLUMN business_rules.effective IS 'From and until when the rule applies. Never starts in the past.';

-- The defaults given by the project owner on 30 December 2026. In TRANSFER_REFUSAL the right to refuse is
-- theirs; the other values are suggested start values.
INSERT INTO business_rules (rule_key, value, effective, reason) VALUES
  ('COMMISSION', '{"percent": 10}', tstzrange(now(), NULL), 'Default'),
  ('CANCELLATION', '{"freeUntilHours": 24, "lateRefundPercent": 50}', tstzrange(now(), NULL), 'Default'),
  ('PAYOUT', '{"frequency": "WEEKLY", "weekday": 5, "minimumAmount": 0, "hoursAfterTrip": 0, "automatic": true}', tstzrange(now(), NULL), 'Default: every Friday'),
  ('CASH_PAYMENT', '{"enabled": false}', tstzrange(now(), NULL), 'Default: customers pay through the platform'),
  ('TRANSFER_DEADLINE', '{"hoursBeforeDeparture": 3}', tstzrange(now(), NULL), 'Default'),
  ('TRANSFER_DIFFERENCE', '{"method": "SHARE", "platformPercent": 100, "firstCompanyPercent": 0}', tstzrange(now(), NULL), 'Default: the platform receives the difference'),
  ('TRANSFER_REFUSAL', '{"allowed": true, "refundPercent": 100, "offerOtherTrip": true, "answerUntilHours": 1, "withoutAnswer": "ACCEPT"}', tstzrange(now(), NULL), 'Default, everything except the right to refuse is suggested');

CREATE FUNCTION business_rule(wanted_key text, for_owner uuid, for_product text, moment timestamptz) RETURNS business_rules
LANGUAGE sql STABLE AS $$
  SELECT * FROM business_rules
  WHERE rule_key = wanted_key AND effective @> moment
    AND (owner_id IS NULL OR owner_id = for_owner) AND (product_type IS NULL OR product_type = for_product)
  ORDER BY owner_id IS NULL, product_type IS NULL LIMIT 1
$$;

-- Rules are history. A running rule can only be given an end, and one that has not started can be removed.
CREATE FUNCTION protect_business_rule() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF lower(OLD.effective) <= now() THEN
      RAISE EXCEPTION 'a rule that has applied cannot be removed' USING ERRCODE = 'restrict_violation';
    END IF;
    RETURN OLD;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF lower(NEW.effective) < now() THEN
      RAISE EXCEPTION 'a rule cannot start in the past' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;
  IF to_jsonb(NEW) - 'effective' <> to_jsonb(OLD) - 'effective' OR lower(NEW.effective) <> lower(OLD.effective)
     OR upper(OLD.effective) <= now() OR upper(NEW.effective) < now() THEN
    RAISE EXCEPTION 'only the end of a current rule can change' USING ERRCODE = 'restrict_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER business_rule_protected BEFORE INSERT OR UPDATE OR DELETE ON business_rules
  FOR EACH ROW EXECUTE FUNCTION protect_business_rule();
