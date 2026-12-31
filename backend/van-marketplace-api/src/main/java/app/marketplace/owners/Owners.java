package app.marketplace.owners;

import app.marketplace.common.error.ApiException;
import app.marketplace.common.security.CurrentUser;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What other modules may ask about companies. Every query for a company starts from {@link #current()}. */
@Service
@Transactional(readOnly = true)
public class Owners {

    /**
     * A company. Its data belongs to the account {@code userId} alone.
     *
     * @param carSharingOnly registered without an address, to share a private car. Such an owner cannot offer van trips.
     */
    public record Owner(UUID id, UUID userId, String displayName, String status, boolean carSharingOnly) {

        public boolean isVerified() {
            return status.equals("VERIFIED");
        }

        /** Refuses an owner that cannot offer van trips now. */
        public void mustSellVanTrips() {
            if (!isVerified()) {
                throw new ApiException(HttpStatus.CONFLICT, "COMPANY_NOT_VERIFIED", "Your company must be approved before it can sell trips.");
            }
            if (carSharingOnly) {
                throw new ApiException(HttpStatus.CONFLICT, "CAR_SHARING_ONLY", "You are registered to share a car. Add your address to offer vans too.");
            }
        }
    }

    private static final String SELECT = "SELECT id, user_id, display_name, verification_status AS status, car_sharing_only FROM owners WHERE ";

    private final JdbcClient jdbc;

    Owners(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<Owner> ofUser(UUID userId) {
        return jdbc.sql(SELECT + "user_id = ?").param(userId).query(Owner.class).optional();
    }

    public Optional<Owner> find(UUID id) {
        return jdbc.sql(SELECT + "id = ?").param(id).query(Owner.class).optional();
    }

    /** The company of the person who is logged in. */
    public Owner current() {
        return ofUser(CurrentUser.id()).orElseThrow(
                () -> new ApiException(HttpStatus.NOT_FOUND, "NO_COMPANY", "Register your company or van first."));
    }

    /** The same, for changes. A suspended company can look but not change anything. */
    public Owner currentForChange() {
        var owner = current();
        if (owner.status().equals("SUSPENDED")) {
            throw new ApiException(HttpStatus.FORBIDDEN, "COMPANY_SUSPENDED", "This company is suspended. Please contact support.");
        }
        return owner;
    }

    /** @param status PENDING, VERIFIED or REJECTED */
    public record BankAccount(UUID id, String status) {}

    /** The newest bank account. An approved one counts before a newer one. */
    public Optional<BankAccount> bankAccount(UUID ownerId) {
        return jdbc.sql("""
                SELECT id, status FROM owner_bank_accounts WHERE owner_id = ? AND status <> 'REPLACED' ORDER BY status <> 'VERIFIED', created_at DESC LIMIT 1
                """).param(ownerId).query(BankAccount.class).optional();
    }

    public Map<UUID, String> names(Collection<UUID> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        return jdbc.sql("SELECT id, display_name FROM owners WHERE id IN (:ids)").param("ids", ids)
                .query((row, n) -> Map.entry(row.getObject("id", UUID.class), row.getString("display_name")))
                .list().stream().collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }

    /** Those of these companies that are approved, with their names. */
    public Map<UUID, String> verifiedNames(Collection<UUID> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        return jdbc.sql(SELECT + "id IN (:ids) AND verification_status = 'VERIFIED'").param("ids", ids).query(Owner.class).list().stream()
                .collect(Collectors.toMap(Owner::id, Owner::displayName));
    }

    /** The accounts of those of these companies that can offer van trips now. */
    public List<UUID> usersSellingVanTrips(Collection<UUID> ids) {
        return ids.isEmpty() ? List.of() : jdbc.sql(SELECT + "id IN (:ids) AND verification_status = 'VERIFIED' AND NOT car_sharing_only").param("ids", ids)
                .query(Owner.class).list().stream().map(Owner::userId).toList();
    }

    /** Nobody checks their own papers. */
    public void refuseOwnCheck(UUID ownerId, UUID staffId) {
        if (find(ownerId).filter(owner -> owner.userId().equals(staffId)).isPresent()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "OWN_CHECK", "Another admin must check your own company.");
        }
    }
}
