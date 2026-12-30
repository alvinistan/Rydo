package app.marketplace.carsharing;

import app.marketplace.carsharing.PricingApprovalDto.Kind;
import app.marketplace.carsharing.PricingApprovalDto.PricingMethod;
import app.marketplace.carsharing.PricingApprovalDto.State;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.LockModeType;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;

/** One written confirmation. It can be ended early, and nothing else about it ever changes. */
@Entity
@Table(name = "cs_pricing_approvals")
class PricingApproval {
    @Id
    @GeneratedValue
    UUID id;

    @Enumerated(EnumType.STRING)
    PricingMethod pricingMethod;

    @Enumerated(EnumType.STRING)
    Kind kind;

    String approvedBy;
    String document;
    LocalDate validFrom;
    LocalDate validUntil;
    UUID recordedBy;
    Instant createdAt;
    Instant endedAt;
    UUID endedBy;
    String endReason;

    State stateOn(LocalDate today) {
        if (endedAt != null) {
            return State.ENDED;
        }
        if (today.isBefore(validFrom)) {
            return State.PLANNED;
        }
        return today.isAfter(validUntil) ? State.EXPIRED : State.VALID;
    }
}

interface PricingApprovalRepository extends JpaRepository<PricingApproval, UUID> {
    List<PricingApproval> findAllByOrderByCreatedAtDescIdAsc();

    List<PricingApproval> findAllByEndedAtIsNull();

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<PricingApproval> findWithLockById(UUID id);
}
