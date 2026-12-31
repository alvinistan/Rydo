import '../l10n/texts.dart';
import 'api/marketplace_api.dart';

/// What an extra charge of a hired van is for.
String chargeName(Texts texts, ChargeType type) => switch (type) {
  ChargeType.waiting => texts.extraWaitTime,
  ChargeType.extraStop => texts.extraStop,
  ChargeType.routeChange => texts.extraRoute,
  ChargeType.night => texts.extraNight,
  ChargeType.toll => texts.extraToll,
  ChargeType.parking => texts.extraParking,
  ChargeType.other => texts.extraOther,
};
