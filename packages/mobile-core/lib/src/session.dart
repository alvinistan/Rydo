import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api/marketplace_api.dart';
import 'dio.dart';
import 'session_store.dart';

final sessionStoreProvider = Provider<SessionStore>((ref) => const SessionStore());

/// Whether someone is logged in.
final sessionProvider = AsyncNotifierProvider<Session, bool>(Session.new, retry: (_, _) => null);

/// The refresh token stays in the phone's encrypted storage, the short-lived access token only in memory.
class Session extends AsyncNotifier<bool> {
  String? _accessToken;
  Future<bool>? _refreshing;

  String? get accessToken => _accessToken;

  LoginClient get _login => MarketplaceApi(ref.read(dioProvider)).login;
  SessionStore get _store => ref.read(sessionStoreProvider);

  @override
  Future<bool> build() async => await _store.read() != null;

  Future<LoginCodeSent> requestCode(String phone, String locale) =>
      _login.requestLoginCode(body: LoginCodeRequest(phone: phone, locale: locale));

  Future<void> logIn(String phone, String code, String locale) async {
    final result = await _login.verifyLoginCode(
      xApp: VerifyLoginCodeXApp.mobile,
      body: LoginCodeCheck(phone: phone, code: code, locale: locale),
    );
    await _keep(result);
    state = const AsyncData(true);
  }

  /// Several requests may find the token too old at once. They share one refresh.
  Future<bool> refresh() => _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<bool> _refresh() async {
    final token = await _store.read();
    if (token == null) return false;
    try {
      await _keep(await _login.refreshSession(xApp: RefreshSessionXApp.mobile, body: RefreshRequest(refreshToken: token)));
      return true;
    } on DioException catch (e) {
      // Without a connection nobody is logged out.
      if (e.response?.statusCode case 401 || 403) await _forget();
      return false;
    }
  }

  /// Ends the session on the server too. Without a connection it fails, so that nobody believes it has ended.
  Future<void> logOut() async {
    final token = await _store.read();
    if (token != null) await _login.logout(xApp: LogoutXApp.mobile, body: RefreshRequest(refreshToken: token));
    await _forget();
  }

  Future<void> _keep(LoginResult result) async {
    await _store.save(result.refreshToken!);
    _accessToken = result.accessToken;
  }

  Future<void> _forget() async {
    await _store.clear();
    _accessToken = null;
    state = const AsyncData(false);
  }
}

/// Adds the access token to requests, and gets a new one when it has run out.
class SessionInterceptor extends Interceptor {
  SessionInterceptor(this._ref, this._dio);

  static const _repeated = 'repeated';
  final Ref _ref;
  final Dio _dio;

  void _addToken(RequestOptions options) {
    final token = _ref.read(sessionProvider.notifier).accessToken;
    if (token != null) options.headers['Authorization'] = 'Bearer $token';
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    _addToken(options);
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    if (err.response?.statusCode != 401 || options.extra[_repeated] == true) return handler.next(err);
    if (!await _ref.read(sessionProvider.notifier).refresh()) return handler.next(err);
    // A form can be read only once.
    if (options.data case final FormData form) options.data = form.clone();
    try {
      handler.resolve(await _dio.fetch<Object?>(options..extra[_repeated] = true));
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
