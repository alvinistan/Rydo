-- Finding shared cars, and following a trip or a booking to its offers and money, without reading whole tables.
CREATE INDEX cs_trip_stops_pickup_idx ON cs_trip_stops (location_id, planned_at) WHERE allows_pickup;
CREATE INDEX cs_offers_trip_idx ON cs_offers (trip_id);
CREATE INDEX cs_money_lines_booking_idx ON cs_money_lines (booking_id);
