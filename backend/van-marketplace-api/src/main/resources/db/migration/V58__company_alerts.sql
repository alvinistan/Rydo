-- What a company wants to be told about. Follows docs/database/design/schema.sql.
CREATE TABLE company_alerts (
  user_id uuid PRIMARY KEY REFERENCES users,
  topics text[] NOT NULL CHECK (topics <@ ARRAY['BOOKINGS','FEW_BOOKINGS','HIRE_REQUESTS','PAPERS','REVIEWS']),
  updated_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE company_alerts IS 'The notifications that a company has chosen. Without a row: all but new reviews. Messages about money, emergencies, moved passengers and checks are always sent.';
