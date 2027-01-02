-- New start values for moving passengers, and a switch with limits for extra charges. Follows docs/database/design/schema.sql.
CREATE FUNCTION valid_extra_charges(value jsonb) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT jsonb_typeof(value->'enabled') = 'boolean' AND jsonb_typeof(value->'limits') = 'object'
     AND (SELECT COALESCE(bool_and(kind IN ('WAITING','EXTRA_STOP','ROUTE_CHANGE','NIGHT','TOLL','PARKING','OTHER')
                                   AND jsonb_typeof(most) = 'number' AND (most#>>'{}')::numeric BETWEEN 1 AND 1000000), true)
                 AND (NOT (value->>'enabled')::boolean OR count(*) > 0)
          FROM jsonb_each(CASE WHEN jsonb_typeof(value->'limits') = 'object' THEN value->'limits' ELSE '{}' END) AS x(kind, most))
$$;
COMMENT ON FUNCTION valid_extra_charges(jsonb) IS 'Which kinds of extra charge a company or driver may ask for, and the most for one charge. Kinds without a limit cannot be asked for.';

ALTER TABLE business_rules DROP CONSTRAINT rule_value_valid;
ALTER TABLE business_rules ADD CONSTRAINT rule_value_valid CHECK (COALESCE(CASE rule_key
    WHEN 'COMMISSION' THEN (value->>'percent')::numeric BETWEEN 0 AND 100
    WHEN 'CANCELLATION' THEN valid_refund_steps(value)
    WHEN 'EXTRA_CHARGES' THEN valid_extra_charges(value)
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
  VALUES ('EXTRA_CHARGES', '{"enabled": false, "limits": {"WAITING": 1500, "EXTRA_STOP": 1500, "TOLL": 2000, "PARKING": 2000}}', tstzrange(now(), NULL), 'Off until an admin switches it on');

-- A company asks until 6 hours before the departure and passengers answer until 3 hours before. A rule that an admin has written stays,
-- and passengers who were moved before keep the time they were told.
WITH ended AS (
  UPDATE business_rules SET effective = tstzrange(lower(effective), now())
  WHERE rule_key IN ('TRANSFER_DEADLINE', 'TRANSFER_REFUSAL') AND owner_id IS NULL AND product_type IS NULL AND created_by IS NULL
    AND lower(effective) < now() AND effective @> now() RETURNING rule_key, value)
INSERT INTO business_rules (rule_key, value, effective, reason)
  SELECT rule_key, CASE rule_key WHEN 'TRANSFER_DEADLINE' THEN '{"hoursBeforeDeparture": 6}'::jsonb ELSE value || '{"answerUntilHours": 3}' END,
         tstzrange(now(), NULL), 'Decided on 2 January 2027' FROM ended;
