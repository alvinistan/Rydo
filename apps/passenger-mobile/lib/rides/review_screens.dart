import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'data.dart';
import 'offer_screens.dart' show CarSharingClosed;
import 'parts.dart';
import 'photos.dart';
import 'words.dart';

/// Every review hangs on this, because one that is written opens another.
final _reviewChanges = Provider<Object>((ref) {
  ref.watch(sessionProvider.select((session) => session.value));
  return Object();
});

final _ofBookingProvider = FutureProvider.autoDispose.family<CarBookingReviews, String>((ref, id) {
  ref.watch(_reviewChanges);
  return ref.watch(apiProvider).carSharingReviews.getCarBookingReviews(id: id);
}, retry: (_, _) => null);

final carReviewsProvider = FutureProvider.autoDispose<CarOwnerReviews>((ref) {
  ref.watch(_reviewChanges);
  return ref.watch(apiProvider).carSharingReviews.getMyCarReviews();
}, retry: (_, _) => null);

final _profileProvider = FutureProvider.autoDispose.family<CarOwnerProfile, String>(
  (ref, trip) => ref.watch(apiProvider).carSharingReviews.getCarOwnerProfile(id: trip),
  retry: (_, _) => null,
);

String _rating(Texts texts, CarRating? rating) => rating == null ? texts.rateNone : texts.rateFrom(rating.average.toStringAsFixed(1), '${rating.count}');

String _name(Texts texts, String name) => name.isEmpty ? texts.offerSomebody : name;

class RatingLine extends StatelessWidget {
  const RatingLine(this.rating, {super.key});

  final CarRating? rating;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 4,
    children: [
      if (rating != null) const Icon(Icons.star, size: 18, color: AppColors.orange),
      Flexible(child: Note(_rating(Texts.of(context), rating))),
    ],
  );
}

class _Stars extends StatelessWidget {
  const _Stars(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: Texts.of(context).rateStars('$count'),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [for (var star = 1; star <= 5; star++) Icon(star <= count ? Icons.star : Icons.star_border, size: 20, color: AppColors.orange)],
    ),
  );
}

class _Review extends StatelessWidget {
  const _Review(this.review);

  final CarReview review;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(_name(Texts.of(context), review.name), style: const TextStyle(fontWeight: FontWeight.w600)),
          _Stars(review.rating),
        ],
      ),
      if (review.comment case final comment?) Text(comment),
      Note(Format.of(context).day(review.at)),
    ],
  );
}

class _Reviews extends StatelessWidget {
  const _Reviews(this.reviews);

  final List<CarReview> reviews;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Panel(title: texts.rateReviews, children: [if (reviews.isEmpty) Note(texts.rateNone), for (final review in reviews) _Review(review)]);
  }
}

/// For both people of a finished booking. What was written stays, so the screen shows it afterwards.
class RateScreen extends ConsumerWidget {
  const RateScreen(this.booking, {super.key, required this.owner});

  final String booking;
  final bool owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final provider = _ofBookingProvider(booking);
    return StepScaffold(
      title: owner ? texts.rateReviews : texts.rateTitle,
      children: [
        Loaded(
          ref.watch(provider),
          retry: () => ref.invalidate(provider),
          explain: rideErrorText,
          builder: (reviews) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Heading(owner ? texts.rateWho(_name(texts, reviews.name)) : _name(texts, reviews.name)),
              Text('${journeyText(context, reviews.from, reviews.to)}, ${Format.of(context).dayTime(reviews.departsAt)}'),
              if (reviews.until case final until?) _Form(booking, until, owner: owner) else ..._written(texts, reviews),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _written(Texts texts, CarBookingReviews reviews) => [
    if (reviews.mine case final mine?)
      Panel(title: texts.rateMine, children: [_Stars(mine.rating), if (mine.comment case final comment?) Text(comment)])
    else
      Text(texts.rateOver),
    Panel(
      title: texts.rateTheirs,
      children: [
        if (reviews.theirs case final theirs?) ...[
          _Stars(theirs.rating),
          if (theirs.comment case final comment?) Text(comment),
        ] else ...[
          Note(texts.rateTheirsNone),
          if (reviews.mine != null) Note(texts.rateBoth),
        ],
      ],
    ),
  ];
}

class _Form extends ConsumerStatefulWidget {
  const _Form(this.booking, this.until, {required this.owner});

  final String booking;
  final DateTime until;
  final bool owner;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> with Saving {
  final _text = TextEditingController();
  int _stars = 0;

  @override
  ProviderOrFamily get changes => _reviewChanges;

  @override
  String explain(Texts texts, Object error) => rideErrorText(texts, error);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() => run(() async {
    final text = _text.text.trim();
    await ref
        .read(apiProvider)
        .carSharingReviews
        .rateCarTraveller(id: widget.booking, body: CarReviewInput(rating: _stars, comment: text.isEmpty ? null : text));
    // The list of rides still offers to rate this one.
    ref
      ..invalidate(carBookingsProvider)
      ..invalidate(carBookingProvider(widget.booking));
  });

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final words = [texts.rate1, texts.rate2, texts.rate3, texts.rate4, texts.rate5];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (index, word) in words.indexed)
              Flexible(
                child: IconButton(
                  tooltip: '${texts.rateStars('${index + 1}')}, $word',
                  isSelected: _stars == index + 1,
                  iconSize: 40,
                  padding: const EdgeInsets.all(4),
                  color: AppColors.orange,
                  onPressed: () => setState(() => _stars = index + 1),
                  icon: Icon(index < _stars ? Icons.star : Icons.star_border),
                ),
              ),
          ],
        ),
        Text(_stars == 0 ? texts.rateChoose : words[_stars - 1], textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        TextField(controller: _text, maxLength: 1000, minLines: 3, maxLines: 8, decoration: InputDecoration(labelText: texts.rateMore, alignLabelWithHint: true)),
        Note('${texts.rateBoth} ${texts.rateUntil(Format.of(context).dayTime(widget.until))}'),
        FilledButton(onPressed: busy || _stars == 0 ? null : _send, child: Text(texts.rateSend)),
        if (!widget.owner)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () => context.push('/car-bookings/${widget.booking}/report'),
            child: Text(texts.rateInstead, textAlign: TextAlign.center),
          ),
      ],
    );
  }
}

/// What passengers wrote about this owner, and whom the owner can rate.
class MyReviewsScreen extends ConsumerWidget {
  const MyReviewsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final words = [texts.rate1, texts.rate2, texts.rate3, texts.rate4, texts.rate5];
    return StepScaffold(
      title: texts.rateReviews,
      children: [
        Loaded(
          ref.watch(carReviewsProvider),
          retry: () => ref.invalidate(carReviewsProvider),
          explain: rideErrorText,
          builder: (mine) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              if (mine.rating != null)
                Panel(
                  title: texts.rateYours,
                  children: [
                    RatingLine(mine.rating),
                    for (final (index, count) in mine.stars.indexed.toList().reversed)
                      if (count > 0) Line(words[index], '$count'),
                  ],
                ),
              if (mine.toRate.isNotEmpty)
                Panel(
                  title: texts.rateTurn,
                  children: [
                    for (final one in mine.toRate) ...[
                      Note(Format.of(context).dayTime(one.departsAt)),
                      OutlinedButton(
                        onPressed: () => context.push('/share/reviews/${one.bookingId}'),
                        child: Text(texts.rateWho(_name(texts, one.name)), textAlign: TextAlign.center),
                      ),
                    ],
                  ],
                ),
              _Reviews(mine.reviews),
            ],
          ),
        ),
      ],
    );
  }
}

/// The owner of a trip on sale, before somebody books.
class OwnerProfileScreen extends ConsumerWidget {
  const OwnerProfileScreen(this.trip, {super.key});

  final String trip;

  /// Exact minutes say more than anybody promised, so long times are in hours.
  static String _time(Texts texts, int minutes) =>
      minutes < 90 ? texts.profileMinutes('${minutes < 1 ? 1 : minutes}') : texts.profileHours('${(minutes / 60).round()}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final profile = ref.watch(_profileProvider(trip));
    if (profile.hasError && errorCode(profile.error!) == 'CAR_SHARING_CLOSED') {
      return StepScaffold(title: texts.shareCarOwner, children: const [CarSharingClosed()]);
    }
    return StepScaffold(
      title: texts.shareCarOwner,
      children: [
        Loaded(
          profile,
          retry: () => ref.invalidate(_profileProvider(trip)),
          explain: rideErrorText,
          builder: (owner) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Row(
                spacing: 12,
                children: [
                  OwnerFace.ofTrip(trip, owner.name),
                  Expanded(child: Heading(owner.name)),
                ],
              ),
              Note(texts.rideSince(MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(owner.since)))),
              Panel(
                children: [
                  Line(texts.rateRating, _rating(texts, owner.rating)),
                  Line(texts.profileFinished, '${owner.tripsFinished}'),
                  Line(texts.profileCancelled, '${owner.tripsCancelled}'),
                  if (owner.answerMinutes case final minutes?) Line(texts.profileAnswers, _time(texts, minutes)),
                  Fact(texts.rideCheckedByUs, texts.rideCheckedList),
                ],
              ),
              _Reviews(owner.reviews),
            ],
          ),
        ),
      ],
    );
  }
}
