-- Companies, their bank accounts and papers.
-- Tables follow docs/database/design/schema.sql.

CREATE TABLE owners (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL UNIQUE REFERENCES users,
  owner_type text NOT NULL CHECK (owner_type IN ('INDIVIDUAL','BUSINESS')),
  display_name text NOT NULL,
  legal_name text NOT NULL,
  business_registration_no text,
  identity_number_encrypted text,
  contact_phone text NOT NULL,
  address text,
  town text,
  verification_status text NOT NULL DEFAULT 'DRAFT'
    CHECK (verification_status IN ('DRAFT','PENDING','MORE_INFO','VERIFIED','REJECTED','SUSPENDED')),
  submitted_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE owners IS 'The company account of a van owner, also for a person with one van. It holds any number of vans and drivers, and receives all earnings. Tenancy boundary for vehicles, drivers, trips and money.';
COMMENT ON COLUMN owners.user_id IS 'The login. One person has one owner account.';
COMMENT ON COLUMN owners.display_name IS 'The name customers see, for example Nila Travels.';

CREATE TABLE owner_documents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  document_type text NOT NULL
    CHECK (document_type IN ('IDENTITY_FRONT','IDENTITY_BACK','BUSINESS_REGISTRATION','ADDRESS_PROOF','BANK_PROOF','OTHER')),
  storage_key text NOT NULL UNIQUE,
  content_type text NOT NULL,
  expires_on date,
  status text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','ACCEPTED','REJECTED','EXPIRED')),
  uploaded_by uuid NOT NULL REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX owner_documents_owner_idx ON owner_documents (owner_id);
COMMENT ON TABLE owner_documents IS 'Private S3 object keys for business documents. Files are never public.';

CREATE TABLE owner_verification_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  from_status text, to_status text NOT NULL,
  reason text, decided_by uuid REFERENCES users,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX owner_verification_history_owner_idx ON owner_verification_history (owner_id, created_at);
COMMENT ON TABLE owner_verification_history IS 'Append-only owner verification decisions.';

CREATE TABLE owner_bank_accounts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES owners,
  bank_code text NOT NULL, branch_code text NOT NULL, branch_name text NOT NULL,
  holder_name text NOT NULL,
  account_number_encrypted text NOT NULL,
  account_last4 char(4) NOT NULL,
  account_fingerprint text NOT NULL,
  proof_storage_key text NOT NULL,
  status text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','VERIFIED','REJECTED','REPLACED')),
  verification_method text CHECK (verification_method IN ('DOCUMENT','TEST_TRANSFER','BANK_API')),
  verified_by uuid REFERENCES users,
  decided_at timestamptz, reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, owner_id),
  CHECK (status NOT IN ('VERIFIED','REPLACED') OR (verification_method IS NOT NULL AND verified_by IS NOT NULL AND decided_at IS NOT NULL)),
  CHECK (status <> 'REJECTED' OR (reason IS NOT NULL AND decided_at IS NOT NULL))
);
CREATE UNIQUE INDEX one_verified_bank_account ON owner_bank_accounts (owner_id) WHERE status = 'VERIFIED';
CREATE UNIQUE INDEX one_pending_bank_account ON owner_bank_accounts (owner_id) WHERE status = 'PENDING';
CREATE INDEX owner_bank_accounts_fingerprint_idx ON owner_bank_accounts (account_fingerprint);
COMMENT ON COLUMN owner_bank_accounts.account_fingerprint IS 'A keyed hash. It shows when another company uses the same account, without revealing the number.';
COMMENT ON TABLE owner_bank_accounts IS 'Where earnings are paid. New details are a new row that must be verified again; the earlier account stays in use until then.';
COMMENT ON COLUMN owner_bank_accounts.account_number_encrypted IS 'Encrypted by the application before storage. Screens show only the last four digits.';
COMMENT ON COLUMN owner_bank_accounts.proof_storage_key IS 'Private S3 object key of the bank book page or statement.';

CREATE TRIGGER owner_verification_history_append_only BEFORE UPDATE OR DELETE ON owner_verification_history
  FOR EACH ROW EXECUTE FUNCTION forbid_change();

-- Bank details never change in place, and an owner cannot approve their own account.
CREATE FUNCTION protect_bank_account() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'bank accounts are kept on record' USING ERRCODE = 'restrict_violation';
  END IF;
  IF TG_OP = 'UPDATE' THEN
    IF (NEW.owner_id, NEW.bank_code, NEW.branch_code, NEW.holder_name, NEW.account_number_encrypted, NEW.account_last4)
       IS DISTINCT FROM (OLD.owner_id, OLD.bank_code, OLD.branch_code, OLD.holder_name, OLD.account_number_encrypted, OLD.account_last4) THEN
      RAISE EXCEPTION 'changed bank details need a new row and a new check' USING ERRCODE = 'restrict_violation';
    END IF;
    IF NEW.status <> OLD.status AND (OLD.status, NEW.status) NOT IN (('PENDING','VERIFIED'),('PENDING','REJECTED'),('VERIFIED','REPLACED')) THEN
      RAISE EXCEPTION 'this bank account decision is final' USING ERRCODE = 'restrict_violation';
    END IF;
  ELSIF NEW.status <> 'PENDING' THEN
    RAISE EXCEPTION 'a new bank account starts unchecked' USING ERRCODE = 'check_violation';
  END IF;
  IF EXISTS (SELECT 1 FROM owners WHERE id = NEW.owner_id AND user_id = NEW.verified_by) THEN
    RAISE EXCEPTION 'owners cannot verify their own bank account' USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER bank_account_protected BEFORE INSERT OR UPDATE OR DELETE ON owner_bank_accounts
  FOR EACH ROW EXECUTE FUNCTION protect_bank_account();

-- Rules for one company exist only for companies that exist.
ALTER TABLE business_rules ADD FOREIGN KEY (owner_id) REFERENCES owners;
