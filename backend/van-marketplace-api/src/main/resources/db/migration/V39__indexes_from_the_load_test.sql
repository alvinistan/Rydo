-- The load test (load/run.ts) found queries that read whole tables. Only indexes, no change of any data.
CREATE INDEX trip_assignments_trip_idx ON trip_assignments (trip_id);
CREATE INDEX trip_stops_pickup_idx ON trip_stops (location_id, planned_at) WHERE allows_pickup;
CREATE INDEX seat_holds_booking_idx ON seat_holds (booking_id);
CREATE INDEX seat_holds_user_idx ON seat_holds (user_id) WHERE status = 'ACTIVE';
CREATE INDEX fare_quotes_request_idx ON fare_quotes (request_id);
CREATE INDEX ledger_entries_booking_idx ON ledger_entries (booking_id) WHERE booking_id IS NOT NULL;
CREATE INDEX payouts_settlement_idx ON payouts (settlement_id);
CREATE INDEX payouts_file_idx ON payouts (file_id) WHERE file_id IS NOT NULL;
