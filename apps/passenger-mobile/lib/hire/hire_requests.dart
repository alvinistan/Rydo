import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../seats/data.dart';
import '../seats/parts.dart';
import '../share/parts.dart' show Loaded, Panel;

/// Requests that still wait for a price or for a decision. Accepted ones are bookings.
class HireRequests extends ConsumerWidget {
  const HireRequests({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    return Loaded(
      ref.watch(hireRequestsProvider),
      retry: () => ref.invalidate(hireRequestsProvider),
      builder: (requests) {
        final open = [
          for (final request in requests)
            if (request.status == HireRequestStatus.open && request.pricesUntil.isAfter(DateTime.now())) request,
        ];
        if (open.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [Heading(texts.hireMine), for (final request in open) _card(context, texts, request)],
          ),
        );
      },
    );
  }

  Widget _card(BuildContext context, Texts texts, HireRequest request) {
    final prices = request.quotes.where((quote) => quote.status == HireQuoteStatus.offered || quote.status == HireQuoteStatus.accepted).length;
    return Panel(
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: prices > 0 ? Pill(texts.hirePrices('$prices'), AppColors.greenText) : Pill(texts.hireOpen, AppColors.orangeText),
        ),
        RouteLines(from: request.from, leaves: request.departsAt, to: request.to, arrives: request.arrivesAt),
        OutlinedButton(onPressed: () => context.push('/hire/${request.id}'), child: Text(texts.hireSee)),
      ],
    );
  }
}
