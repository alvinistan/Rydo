import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'api/marketplace_api.dart';
import 'theme.dart';

/// The seats of a van from above, with the front at the top. The driver sits on the right.
class SeatPlan extends StatelessWidget {
  const SeatPlan({super.key, required this.seats, this.chosen = const [], this.canPick, this.onPick});

  final List<TripSeat> seats;
  final List<int> chosen;

  /// Which seats answer a tap. Without it, those that are free.
  final bool Function(TripSeat seat)? canPick;

  /// Null for a picture that only shows the seats.
  final ValueChanged<TripSeat>? onPick;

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
                            final seat? => _Seat(
                              seat,
                              mine: chosen.contains(seat.seatNo),
                              onTap: switch (onPick) {
                                final pick? when canPick?.call(seat) ?? seat.state == TripSeatState.available => () => pick(seat),
                                _ => null,
                              },
                              button: onPick != null,
                            ),
                            null when row == 1 && column == columns => Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(texts.appDriver, style: muted))),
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
  const _Seat(this.seat, {required this.mine, required this.onTap, required this.button});

  final TripSeat seat;
  final bool mine;
  final VoidCallback? onTap;
  final bool button;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final (text, fill, line, colour) = switch (seat.state) {
      _ when mine => (texts.seatYours, AppColors.blue, AppColors.blue, Colors.white),
      TripSeatState.booked => (texts.seatBooked, AppColors.muted, AppColors.muted, Colors.white),
      TripSeatState.held => (texts.seatHeld, const Color(0xFFFDF0D8), AppColors.orange, AppColors.orangeText),
      TripSeatState.available when seat.ladies => (texts.seatWomen, Colors.white, AppColors.greenText, AppColors.navy),
      TripSeatState.available => (texts.seatFree, Colors.white, AppColors.muted, AppColors.navy),
      _ => (texts.seatNotSold, AppColors.line, AppColors.line, AppColors.muted),
    };
    final blocked = !mine && seat.state == TripSeatState.blocked;
    return Semantics(
      button: button,
      enabled: button ? onTap != null : null,
      selected: mine,
      label: '${texts.seatOne(seat.label)}, $text',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: line, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(seat.label, style: TextStyle(color: colour, fontSize: 16, height: 1.2, fontWeight: FontWeight.w600)),
                if (blocked)
                  const Icon(Icons.close, size: 24, color: AppColors.danger)
                else
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: TextStyle(color: colour, fontSize: 13, height: 1.3)))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The usual layout of a van, before anybody has booked.
List<TripSeat> vanPlan(List<VehicleSeat> seats) => [
  for (final (index, seat) in seats.indexed)
    TripSeat(
      seatNo: index + 1,
      label: seat.label,
      row: seat.row,
      column: seat.column,
      ladies: seat.kind == 'LADIES',
      state: seat.kind == 'CLOSED' ? TripSeatState.blocked : TripSeatState.available,
    ),
];

/// How many seats are available and how many are not.
String seatSum(Texts texts, List<TripSeat> seats) {
  final closed = seats.where((seat) => seat.state == TripSeatState.blocked).length;
  return texts.layoutCounts('${seats.length - closed}', '$closed');
}

/// The name of a layout and what it means.
(String, String) templateName(Texts texts, SeatTemplate template) => switch (template) {
  SeatTemplate.standard => (texts.layoutStandard, texts.layoutStandardHelp),
  SeatTemplate.bus => (texts.layoutBus, texts.layoutBusHelp),
  SeatTemplate.noSeats => (texts.layoutNone, texts.layoutNoneHelp),
  SeatTemplate.custom => (texts.layoutCustom, texts.layoutCustomHelp),
};
