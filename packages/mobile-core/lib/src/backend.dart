import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api/marketplace_api.dart';
import 'dio.dart';
import 'session.dart';

/// The API as the person who is logged in, if anyone is.
final apiProvider = Provider<MarketplaceApi>((ref) {
  final plain = ref.watch(dioProvider);
  final dio = Dio(plain.options)..httpClientAdapter = plain.httpClientAdapter;
  dio.interceptors.add(SessionInterceptor(ref, dio));
  return MarketplaceApi(dio);
});

final configProvider = FutureProvider<PublicConfig>((ref) => ref.watch(apiProvider).configuration.getConfig());

/// Whether the backend can serve requests now.
final backendReadyProvider = FutureProvider.autoDispose<bool>((ref) async {
  final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  try {
    await ref.watch(dioProvider).get<Object?>('/actuator/health/readiness');
    return true;
  } on DioException {
    return false;
  }
}, retry: (_, _) => null);
