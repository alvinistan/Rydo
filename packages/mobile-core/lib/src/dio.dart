import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Set with `--dart-define=API_BASE_URL=…`. The default reaches the developer's machine from the Android emulator.
const _configuredUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8080');

/// Refuses to run a release build that would send personal data unencrypted.
String checkedBaseUrl(String url, {required bool release}) {
  if (release && !url.startsWith('https://')) {
    throw StateError('A release build needs an https API_BASE_URL, not "$url"');
  }
  return url;
}

/// Plain requests, without a login.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: checkedBaseUrl(_configuredUrl, release: kReleaseMode),
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );
  ref.onDispose(dio.close);
  return dio;
});
