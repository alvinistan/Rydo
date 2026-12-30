-- Car owners and their cars, checked for Car Sharing on top of the normal checks of companies, drivers and vehicles.
-- Tables follow docs/database/design/car-sharing.sql.

ALTER TABLE owners ADD COLUMN car_sharing_only boolean NOT NULL DEFAULT false;
COMMENT ON COLUMN owners.car_sharing_only IS 'Registered only to share a private car, so the address and its proof were not asked for. Such an owner cannot offer van trips.';

CREATE TABLE cs_owner_profiles (
  owner_id uuid PRIMARY KEY REFERENCES owners,
  status text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','MORE_INFO','VERIFIED','REJECTED','SUSPENDED')),
  reason text, decided_by uuid REFERENCES users, decided_at timestamptz,
  submitted_at timestamptz NOT NULL DEFAULT now(),
  CHECK (status = 'PENDING' OR (decided_by IS NOT NULL AND decided_at IS NOT NULL)),
  CHECK (status IN ('PENDING','VERIFIED') OR reason IS NOT NULL)
);
COMMENT ON TABLE cs_owner_profiles IS 'Permission of one owner to offer shared cars. Identity, licence, photo and bank account are checked once, in owners, drivers and owner_bank_accounts.';

CREATE TABLE cs_vehicle_approvals (
  vehicle_id uuid PRIMARY KEY,
  owner_id uuid NOT NULL,
  status text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','MORE_INFO','VERIFIED','REJECTED','SUSPENDED')),
  max_shared_seats smallint CHECK (max_shared_seats > 0),
  reason text, decided_by uuid REFERENCES users, decided_at timestamptz,
  submitted_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (vehicle_id, owner_id) REFERENCES vehicles (id, owner_id),
  CHECK (status = 'PENDING' OR (decided_by IS NOT NULL AND decided_at IS NOT NULL)),
  CHECK (status IN ('PENDING','VERIFIED') OR reason IS NOT NULL),
  CONSTRAINT shared_seats_decided CHECK (status <> 'VERIFIED' OR max_shared_seats IS NOT NULL)
);
COMMENT ON TABLE cs_vehicle_approvals IS 'Permission of one car for Car Sharing, on top of the normal vehicle check. The normal vehicle insurance is enough; no extra passenger cover is asked for.';

CREATE TABLE cs_check_history (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  owner_id uuid NOT NULL REFERENCES owners,
  vehicle_id uuid,
  from_status text, to_status text NOT NULL,
  reason text, decided_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (vehicle_id, owner_id) REFERENCES vehicles (id, owner_id)
);
CREATE INDEX cs_check_history_idx ON cs_check_history (owner_id, vehicle_id);
COMMENT ON TABLE cs_check_history IS 'Every step of the checks for Car Sharing. Without a vehicle, the row is about the owner. Append-only.';
CREATE TRIGGER append_only BEFORE UPDATE OR DELETE ON cs_check_history FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER append_only_truncate BEFORE TRUNCATE ON cs_check_history EXECUTE FUNCTION forbid_change();

CREATE TABLE cs_model_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES users,
  model text NOT NULL CHECK (length(model) BETWEEN 2 AND 100),
  status text NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','ADDED','REFUSED')),
  decided_by uuid REFERENCES users, decided_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((status = 'OPEN') = (decided_by IS NULL) AND (decided_by IS NULL) = (decided_at IS NULL))
);
CREATE INDEX cs_model_requests_user_idx ON cs_model_requests (user_id);
COMMENT ON TABLE cs_model_requests IS 'Car models that an owner did not find in the list. An admin adds them to the vehicle catalogue, and then the owner can choose them.';

CREATE FUNCTION cs_check_owner_approval() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE o owners;
BEGIN
  IF NEW.status <> 'VERIFIED' THEN RETURN NEW; END IF;
  SELECT * INTO o FROM owners WHERE id = NEW.owner_id;
  IF NEW.decided_by = o.user_id THEN
    RAISE EXCEPTION 'owners cannot approve themselves' USING ERRCODE = 'check_violation';
  END IF;
  IF TG_TABLE_NAME = 'cs_owner_profiles' AND (o.verification_status <> 'VERIFIED'
     OR NOT EXISTS (SELECT 1 FROM drivers WHERE owner_id = o.id AND user_id = o.user_id AND verification_status = 'VERIFIED')
     OR NOT EXISTS (SELECT 1 FROM owner_bank_accounts WHERE owner_id = o.id AND status = 'VERIFIED')) THEN
    RAISE EXCEPTION 'identity, driving licence and bank account must be verified first' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER cs_owner_approval BEFORE INSERT OR UPDATE ON cs_owner_profiles FOR EACH ROW EXECUTE FUNCTION cs_check_owner_approval();
CREATE TRIGGER cs_vehicle_approval BEFORE INSERT OR UPDATE ON cs_vehicle_approvals FOR EACH ROW EXECUTE FUNCTION cs_check_owner_approval();

CREATE TABLE cs_emergency_contacts (
  user_id uuid PRIMARY KEY REFERENCES users,
  full_name text,
  phone text NOT NULL CHECK (phone ~ '^\+[1-9][0-9]{7,14}$'),
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE cs_emergency_contacts IS 'Whom to inform in an emergency. Never shown to other travellers.';
