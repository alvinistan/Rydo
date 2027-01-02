import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

typedef _Look = ({String name, Color back, Color ink});

/// The seats of a private car. There are only a few, so they stand in a row and not on a plan.
class SeatButtons extends StatelessWidget {
  const SeatButtons(this.seats, {super.key, this.chosen = const [], required this.onPick});

  final List<CarSeat> seats;
  final List<CarSeat> chosen;
  final ValueChanged<CarSeat>? onPick;

  static _Look _ladies(Texts texts) => (name: texts.seatWomen, back: AppColors.orange, ink: AppColors.navy);

  static _Look _look(Texts texts, CarSeatState state) => switch (state) {
    CarSeatState.booked => (name: texts.seatBooked, back: AppColors.seatBooked, ink: AppColors.navy),
    CarSeatState.pending => (name: texts.rideSeatPending, back: AppColors.seatPending, ink: AppColors.navy),
    CarSeatState.available => (name: texts.rideSeatFree, back: AppColors.seatFree, ink: AppColors.navy),
    _ => (name: texts.rideKept, back: AppColors.danger, ink: Colors.white),
  };

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final colours = [
      _look(texts, CarSeatState.available),
      _look(texts, CarSeatState.booked),
      _look(texts, CarSeatState.pending),
      _ladies(texts),
      _look(texts, CarSeatState.notAvailable),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [for (final seat in seats) _seat(texts, seat)]),
        Semantics(
          label: '${texts.rideSeatColours}: ${colours.map((one) => one.name).join(', ')}',
          excludeSemantics: true,
          child: Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              for (final one in colours)
                Text.rich(
                  TextSpan(
                    children: [
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Container(
                          width: 16,
                          height: 16,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(color: one.back, borderRadius: BorderRadius.circular(4)),
                        ),
                      ),
                      TextSpan(text: one.name),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _seat(Texts texts, CarSeat seat) {
    final mine = chosen.contains(seat);
    final free = seat.state == CarSeatState.available;
    final look = mine
        ? (name: texts.seatYours, back: AppColors.blue, ink: Colors.white)
        : free && seat.ladies
        ? _ladies(texts)
        : _look(texts, seat.state);
    final pick = free && onPick != null ? () => onPick!(seat) : null;
    return Semantics(
      button: true,
      enabled: pick != null,
      selected: mine,
      label: '${texts.seatOne(seat.label)}, ${look.name}',
      excludeSemantics: true,
      onTap: pick,
      child: Material(
        color: look.back,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: pick,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 84, minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    seat.label,
                    style: TextStyle(color: look.ink, fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  Text(look.name, style: TextStyle(color: look.ink)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
