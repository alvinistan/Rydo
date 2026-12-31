import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api/marketplace_api.dart';
import 'dio.dart';
import 'session.dart';

/// The API as the person who is logged in, if anyone is.
final apiProvider = Provider<MarketplaceApi>((ref) => MarketplaceApi(ref.watch(_apiDio)));

final _apiDio = Provider<Dio>((ref) {
  final plain = ref.watch(dioProvider);
  final dio = Dio(plain.options)..httpClientAdapter = plain.httpClientAdapter;
  dio.interceptors.add(SessionInterceptor(ref, dio));
  return dio;
});

/// A picture at an address of the API, or null where there is none. The generated API reads files as text.
final pictureProvider = FutureProvider.autoDispose.family<Uint8List?, String>((ref, path) async {
  final cancel = CancelToken();
  ref.onDispose(cancel.cancel);
  try {
    final answer = await ref.watch(_apiDio).get<List<int>>(path, options: Options(responseType: ResponseType.bytes), cancelToken: cancel);
    return switch (answer.data) {
      final data? when data.isNotEmpty => Uint8List.fromList(data),
      _ => null,
    };
  } on DioException {
    return null;
  }
}, retry: (_, _) => null);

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
