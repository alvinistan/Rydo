import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'data.dart';
import 'words.dart';

/// Checks one ticket after the other with the camera. One ticket is for all seats of a booking.
class ScanTicketScreen extends ConsumerStatefulWidget {
  const ScanTicketScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<ScanTicketScreen> createState() => _ScanTicketState();
}

class _ScanTicketState extends ConsumerState<ScanTicketScreen> {
  bool _busy = false;
  List<CarTripPassenger>? _aboard;
  Object? _refused;

  Future<void> _check(String code) async {
    // The camera sees the same code many times in a second.
    if (_busy || _aboard != null || _refused != null || code.trim().isEmpty) return;
    setState(() => _busy = true);
    List<CarTripPassenger>? aboard;
    Object? refused;
    try {
      // A longer code is not one of ours, but the server says so in the same words.
      aboard = await ref
          .read(apiProvider)
          .carSharingBookings
          .checkCarTicket(id: widget.id, body: CarTicketCheck(code: code.length > 200 ? code.substring(0, 200) : code));
    } on Exception catch (error) {
      refused = error;
    }
    if (!mounted) return;
    if (aboard != null) ref.invalidate(rideChanges);
    setState(() {
      _busy = false;
      _aboard = aboard;
      _refused = refused;
    });
  }

  void _next() => setState(() {
    _aboard = null;
    _refused = null;
  });

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    if (_aboard != null || _refused != null) return _answer(texts);
    return StepScaffold(
      title: texts.boardScan,
      children: [
        Text(texts.boardHold, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        AspectRatio(
          aspectRatio: 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: MobileScanner(
              onDetect: (found) => _check(found.barcodes.firstOrNull?.rawValue ?? ''),
              errorBuilder: (_, _) => ColoredBox(
                color: AppColors.navy,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(texts.rideCamera, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_busy) const LinearProgressIndicator(),
      ],
    );
  }

  /// Green or red over the whole screen, so that it can be read at a glance.
  Widget _answer(Texts texts) {
    final aboard = _aboard;
    final good = aboard != null;
    final colour = good ? AppColors.greenText : AppColors.danger;
    return Scaffold(
      backgroundColor: colour,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 48, 20, 20),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 16,
                    children: [
                      CircleAvatar(radius: 44, backgroundColor: Colors.white, child: Icon(good ? Icons.check : Icons.close, size: 52, color: colour)),
                      Text(
                        good ? texts.boardAboard : texts.boardNo,
                        style: const TextStyle(color: Colors.white, fontSize: 34, height: 1.15, fontWeight: FontWeight.w800),
                      ),
                      if (good)
                        for (final person in aboard)
                          Text('${texts.seatOne(person.seat)}: ${person.fullName ?? person.booking}', style: const TextStyle(color: Colors.white, fontSize: 18))
                      else
                        Text(rideErrorText(texts, _refused!), style: const TextStyle(color: Colors.white, fontSize: 18)),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.navy),
                    onPressed: _next,
                    child: Text(good ? texts.boardNext : texts.boardAgain),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(backgroundColor: colour, foregroundColor: Colors.white, side: const BorderSide(color: Colors.white)),
                    onPressed: () => context.pop(),
                    child: Text(texts.boardBack),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
