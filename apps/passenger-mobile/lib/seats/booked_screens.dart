import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../hire/extras.dart';
import '../hire/hire_requests.dart';
import 'change_screens.dart';
import 'data.dart';
import 'home_screen.dart';
import 'parts.dart';
import 'rating_screens.dart';
import 'refund_screens.dart';
import 'track_screen.dart';

class BookedScreen extends StatelessWidget {
  const BookedScreen(this.booking, {super.key});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    if (booking.status == BookingStatus.cancelled) return CancelledScreen(booking);
    return StepScaffold(
      title: texts.bookedReference(booking.reference),
      footer: [
        FilledButton.icon(
          onPressed: () => context.push('/bookings/${booking.id}/tickets'),
          icon: const Icon(Icons.confirmation_number_outlined),
          label: Text(texts.ticketShow),
        ),
        if (booking.status == BookingStatus.confirmed) FollowButton(booking),
        TextButton(onPressed: () => context.go('/'), child: Text(texts.goHome)),
      ],
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: AppColors.greenText, borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                const Icon(Icons.check_circle, size: 56, color: Colors.white),
                Text(
                  switch (booking) {
                    Booking(type: BookingType.wholeVehicle) => texts.hireBooked,
                    Booking(move: BookingMove(answer: BookingMoveAnswer.otherTrip)) => texts.movedNewTrip,
                    Booking(replaces: BookingLink()) => texts.changeDone,
                    _ => texts.bookedTitle,
                  },
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
        Panel(
          children: [
            RouteLines.booking(booking),
            Text('${booking.vehicle}, ${booking.company}', style: const TextStyle(fontWeight: FontWeight.w600)),
            if ((booking.registrationNumber, booking.driver) case (final plate?, final driver?)) Text(texts.bookedVan(plate, driver)),
            if (booking.type == BookingType.wholeVehicle) Line(texts.hireVan, texts.hirePeople('${booking.passengerCount}')),
            Line(texts.payTotal, Format.of(context).money(booking.fare), big: true),
            if (booking.paymentMethod != BookingPaymentMethod.cash) CancelTerms(booking.refundSteps),
          ],
        ),
        if (booking.paymentMethod == BookingPaymentMethod.cash) _Cash(booking.id),
        if (booking.type == BookingType.wholeVehicle) Extras(booking.id),
        Refunds(booking.id),
        if (booking.cancellation != null)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () => context.push('/bookings/${booking.id}/${booking.options == null ? 'cancel' : 'change'}'),
            child: Text(booking.options == null ? texts.cancelLink : texts.changeLink),
          ),
      ],
    );
  }
}

/// What the passenger still pays in the van, and a receipt for each time the driver took money.
class _Cash extends ConsumerWidget {
  const _Cash(this.booking);

  final String booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return Loaded(
      ref.watch(cashProvider(booking)),
      retry: () => ref.invalidate(cashProvider(booking)),
      builder: (cash) => Panel(
        title: cash.outstanding > 0 ? texts.cashBring(format.money(cash.outstanding)) : texts.cashPaid,
        children: [
          Line(texts.cashFare, format.money(cash.due)),
          Line(texts.cashPaid, format.money(cash.collected)),
          Line(texts.cashLeft, format.money(cash.outstanding), big: true),
          for (final receipt in cash.receipts)
            Text(
              '${texts.cashReceipt(receipt.reference)}: ${format.money(receipt.amount)}, ${format.dayTime(receipt.at)}',
              style: const TextStyle(color: AppColors.muted),
            ),
        ],
      ),
    );
  }
}

class TicketsScreen extends ConsumerWidget {
  const TicketsScreen(this.booking, {super.key});

  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final provider = ticketsProvider(booking.id);
    return StepScaffold(
      title: texts.ticketYours,
      background: AppColors.navy,
      children: [
        Loaded(
          ref.watch(provider),
          retry: () => ref.invalidate(provider),
          builder: (tickets) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [for (final ticket in tickets) _ticket(texts, ticket)],
          ),
        ),
        Text(texts.ticketHelp, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
      ],
    );
  }

  Widget _ticket(Texts texts, Ticket ticket) {
    final person = booking.passengers.where((person) => person.seatNo == ticket.seatNo).firstOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          spacing: 12,
          children: [
            QrImageView(data: ticket.qr, size: 220, semanticsLabel: ticket.reference),
            Text(ticket.reference, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            switch (ticket.status) {
              TicketStatus.issued => Pill(texts.ticketReady, AppColors.greenText),
              TicketStatus.cancelled => Pill(texts.mineCancelled, AppColors.danger),
              _ => Pill(texts.ticketUsed, AppColors.muted),
            },
            const Divider(),
            RouteLines.booking(booking),
            if (person != null) ...[
              SizedBox(width: double.infinity, child: Line(texts.ticketPassenger, person.fullName)),
              SizedBox(width: double.infinity, child: Line(texts.ticketSeat, person.seat ?? texts.hireVan, big: true)),
            ],
          ],
        ),
      ),
    );
  }
}

class MyTripsScreen extends ConsumerWidget {
  const MyTripsScreen({super.key});

  static bool _payable(Booking booking) =>
      booking.status == BookingStatus.pendingPayment && (booking.heldUntil?.isAfter(DateTime.now()) ?? false);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final toRate = ref.watch(toRateProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: Text(texts.mineTitle)),
      bottomNavigationBar: const PassengerNavigation(1),
      body: SafeArea(
        child: Loaded(
          ref.watch(bookingsProvider),
          retry: () => ref.invalidate(bookingsProvider),
          builder: (bookings) {
            final coming = [
              for (final booking in bookings)
                if (_payable(booking) || booking.status == BookingStatus.confirmed && booking.arrivesAt.isAfter(DateTime.now())) booking,
            ]..sort((a, b) => a.departsAt.compareTo(b.departsAt));
            final past = bookings.where((booking) => !coming.contains(booking));
            return RefreshIndicator(
              onRefresh: () {
                ref.invalidate(hireRequestsProvider);
                ref.invalidate(toRateProvider);
                ref.invalidate(ticketHoldsProvider);
                return ref.refresh(bookingsProvider.future);
              },
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (bookings.isEmpty) ...[
                    Text(texts.mineNone),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: () => context.go('/'), child: Text(texts.goFind)),
                  ],
                  const HireRequests(),
                  if (coming.isNotEmpty) Heading(texts.mineComing),
                  for (final booking in coming) _card(context, texts, booking),
                  const HeldTickets(),
                  if (past.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 24), child: Heading(texts.minePast)),
                  for (final booking in past) _card(context, texts, booking, rate: toRate.contains(booking.id)),
                  const SizedBox(height: 16),
                  TextButton(onPressed: () => context.push('/my-car-rides'), child: Text(texts.rideBooked)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _card(BuildContext context, Texts texts, Booking booking, {bool rate = false}) {
    final payable = _payable(booking);
    final (state, colour) = switch (booking.status) {
      BookingStatus.pendingPayment when payable => (texts.mineUnpaid, AppColors.orangeText),
      BookingStatus.pendingPayment || BookingStatus.expired => (texts.mineExpired, AppColors.muted),
      BookingStatus.confirmed => (texts.mineConfirmed, AppColors.greenText),
      BookingStatus.completed => (texts.mineCompleted, AppColors.muted),
      BookingStatus.cancelled when booking.replacedBy != null => (texts.mineMoved, AppColors.muted),
      BookingStatus.cancelled when booking.ticketHold != null => (texts.holdHeld, AppColors.orangeText),
      BookingStatus.cancelled => (texts.mineCancelled, AppColors.muted),
      _ => (texts.mineMissed, AppColors.muted),
    };
    final van = booking.type == BookingType.wholeVehicle;
    final labels = booking.passengers.map((person) => person.seat).join(', ');
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [Text(booking.reference, style: const TextStyle(fontWeight: FontWeight.w600)), Pill(state, colour)],
          ),
          RouteLines.booking(booking),
          Text(
            '${van ? texts.hireVan : booking.passengers.length == 1 ? texts.seatOne(labels) : texts.seatMany(labels)} · ${booking.company}',
            style: const TextStyle(color: AppColors.muted),
          ),
          if (van && booking.status == BookingStatus.confirmed) Extras(booking.id, onlyOpen: true),
          if (booking.move?.answer == BookingMoveAnswer.waiting) ...[
            Text(texts.movedTo(booking.company), style: const TextStyle(fontWeight: FontWeight.w600)),
            FilledButton(onPressed: () => context.push('/bookings/${booking.id}/move'), child: Text(texts.movedLook)),
          ],
          if (payable) FilledButton(onPressed: () => context.push('/bookings/${booking.id}/pay'), child: Text(texts.minePay)),
          if (rate) FilledButton(onPressed: () => context.push('/bookings/${booking.id}/rate'), child: Text(texts.vanRateThis)),
          if (booking.status == BookingStatus.confirmed || booking.status == BookingStatus.completed)
            OutlinedButton(onPressed: () => context.push('/bookings/${booking.id}/tickets'), child: Text(texts.ticketShow)),
          if (booking.status == BookingStatus.confirmed) FollowButton(booking),
          if (booking.status == BookingStatus.confirmed || booking.status == BookingStatus.completed)
            TextButton(onPressed: () => context.push('/help?booking=${booking.id}'), child: Text(texts.helpGet)),
          if (booking.status == BookingStatus.confirmed || booking.status == BookingStatus.cancelled)
            TextButton(onPressed: () => context.push('/bookings/${booking.id}'), child: Text(texts.mineDetails)),
        ],
      ),
    );
  }
}
