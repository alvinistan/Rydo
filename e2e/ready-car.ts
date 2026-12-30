import type { Page } from "@playwright/test";
import { query } from "./people";
import { readyCompany } from "./ready-company";

const STAFF = "(SELECT user_id FROM user_roles WHERE role_code = 'ADMIN' LIMIT 1)";
export const day = (ahead: number) => new Date(Date.now() + 5.5 * 3_600_000 + ahead * 86_400_000).toISOString().slice(0, 10);

/** The registration for Car Sharing and its checks have a test of their own. */
export function readyCar(phone: string) {
  const { plate } = readyCompany(phone);
  query(`
    WITH company AS (SELECT o.id FROM owners o JOIN users u ON u.id = o.user_id WHERE u.phone = '${phone}')
    INSERT INTO owner_bank_accounts (owner_id, bank_code, branch_code, branch_name, account_number_encrypted, account_last4, account_fingerprint, proof_storage_key, holder_name)
      SELECT id, '7010', '001', 'Test', 'x', '0000', id::text, 'x', 'Test Owner' FROM company;
    UPDATE owner_bank_accounts SET status = 'VERIFIED', verification_method = 'DOCUMENT', verified_by = ${STAFF}, decided_at = now()
      WHERE owner_id = (SELECT o.id FROM owners o JOIN users u ON u.id = o.user_id WHERE u.phone = '${phone}');
    INSERT INTO cs_owner_profiles (owner_id, status, decided_by, decided_at)
      SELECT o.id, 'VERIFIED', ${STAFF}, now() FROM owners o JOIN users u ON u.id = o.user_id WHERE u.phone = '${phone}';
    INSERT INTO cs_vehicle_approvals (vehicle_id, owner_id, status, max_shared_seats, decided_by, decided_at)
      SELECT id, owner_id, 'VERIFIED', 3, ${STAFF}, now() FROM vehicles WHERE registration_number = '${plate}'`);
  return plate;
}

export const close = () => {
  query(`INSERT INTO cs_openings (open, changed_by) VALUES (false, ${STAFF});
    UPDATE cs_approvals SET ended_at = now(), ended_by = ${STAFF}, end_reason = 'End of the test' WHERE ended_at IS NULL`);
};
export const open = () => {
  query(`INSERT INTO cs_approvals (kind, approved_by, document, valid_from, valid_until, recorded_by)
      SELECT kind, 'End-to-end test', 'Not a real document', current_date - 1, current_date + 90, ${STAFF} FROM unnest(ARRAY['LEGAL','INSURANCE']) kind;
    INSERT INTO cs_openings (open, changed_by) VALUES (true, ${STAFF})`);
};
export async function place(page: Page, label: string, name: string) {
  await page.getByLabel(label, { exact: true }).last().fill(name);
  await page.getByRole("option", { name }).first().click();
}
