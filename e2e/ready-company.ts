import { query } from "./people";

/** An approved company with one van of 9 seats and its owner as the driver. Registration itself has its own test. */
export function readyCompany(phone: string) {
  // Seven digits, because with four of them two companies of one run can get the same number plate.
  const number = phone.slice(-7);
  const names = { company: `Trip Travels ${number}`, driver: `Trip Driver ${number}`, plate: `PY-${number}` };
  query(`
    DO $$
    DECLARE person uuid; company uuid; van uuid; layout uuid; driver uuid;
    BEGIN
      SELECT id INTO person FROM users WHERE phone = '${phone}';
      INSERT INTO user_roles (user_id, role_code) VALUES (person, 'OWNER'), (person, 'DRIVER') ON CONFLICT DO NOTHING;
      INSERT INTO owners (user_id, owner_type, display_name, legal_name, contact_phone, address, town, verification_status)
        VALUES (person, 'BUSINESS', '${names.company}', 'Test Owner', '${phone}', '1 Test Road', 'Jaffna', 'VERIFIED') RETURNING id INTO company;
      INSERT INTO drivers (owner_id, user_id, full_name, phone, licence_number, licence_class, licence_expires_on, verification_status)
        VALUES (company, person, '${names.driver}', '${phone}', 'B${phone.slice(-7)}', 'D1', current_date + 700, 'VERIFIED') RETURNING id INTO driver;
      INSERT INTO vehicles (owner_id, variant_id, category_id, registration_number, manufacture_year, air_conditioned, luggage_pieces,
          declared_passenger_seats, document_passenger_seats, verified_passenger_seats, document_count_includes_driver, verification_status)
        SELECT company, v.id, c.id, '${names.plate}', 2015, true, 4, 9, 9, 9, false, 'VERIFIED'
        FROM vehicle_variants v, vehicle_categories c WHERE v.active LIMIT 1 RETURNING id INTO van;
      INSERT INTO vehicle_seat_layouts (vehicle_id, version, row_count, column_count, is_current) VALUES (van, 1, 4, 4, true) RETURNING id INTO layout;
      INSERT INTO vehicle_seats (layout_id, label, row_no, column_no, ladies_designated)
        SELECT layout, n::text, 2 + (n - 1) / 3, 1 + (n - 1) % 3, n = 1 FROM generate_series(1, 9) n;
      INSERT INTO vehicle_documents (vehicle_id, document_type, storage_key, content_type, expires_on, status, uploaded_by)
        SELECT van, kind, 'e2e/' || van || '/' || kind, 'image/jpeg', CASE WHEN kind <> 'REGISTRATION' THEN current_date + 300 END, 'ACCEPTED', person
        FROM unnest(ARRAY['REGISTRATION','INSURANCE','REVENUE_LICENCE']) kind;
      INSERT INTO vehicle_driver_assignments (vehicle_id, owner_id, driver_id, assignment_role, effective, assigned_by)
        VALUES (van, company, driver, 'PRIMARY', tstzrange(now(), NULL), person);
    END $$`);
  return names;
}
