import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'dio.dart';

/// Opens a live connection. Tests put another one in its place.
final liveSocketProvider = Provider<WebSocketChannel Function(Uri)>((ref) => WebSocketChannel.connect);

/// Reads something once and then listens to its changes. When the connection breaks, it reads again a few seconds later.
///
/// Only the first reading can fail. After that the last known state stays, with the time at which it was true.
Stream<T> followLive<T>(
  Ref ref, {
  required Future<T> Function() read,
  required String Function(T) ticket,
  required T Function(T, Map<String, Object?>) change,
  required bool Function(T) over,
}) async* {
  final address = Uri.parse(ref.read(dioProvider).options.baseUrl).replace(path: '/api/v1/live');
  final connect = ref.read(liveSocketProvider);
  WebSocketChannel? socket;
  Timer? pause;
  final gone = Completer<void>();
  ref.onDispose(() {
    pause?.cancel();
    gone.complete();
    unawaited(socket?.sink.close().catchError((_) => null));
  });

  T? last;
  while (!gone.isCompleted) {
    try {
      last = await read();
    } catch (_) {
      if (last == null) rethrow;
    }
    if (gone.isCompleted) return;
    yield last as T;
    if (over(last)) return;
    try {
      socket = connect(address.replace(scheme: address.scheme == 'https' ? 'wss' : 'ws'));
      await socket.ready;
      socket.sink.add(ticket(last));
      await for (final message in socket.stream) {
        last = change(last as T, jsonDecode(message as String) as Map<String, Object?>);
        yield last;
        if (over(last)) return;
      }
    } catch (_) {
      // Reads again below.
    } finally {
      unawaited(socket?.sink.close().catchError((_) => null));
    }
    if (gone.isCompleted) return;
    final waited = Completer<void>();
    pause = Timer(const Duration(seconds: 5), waited.complete);
    await Future.any([waited.future, gone.future]);
  }
}
