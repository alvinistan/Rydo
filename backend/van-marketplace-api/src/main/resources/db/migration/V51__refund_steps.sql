-- How much of the price comes back depends on how early somebody cancels, in as many steps as the admin wants.
-- Bookings keep the rule that they were made under. Follows docs/database/design/schema.sql.
CREATE FUNCTION valid_refund_steps(value jsonb) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE
    WHEN NOT value ? 'steps' THEN (value->>'freeUntilHours')::numeric >= 0 AND (value->>'lateRefundPercent')::numeric BETWEEN 0 AND 100
    WHEN jsonb_typeof(value->'steps') <> 'array' OR jsonb_array_length(value->'steps') NOT BETWEEN 1 AND 10 THEN false
    ELSE (SELECT bool_and(COALESCE(hours = trunc(hours) AND hours <= 8760 AND percent BETWEEN 0 AND 100 AND (hours < hours_before OR n = 1)
                                   AND (percent <= percent_before OR n = 1), false)) AND min(hours) = 0
          FROM (SELECT n, hours, percent, lag(hours) OVER w AS hours_before, lag(percent) OVER w AS percent_before
                FROM (SELECT n, (step->>'hoursBefore')::numeric AS hours, (step->>'percent')::numeric AS percent
                      FROM jsonb_array_elements(value->'steps') WITH ORDINALITY AS x(step, n)) s WINDOW w AS (ORDER BY n)) s)
  END
$$;
COMMENT ON FUNCTION valid_refund_steps(jsonb) IS 'The refund gets smaller step by step towards the departure, and the last step counts until the departure. Rules from before the steps have one free time and one percentage.';

ALTER TABLE business_rules DROP CONSTRAINT rule_value_valid;
ALTER TABLE business_rules ADD CONSTRAINT rule_value_valid CHECK (COALESCE(CASE rule_key
    WHEN 'COMMISSION' THEN (value->>'percent')::numeric BETWEEN 0 AND 100
    WHEN 'CANCELLATION' THEN valid_refund_steps(value)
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

-- The new start values. A rule that an admin has written stays.
WITH ended AS (
  UPDATE business_rules SET effective = tstzrange(lower(effective), now())
  WHERE rule_key = 'CANCELLATION' AND owner_id IS NULL AND product_type IS NULL AND created_by IS NULL AND lower(effective) < now()
    AND effective @> now() AND NOT value ? 'steps' RETURNING id)
INSERT INTO business_rules (rule_key, value, effective, reason)
  SELECT 'CANCELLATION', '{"steps": [{"hoursBefore": 72, "percent": 100}, {"hoursBefore": 48, "percent": 80}, {"hoursBefore": 12, "percent": 70}, {"hoursBefore": 0, "percent": 50}]}',
         tstzrange(now(), NULL), 'Decided on 2 January 2027' FROM ended;
