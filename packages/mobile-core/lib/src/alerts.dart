import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' hide Notification;

import '../l10n/texts.dart';
import 'api/marketplace_api.dart';
import 'backend.dart';
import 'format.dart';
import 'language.dart';
import 'screens.dart';
import 'session.dart';
import 'theme.dart';

/// Which notifications an app shows, and what each one opens.
class Alerts {
  const Alerts({required this.audience, required this.open, this.navigation});

  final List<NotificationAudience> audience;
  final String? Function(Notification alert) open;

  /// The bar at the bottom of the page.
  final Widget? navigation;
}

const _newEvery = Duration(minutes: 1);

/// How many notifications have not been seen.
final unreadProvider = FutureProvider.autoDispose.family<int, Alerts>((ref, alerts) async {
  if (ref.watch(sessionProvider).value != true) return 0;
  final timer = Timer(_newEvery, ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return (await ref.watch(apiProvider).notifications.countUnreadNotifications(audience: alerts.audience)).count.toInt();
}, retry: (_, _) => null);

final _listProvider = FutureProvider.autoDispose.family<List<Notification>, Alerts>((ref, alerts) async {
  if (ref.watch(sessionProvider).value != true) return const [];
  final language = ref.watch(localeProvider).languageCode;
  final timer = Timer(_newEvery, ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  final client = ref.watch(apiProvider).notifications;
  final list = await client.listNotifications(audience: alerts.audience, language: language);
  // What was loaded counts as seen, but keeps its mark until the page is opened again.
  if (list.where((alert) => !alert.read).firstOrNull case final newest?) {
    unawaited(
      client.readNotifications(body: NotificationsReadInput(audiences: alerts.audience, until: newest.createdAt)).then((_) {
        if (ref.mounted) ref.invalidate(unreadProvider(alerts));
        // Without a connection it stays new and is marked the next time.
      }, onError: (_) {}),
    );
  }
  return list;
}, retry: (_, _) => null);

/// The bell, with the number of notifications that have not been seen.
class AlertsIcon extends ConsumerWidget {
  const AlertsIcon(this.alerts, {super.key});

  final Alerts alerts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadProvider(alerts)).value ?? 0;
    return Badge(
      isLabelVisible: unread > 0,
      backgroundColor: AppColors.orange,
      textColor: AppColors.navy,
      label: Text(unread > 99 ? '99+' : '$unread', semanticsLabel: Texts.of(context).alertsNew('$unread')),
      child: const Icon(Icons.notifications_outlined),
    );
  }
}

class AlertsScreen extends ConsumerWidget {
  const AlertsScreen(this.alerts, {super.key});

  final Alerts alerts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(texts.alertsTitle)),
      bottomNavigationBar: alerts.navigation,
      body: SafeArea(
        child: ref.watch(sessionProvider).value == false
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: FilledButton(onPressed: () => context.push('/login'), child: Text(texts.signInOrRegister)),
              )
            : Loaded(
                ref.watch(_listProvider(alerts)),
                retry: () => ref.invalidate(_listProvider(alerts)),
                builder: (list) => RefreshIndicator(
                  onRefresh: () => ref.refresh(_listProvider(alerts).future),
                  child: list.isEmpty
                      ? ListView(padding: const EdgeInsets.all(24), children: [Text(texts.alertsNone)])
                      : ListView.separated(
                          itemCount: list.length,
                          separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.line),
                          itemBuilder: (_, index) => _Row(list[index], alerts.open(list[index])),
                        ),
                ),
              ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.alert, this.path);

  final Notification alert;
  final String? path;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final (icon, colour) = _look(alert.code);
    return ListTile(
      tileColor: alert.read ? Colors.white : Color.alphaBlend(AppColors.blue.withValues(alpha: 0.05), Colors.white),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      titleAlignment: ListTileTitleAlignment.top,
      leading: CircleAvatar(backgroundColor: colour.withValues(alpha: 0.12), foregroundColor: colour, child: Icon(icon, size: 20)),
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Expanded(child: Text(alert.title, style: const TextStyle(fontWeight: FontWeight.w600))),
          Text(_ago(context, alert.createdAt), style: const TextStyle(fontSize: 13, color: AppColors.muted)),
        ],
      ),
      subtitle: Text(alert.text, style: const TextStyle(color: AppColors.muted)),
      trailing: alert.read ? null : Icon(Icons.circle, size: 10, color: AppColors.blue, semanticLabel: texts.alertsUnread),
      onTap: path == null ? null : () => context.push(path!),
    );
  }

  static String _ago(BuildContext context, DateTime moment) {
    final texts = Texts.of(context);
    final ago = DateTime.now().difference(moment);
    if (ago.inMinutes < 1) return texts.alertsNow;
    if (ago.inHours < 1) return texts.alertsMinutes('${ago.inMinutes}');
    return ago.inDays < 1 ? texts.alertsHours('${ago.inHours}') : Format.of(context).day(Format.there(moment));
  }

  static final _kinds = [
    (RegExp(r'^CASH_(TAKEN|CORRECTED)$'), Icons.payments_outlined, AppColors.greenText),
    (
      RegExp(r'CANCELLED|GIVEN_UP|MISSED|REFUSED|REJECTED|SUSPENDED|MORE_INFO|ENDING|TAKEN$'),
      Icons.error_outline,
      AppColors.orangeText,
    ),
    (RegExp('^MOVED|CHANGED|JOINED'), Icons.swap_horiz, AppColors.orangeText),
    (RegExp('CHARGE|OFFER|PRICE|REFUND|PAYOUT|BANK'), Icons.payments_outlined, AppColors.greenText),
    (RegExp('BOOKED|HIRED|SOLD|APPROVED|RESTORED|ARRIVED'), Icons.check, AppColors.greenText),
    (RegExp('REMINDER|STARTED|LEFT'), Icons.schedule, AppColors.blue),
  ];

  /// A code that this version does not know yet still gets a bell.
  static (IconData, Color) _look(String code) {
    for (final (codes, icon, colour) in _kinds) {
      if (codes.hasMatch(code)) return (icon, colour);
    }
    return (Icons.notifications_outlined, AppColors.blue);
  }
}
