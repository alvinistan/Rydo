import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_core/mobile_core.dart';

/// Everything that a car owner registers. The parts are kept once, also for people who have vans.
/// The same rules as in apps/passenger-web/src/share/registration.ts.
class Registration {
  const Registration({required this.sharing, this.company, this.driver, this.worksElsewhere = false, this.vehicles = const []});

  final Company? company;

  /// The person as the driver of the own cars.
  final DriverProfile? driver;

  /// The person drives for another company, and that is not the driver of the own cars.
  final bool worksElsewhere;
  final List<Vehicle> vehicles;
  final CarOwner sharing;

  /// What the person must still enter before the registration can be sent.
  List<Part> get missing {
    final company = this.company;
    final driver = this.driver;
    return [
      if (company == null || sharing.emergencyPhone == null || (isOpen(company.status.value) && company.missing.isNotEmpty)) Part.about,
      if (driver == null || !driver.joined || (isOpen(driver.verificationStatus) && driver.missing.isNotEmpty)) Part.licence,
      if (company == null || company.bankAccounts.every((account) => account.status == BankAccountStatus.rejected)) Part.bank,
    ];
  }

  Vehicle? car(String id) => vehicles.where((car) => car.id == id).firstOrNull;

  SharedCar? shared(Vehicle car) => sharing.cars.where((shared) => shared.vehicleId == car.id).firstOrNull;

  /// One state for the owner: first the check of the car itself, then the one for Car Sharing.
  String carStatus(Vehicle car) {
    if (car.operatingStatus == VehicleOperatingStatus.suspended) return 'SUSPENDED';
    if (car.verificationStatus != VehicleVerificationStatus.verified) return car.verificationStatus.value;
    return shared(car)?.status.value ?? 'DRAFT';
  }

  /// What can be sent for a check now, in the order that the server needs. Nothing while a part is missing.
  List<Step> toSend([Vehicle? car]) {
    if (missing.isNotEmpty || (car != null && !car.complete)) return const [];
    return [
      if (isOpen(company!.status.value)) Step.company,
      if (isOpen(driver!.verificationStatus)) Step.driver,
      if (isOpen(sharing.status.value)) Step.person,
      if (car != null && isOpen(car.verificationStatus.value)) Step.vehicle,
      if (car != null && isOpen(shared(car)?.status.value ?? 'DRAFT')) Step.car,
    ];
  }

  /// When one step fails, the next try goes on from there.
  Future<void> send(MarketplaceApi api, [Vehicle? car]) async {
    for (final step in toSend(car)) {
      await switch (step) {
        Step.company => api.myCompany.submitCompany(),
        Step.driver => api.drivers.submitDriver(),
        Step.person => api.carSharingOwner.submitMyCarSharing(),
        Step.vehicle => api.vehicles.submitVehicle(id: car!.id),
        Step.car => api.carSharingOwner.submitSharedCar(vehicleId: car!.id),
      };
    }
  }
}

enum Part {
  about,
  licence,
  bank;

  String name(Texts texts) => switch (this) {
    about => texts.shareAbout,
    licence => texts.shareDrivingLicence,
    bank => texts.ownBank,
  };
}

enum Step { company, driver, person, vehicle, car }

extension CarState on Vehicle {
  bool get complete => !isOpen(verificationStatus.value) || (missingDocuments.isEmpty && photos.length >= SaveVehiclePhotoView.values.length);

  bool get suspended => operatingStatus == VehicleOperatingStatus.suspended;

  bool get open => isOpen(verificationStatus.value) && !suspended;

  /// The saved car as input, so that a screen can change a part and keep the rest.
  Map<String, Object?> get input => {
    'variantId': variantId,
    'registrationNumber': registrationNumber,
    'manufactureYear': manufactureYear,
    'passengerSeats': declaredSeats,
    'airConditioned': airConditioned,
    'features': features,
    'luggagePieces': ?luggagePieces,
    'luggageNote': ?luggageNote,
    'colour': ?colour,
    'fuelType': ?fuelType,
    'transmission': ?transmission,
  };
}

/// Null instead of the failure with this code.
Future<T?> _orNull<T>(Future<T> request, String code) async {
  try {
    return await request;
  } catch (e) {
    if (errorCode(e) == code) return null;
    rethrow;
  }
}

final registrationProvider = FutureProvider.autoDispose<Registration>((ref) async {
  final api = ref.watch(apiProvider);
  final loaded = await Future.wait<Object?>([
    _orNull(api.myCompany.getCompany(), 'NO_COMPANY'),
    _orNull(api.drivers.getDriverProfile(), 'NOT_A_DRIVER'),
    api.carSharingOwner.getMyCarSharing(),
  ]);
  final company = loaded[0] as Company?;
  final driver = loaded[1] as DriverProfile?;
  final own = driver != null && driver.company == company?.displayName;
  return Registration(
    company: company,
    driver: own ? driver : null,
    worksElsewhere: driver != null && company != null && !own,
    vehicles: company == null ? const [] : await api.vehicles.listVehicles(),
    sharing: loaded[2]! as CarOwner,
  );
}, retry: (_, _) => null);

final banksProvider = FutureProvider.autoDispose<List<Bank>>((ref) => ref.watch(apiProvider).myCompany.listBanks(), retry: (_, _) => null);

final variantsProvider = FutureProvider.autoDispose<List<VehicleVariant>>(
  (ref) => ref.watch(apiProvider).vehicleCatalogue.listVehicleVariants(),
  retry: (_, _) => null,
);

final featuresProvider = FutureProvider.autoDispose<List<VehicleFeature>>(
  (ref) => ref.watch(apiProvider).vehicleCatalogue.listVehicleFeatures(),
  retry: (_, _) => null,
);

final modelRequestsProvider = FutureProvider.autoDispose<List<ModelRequest>>(
  (ref) => ref.watch(apiProvider).carSharingOwner.listMyModelRequests(),
  retry: (_, _) => null,
);
