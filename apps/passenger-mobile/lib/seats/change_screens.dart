import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'data.dart';

const _muted = TextStyle(color: AppColors.muted);
const _warning = TextStyle(color: AppColors.orangeText, fontWeight: FontWeight.w600);

(String, Color) _state(Texts texts, TicketHoldStatus status) => switch (status) {
  TicketHoldStatus.held => (texts.holdHeld, AppColors.orangeText),
  TicketHoldStatus.used => (texts.holdUsed, AppColors.muted),
  TicketHoldStatus.refunded => (texts.holdRefunded, AppColors.muted),
  _ => (texts.holdExpired, AppColors.muted),
};

/// Sends a change and loads everything again that it touches.
mixin _Changing<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  bool busy = false;

  /// [send] gives the address of the next screen.
  Future<void> change(Future<String> Function(MovingAndHoldingTicketsClient tickets) send) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final router = GoRouter.of(context);
    final texts = Texts.of(context);
    setState(() => busy = true);
    String? next;
    try {
      next = await send(ref.read(apiProvider).movingAndHoldingTickets);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(texts, e))));
    }
    container
      ..invalidate(bookingProvider)
      ..invalidate(bookingsProvider)
      ..invalidate(ticketsProvider)
      ..invalidate(refundsProvider)
      ..invalidate(ticketHoldsProvider)
      ..invalidate(changeTripsProvider);
    if (next != null) router.go(next);
    if (mounted) setState(() => busy = false);
  }
}

String _after(Booking booking) => '/bookings/${booking.id}${booking.status == BookingStatus.pendingPayment ? '/pay' : ''}';

/// The departure is over, or the booking was changed on another device.
class _TooLate extends StatelessWidget {
  const _TooLate(this.booking);

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return StepScaffold(
      title: texts.bookedReference(booking.reference),
      footer: [FilledButton(onPressed: () => context.go('/my-trips'), child: Text(texts.mineTitle))],
      children: [Text(texts.errorChangeLate)],
    );
  }
}

/// Move, hold or cancel a paid booking.
class ChangeScreen extends StatelessWidget {
  const ChangeScreen(this.booking, {super.key});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final options = booking.options;
    if (options == null) return _TooLate(booking);
    final texts = Texts.of(context);
    final format = Format.of(context);
    final path = '/bookings/${booking.id}';
    String over(DateTime until) => until.isAfter(DateTime.now()) ? texts.changeOff : texts.changeEnded(format.dayTime(until));
    return StepScaffold(
      title: texts.changeTitle,
      subtitle: texts.bookedReference(booking.reference),
      footer: [OutlinedButton(onPressed: () => context.go(path), child: Text(texts.cancelKeep))],
      children: [
        Panel(children: [RouteLines.booking(booking)]),
        _Choice(texts.changeMove, options.move ? texts.changeMoveHelp : over(options.moveUntil), options.move ? '$path/change/trips' : null),
        _Choice(texts.changeHold, options.hold ? texts.changeHoldHelp : over(options.holdUntil), options.hold ? '$path/hold' : null),
        if (booking.cancellation case final terms?)
          _Choice(texts.changeCancel, texts.changeCancelHelp('${terms.percent}'), '$path/cancel', colour: AppColors.danger),
        if (options.move) Text(texts.changeMoveUntil(format.dayTime(options.moveUntil)), style: _warning),
        if (options.hold) Text(texts.changeHoldUntil(format.dayTime(options.holdUntil)), style: _warning),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice(this.title, this.note, this.path, {this.colour});

  final String title;
  final String note;
  final String? path;
  final Color? colour;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      title: Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: path == null ? AppColors.muted : colour)),
      subtitle: Text(note, style: _muted),
      trailing: path == null ? null : const Icon(Icons.chevron_right),
      onTap: path == null ? null : () => context.push(path!),
    ),
  );
}

class MoveSeatsScreen extends StatelessWidget {
  const MoveSeatsScreen(this.booking, {super.key});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    if (booking.options?.move != true) return _TooLate(booking);
    final texts = Texts.of(context);
    return _PickTrip(
      title: texts.changeMove,
      of: (booking: booking.id, token: null),
      value: texts.movedPaid,
      notes: [texts.changeSeats, texts.changeGone, if (booking.cancellation case final terms?) texts.changeCap('${terms.percent}')],
      take: texts.changeDo,
      pay: texts.changePay,
      send: (tickets, body) => tickets.changeBooking(id: booking.id, body: body),
      keep: TextButton(onPressed: () => context.go('/bookings/${booking.id}'), child: Text(texts.cancelKeep)),
    );
  }
}

/// Trips with enough free seats, and what the chosen one costs or gives back.
class _PickTrip extends ConsumerStatefulWidget {
  const _PickTrip({
    required this.title,
    required this.of,
    required this.value,
    required this.notes,
    required this.take,
    required this.pay,
    required this.send,
    required this.keep,
  });

  final String title;
  final ({String? booking, String? token}) of;
  final String value;
  final List<String> notes;
  final String take;
  final String Function(String amount) pay;
  final Future<Booking> Function(MovingAndHoldingTicketsClient tickets, BookingChangeInput body) send;
  final Widget keep;

  @override
  ConsumerState<_PickTrip> createState() => _PickTripState();
}

class _PickTripState extends ConsumerState<_PickTrip> with _Changing {
  DateTime? _day;
  String? _chosen;

  Future<void> _chooseDay() async {
    final today = Format.today();
    final day = await showDatePicker(context: context, initialDate: _day ?? today, firstDate: today, lastDate: today.add(const Duration(days: 180)));
    if (day != null && mounted) setState(() => _day = day);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final provider = changeTripsProvider((booking: widget.of.booking, token: widget.of.token, day: _day == null ? null : Format.isoDay(_day!)));
    final trips = ref.watch(provider);
    final offered = trips.value?.trips ?? const <ChangeTrip>[];
    final trip = offered.where((one) => one.tripId == _chosen).firstOrNull ?? offered.firstOrNull;
    return StepScaffold(
      title: widget.title,
      footer: [
        if (trip != null)
          FilledButton(
            onPressed: busy
                ? null
                : () => change(
                    (tickets) async => _after(await widget.send(tickets, BookingChangeInput(tripId: trip.tripId, price: trip.price))),
                  ),
            child: Text(trip.toPay > 0 ? widget.pay(format.money(trip.toPay)) : widget.take),
          ),
        widget.keep,
      ],
      children: [
        OutlinedButton.icon(
          onPressed: _chooseDay,
          icon: const Icon(Icons.calendar_today),
          label: Text(_day == null ? texts.changeDate : '${texts.changeDate}: ${format.day(_day!)}'),
        ),
        if (_day != null) TextButton(onPressed: () => setState(() => _day = null), child: Text(texts.changeAnyDate)),
        Loaded(
          trips,
          retry: () => ref.invalidate(provider),
          builder: (trips) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Heading(texts.changeVans('${trips.seats}')),
              if (trips.trips.isEmpty) Text(texts.changeNone, style: _warning),
              RadioGroup<String>(
                groupValue: trip?.tripId,
                onChanged: (id) => setState(() => _chosen = id),
                child: Column(
                  children: [
                    for (final one in trips.trips)
                      Card(
                        child: RadioListTile<String>(
                          value: one.tripId,
                          title: Text('${format.dayTime(one.departsAt)}\n${format.money(one.seatPrice)}'),
                          subtitle: Text('${one.company}, ${one.vehicle}\n${texts.movedFree('${one.freeSeats}')}'),
                        ),
                      ),
                  ],
                ),
              ),
              if (trip != null) ...[
                Panel(
                  children: [
                    Line(widget.value, format.money(trips.value)),
                    Line(texts.changeNewPrice('${trips.seats}'), format.money(trip.price)),
                    const Divider(height: 1),
                    if (trip.back > 0)
                      Line(texts.movedBack, format.money(trip.back), big: true)
                    else
                      Line(texts.movedMore, format.money(trip.toPay), big: true),
                  ],
                ),
                for (final note in widget.notes) Text(note, style: _muted),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class HoldScreen extends ConsumerStatefulWidget {
  const HoldScreen(this.booking, {super.key});

  final Booking booking;

  @override
  ConsumerState<HoldScreen> createState() => _HoldScreenState();
}

class _HoldScreenState extends ConsumerState<HoldScreen> with _Changing {
  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final options = booking.options;
    if (options == null || !options.hold) return _TooLate(booking);
    final texts = Texts.of(context);
    return StepScaffold(
      title: texts.changeHold,
      subtitle: texts.bookedReference(booking.reference),
      footer: [
        FilledButton(
          onPressed: busy ? null : () => change((tickets) async => '/tokens/${(await tickets.holdTicket(id: booking.id)).token}'),
          child: Text(texts.changeHold),
        ),
        OutlinedButton(onPressed: busy ? null : () => context.go('/bookings/${booking.id}'), child: Text(texts.cancelKeep)),
      ],
      children: [
        Panel(children: [RouteLines.booking(booking)]),
        Panel(
          title: texts.holdWhat,
          children: [
            for (final (number, title, note) in [
              (1, texts.holdStep1, texts.holdStep1Help),
              (2, texts.holdStep2, texts.holdStep2Help),
              (3, texts.holdStep3, texts.holdStep3Help),
            ])
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Text('$number.', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.blue)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(note, style: _muted),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
        Panel(children: [Line(texts.changeTokenValue, Format.of(context).money(booking.fare), big: true)]),
        Text(
          [texts.holdTerms('${options.tokenMonths}'), if (booking.cancellation case final terms?) texts.changeCap('${terms.percent}')].join(' '),
          style: _muted,
        ),
      ],
    );
  }
}

/// The token of one held ticket.
class TokenScreen extends ConsumerWidget {
  const TokenScreen(this.token, {super.key});

  final String token;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final holds = ref.watch(ticketHoldsProvider);
    final ticket = holds.value?.where((one) => one.token == token).firstOrNull;
    return StepScaffold(
      title: texts.holdNumber,
      footer: [
        if (ticket?.status == TicketHoldStatus.held)
          FilledButton(onPressed: () => context.push('/use-token/$token'), child: Text(texts.holdChoose)),
        if (ticket?.status == TicketHoldStatus.expired)
          FilledButton(onPressed: () => context.push('/help?booking=${ticket!.booking.id}'), child: Text(texts.helpGet)),
        if (ticket?.usedFor case final next?)
          FilledButton(onPressed: () => context.go('/bookings/${next.id}'), child: Text(texts.changeNewShow)),
        TextButton(onPressed: () => context.go('/my-trips'), child: Text(texts.mineTitle)),
      ],
      children: [
        Loaded(
          holds,
          retry: () => ref.invalidate(ticketHoldsProvider),
          builder: (_) => ticket == null
              ? Text(texts.errorToken)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          ticket.token,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 1),
                        ),
                      ),
                    ),
                    if (ticket.status == TicketHoldStatus.held)
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: ticket.token));
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texts.holdCopied)));
                        },
                        icon: const Icon(Icons.copy),
                        label: Text(texts.holdCopy),
                      ),
                    Panel(
                      children: [
                        Line(texts.holdStatus, _state(texts, ticket.status).$1),
                        Line(texts.holdUntil, format.day(Format.there(ticket.validUntil))),
                        Line(texts.holdRoute, '${format.place(ticket.from)} → ${format.place(ticket.to)}'),
                        Line(texts.holdSeats, '${ticket.seats}'),
                        Line(texts.holdValue, format.money(ticket.value), big: true),
                      ],
                    ),
                    if (ticket.status == TicketHoldStatus.held) Text(texts.holdOnce, style: _muted),
                    if (ticket.status == TicketHoldStatus.expired) Text(texts.holdExpiredHelp, style: _warning),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Asks for the number of a token.
class EnterTokenScreen extends ConsumerStatefulWidget {
  const EnterTokenScreen({super.key});

  @override
  ConsumerState<EnterTokenScreen> createState() => _EnterTokenScreenState();
}

class _EnterTokenScreenState extends ConsumerState<EnterTokenScreen> {
  final _number = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _find(List<TicketHold> holds) {
    final texts = Texts.of(context);
    final token = _number.text.trim().toUpperCase();
    final ticket = holds.where((one) => one.token == token).firstOrNull;
    if (ticket?.status == TicketHoldStatus.held) {
      setState(() => _problem = null);
      context.push('/use-token/$token');
      return;
    }
    setState(
      () => _problem = switch (ticket?.status) {
        null => texts.errorToken,
        TicketHoldStatus.expired => texts.errorTokenOver,
        _ => texts.errorTokenUsed,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final holds = ref.watch(ticketHoldsProvider);
    return StepScaffold(
      title: texts.holdUseTitle,
      footer: [FilledButton(onPressed: holds.hasValue ? () => _find(holds.requireValue) : null, child: Text(texts.holdFind))],
      children: [
        TextField(
          controller: _number,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          decoration: InputDecoration(labelText: texts.holdEnter, hintText: 'RH-XXXX-XXXX', errorText: _problem, errorMaxLines: 3),
        ),
        Loaded(holds, retry: () => ref.invalidate(ticketHoldsProvider), builder: (_) => const SizedBox.shrink()),
      ],
    );
  }
}

/// Books another trip with a token.
class UseTokenScreen extends StatelessWidget {
  const UseTokenScreen(this.token, {super.key});

  final String token;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return _PickTrip(
      title: texts.holdUseTitle,
      of: (booking: null, token: token),
      value: texts.changeTokenValue,
      notes: [texts.changeSeats],
      take: texts.changeUse,
      pay: texts.changeUsePay,
      send: (tickets, body) => tickets.useTicketHold(token: token, body: body),
      keep: TextButton(onPressed: () => context.go('/my-trips'), child: Text(texts.mineTitle)),
    );
  }
}

/// Held tickets under "My trips". Those that were used are seen in their bookings.
class HeldTickets extends ConsumerWidget {
  const HeldTickets({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final open = [
      for (final ticket in ref.watch(ticketHoldsProvider).value ?? const <TicketHold>[])
        if (ticket.status == TicketHoldStatus.held || ticket.status == TicketHoldStatus.expired) ticket,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (open.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 24), child: Heading(texts.holdMine)),
        for (final ticket in open)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Panel(
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(ticket.token, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Pill(_state(texts, ticket.status).$1, _state(texts, ticket.status).$2),
                  ],
                ),
                Text('${format.place(ticket.from)} → ${format.place(ticket.to)}, ${format.money(ticket.value)}'),
                Text('${texts.holdUntil}: ${format.day(Format.there(ticket.validUntil))}', style: _muted),
                FilledButton(onPressed: () => context.push('/tokens/${ticket.token}'), child: Text(texts.holdShow)),
              ],
            ),
          ),
        TextButton(onPressed: () => context.push('/use-token'), child: Text(texts.holdUseLink)),
      ],
    );
  }
}
