-- The team can cancel one booking for a passenger. Follows docs/database/design/schema.sql.
ALTER TABLE refunds DROP CONSTRAINT refunds_reason_check;
ALTER TABLE refunds ADD CONSTRAINT refunds_reason_check CHECK (reason IN
  ('PASSENGER_CANCELLED','MOVE_REFUSED','TRIP_CANCELLED','PAID_TWICE','PAID_TOO_LATE','WRONG_AMOUNT','COMPLAINT','TEAM_CANCELLED'));
