import 'package:dio/dio.dart';

import '../l10n/texts.dart';

/// What to tell the person about a failed request.
String errorText(Texts texts, Object error) {
  if (error is! DioException) return texts.errorBody;
  if (error.response == null) return texts.errorConnection;
  return switch (errorCode(error)) {
    'CODE_WRONG' => texts.errorCode,
    'TOO_MANY_ATTEMPTS' => texts.errorTooMany,
    'NIC_WRONG' => texts.nicWrong,
    'SMS_NOT_AVAILABLE' => texts.errorSms,
    'ACCOUNT_SUSPENDED' => texts.errorSuspended,
    'FILE_TYPE_REFUSED' || 'FILE_DAMAGED' => texts.errorFileType,
    'CONTENT_TOO_LARGE' || 'PAYLOAD_TOO_LARGE' => texts.errorFileLarge,
    'EXPIRY_NEEDED' || 'DOCUMENT_EXPIRED' => texts.errorEndDate,
    'DOCUMENTS_MISSING' || 'BANK_PROOF_MISSING' => texts.errorPapersMissing,
    'LICENCE_IN_USE' => texts.errorLicenceUsed,
    'DRIVER_LOCKED' || 'COMPANY_LOCKED' || 'VEHICLE_LOCKED' => texts.errorLocked,
    'DRIVER_HAS_COMPANY' => texts.errorDriverTaken,
    'REGISTRATION_IN_USE' => texts.errorPlateUsed,
    'REGISTRATION_NUMBER_WRONG' => texts.errorPlate,
    'BANK_ACCOUNT_WAITING' => texts.errorBankWaiting,
    'SEAT_TAKEN' => texts.errorSeatTaken,
    'LADIES_SEAT' => texts.whoWomanNeeded,
    'TRIP_NOT_ON_SALE' || 'SEATS_NOT_SOLD' => texts.errorTripGone,
    'TOO_MANY_UNPAID' => texts.errorManyUnpaid,
    'SAME_PLACE' => texts.goPlaces,
    'VAN_NOT_FREE' || 'QUOTE_GONE' => texts.errorVanGone,
    'TOO_MANY_PASSENGERS' => texts.errorVanSmall,
    'REQUEST_BEING_PAID' => texts.errorHirePaying,
    'REQUEST_ENDED' => texts.errorHireEnded,
    'TOO_MANY_REQUESTS_OPEN' => texts.errorHireMany,
    'TIMES_WRONG' => texts.errorHireTime,
    'CHARGE_DECIDED' || 'CHARGE_NOT_PAYABLE' || 'CHARGE_NOT_FOUND' => texts.extraGone,
    'TOO_MANY_CHARGES_OPEN' => texts.errorExtraMany,
    'PAYMENTS_NOT_AVAILABLE' => texts.payNotYet,
    'TRIP_NOT_POSSIBLE' || 'NOT_ENOUGH_SEATS' => texts.errorMoveGone,
    'ANSWER_NOT_POSSIBLE' => texts.errorMoveAnswered,
    'REFUND_CHANGED' => texts.errorCancelChanged,
    'ANSWER_MOVE_FIRST' => texts.errorCancelMove,
    'TOO_LATE_TO_CANCEL' || 'BOOKING_STATUS_WRONG' => texts.errorCancelLate,
    'MOVE_TOO_LATE' || 'HOLD_TOO_LATE' => texts.errorChangeLate,
    'MOVE_OFF' || 'HOLD_OFF' || 'CHANGE_NOT_POSSIBLE' => texts.errorChangeOff,
    'PRICE_CHANGED' => texts.errorChangePrice,
    'TOKEN_NOT_FOUND' => texts.errorToken,
    'TOKEN_USED' => texts.errorTokenUsed,
    'TOKEN_EXPIRED' => texts.errorTokenOver,
    'BOOKING_NOT_PAYABLE' => texts.payOver,
    'CASH_NOT_ALLOWED' => texts.errorCashOff,
    'TOO_MANY_CASH' => texts.errorCashMany,
    'TRIP_NOT_STARTED' => texts.cashLater,
    'ALREADY_ON_BOARD' => texts.errorOnBoard,
    'CASH_WAS_TAKEN' => texts.errorCashTaken,
    'CASH_TOO_MUCH' => texts.errorCashMuch,
    'TOO_EARLY_TO_START' => texts.errorGoEarly,
    'TOO_EARLY_TO_FINISH' => texts.errorGoFinishEarly,
    'TRIP_HAS_NO_PASSENGERS' => texts.errorGoNobody,
    'TRIP_CANNOT_START' => texts.errorGoBlocked,
    'TOO_MANY_OPEN' => texts.errorTooManyOpen,
    'HELP_CLOSED' => texts.helpClosedHelp,
    'TRIP_STATUS_WRONG' || 'TRIP_NOT_FOUND' => texts.errorGoChanged,
    _ => texts.errorBody,
  };
}

/// The code of a refused request, or null for other failures.
String? errorCode(Object error) {
  final body = error is DioException ? error.response?.data : null;
  return body is Map ? body['code'] as String? : null;
}
