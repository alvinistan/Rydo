import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../rides/data.dart';
import '../rides/draft.dart';
import '../rides/my_rides_screen.dart' show RideCard;
import '../rides/parts.dart';
import '../rides/price_screens.dart' show OffersToAnswer, waitsFor;
import '../rides/review_screens.dart' show RatingLine, carReviewsProvider;
import '../rides/words.dart';
import 'registration.dart';

/// What an approved owner wants to know first. Each part loads on its own, so one failure leaves the rest.
/// The same as in apps/passenger-web/src/share/dashboard.tsx.
class Dashboard extends ConsumerWidget {
  const Dashboard(this.registration, {super.key});

  final Registration registration;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(texts.dashHello(registration.driver?.fullName ?? ''), style: Theme.of(context).textTheme.headlineSmall),
        if (ref.watch(carSharingOpenProvider).value == false) Warning(texts.rideClosedOwner),
        FilledButton.icon(onPressed: () => context.push('/share/trips/new'), icon: const Icon(Icons.add), label: Text(texts.rideNew)),
        const _Offer(),
        Heading(texts.dashNext),
        const _NextTrip(),
        OutlinedButton(onPressed: () => context.push('/share/trips'), child: Text(texts.rideMine)),
        _Tile(
          path: '/share/earnings',
          title: texts.dashPayout,
          child: Loaded(
            ref.watch(carPayoutsProvider),
            retry: () => ref.invalidate(carPayoutsProvider),
            explain: rideErrorText,
            builder: (next) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(format.money(next.nextAmount), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                Note(next.heldSince == null ? format.day(DateTime.parse(next.nextPayoutOn)) : texts.payOnHold),
              ],
            ),
          ),
        ),
        _Tile(
          path: '/share/reviews',
          title: texts.rateYours,
          child: Loaded(
            ref.watch(carReviewsProvider),
            retry: () => ref.invalidate(carReviewsProvider),
            explain: rideErrorText,
            builder: (mine) => RatingLine(mine.rating),
          ),
        ),
        for (final (:path, :of, :type, :on, :over) in registration.endingPapers(Format.isoDay(Format.today())))
          _Notice(
            path: path,
            color: over ? AppColors.danger : AppColors.orangeText,
            lines: [
              (over ? texts.dashPaperOver : texts.dashPaperEnds)([_paper(texts, type), if (of.isNotEmpty) of].join(', '), format.day(DateTime.parse(on))),
            ],
          ),
      ],
    );
  }
}

String _paper(Texts texts, String type) => switch (type) {
  'LICENCE_FRONT' => texts.docLicenceFront,
  'INSURANCE' => texts.docInsurance,
  'REVENUE_LICENCE' => texts.docRevenue,
  'FITNESS' => texts.docFitness,
  'PASSENGER_PERMIT' => texts.docPermit,
  _ => texts.docOther,
};

/// One offer is shown as it is. Several are counted.
class _Offer extends ConsumerWidget {
  const _Offer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final format = Format.of(context);
    final waiting = (ref.watch(priceOffersProvider(true)).value ?? const []).where((offer) => waitsFor(offer, owner: true)).toList();
    if (waiting.isEmpty) return const SizedBox.shrink();
    if (waiting.length > 1) return const OffersToAnswer();
    final offer = waiting.single;
    return _Notice(
      path: '/share/offers/${offer.id}',
      color: AppColors.orangeText,
      lines: [
        texts.dashOffer(format.money(offer.seatPrice)),
        texts.dashOfferWho(offer.passenger.isEmpty ? texts.offerSomebody : offer.passenger, '${offer.seats}', format.dayTime(offer.departsAt)),
        if (offer.until case final until?) texts.offerUntil(format.dayTime(until)),
      ],
    );
  }
}

class _NextTrip extends ConsumerWidget {
  const _NextTrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final offers = ref.watch(priceOffersProvider(true)).value ?? const [];
    return Loaded(
      ref.watch(ridesProvider),
      retry: () => ref.invalidate(ridesProvider),
      explain: rideErrorText,
      builder: (mine) {
        final ride = nextRide(mine.rides, DateTime.now());
        if (ride == null) return Note(texts.dashNone);
        final talks = offers
            .where((offer) => offer.tripId == ride.id && (offer.status == CarPriceOfferStatus.sent || offer.status == CarPriceOfferStatus.countered))
            .fold(0, (sum, offer) => sum + offer.seats);
        return RideCard(ride, more: [if (talks > 0) Note(texts.dashTalks('$talks'))]);
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.path, required this.title, required this.child});

  final String path;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push(path),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [Note(title), child]),
      ),
    ),
  );
}

/// Something to do soon. It opens the page where it is done.
class _Notice extends StatelessWidget {
  const _Notice({required this.path, required this.color, required this.lines});

  final String path;
  final Color color;
  final List<String> lines;

  @override
  Widget build(BuildContext context) => Material(
    color: color.withValues(alpha: 0.1),
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push(path),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  for (final (index, line) in lines.indexed)
                    Text(
                      line,
                      style: TextStyle(color: color, fontWeight: index == 0 ? FontWeight.w600 : null),
                    ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: color),
          ],
        ),
      ),
    ),
  );
}
