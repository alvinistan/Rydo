package app.marketplace.vehiclecatalog;

/** Only REFERENCE_ONLY comes with a seat number, and then a source is recorded. */
enum CapacityStatus {
    UNKNOWN,
    REQUIRES_VERIFICATION,
    REFERENCE_ONLY
}
