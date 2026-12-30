-- The settings of Car Sharing. The van rules stay as they are.
-- Follows docs/database/design/car-sharing.sql. Takes the next free number when it is merged.

ALTER TABLE business_rules DROP CONSTRAINT rule_value_valid;
ALTER TABLE business_rules ADD CONSTRAINT rule_value_valid CHECK (COALESCE(CASE rule_key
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
    WHEN 'CS_SEAT_PRICE' THEN COALESCE((value->>'minimum')::numeric, 1) > 0
                          AND COALESCE((value->>'maximum')::numeric, 'Infinity') >= COALESCE((value->>'minimum')::numeric, 1)
    WHEN 'CS_PASSENGER_FEE' THEN (value->>'amount')::numeric >= 0
    WHEN 'CS_NEGOTIATION' THEN jsonb_typeof(value->'enabled') = 'boolean' AND (value->>'lowestOfferPercent')::numeric BETWEEN 0 AND 100
                           AND (value->>'maxCounterOffers')::int >= 0 AND (value->>'answerHours')::numeric > 0
    WHEN 'CS_SEAT_HOLD' THEN (value->>'minutes')::numeric BETWEEN 1 AND 60
    WHEN 'CS_DETOUR' THEN (value->>'maxKm')::numeric >= 0
  END, false));

-- Owners set their own seat price, so its limits start empty. The other values are suggested start values.
INSERT INTO business_rules (rule_key, product_type, value, effective, reason) VALUES
  ('CS_SEAT_PRICE', 'CAR_SHARING', '{}', tstzrange(now(), NULL), 'Default: car owners decide'),
  ('CS_PASSENGER_FEE', 'CAR_SHARING', '{"amount": 0}', tstzrange(now(), NULL), 'Suggested: no fee'),
  ('CS_NEGOTIATION', 'CAR_SHARING', '{"enabled": true, "lowestOfferPercent": 70, "maxCounterOffers": 3, "answerHours": 12}', tstzrange(now(), NULL), 'Suggested'),
  ('CS_SEAT_HOLD', 'CAR_SHARING', '{"minutes": 8}', tstzrange(now(), NULL), 'Suggested'),
  ('CS_DETOUR', 'CAR_SHARING', '{"maxKm": 20}', tstzrange(now(), NULL), 'Suggested');
