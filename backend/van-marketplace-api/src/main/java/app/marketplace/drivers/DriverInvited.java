package app.marketplace.drivers;

import java.util.UUID;

/** A company named this mobile number as its driver. The person gets a message that says how to join. */
public record DriverInvited(String phone, String company, UUID invitedBy) {}
