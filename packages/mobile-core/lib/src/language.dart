import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/texts.dart';

/// Each language in its own script, for the language menu.
const languageNames = {'en': 'English', 'ta': 'தமிழ்', 'si': 'සිංහල'};

/// Where the passenger app keeps the trip that a car owner is driving, to go on with it after the app was closed.
const onTheRoadKey = 'on-the-road';

final preferencesProvider = Provider<SharedPreferencesWithCache>((ref) => throw UnimplementedError('set in startMobileApp'));

/// The saved choice, then the phone's languages, then English.
Locale initialLocale(String? saved, List<Locale> preferred) {
  for (final code in [saved, for (final locale in preferred) locale.languageCode]) {
    if (languageNames.containsKey(code)) return Locale(code!);
  }
  return Texts.supportedLocales.first;
}

final localeProvider = NotifierProvider<LocaleNotifier, Locale>(LocaleNotifier.new);

class LocaleNotifier extends Notifier<Locale> {
  static const preferenceKey = 'language';

  @override
  Locale build() =>
      initialLocale(ref.watch(preferencesProvider).getString(preferenceKey), PlatformDispatcher.instance.locales);

  Future<void> change(String code) async {
    state = Locale(code);
    await ref.read(preferencesProvider).setString(preferenceKey, code);
  }
}
