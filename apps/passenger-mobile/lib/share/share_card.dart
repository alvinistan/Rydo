import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

/// The way from the home page to the registration of car owners.
class ShareCard extends StatelessWidget {
  const ShareCard({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(texts.shareTitle, style: Theme.of(context).textTheme.titleMedium),
            FilledButton(onPressed: () => context.push('/share'), child: Text(texts.shareCar)),
          ],
        ),
      ),
    );
  }
}
