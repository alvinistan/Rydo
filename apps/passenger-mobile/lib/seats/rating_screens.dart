import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';


/// The bookings that can be rated now.
final toRateProvider = FutureProvider.autoDispose<List<String>>((ref) {
  ref.watch(sessionProvider.select((session) => session.value));
  return ref.watch(apiProvider).reviews.listBookingsToReview();
}, retry: (_, _) => null);

final _ownReviewProvider = FutureProvider.autoDispose.family<OwnReview?, String>((ref, id) async {
  try {
    return await ref.watch(apiProvider).reviews.getOwnReview(id: id);
  } on Object catch (error) {
    if (errorCode(error) == 'REVIEW_NOT_FOUND') return null;
    rethrow;
  }
}, retry: (_, _) => null);

final _reviewsProvider = FutureProvider.autoDispose.family<CompanyReviews, String>(
  (ref, trip) => ref.watch(apiProvider).reviews.listCompanyReviews(id: trip),
  retry: (_, _) => null,
);

String _average(BuildContext context, CompanyRating rating) => Format.of(context).average(rating.average);

/// A company with its rating, for a list.
String rated(BuildContext context, String company, CompanyRating? rating) => rating == null
    ? Texts.of(context).rateNew(company)
    : '$company, ${_average(context, rating)} (${rating.reviews})';

String _ratingText(BuildContext context, CompanyRating rating) => rating.reviews == 1
    ? Texts.of(context).rateTrip(_average(context, rating))
    : Texts.of(context).rateTrips(_average(context, rating), '${rating.reviews}');

/// A company with a way to what passengers say about it.
class RatedCompany extends StatelessWidget {
  const RatedCompany(this.offer, {super.key});

  final TripOffer offer;

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(color: AppColors.muted);
    final rating = offer.rating;
    if (rating == null) return Text(Texts.of(context).rateNew(offer.company), style: muted);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(offer.company, style: muted),
        TextButton(onPressed: () => context.push('/trips/${offer.id}/reviews'), child: Text(_ratingText(context, rating))),
      ],
    );
  }
}

String _praiseName(Texts texts, ReviewPraise praise) => switch (praise) {
  ReviewPraise.onTime => texts.rateOnTime,
  ReviewPraise.cleanVan => texts.rateCleanVan,
  ReviewPraise.safeDriving => texts.rateSafeDriving,
  ReviewPraise.helpfulDriver => texts.rateHelpfulDriver,
};

class _Stars extends StatelessWidget {
  const _Stars(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: Texts.of(context).rateOf5('$count'),
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (var star = 1; star <= 5; star++) Icon(Icons.star, size: 20, color: star <= count ? AppColors.orange : AppColors.line)],
      ),
    ),
  );
}

class _Praised extends StatelessWidget {
  const _Praised(this.praise);

  final List<ReviewPraise> praise;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [for (final one in praise) Pill(_praiseName(Texts.of(context), one), AppColors.muted)],
  );
}

/// What passengers say about the company of a trip that is on sale.
class ReviewsScreen extends ConsumerWidget {
  const ReviewsScreen(this.trip, {super.key});

  final String trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final loaded = ref.watch(_reviewsProvider(trip));
    if (loaded.value case final all?) {
      final format = Format.of(context);
      return StepScaffold(
        title: texts.rateSay,
        children: [
          Heading(all.company),
          Text(all.rating == null ? texts.rateNone : _ratingText(context, all.rating!)),
          for (final review in all.reviews)
            Panel(
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [Text(review.author.isEmpty ? texts.rateSomebody : review.author, style: const TextStyle(fontWeight: FontWeight.w600)), _Stars(review.rating)],
                ),
                if (review.praise.isNotEmpty) _Praised(review.praise),
                if (review.comment case final comment?) Text(comment),
                Text(format.day(Format.there(review.at)), style: const TextStyle(color: AppColors.muted)),
              ],
            ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(texts.rateSay)),
      body: Center(child: Loaded(loaded, retry: () => ref.invalidate(_reviewsProvider(trip)), builder: (_) => const SizedBox())),
    );
  }
}

/// Rates a finished trip, or shows how it was rated.
class RateScreen extends ConsumerStatefulWidget {
  const RateScreen(this.booking, {super.key});

  final Booking booking;

  @override
  ConsumerState<RateScreen> createState() => _RateScreenState();
}

class _RateScreenState extends ConsumerState<RateScreen> with Saving {
  final _comment = TextEditingController();
  final _praise = <ReviewPraise>{};
  int _stars = 0;

  @override
  ProviderOrFamily get changes => toRateProvider;

  @override
  String explain(Texts texts, Object error) => switch (errorCode(error)) {
    'TRIP_NOT_FINISHED' => texts.rateNotYet,
    'TOO_LATE_TO_REVIEW' => texts.rateOver,
    _ => super.explain(texts, error),
  };

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final comment = _comment.text.trim();
    final sent = await run(
      () => ref
          .read(apiProvider)
          .reviews
          .reviewTrip(
            id: widget.booking.id,
            body: ReviewInput(rating: _stars, praise: _praise.toList(), comment: comment.isEmpty ? null : comment),
          ),
    );
    if (sent) ref.invalidate(_ownReviewProvider);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final open = ref.watch(toRateProvider);
    if (open.value case final ids?) return ids.contains(widget.booking.id) ? _form(texts) : _done(texts);
    return Scaffold(
      appBar: AppBar(title: Text(texts.rateTitle)),
      body: Center(child: Loaded(open, retry: () => ref.invalidate(toRateProvider), builder: (_) => const SizedBox())),
    );
  }

  Widget get _journey => Panel(
    children: [
      Text(widget.booking.company, style: const TextStyle(fontWeight: FontWeight.w600)),
      RouteLines.booking(widget.booking),
    ],
  );

  Widget _form(Texts texts) {
    final words = [texts.rateStar1, texts.rateStar2, texts.rateStar3, texts.rateStar4, texts.rateStar5];
    return StepScaffold(
      title: texts.rateTitle,
      footer: [FilledButton(onPressed: _stars == 0 || busy ? null : _send, child: Text(texts.rateSend))],
      children: [
        _journey,
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (index, word) in words.indexed)
              IconButton(
                tooltip: word,
                iconSize: 40,
                padding: const EdgeInsets.all(4),
                isSelected: index + 1 == _stars,
                onPressed: () => setState(() => _stars = index + 1),
                icon: Icon(Icons.star, color: index < _stars ? AppColors.orange : AppColors.line),
              ),
          ],
        ),
        Text(
          _stars == 0 ? '' : words[_stars - 1],
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        Heading(texts.rateGood),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final one in ReviewPraise.values)
              FilterChip(
                label: Text(_praiseName(texts, one)),
                selected: _praise.contains(one),
                onSelected: (yes) => setState(() => yes ? _praise.add(one) : _praise.remove(one)),
              ),
          ],
        ),
        TextField(
          controller: _comment,
          maxLength: 1000,
          minLines: 4,
          maxLines: 10,
          decoration: InputDecoration(labelText: texts.rateMore, alignLabelWithHint: true),
        ),
        Text(texts.ratePublic, style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }

  Widget _done(Texts texts) {
    final own = ref.watch(_ownReviewProvider(widget.booking.id));
    return StepScaffold(
      title: texts.rateTitle,
      footer: [OutlinedButton(onPressed: () => context.go('/my-trips'), child: Text(texts.mineTitle))],
      children: [
        if (own.hasValue)
          Heading(
            own.value != null
                ? texts.rateThanks
                : widget.booking.status == BookingStatus.completed
                ? texts.rateOver
                : texts.rateNotYet,
          )
        else
          Loaded(own, retry: () => ref.invalidate(_ownReviewProvider(widget.booking.id)), builder: (_) => const SizedBox()),
        _journey,
        if (own.value case final review?)
          Panel(
            children: [
              _Stars(review.rating),
              if (review.praise.isNotEmpty) _Praised(review.praise),
              if (review.comment case final comment?) Text(comment),
            ],
          ),
      ],
    );
  }
}
