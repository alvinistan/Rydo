-- Vehicle catalogue: tables follow docs/database/design/schema.sql, then the starting data.
-- Seat numbers are never invented here: every variant starts without one.

CREATE TABLE vehicle_brands (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  active boolean NOT NULL DEFAULT true
);
CREATE UNIQUE INDEX vehicle_brands_name_key ON vehicle_brands (lower(name));
COMMENT ON TABLE vehicle_brands IS 'Manufacturers, for example Toyota.';

CREATE TABLE vehicle_categories (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL UNIQUE,
  name text NOT NULL, name_ta text, name_si text,
  min_passenger_seats smallint NOT NULL,
  max_passenger_seats smallint NOT NULL,
  sort_order smallint NOT NULL DEFAULT 0,
  active boolean NOT NULL DEFAULT true,
  CHECK (min_passenger_seats > 0 AND max_passenger_seats >= min_passenger_seats)
);
COMMENT ON TABLE vehicle_categories IS 'Marketplace search classes, not manufacturer specifications. Ranges overlap on purpose, so a category is chosen and never derived from the seat count.';

CREATE TABLE vehicle_models (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES vehicle_brands,
  name text NOT NULL,
  local_aliases text[] NOT NULL DEFAULT '{}',
  active boolean NOT NULL DEFAULT true
);
CREATE UNIQUE INDEX vehicle_models_name_key ON vehicle_models (brand_id, lower(name));
COMMENT ON TABLE vehicle_models IS 'Models under a brand.';
COMMENT ON COLUMN vehicle_models.local_aliases IS 'Names people search for in Sri Lanka, such as "Dolphin" or "KDH".';

CREATE TABLE vehicle_variants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  model_id uuid NOT NULL REFERENCES vehicle_models,
  model_code text CHECK (model_code = upper(model_code)),
  name text NOT NULL,
  body_type text,
  roof_type text,
  suggested_category_id uuid REFERENCES vehicle_categories,
  reference_passenger_seats smallint CHECK (reference_passenger_seats > 0),
  capacity_status text NOT NULL DEFAULT 'UNKNOWN' CHECK (capacity_status IN ('UNKNOWN','REQUIRES_VERIFICATION','REFERENCE_ONLY')),
  code_verified boolean NOT NULL DEFAULT false,
  source_note text,
  active boolean NOT NULL DEFAULT true,
  CHECK ((capacity_status = 'REFERENCE_ONLY') = (reference_passenger_seats IS NOT NULL)),
  CHECK (reference_passenger_seats IS NULL OR source_note IS NOT NULL),
  CHECK (NOT code_verified OR (model_code IS NOT NULL AND source_note IS NOT NULL))
);
CREATE UNIQUE INDEX vehicle_variants_key ON vehicle_variants (model_id, model_code, lower(name)) NULLS NOT DISTINCT;
COMMENT ON TABLE vehicle_variants IS 'Model codes and variants. A capacity here is a hint only and is never copied to a vehicle.';
COMMENT ON COLUMN vehicle_variants.source_note IS 'Where the seat number or the confirmed code comes from. Required for both.';

CREATE TABLE vehicle_features (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text NOT NULL UNIQUE,
  feature_group text NOT NULL CHECK (feature_group IN ('CLIMATE','COMFORT','SAFETY','DRIVING','CONNECTIVITY','PASSENGER')),
  name text NOT NULL, name_ta text, name_si text,
  value_type text NOT NULL DEFAULT 'BOOLEAN' CHECK (value_type IN ('BOOLEAN','NUMBER','TEXT')),
  active boolean NOT NULL DEFAULT true
);
COMMENT ON TABLE vehicle_features IS 'Configurable features. Values are recorded per vehicle, never per model code.';

INSERT INTO vehicle_categories (code, name, name_ta, name_si, min_passenger_seats, max_passenger_seats, sort_order) VALUES
  ('SMALL_CAR',    'Small car',    'சிறிய கார்',        'කුඩා කාර්',        1,  4, 1),
  ('MINI_VAN',     'Mini van',     'மினி வேன்',          'මිනි වෑන්',         4,  5, 2),
  ('COMPACT_VAN',  'Compact van',  'சிறிய வேன்',         'කුඩා වෑන්',         5,  7, 3),
  ('STANDARD_VAN', 'Standard van', 'சாதாரண வேன்',       'සාමාන්‍ය වෑන්',     8, 10, 4),
  ('LARGE_VAN',    'Large van',    'பெரிய வேன்',         'විශාල වෑන්',       11, 14, 5),
  ('COMMUTER_VAN', 'Commuter van', 'கம்யூட்டர் வேன்',    'කොමියුටර් වෑන්',   15, 16, 6),
  ('LUXURY_VAN',   'Luxury van',   'சொகுசு வேன்',        'සුඛෝපභෝගී වෑන්',    5,  8, 7);

INSERT INTO vehicle_features (feature_group, code, name, name_ta, name_si, value_type) VALUES
  ('CLIMATE','AUTO_AC','Automatic AC','தானியங்கி ஏசி','ස්වයංක්‍රීය ඒසී','BOOLEAN'),
  ('CLIMATE','HEATER','Heater','ஹீட்டர்','හීටර්','BOOLEAN'),
  ('CLIMATE','FRONT_DEFOGGER','Front defogger','முன் கண்ணாடி பனி நீக்கி','ඉදිරි වීදුරු මීදුම් ඉවත් කරනය','BOOLEAN'),
  ('CLIMATE','REAR_DEFOGGER','Rear defogger','பின் கண்ணாடி பனி நீக்கி','පසුපස වීදුරු මීදුම් ඉවත් කරනය','BOOLEAN'),
  ('CLIMATE','AIR_RECIRCULATION','Air recirculation','காற்று மறுசுழற்சி','වාතය නැවත සංසරණය','BOOLEAN'),
  ('COMFORT','POWER_WINDOWS','Power windows','பவர் ஜன்னல்கள்','පවර් ජනෙල්','BOOLEAN'),
  ('COMFORT','CENTRAL_LOCKING','Central locking','சென்ட்ரல் லாக்','සෙන්ට්‍රල් ලොක්','BOOLEAN'),
  ('COMFORT','CHILD_LOCK','Child lock','குழந்தைப் பாதுகாப்பு பூட்டு','ළමා ආරක්ෂක අගුල','BOOLEAN'),
  ('COMFORT','ADJUSTABLE_SEATS','Adjustable seats','சரிசெய்யக்கூடிய இருக்கைகள்','සීරුමාරු කළ හැකි ආසන','BOOLEAN'),
  ('COMFORT','RECLINING_SEATS','Reclining seats','சாயும் இருக்கைகள்','පසුපසට හැරවිය හැකි ආසන','BOOLEAN'),
  ('SAFETY','REVERSE_CAMERA','Reverse camera','ரிவர்ஸ் கேமரா','රිවර්ස් කැමරාව','BOOLEAN'),
  ('SAFETY','PARKING_SENSORS','Parking sensors','பார்க்கிங் சென்சார்','පාර්කින් සෙන්සර්','BOOLEAN'),
  ('SAFETY','ABS','ABS brakes','ஏபிஎஸ் பிரேக்','ඒබීඑස් තිරිංග','BOOLEAN'),
  ('SAFETY','AIRBAGS','Airbags','ஏர்பேக்','එයාර්බෑග්','BOOLEAN'),
  ('SAFETY','FOUR_WHEEL_DRIVE','4WD / AWD','நான்கு சக்கர இயக்கம்','සිව් රෝද ධාවනය','BOOLEAN'),
  ('DRIVING','ECO_MODE','ECO mode','ஈகோ மோட்','ඊකෝ මෝඩ්','BOOLEAN'),
  ('DRIVING','SPORT_MODE','Sport mode','ஸ்போர்ட் மோட்','ස්පෝර්ට් මෝඩ්','BOOLEAN'),
  ('DRIVING','CRUISE_CONTROL','Cruise control','குரூஸ் கண்ட்ரோல்','කෲස් කන්ට්‍රෝල්','BOOLEAN'),
  ('CONNECTIVITY','BLUETOOTH','Bluetooth','புளூடூத்','බ්ලූටූත්','BOOLEAN'),
  ('CONNECTIVITY','MUSIC_SYSTEM','Music system','இசை அமைப்பு','සංගීත පද්ධතිය','BOOLEAN'),
  ('CONNECTIVITY','GPS','GPS','ஜிபிஎஸ்','ජීපීඑස්','BOOLEAN'),
  ('CONNECTIVITY','ENTERTAINMENT','TV / entertainment','டிவி / பொழுதுபோக்கு','රූපවාහිනී / විනෝදාස්වාද','BOOLEAN'),
  ('PASSENGER','USB_CHARGING','USB charging','யூஎஸ்பி சார்ஜிங்','යූඑස්බී චාර්ජින්','BOOLEAN'),
  ('PASSENGER','TYPE_C_CHARGING','Type-C charging','டைப்-சி சார்ஜிங்','ටයිප්-සී චාර්ජින්','BOOLEAN'),
  ('PASSENGER','CHARGING_PORTS','Number of charging ports','சார்ஜிங் போர்ட்களின் எண்ணிக்கை','චාර්ජින් පෝට් ගණන','NUMBER'),
  ('PASSENGER','PASSENGER_SEAT_BELTS','Passenger seat belts','பயணிகள் சீட் பெல்ட்','මගී ආසන පටි','BOOLEAN');

INSERT INTO vehicle_brands (name) VALUES
  ('Suzuki'), ('Toyota'), ('Nissan'), ('Mitsubishi'), ('Daihatsu'), ('Mazda'), ('Mercedes-Benz'), ('Honda');

INSERT INTO vehicle_models (brand_id, name, local_aliases)
SELECT b.id, m.name, m.aliases FROM (VALUES
  ('Suzuki', 'Wagon R', '{WagonR}'::text[]),
  ('Suzuki', 'Every', '{}'),
  ('Toyota', 'Dolphin', '{Hiace Dolphin}'),
  ('Toyota', 'Hiace', '{}'),
  ('Toyota', 'Hiace KDH', '{KDH}'),
  ('Toyota', 'TownAce', '{Town Ace}'),
  ('Toyota', 'Noah', '{}'),
  ('Toyota', 'Voxy', '{}'),
  ('Toyota', 'Alphard', '{}'),
  ('Toyota', 'Super Grandia', '{}'),
  ('Toyota', 'Prius', '{}'),
  ('Toyota', 'Axio', '{Corolla Axio}'),
  ('Toyota', 'Allion', '{}'),
  ('Nissan', 'Caravan', '{}'),
  ('Nissan', 'Clipper', '{}'),
  ('Nissan', 'Vanette', '{}'),
  ('Mitsubishi', 'Delica', '{L300}'),
  ('Daihatsu', 'Hijet', '{}'),
  ('Mazda', 'Bongo', '{}'),
  ('Mercedes-Benz', 'Vito', '{}'),
  ('Honda', 'Vezel', '{}')
) AS m (brand, name, aliases) JOIN vehicle_brands b ON b.name = m.brand;

-- Codes and variants as given in the project brief. None is marked as confirmed.
INSERT INTO vehicle_variants (model_id, model_code, name, body_type, roof_type)
SELECT m.id, v.code, v.name, v.body, v.roof FROM (VALUES
  ('Wagon R', 'MH34S', 'Standard', NULL, NULL), ('Wagon R', 'MH44S', 'Standard', NULL, NULL),
  ('Wagon R', 'MH55S', 'Standard', NULL, NULL), ('Wagon R', 'MH85S', 'Standard', NULL, NULL),
  ('Wagon R', 'MH95S', 'Standard', NULL, NULL), ('Wagon R', NULL, 'Custom Z', NULL, NULL),
  ('Dolphin', 'LH103', 'Standard', NULL, NULL), ('Dolphin', 'LH113', 'Standard', NULL, NULL),
  ('Dolphin', 'LH115', 'Standard', NULL, NULL), ('Dolphin', 'LH172', 'Standard', NULL, NULL),
  ('Dolphin', NULL, 'High Roof', NULL, 'High roof'), ('Dolphin', NULL, 'Super Long', 'Super long', NULL),
  ('Hiace KDH', 'KDH200', 'Standard', NULL, NULL), ('Hiace KDH', 'KDH201', 'Standard', NULL, NULL),
  ('Hiace KDH', 'KDH202', 'Standard', NULL, NULL), ('Hiace KDH', 'KDH220', 'Standard', NULL, NULL),
  ('Hiace KDH', 'KDH222', 'Standard', NULL, NULL), ('Hiace KDH', NULL, 'High Roof', NULL, 'High roof'),
  ('Hiace KDH', NULL, 'Super Long', 'Super long', NULL), ('Hiace KDH', NULL, 'Commuter', NULL, NULL),
  ('Caravan', 'E24', 'Standard', NULL, NULL), ('Caravan', 'E25', 'Standard', NULL, NULL),
  ('Caravan', 'E26', 'Standard', NULL, NULL), ('Caravan', NULL, 'High Roof', NULL, 'High roof'),
  ('Delica', 'L300', 'Standard', NULL, NULL), ('Delica', 'D:5', 'Standard', NULL, NULL),
  ('Delica', 'L300', 'Van', NULL, NULL)
) AS v (model, code, name, body, roof) JOIN vehicle_models m ON m.name = v.model;

-- Every other model can be registered too. Its codes are added when they are known.
INSERT INTO vehicle_variants (model_id, name)
SELECT id, 'Standard' FROM vehicle_models m WHERE NOT EXISTS (SELECT 1 FROM vehicle_variants v WHERE v.model_id = m.id);

UPDATE vehicle_variants SET capacity_status = 'REQUIRES_VERIFICATION',
  source_note = 'Some catalogue examples show four passenger seats without the driver. Check the registration document.'
WHERE model_id = (SELECT id FROM vehicle_models WHERE name = 'Wagon R');
UPDATE vehicle_variants SET
  source_note = source_note || ' Code to confirm: Japanese catalogue sites list the Custom Z of 2022 under MH55S, MH85S and MH95S.'
WHERE name = 'Custom Z';
