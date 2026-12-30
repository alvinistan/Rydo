package app.marketplace.carsharing;

import app.marketplace.carsharing.ApprovalDto.Kind;
import app.marketplace.carsharing.ApprovalDto.State;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

/** One written confirmation. It can be ended early, and nothing else about it ever changes. */
@Entity
@Table(name = "cs_approvals")
class Approval {
    @Id
    @GeneratedValue
    UUID id;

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

interface ApprovalRepository extends JpaRepository<Approval, UUID> {
    List<Approval> findAllByOrderByCreatedAtDescIdAsc();

    List<Approval> findAllByEndedAtIsNull();
}
