package app.marketplace.vehicles;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.util.ArrayList;
import java.util.List;

/**
 * Where the passenger seats are, seen from above with the front at the top. Four columns; the driver sits in row 1,
 * column 4, because the wheel is on the right.
 */
final class SeatPlan {

    static final int COLUMNS = 4;

    @Schema(name = "SeatKind")
    enum Kind { NORMAL, LADIES, CLOSED }

    @Schema(name = "VehicleSeatInput")
    record Place(@NotNull @Min(1) @Max(20) Integer row, @NotNull @Min(1) @Max(COLUMNS) Integer column, @NotNull Kind kind) {}

    private SeatPlan() {}

    /** A usual arrangement to start from. The owner moves the seats to fit the vehicle. */
    static List<Place> usual(int seats) {
        var places = new ArrayList<Place>();
        int front = seats > 4 ? 2 : 1;
        for (int column = 1; column <= Math.min(front, seats); column++) {
            places.add(new Place(1, column, Kind.NORMAL));
        }
        int left = seats - front;
        for (int row = 2; left > 0; row++) {
            // One seat left over goes into the last row, where the aisle ends.
            int inRow = left == 4 ? 4 : Math.min(3, left);
            int[] columns = inRow == 4 ? new int[] {1, 2, 3, 4} : new int[] {1, 2, 4};
            for (int i = 0; i < inRow; i++) {
                places.add(new Place(row, columns[i], Kind.NORMAL));
            }
            left -= inRow;
        }
        return places;
    }
}
