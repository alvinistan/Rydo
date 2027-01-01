package app.marketplace.common;

import io.swagger.v3.oas.annotations.media.Schema;

/** Of a passenger. Owners and drivers see only how many women and men travel. */
@Schema(name = "PassengerGender", enumAsRef = true, description = "UNDISCLOSED: the person would rather not say")
public enum Gender { FEMALE, MALE, UNDISCLOSED }
