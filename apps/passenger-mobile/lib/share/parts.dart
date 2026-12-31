import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

/// A screen of the registration. With [step], one of its four steps.
class ShareScaffold extends ConsumerWidget {
  const ShareScaffold({super.key, required this.title, this.step, required this.children});

  final String title;
  final int? step;
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    // The session can also end while this screen is open.
    ref.listen(sessionProvider, (_, session) {
      if (session.value == false) context.go('/');
    });
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        // Not a lazy list: a form that scrolls away must keep what was typed.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 20,
            children: [
              if (step case final step?)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Text(texts.shareStep('$step'), style: const TextStyle(color: AppColors.muted)),
                    ExcludeSemantics(child: LinearProgressIndicator(value: step / 4, minHeight: 6, borderRadius: BorderRadius.circular(3))),
                  ],
                ),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
