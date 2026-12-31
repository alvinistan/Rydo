-- A busy month for the load test: 500 companies with one van each, 1,000 trips a day for 30 days, 300 passengers.
-- Only for an empty test database on which the server has started once.
DO $$
DECLARE
  c record; person uuid; company uuid; van uuid; layout uuid; driver uuid;
BEGIN
  FOR c IN SELECT n, '+9470' || lpad(n::text, 7, '0') AS phone FROM generate_series(1, 500) n LOOP
    INSERT INTO users (full_name, phone, locale) VALUES ('Load Owner ' || c.n, c.phone, 'en') RETURNING id INTO person;
    INSERT INTO user_roles (user_id, role_code) VALUES (person, 'OWNER'), (person, 'DRIVER');
    INSERT INTO owners (user_id, owner_type, display_name, legal_name, contact_phone, address, town, verification_status)
      VALUES (person, 'BUSINESS', 'Load Travels ' || c.n, 'Load Owner', c.phone, '1 Test Road', 'Jaffna', 'VERIFIED') RETURNING id INTO company;
    INSERT INTO drivers (owner_id, user_id, full_name, phone, licence_number, licence_class, licence_expires_on, verification_status)
      VALUES (company, person, 'Load Driver ' || c.n, c.phone, 'B' || lpad(c.n::text, 7, '0'), 'D1', current_date + 700, 'VERIFIED') RETURNING id INTO driver;
    INSERT INTO vehicles (owner_id, variant_id, category_id, registration_number, manufacture_year, air_conditioned, luggage_pieces,
        declared_passenger_seats, document_passenger_seats, verified_passenger_seats, document_count_includes_driver, verification_status)
      SELECT company, v.id, k.id, 'PL-' || lpad(c.n::text, 4, '0'), 2015, true, 4, 9, 9, 9, false, 'VERIFIED'
      FROM vehicle_variants v, vehicle_categories k WHERE v.active LIMIT 1 RETURNING id INTO van;
    INSERT INTO vehicle_seat_layouts (vehicle_id, version, row_count, column_count, is_current) VALUES (van, 1, 4, 4, true) RETURNING id INTO layout;
    INSERT INTO vehicle_seats (layout_id, label, row_no, column_no, ladies_designated)
      SELECT layout, n::text, 2 + (n - 1) / 3, 1 + (n - 1) % 3, false FROM generate_series(1, 9) n;
    INSERT INTO vehicle_documents (vehicle_id, document_type, storage_key, content_type, expires_on, status, uploaded_by)
      SELECT van, kind, 'load/' || van || '/' || kind, 'image/jpeg', CASE WHEN kind <> 'REGISTRATION' THEN current_date + 300 END, 'ACCEPTED', person
      FROM unnest(ARRAY['REGISTRATION','INSURANCE','REVENUE_LICENCE']) kind;
    INSERT INTO vehicle_driver_assignments (vehicle_id, owner_id, driver_id, assignment_role, effective, assigned_by)
      VALUES (van, company, driver, 'PRIMARY', tstzrange(now(), NULL), person);
  END LOOP;
END $$;

INSERT INTO users (full_name, phone, locale) SELECT 'Load Passenger ' || n, '+9471' || lpad(n::text, 7, '0'), 'en' FROM generate_series(1, 300) n;
INSERT INTO user_roles (user_id, role_code) SELECT id, 'PASSENGER' FROM users WHERE phone LIKE '+9471%';

-- Day 0 is a trip that leaves in an hour: the first 100 vans use it to send their location.
WITH place AS (
  SELECT id, row_number() OVER (ORDER BY name_en) - 1 AS n FROM locations
  WHERE geo IS NOT NULL AND name_en IN ('Colombo','Jaffna','Kandy','Galle','Vavuniya','Anuradhapura','Trincomalee','Batticaloa','Kurunegala','Matara')
), van AS (
  SELECT o.id AS owner, o.user_id, v.id, l.id AS layout, right(o.contact_phone, 7)::int AS n
  FROM owners o JOIN vehicles v ON v.owner_id = o.id JOIN vehicle_seat_layouts l ON l.vehicle_id = v.id WHERE o.contact_phone LIKE '+9470%'
), planned AS (
  SELECT van.*, day, way, a.id AS a, b.id AS b, CASE WHEN day = 0 THEN now() + interval '1 hour'
    ELSE ((now() AT TIME ZONE 'Asia/Colombo')::date + day + time '05:00' + (van.n % 11) * interval '10 minutes' + way * interval '9 hours') AT TIME ZONE 'Asia/Colombo' END AS leaves
  FROM van CROSS JOIN generate_series(0, 31) day CROSS JOIN generate_series(0, 1) way
  JOIN place a ON a.n = CASE way WHEN 0 THEN van.n % 10 ELSE (van.n + 1 + van.n / 10 % 9) % 10 END
  JOIN place b ON b.n = CASE way WHEN 1 THEN van.n % 10 ELSE (van.n + 1 + van.n / 10 % 9) % 10 END
  WHERE day >= 2 OR day = 0 AND way = 0 AND van.n <= 100
)
INSERT INTO trips (reference, owner_id, product_type, vehicle_id, origin_id, destination_id, departs_at, arrives_at, occupied, declared_mode,
    passenger_seats, layout_id, seat_price, whole_vehicle_price, status, created_by)
  SELECT 'TR-L' || n || '-' || day || '-' || way, owner, 'RETURN_TRIP', id, a, b, leaves, leaves + interval '8 hours',
    tstzrange(leaves, leaves + interval '8 hours 30 minutes'), 'FLEXIBLE', 9, layout, 4800, 38000, 'DRAFT', user_id FROM planned;
INSERT INTO trip_stops (trip_id, stop_no, location_id, allows_pickup, allows_dropoff, planned_at)
  SELECT id, 1, origin_id, true, false, departs_at FROM trips WHERE reference LIKE 'TR-L%' UNION ALL
  SELECT id, 2, destination_id, false, true, arrives_at FROM trips WHERE reference LIKE 'TR-L%';
INSERT INTO trip_seats (trip_id, seat_no, passenger_seats, label)
  SELECT id, n, 9, n::text FROM trips, generate_series(1, 9) n WHERE reference LIKE 'TR-L%';
INSERT INTO trip_assignments (trip_id, owner_id, driver_id, occupied, assigned_by)
  SELECT t.id, t.owner_id, d.id, t.occupied, t.created_by FROM trips t JOIN drivers d ON d.owner_id = t.owner_id WHERE t.reference LIKE 'TR-L%';
UPDATE trips SET status = 'PUBLISHED' WHERE reference LIKE 'TR-L%';
ANALYZE;
