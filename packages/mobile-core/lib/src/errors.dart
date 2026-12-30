import 'package:dio/dio.dart';

import '../l10n/texts.dart';

/// What to tell the person about a failed request.
String errorText(Texts texts, Object error) {
  if (error is! DioException) return texts.errorBody;
  final body = error.response?.data;
  if (error.response == null) return texts.errorConnection;
  return switch (body is Map ? body['code'] : null) {
    'CODE_WRONG' => texts.errorCode,
    'TOO_MANY_ATTEMPTS' => texts.errorTooMany,
    'SMS_NOT_AVAILABLE' => texts.errorSms,
    'ACCOUNT_SUSPENDED' => texts.errorSuspended,
    _ => texts.errorBody,
  };
}
