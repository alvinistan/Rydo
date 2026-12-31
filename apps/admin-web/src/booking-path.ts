/** Bookings of shared cars have their own numbers and their own record. */
export const bookingPath = (reference: string) => (reference.startsWith("CS-") ? `/car-sharing/bookings/${reference}` : `/bookings/${reference}/money`);
