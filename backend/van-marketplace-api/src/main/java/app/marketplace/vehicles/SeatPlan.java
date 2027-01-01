package app.marketplace.vehicles;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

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

    /** Arrangements that an owner can start from. All of them are made here, so this is the place to change one. */
    @Schema(name = "SeatTemplate", enumAsRef = true, description = """
            STANDARD: every seat is for sale. BUS: the last row is not for sale. NO_SEATS: only the front seat, for vans that are hired as a whole. \
            CUSTOM: the owner has placed the seats or closed others""")
    public enum Template { STANDARD, BUS, NO_SEATS, CUSTOM }

    private SeatPlan() {}

    static List<Place> of(Template template, int seats) {
        var standard = standard(seats);
        return switch (template) {
            case STANDARD, CUSTOM -> standard;
            case BUS -> {
                int last = standard.getLast().row();
                yield standard.stream().map(place -> new Place(place.row(), place.column(), place.row() == last && last > 1 ? Kind.CLOSED : Kind.NORMAL)).toList();
            }
            case NO_SEATS -> standard.subList(0, 1);
        };
    }

    /** What a layout still looks like. Seats for ladies are for sale and make no difference. */
    static Template template(List<Place> places, int seats) {
        var now = forSale(places);
        return List.of(Template.STANDARD, Template.BUS, Template.NO_SEATS).stream().filter(one -> forSale(of(one, seats)).equals(now)).findFirst()
                .orElse(Template.CUSTOM);
    }

    private static Map<List<Integer>, Boolean> forSale(List<Place> places) {
        return places.stream().collect(Collectors.toMap(place -> List.of(place.row(), place.column()), place -> place.kind() != Kind.CLOSED));
    }

    /** At least one seat beside the driver, then rows of three. With 10 seats: one in front and three full rows. */
    private static List<Place> standard(int seats) {
        var places = new ArrayList<Place>();
        int front = seats > 4 && seats % 3 != 1 ? 2 : 1;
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
