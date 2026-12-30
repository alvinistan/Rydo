import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'errors.dart';

/// Runs one change at a time and says why it failed.
mixin Saving<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  bool busy = false;

  /// What to load again after a change. Also after an error, because a change can have several steps.
  ProviderOrFamily get changes;

  /// What to say about a failure. A part of the app with its own rules can say more.
  String explain(Texts texts, Object error) => errorText(texts, error);

  /// Whether the work succeeded and this widget is still shown.
  Future<bool> run(Future<void> Function() work) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final texts = Texts.of(context);
    var done = false;
    setState(() => busy = true);
    try {
      await work();
      done = true;
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(explain(texts, e))));
    }
    container.invalidate(changes);
    if (mounted) setState(() => busy = false);
    return done && mounted;
  }
}
