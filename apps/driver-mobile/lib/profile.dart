import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_core/mobile_core.dart';

/// Me as a driver, or null when no company has added my number.
final driverProfileProvider = FutureProvider.autoDispose<DriverProfile?>((ref) async {
  try {
    return await ref.watch(apiProvider).drivers.getDriverProfile();
  } catch (e) {
    if (errorCode(e) == 'NOT_A_DRIVER') return null;
    rethrow;
  }
}, retry: (_, _) => null);

String stateOf(DriverProfile driver) => driver.state == DriverProfileState.suspended ? 'SUSPENDED' : driver.verificationStatus;
