-- Places of Sri Lanka in three languages, stops of companies, and routes with distance and travel time.
-- Tables follow docs/database/design/schema.sql.

CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE TABLE locations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  parent_id uuid REFERENCES locations,
  owner_id uuid REFERENCES owners,
  location_type text NOT NULL CHECK (location_type IN ('PROVINCE','DISTRICT','TOWN','AIRPORT','BUS_STAND','LANDMARK','STOP')),
  name_en text NOT NULL, name_ta text, name_si text,
  aliases text NOT NULL DEFAULT '',
  geo geography(Point,4326),
  geo_source text CHECK (geo_source IN ('GEONAMES','ESTIMATE','TOWN','COMPANY','ADMIN')),
  featured boolean NOT NULL DEFAULT false,
  active boolean NOT NULL DEFAULT true,
  search_text text NOT NULL GENERATED ALWAYS AS
    (lower(name_en || ' ' || coalesce(name_ta, '') || ' ' || coalesce(name_si, '') || ' ' || aliases)) STORED,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (location_type IN ('PROVINCE','DISTRICT') OR (geo IS NOT NULL AND parent_id IS NOT NULL)),
  CHECK ((geo IS NULL) = (geo_source IS NULL)),
  CHECK (owner_id IS NULL OR location_type = 'STOP')
);
CREATE INDEX locations_geo_idx ON locations USING gist (geo);
CREATE INDEX locations_search_idx ON locations USING gin (search_text gin_trgm_ops);
CREATE INDEX locations_owner_idx ON locations (owner_id);
CREATE UNIQUE INDEX one_name_per_parent ON locations (parent_id, location_type, owner_id, lower(name_en)) NULLS NOT DISTINCT;
COMMENT ON TABLE locations IS 'Province, district, town and stop hierarchy with names in three languages.';
COMMENT ON COLUMN locations.owner_id IS 'Set only for stops that an operator defined for itself.';
COMMENT ON COLUMN locations.aliases IS 'Other names and spellings that people search for, separated by commas.';
COMMENT ON COLUMN locations.geo_source IS 'Where the position comes from. ESTIMATE: an admin still has to check it. TOWN: only the town is known.';
COMMENT ON COLUMN locations.featured IS 'Offered before the first letter is typed.';

CREATE TABLE routes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  origin_id uuid NOT NULL REFERENCES locations,
  destination_id uuid NOT NULL REFERENCES locations,
  name text NOT NULL DEFAULT '',
  distance_m integer NOT NULL CHECK (distance_m > 0),
  duration_s integer NOT NULL CHECK (duration_s > 0),
  path geography(LineString,4326),
  distance_source text NOT NULL CHECK (distance_source IN ('ESTIMATE','ADMIN','MAP_PROVIDER')),
  active boolean NOT NULL DEFAULT true,
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (origin_id <> destination_id),
  UNIQUE (origin_id, destination_id, name)
);
CREATE INDEX routes_destination_idx ON routes (destination_id);
COMMENT ON TABLE routes IS 'Reusable routes, one per direction. The name tells two ways between the same places apart and is empty for the usual one.';
COMMENT ON COLUMN routes.distance_source IS 'ESTIMATE is worked out from the straight line until an admin or a map provider gives the real distance.';

-- Starting data, which admins extend. Positions marked GEONAMES come from https://www.geonames.org (CC BY 4.0).
-- ESTIMATE positions and the Tamil and Sinhala names still need a check by people who know the places.
INSERT INTO locations (location_type, name_en, name_ta, name_si) VALUES
  ('PROVINCE', 'Western', 'மேல் மாகாணம்', 'බස්නාහිර පළාත'),
  ('PROVINCE', 'Central', 'மத்திய மாகாணம்', 'මධ්‍යම පළාත'),
  ('PROVINCE', 'Southern', 'தென் மாகாணம்', 'දකුණු පළාත'),
  ('PROVINCE', 'Northern', 'வட மாகாணம்', 'උතුරු පළාත'),
  ('PROVINCE', 'Eastern', 'கிழக்கு மாகாணம்', 'නැගෙනහිර පළාත'),
  ('PROVINCE', 'North Western', 'வடமேல் மாகாணம்', 'වයඹ පළාත'),
  ('PROVINCE', 'North Central', 'வடமத்திய மாகாணம்', 'උතුරු මැද පළාත'),
  ('PROVINCE', 'Uva', 'ஊவா மாகாணம்', 'ඌව පළාත'),
  ('PROVINCE', 'Sabaragamuwa', 'சபரகமுவ மாகாணம்', 'සබරගමුව පළාත');

INSERT INTO locations (parent_id, location_type, name_en, name_ta, name_si)
SELECT p.id, 'DISTRICT', d.en, d.ta, d.si FROM (VALUES
  ('Western', 'Colombo', 'கொழும்பு', 'කොළඹ'),
  ('Western', 'Gampaha', 'கம்பஹா', 'ගම්පහ'),
  ('Western', 'Kalutara', 'களுத்துறை', 'කළුතර'),
  ('Central', 'Kandy', 'கண்டி', 'මහනුවර'),
  ('Central', 'Matale', 'மாத்தளை', 'මාතලේ'),
  ('Central', 'Nuwara Eliya', 'நுவரெலியா', 'නුවරඑළිය'),
  ('Southern', 'Galle', 'காலி', 'ගාල්ල'),
  ('Southern', 'Matara', 'மாத்தறை', 'මාතර'),
  ('Southern', 'Hambantota', 'அம்பாந்தோட்டை', 'හම්බන්තොට'),
  ('Northern', 'Jaffna', 'யாழ்ப்பாணம்', 'යාපනය'),
  ('Northern', 'Kilinochchi', 'கிளிநொச்சி', 'කිලිනොච්චිය'),
  ('Northern', 'Mannar', 'மன்னார்', 'මන්නාරම'),
  ('Northern', 'Mullaitivu', 'முல்லைத்தீவு', 'මුලතිව්'),
  ('Northern', 'Vavuniya', 'வவுனியா', 'වවුනියාව'),
  ('Eastern', 'Trincomalee', 'திருகோணமலை', 'ත්‍රිකුණාමලය'),
  ('Eastern', 'Batticaloa', 'மட்டக்களப்பு', 'මඩකලපුව'),
  ('Eastern', 'Ampara', 'அம்பாறை', 'අම්පාර'),
  ('North Western', 'Kurunegala', 'குருநாகல்', 'කුරුණෑගල'),
  ('North Western', 'Puttalam', 'புத்தளம்', 'පුත්තලම'),
  ('North Central', 'Anuradhapura', 'அனுராதபுரம்', 'අනුරාධපුරය'),
  ('North Central', 'Polonnaruwa', 'பொலன்னறுவை', 'පොළොන්නරුව'),
  ('Uva', 'Badulla', 'பதுளை', 'බදුල්ල'),
  ('Uva', 'Monaragala', 'மொனராகலை', 'මොනරාගල'),
  ('Sabaragamuwa', 'Ratnapura', 'இரத்தினபுரி', 'රත්නපුර'),
  ('Sabaragamuwa', 'Kegalle', 'கேகாலை', 'කෑගල්ල')
) d (province, en, ta, si) JOIN locations p ON p.location_type = 'PROVINCE' AND p.name_en = d.province;

INSERT INTO locations (parent_id, location_type, name_en, name_ta, name_si, aliases, geo, geo_source, featured)
SELECT p.id, 'TOWN', t.en, t.ta, t.si, t.aliases, ST_SetSRID(ST_MakePoint(t.lng, t.lat), 4326)::geography, t.source, t.featured FROM (VALUES
  ('Colombo', 'Colombo', 'கொழும்பு', 'කොළඹ', '', 6.93548, 79.84868, 'GEONAMES', true),
  ('Colombo', 'Dehiwala-Mount Lavinia', 'தெஹிவளை-கல்கிசை', 'දෙහිවල-ගල්කිස්ස', 'Dehiwala, Mount Lavinia', 6.84019, 79.87116, 'GEONAMES', false),
  ('Colombo', 'Maharagama', 'மஹரகம', 'මහරගම', '', 6.848, 79.9265, 'GEONAMES', false),
  ('Colombo', 'Moratuwa', 'மொரட்டுவை', 'මොරටුව', '', 6.773, 79.8816, 'GEONAMES', false),
  ('Colombo', 'Sri Jayawardenepura Kotte', 'ஸ்ரீ ஜயவர்தனபுர கோட்டை', 'ශ්‍රී ජයවර්ධනපුර කෝට්ටේ', 'Kotte, Sri Jayewardenepura', 6.88297, 79.90708, 'GEONAMES', false),
  ('Colombo', 'Battaramulla', 'பத்தரமுல்லை', 'බත්තරමුල්ල', '', 6.8964, 79.9181, 'GEONAMES', false),
  ('Colombo', 'Homagama', 'ஹோமாகம', 'හෝමාගම', '', 6.844, 80.0024, 'GEONAMES', false),
  ('Colombo', 'Hanwella', 'ஹன்வெல்ல', 'හංවැල්ල', '', 6.9012, 80.0852, 'GEONAMES', false),
  ('Gampaha', 'Negombo', 'நீர்கொழும்பு', 'මීගමුව', '', 7.2083, 79.8358, 'GEONAMES', false),
  ('Gampaha', 'Katunayake', 'கட்டுநாயக்க', 'කටුනායක', 'Katunayaka', 7.16992, 79.88837, 'GEONAMES', false),
  ('Gampaha', 'Gampaha', 'கம்பஹா', 'ගම්පහ', '', 7.0897, 79.9925, 'GEONAMES', false),
  ('Gampaha', 'Ja-Ela', 'ஜா-எல', 'ජා-ඇල', 'Ja Ela', 7.0744, 79.8919, 'GEONAMES', false),
  ('Gampaha', 'Kandana', 'கந்தானை', 'කඳාන', '', 7.048, 79.8937, 'GEONAMES', false),
  ('Gampaha', 'Wattala', 'வத்தளை', 'වත්තල', '', 6.98918, 79.89167, 'GEONAMES', false),
  ('Gampaha', 'Kelaniya', 'களனி', 'කැලණිය', '', 6.9553, 79.922, 'GEONAMES', false),
  ('Gampaha', 'Minuwangoda', 'மினுவாங்கொடை', 'මිනුවන්ගොඩ', '', 7.1663, 79.9533, 'GEONAMES', false),
  ('Kalutara', 'Kalutara', 'களுத்துறை', 'කළුතර', '', 6.5831, 79.9593, 'GEONAMES', false),
  ('Kalutara', 'Panadura', 'பாணந்துறை', 'පානදුර', '', 6.7132, 79.9026, 'GEONAMES', false),
  ('Kalutara', 'Beruwala', 'பேருவளை', 'බේරුවල', '', 6.4788, 79.9828, 'GEONAMES', false),
  ('Kalutara', 'Horana', 'ஹொரணை', 'හොරණ', '', 6.7159, 80.0626, 'GEONAMES', false),
  ('Kandy', 'Kandy', 'கண்டி', 'මහනුවර', 'Mahanuwara', 7.2906, 80.6336, 'GEONAMES', false),
  ('Kandy', 'Gampola', 'கம்பளை', 'ගම්පොළ', '', 7.1643, 80.5696, 'GEONAMES', false),
  ('Kandy', 'Kadugannawa', 'கடுகண்ணாவை', 'කඩුගන්නාව', '', 7.2547, 80.5242, 'GEONAMES', false),
  ('Matale', 'Matale', 'மாத்தளை', 'මාතලේ', '', 7.4698, 80.6217, 'GEONAMES', false),
  ('Matale', 'Dambulla', 'தம்புள்ளை', 'දඹුල්ල', '', 7.86, 80.65167, 'GEONAMES', false),
  ('Matale', 'Sigiriya', 'சீகிரியா', 'සීගිරිය', '', 7.94946, 80.75037, 'GEONAMES', false),
  ('Nuwara Eliya', 'Nuwara Eliya', 'நுவரெலியா', 'නුවරඑළිය', '', 6.97078, 80.78286, 'GEONAMES', false),
  ('Nuwara Eliya', 'Hatton', 'ஹட்டன்', 'හැටන්', '', 6.8916, 80.5955, 'GEONAMES', false),
  ('Nuwara Eliya', 'Talawakele', 'தலவாக்கலை', 'තලවාකැලේ', '', 6.9371, 80.6581, 'GEONAMES', false),
  ('Galle', 'Galle', 'காலி', 'ගාල්ල', '', 6.0461, 80.2103, 'GEONAMES', false),
  ('Galle', 'Ambalangoda', 'அம்பலாங்கொடை', 'අම්බලන්ගොඩ', '', 6.2355, 80.0538, 'GEONAMES', false),
  ('Galle', 'Hikkaduwa', 'ஹிக்கடுவை', 'හික්කඩුව', '', 6.1407, 80.1012, 'GEONAMES', false),
  ('Galle', 'Bentota', 'பெந்தோட்டை', 'බෙන්තොට', '', 6.42598, 79.99575, 'GEONAMES', false),
  ('Matara', 'Matara', 'மாத்தறை', 'මාතර', '', 5.94851, 80.53528, 'GEONAMES', false),
  ('Matara', 'Weligama', 'வெலிகம', 'වැලිගම', '', 5.97501, 80.42968, 'GEONAMES', false),
  ('Matara', 'Mirissa', 'மிரிஸ்ஸ', 'මිරිස්ස', '', 5.94655, 80.45831, 'GEONAMES', false),
  ('Hambantota', 'Hambantota', 'அம்பாந்தோட்டை', 'හම්බන්තොට', '', 6.1241, 81.1185, 'GEONAMES', false),
  ('Hambantota', 'Tangalle', 'தங்காலை', 'තංගල්ල', '', 6.02338, 80.79738, 'GEONAMES', false),
  ('Hambantota', 'Ambalantota', 'அம்பலாந்தோட்டை', 'අම්බලන්තොට', '', 6.1196, 81.0214, 'GEONAMES', false),
  ('Hambantota', 'Beliatta', 'பெலியத்த', 'බෙලිඅත්ත', '', 6.0496, 80.73252, 'GEONAMES', false),
  ('Jaffna', 'Jaffna', 'யாழ்ப்பாணம்', 'යාපනය', 'Yalpanam, Yarl', 9.66845, 80.00742, 'GEONAMES', true),
  ('Jaffna', 'Point Pedro', 'பருத்தித்துறை', 'පේදුරුතුඩුව', 'Paruthithurai', 9.81667, 80.23333, 'GEONAMES', false),
  ('Jaffna', 'Valvettithurai', 'வல்வெட்டித்துறை', 'වල්වෙටිතුරෙයි', 'Valvedditturai', 9.81667, 80.16667, 'GEONAMES', false),
  ('Jaffna', 'Chavakachcheri', 'சாவகச்சேரி', 'චාවකච්චේරි', '', 9.6588, 80.1600, 'ESTIMATE', false),
  ('Jaffna', 'Nallur', 'நல்லூர்', 'නල්ලූර්', '', 9.6745, 80.0296, 'ESTIMATE', false),
  ('Kilinochchi', 'Kilinochchi', 'கிளிநொச்சி', 'කිලිනොච්චිය', '', 9.3961, 80.3982, 'GEONAMES', false),
  ('Kilinochchi', 'Paranthan', 'பரந்தன்', 'පරන්තන්', '', 9.4330, 80.4000, 'ESTIMATE', false),
  ('Mannar', 'Mannar', 'மன்னார்', 'මන්නාරම', '', 8.98945, 79.87842, 'GEONAMES', false),
  ('Mullaitivu', 'Mullaitivu', 'முல்லைத்தீவு', 'මුලතිව්', 'Mullaittivu', 9.268, 80.815, 'GEONAMES', false),
  ('Mullaitivu', 'Mankulam', 'மாங்குளம்', 'මාන්කුලම', '', 9.1333, 80.4500, 'ESTIMATE', false),
  ('Vavuniya', 'Vavuniya', 'வவுனியா', 'වවුනියාව', '', 8.7514, 80.4971, 'GEONAMES', false),
  ('Trincomalee', 'Trincomalee', 'திருகோணமலை', 'ත්‍රිකුණාමලය', 'Trinco', 8.5778, 81.2289, 'GEONAMES', false),
  ('Batticaloa', 'Batticaloa', 'மட்டக்களப்பு', 'මඩකලපුව', 'Batti', 7.7102, 81.6924, 'GEONAMES', false),
  ('Batticaloa', 'Eravur', 'ஏறாவூர்', 'එරාවුර්', '', 7.7782, 81.6038, 'GEONAMES', false),
  ('Batticaloa', 'Kattankudy', 'காத்தான்குடி', 'කාත්තන්කුඩි', '', 7.6750, 81.7300, 'ESTIMATE', false),
  ('Batticaloa', 'Vakarai', 'வாகரை', 'වාකරේ', '', 8.13333, 81.43333, 'GEONAMES', false),
  ('Ampara', 'Ampara', 'அம்பாறை', 'අම්පාර', '', 7.29754, 81.68202, 'GEONAMES', false),
  ('Ampara', 'Kalmunai', 'கல்முனை', 'කල්මුණේ', '', 7.40902, 81.83472, 'GEONAMES', false),
  ('Ampara', 'Akkaraipattu', 'அக்கரைப்பற்று', 'අක්කරපත්තුව', '', 7.2140, 81.8490, 'ESTIMATE', false),
  ('Ampara', 'Pottuvil', 'பொத்துவில்', 'පොතුවිල්', '', 6.8762, 81.8267, 'GEONAMES', false),
  ('Kurunegala', 'Kurunegala', 'குருநாகல்', 'කුරුණෑගල', '', 7.4839, 80.3683, 'GEONAMES', false),
  ('Kurunegala', 'Kuliyapitiya', 'குளியாப்பிட்டி', 'කුලියාපිටිය', '', 7.4688, 80.0401, 'GEONAMES', false),
  ('Puttalam', 'Puttalam', 'புத்தளம்', 'පුත්තලම', '', 8.0362, 79.8283, 'GEONAMES', false),
  ('Puttalam', 'Chilaw', 'சிலாபம்', 'හලාවත', 'Halawatha', 7.57583, 79.79528, 'GEONAMES', false),
  ('Anuradhapura', 'Anuradhapura', 'அனுராதபுரம்', 'අනුරාධපුරය', '', 8.31223, 80.41306, 'GEONAMES', false),
  ('Anuradhapura', 'Medawachchiya', 'மதவாச்சி', 'මැදවච්චිය', '', 8.5400, 80.4930, 'ESTIMATE', false),
  ('Anuradhapura', 'Mihintale', 'மிஹிந்தலை', 'මිහින්තලේ', '', 8.3593, 80.5103, 'GEONAMES', false),
  ('Anuradhapura', 'Habarana', 'ஹபரணை', 'හබරණ', '', 8.0367, 80.7497, 'ESTIMATE', false),
  ('Polonnaruwa', 'Polonnaruwa', 'பொலன்னறுவை', 'පොළොන්නරුව', '', 7.93965, 81.00274, 'GEONAMES', false),
  ('Badulla', 'Badulla', 'பதுளை', 'බදුල්ල', '', 6.9802, 81.0577, 'GEONAMES', false),
  ('Badulla', 'Haputale', 'ஹப்புத்தளை', 'හපුතලේ', '', 6.76566, 80.95104, 'GEONAMES', false),
  ('Badulla', 'Ella', 'எல்ல', 'ඇල්ල', '', 6.8756, 81.0463, 'GEONAMES', false),
  ('Monaragala', 'Monaragala', 'மொனராகலை', 'මොනරාගල', 'Moneragala', 6.8714, 81.3487, 'GEONAMES', false),
  ('Monaragala', 'Wellawaya', 'வெல்லவாய', 'වැල්ලවාය', '', 6.73694, 81.10279, 'GEONAMES', false),
  ('Monaragala', 'Kataragama', 'கதிர்காமம்', 'කතරගම', 'Kathirgamam', 6.4134, 81.3346, 'GEONAMES', false),
  ('Ratnapura', 'Ratnapura', 'இரத்தினபுரி', 'රත්නපුර', '', 6.6858, 80.4036, 'GEONAMES', false),
  ('Ratnapura', 'Embilipitiya', 'எம்பிலிப்பிட்டி', 'ඇඹිලිපිටිය', '', 6.3430, 80.8490, 'ESTIMATE', false),
  ('Kegalle', 'Kegalle', 'கேகாலை', 'කෑගල්ල', '', 7.2523, 80.3436, 'GEONAMES', false),
  ('Kegalle', 'Warakapola', 'வரக்காப்பொல', 'වරකාපොල', '', 7.2270, 80.1960, 'ESTIMATE', false)
) t (district, en, ta, si, aliases, lat, lng, source, featured) JOIN locations p ON p.location_type = 'DISTRICT' AND p.name_en = t.district;

INSERT INTO locations (parent_id, location_type, name_en, name_ta, name_si, aliases, geo, geo_source, featured)
SELECT p.id, x.type, x.en, x.ta, x.si, x.aliases, ST_SetSRID(ST_MakePoint(x.lng, x.lat), 4326)::geography, 'ESTIMATE', x.featured FROM (VALUES
  ('AIRPORT', 'TOWN', 'Katunayake', 'Bandaranaike International Airport', 'பண்டாரநாயக்க சர்வதேச விமான நிலையம்', 'බණ්ඩාරනායක ජාත්‍යන්තර ගුවන්තොටුපළ', 'BIA, CMB, Colombo Airport, Katunayake Airport', 7.1808, 79.8841, true),
  ('AIRPORT', 'DISTRICT', 'Jaffna', 'Jaffna International Airport', 'யாழ்ப்பாணம் சர்வதேச விமான நிலையம்', 'යාපනය ජාත්‍යන්තර ගුවන්තොටුපළ', 'JAF, Palaly', 9.7923, 80.0701, false),
  ('AIRPORT', 'DISTRICT', 'Hambantota', 'Mattala Rajapaksa International Airport', 'மத்தள ராஜபக்ஷ சர்வதேச விமான நிலையம்', 'මත්තල රාජපක්ෂ ජාත්‍යන්තර ගුවන්තොටුපළ', 'HRI', 6.2847, 81.1238, false),
  ('LANDMARK', 'TOWN', 'Colombo', 'Colombo Fort Railway Station', 'கொழும்பு கோட்டை ரயில் நிலையம்', 'කොළඹ කොටුව දුම්රිය ස්ථානය', 'Fort', 6.9336, 79.8500, false),
  ('BUS_STAND', 'TOWN', 'Colombo', 'Colombo Central Bus Stand', 'கொழும்பு மத்திய பேருந்து நிலையம்', 'කොළඹ මධ්‍යම බස් නැවතුම්පොළ', 'Pettah', 6.9353, 79.8553, false),
  ('BUS_STAND', 'TOWN', 'Jaffna', 'Jaffna Central Bus Stand', 'யாழ்ப்பாணம் மத்திய பேருந்து நிலையம்', 'යාපනය මධ්‍යම බස් නැවතුම්පොළ', '', 9.6664, 80.0128, false)
) x (type, parent_type, parent, en, ta, si, aliases, lat, lng, featured) JOIN locations p ON p.location_type = x.parent_type AND p.name_en = x.parent;
