import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/data.dart' show refundsProvider;
import '../seats/refund_screens.dart';
import 'booking_screens.dart' show carRoute;
import 'data.dart';
import 'parts.dart';
import 'words.dart';

/// Shows what comes back before paid seats in a shared car are given up.
class CarCancelScreen extends ConsumerStatefulWidget {
  const CarCancelScreen(this.booking, {super.key});

  final CarBooking booking;

  @override
  ConsumerState<CarCancelScreen> createState() => _CarCancelScreenState();
}

class _CarCancelScreenState extends ConsumerState<CarCancelScreen> {
  bool _busy = false;

  Future<void> _cancel(num refund) async {
    final id = widget.booking.id;
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final router = GoRouter.of(context);
    final texts = Texts.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(apiProvider).carSharingBookings.cancelCarBooking(id: id, body: CarBookingCancellationInput(refund: refund));
      router.go('/car-bookings/$id');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(rideErrorText(texts, e))));
    }
    container
      ..invalidate(carBookingProvider(id))
      ..invalidate(carBookingsProvider)
      ..invalidate(carOfferProvider(widget.booking.tripId))
      ..invalidate(refundsProvider((booking: id, car: true)));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final terms = booking.cancellation;
    final texts = Texts.of(context);
    if (booking.status == CarBookingStatus.cancelled) return CarCancelledScreen(booking);
    if (terms == null) {
      return StepScaffold(
        title: texts.bookedReference(booking.reference),
        footer: [FilledButton(onPressed: () => context.go('/my-car-rides'), child: Text(texts.rideBooked))],
        children: [Text(texts.errorCancelLate)],
      );
    }
    return CancelQuestion(
      reference: booking.reference,
      route: carRoute(booking),
      refund: terms.refund,
      fee: terms.fee,
      freeUntil: terms.freeUntil,
      onCancel: _busy ? null : () => _cancel(terms.refund),
      onKeep: _busy ? null : () => context.go('/car-bookings/${booking.id}'),
    );
  }
}

/// A booking that has ended, with the way of the money.
class CarCancelledScreen extends StatelessWidget {
  const CarCancelledScreen(this.booking, {super.key});

  final CarBooking booking;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return StepScaffold(
      title: texts.bookedReference(booking.reference),
      footer: [FilledButton(onPressed: () => context.go('/my-car-rides'), child: Text(texts.rideBooked))],
      children: [
        Heading(texts.mineCancelled),
        Panel(children: [carRoute(booking)]),
        Refunds(booking.id, car: true, none: Note(texts.refundNone)),
      ],
    );
  }
}

/// What the shared trips of an owner bring after the commission.
class EarningsScreen extends ConsumerWidget {
  const EarningsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(texts.rideEarnTitle)),
      body: SafeArea(
        child: Loaded(
          ref.watch(carEarningsProvider),
          retry: () => ref.invalidate(carEarningsProvider),
          explain: rideErrorText,
          builder: (earnings) => RefreshIndicator(
            onRefresh: () => ref.refresh(carEarningsProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Panel(
                  children: [
                    Line(texts.rideEarnComing, format.money(earnings.coming), big: true),
                    Line(texts.rideEarnDone, format.money(earnings.earned), big: true),
                  ],
                ),
                const SizedBox(height: 12),
                Warning(texts.rideEarnPayoutsLater),
                const SizedBox(height: 24),
                Heading(texts.rideEarnTrips),
                if (earnings.trips.isEmpty) Note(texts.rideEarnNone),
                for (final trip in earnings.trips) Padding(padding: const EdgeInsets.only(top: 12), child: _trip(context, texts, format, trip)),
                const SizedBox(height: 16),
                Note(texts.rideEarnApart),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _trip(BuildContext context, Texts texts, Format format, CarTripEarnings trip) => Panel(
    children: [
      Line(format.dayTime(trip.departsAt), format.money(trip.earns), big: true),
      Text(journeyText(context, trip.from, trip.to)),
      if (trip.status == CarTripEarningsStatus.cancelled || trip.status == CarTripEarningsStatus.completed) RidePill(trip.status.value),
      Note(texts.rideEarnLine('${trip.seats}', format.money(trip.fares), format.money(trip.commission))),
      OutlinedButton(onPressed: () => context.push('/share/trips/${trip.tripId}'), child: Text(texts.tripDetailsTitle)),
    ],
  );
}
