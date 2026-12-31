-- The page with the audit log reads the newest entries first, whatever they are about.
CREATE INDEX audit_logs_time_idx ON audit_logs (created_at DESC, id DESC);
CREATE INDEX status_history_time_idx ON status_history (created_at DESC, id DESC);
