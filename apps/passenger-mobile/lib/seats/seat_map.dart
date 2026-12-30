import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

/// The seats from above, with the front at the top. The driver sits on the right.
class SeatMap extends StatelessWidget {
  const SeatMap({super.key, required this.seats, required this.chosen, required this.onPick});

  final List<TripSeat> seats;
  final List<int> chosen;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final rows = seats.fold(1, (most, seat) => max(most, seat.row));
    final columns = seats.fold(4, (most, seat) => max(most, seat.column));
    const muted = TextStyle(fontSize: 13, color: AppColors.muted);
    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.line),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(44), bottom: Radius.circular(20)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 24, 12, 16),
          // A van with many columns shrinks to the width of the phone.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              spacing: 10,
              children: [
                Text(texts.seatFront, style: muted),
                for (var row = 1; row <= rows; row++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      for (var column = 1; column <= columns; column++)
                        SizedBox(
                          width: 66,
                          height: 58,
                          child: switch (seats.where((seat) => seat.row == row && seat.column == column).firstOrNull) {
                            final seat? => _Seat(seat, mine: chosen.contains(seat.seatNo), onTap: () => onPick(seat.seatNo)),
                            null when row == 1 && column == columns => Center(child: Text(texts.appDriver, style: muted)),
                            null => null,
                          },
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Seat extends StatelessWidget {
  const _Seat(this.seat, {required this.mine, required this.onTap});

  final TripSeat seat;
  final bool mine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final (text, fill, line, colour) = switch (seat.state) {
      _ when mine => (texts.seatYours, AppColors.blue, AppColors.blue, Colors.white),
      TripSeatState.booked => (texts.seatBooked, AppColors.line, AppColors.line, AppColors.muted),
      TripSeatState.held => (texts.seatHeld, const Color(0xFFFDF0D8), AppColors.orange, AppColors.orangeText),
      TripSeatState.available when seat.ladies => (texts.seatWomen, Colors.white, AppColors.greenText, AppColors.navy),
      TripSeatState.available => (texts.seatFree, Colors.white, AppColors.muted, AppColors.navy),
      _ => (texts.seatNotSold, AppColors.line, AppColors.line, AppColors.muted),
    };
    final free = seat.state == TripSeatState.available;
    return Semantics(
      button: true,
      enabled: free,
      selected: mine,
      label: '${texts.seatOne(seat.label)}, $text',
      excludeSemantics: true,
      onTap: free ? onTap : null,
      child: Material(
        color: fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: line, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: free ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(seat.label, style: TextStyle(color: colour, fontSize: 16, height: 1.2, fontWeight: FontWeight.w600)),
                Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: TextStyle(color: colour, fontSize: 13, height: 1.3)))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
