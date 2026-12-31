import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'alerts.dart';
import 'app.dart';
import 'backend.dart';
import 'language.dart';
import 'session.dart';
import 'theme.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen(this.app, {super.key});

  final MobileApp app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final theme = Theme.of(context).textTheme;
    final brand = ref.watch(configProvider).value?.brandName;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          spacing: 12,
          children: [
            Image.asset('assets/logo.png', package: 'mobile_core', height: 36, semanticLabel: brand, excludeFromSemantics: brand == null),
            Flexible(child: Text(app.name(texts), overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          if (app.alerts case final alerts? when ref.watch(sessionProvider).value == true)
            IconButton(onPressed: () => context.push('/alerts'), tooltip: texts.alertsTitle, icon: AlertsIcon(alerts)),
          const LanguageMenu(),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(app.welcome(texts), style: theme.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Text(texts.comingSoon, style: theme.bodyLarge?.copyWith(color: AppColors.muted)),
            const SizedBox(height: 24),
            if (app.member case final member? when ref.watch(sessionProvider).value == true) ...[member, const SizedBox(height: 24)],
            const _ServiceStatus(),
            const SizedBox(height: 24),
            const _AccountButton(),
          ],
        ),
      ),
    );
  }
}

class _AccountButton extends ConsumerWidget {
  const _AccountButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    return switch (ref.watch(sessionProvider).value) {
      null => const SizedBox.shrink(),
      true => OutlinedButton(onPressed: () => context.push('/account'), child: Text(texts.account)),
      false => FilledButton(onPressed: () => context.push('/login'), child: Text(texts.signInOrRegister)),
    };
  }
}

class LanguageMenu extends ConsumerWidget {
  const LanguageMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(localeProvider).languageCode;
    return PopupMenuButton<String>(
      tooltip: Texts.of(context).language,
      icon: const Icon(Icons.language),
      initialValue: current,
      onSelected: ref.read(localeProvider.notifier).change,
      itemBuilder: (_) => [
        for (final MapEntry(:key, :value) in languageNames.entries) PopupMenuItem(value: key, child: Text(value)),
      ],
    );
  }
}

class _ServiceStatus extends ConsumerWidget {
  const _ServiceStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    final ready = ref.watch(backendReadyProvider);
    final (text, colour, icon) = switch (ready.value) {
      null => (texts.statusChecking, AppColors.orangeText, Icons.hourglass_empty),
      true => (texts.statusOnline, AppColors.greenText, Icons.check_circle),
      false => (texts.statusOffline, AppColors.danger, Icons.cloud_off),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Text(texts.serviceStatus, style: Theme.of(context).textTheme.titleMedium),
            Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Icon(icon, color: colour, size: 20),
                  Expanded(child: Text(text, style: TextStyle(color: colour, fontWeight: FontWeight.w600))),
                ],
              ),
            ),
            if (ready.value == false)
              OutlinedButton(
                onPressed: () {
                  ref.invalidate(backendReadyProvider);
                  ref.invalidate(configProvider);
                },
                child: Text(texts.tryAgain),
              ),
          ],
        ),
      ),
    );
  }
}

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              Text(texts.notFoundTitle, style: Theme.of(context).textTheme.headlineSmall),
              Text(texts.notFoundBody, textAlign: TextAlign.center),
              FilledButton(onPressed: () => context.go('/'), child: Text(texts.goHome)),
            ],
          ),
        ),
      ),
    );
  }
}
