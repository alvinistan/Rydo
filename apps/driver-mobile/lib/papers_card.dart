import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'company/data.dart';
import 'profile.dart';

/// On the home page: which company the driver belongs to, and how far the check of the papers is.
class PapersCard extends ConsumerWidget {
  const PapersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final titles = Theme.of(context).textTheme.titleMedium;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: switch (ref.watch(driverProfileProvider)) {
            AsyncData(value: null) => [
              Text(texts.driverNoCompany, style: titles),
              Text(texts.driverNoCompanyHelp),
              if (ref.watch(ownCompanyProvider) case AsyncData(value: null))
                FilledButton(onPressed: () => context.push('/company/about'), child: Text(texts.ownRegisterTitle)),
              OutlinedButton(onPressed: () => ref.invalidate(driverProfileProvider), child: Text(texts.tryAgain)),
            ],
            AsyncData(value: final driver?) => [
              Text(driver.joined ? driver.company : texts.driverAdded(driver.company), style: titles),
              if (driver.joined) Align(alignment: AlignmentDirectional.centerStart, child: StateLabel.check(texts, stateOf(driver))),
              FilledButton(
                onPressed: () => context.push('/papers'),
                child: Text(driver.joined ? texts.driverPapers : texts.driverJoin),
              ),
            ],
            AsyncError(:final error) => [
              Text(errorText(texts, error)),
              OutlinedButton(onPressed: () => ref.invalidate(driverProfileProvider), child: Text(texts.tryAgain)),
            ],
            _ => [Center(child: CircularProgressIndicator(semanticsLabel: texts.loading))],
          },
        ),
      ),
    );
  }
}
