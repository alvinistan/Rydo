import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'dashboard.dart';
import 'parts.dart';
import 'registration.dart';

/// What car owners need before they start, and afterwards the state of everything they sent.
class ShareScreen extends ConsumerWidget {
  const ShareScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ShareScaffold(
    title: Texts.of(context).shareCar,
    children: [
      Loaded(
        ref.watch(registrationProvider),
        retry: () => ref.invalidate(registrationProvider),
        builder: (registration) => registration.sharing.status == CarOwnerStatus.draft && registration.sharing.emergencyPhone == null
            ? const _Start()
            : _Overview(registration),
      ),
    ],
  );
}

class _Start extends StatelessWidget {
  const _Start();

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        Text(texts.shareTitle, style: Theme.of(context).textTheme.headlineSmall),
        Panel(
          title: texts.shareNeeds,
          children: [
            Fact(texts.shareYou, texts.shareNeedsYou),
            Fact(texts.shareYourCar, texts.shareNeedsCar),
            Fact(texts.shareForPayouts, texts.shareNeedsBank),
          ],
        ),
        Text(texts.shareWeCheck),
        Text(texts.shareSameLogin, style: const TextStyle(color: AppColors.muted)),
        FilledButton(onPressed: () => context.push('/share/about'), child: Text(texts.shareRegister)),
      ],
    );
  }
}

class _Overview extends ConsumerStatefulWidget {
  const _Overview(this.registration);

  final Registration registration;

  @override
  ConsumerState<_Overview> createState() => _OverviewState();
}

class _OverviewState extends ConsumerState<_Overview> with Saving {
  @override
  get changes => registrationProvider;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final registration = widget.registration;
    final Registration(:company, :driver, :sharing, :vehicles, :missing) = registration;
    final bank = company?.bankAccounts.firstOrNull;
    final parts = [
      (Part.about, '/share/about', company?.status.value, company?.message),
      (Part.licence, '/share/licence', driver?.state == DriverProfileState.suspended ? 'SUSPENDED' : driver?.verificationStatus, driver?.message),
      (Part.bank, '/share/licence', bank?.status.value, bank?.reason),
    ];
    final drives = vehicles.isNotEmpty && (driver?.joined ?? false);
    final dashboard = drives && sharing.status == CarOwnerStatus.verified;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        if (dashboard) Dashboard(registration),
        Text(texts.shareStatus, style: Theme.of(context).textTheme.headlineSmall),
        if (sharing.message case final message?) AdminMessage(message),
        if (sharing.status == CarOwnerStatus.verified) Text(texts.shareApproved),
        if (sharing.status == CarOwnerStatus.pending) Text(texts.shareChecking),
        Panel(
          title: texts.shareCarOwner,
          state: StateLabel.check(texts, sharing.status.value),
          children: [
            for (final (part, path, status, message) in parts) ...[
              StateRow(
                TextButton(onPressed: () => context.push(path), child: Text(part.name(texts))),
                StateLabel.check(texts, status ?? 'DRAFT'),
              ),
              if (message != null) Text(message, style: const TextStyle(color: AppColors.danger)),
            ],
            if (missing.isNotEmpty) Text(texts.shareStillNeeded(missing.map((part) => part.name(texts)).join(', '))),
            if (registration.toSend().isNotEmpty)
              FilledButton(
                onPressed: busy ? null : () => run(() => registration.send(ref.read(apiProvider))),
                child: Text(texts.sendForCheck),
              ),
          ],
        ),
        Text(texts.shareMyCars, style: Theme.of(context).textTheme.titleLarge),
        if (vehicles.isEmpty) Text(texts.ownVehicleNone),
        for (final car in vehicles) _Car(registration, car),
        if (company != null) OutlinedButton(onPressed: () => context.push('/share/cars/new'), child: Text(texts.shareAddCar)),
        if (drives && !dashboard)
          FilledButton(onPressed: () => context.push('/share/trips'), child: Text(texts.rideMine)),
      ],
    );
  }
}

class _Car extends StatelessWidget {
  const _Car(this.registration, this.car);

  final Registration registration;
  final Vehicle car;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final shared = registration.shared(car);
    final status = registration.carStatus(car);
    final last = isOpen(status) ? texts.sendForCheck : texts.shareFeatures;
    String? ends(String type) {
      final date = car.documents.where((paper) => paper.type == type).firstOrNull?.expiresOn;
      return date == null ? null : dayText(context, date);
    }

    return Panel(
      title: '${car.title}, ${car.registrationNumber}',
      state: StateLabel.check(texts, status),
      children: [
        if (car.message ?? shared?.message case final message?) AdminMessage(message),
        if (shared?.maxSharedSeats case final seats? when status == 'VERIFIED') Text(texts.shareSeatsOffered('$seats')),
        if (ends('INSURANCE') case final day?) Fact(texts.shareInsuranceEnds, day),
        if (ends('REVENUE_LICENCE') case final day?) Fact(texts.shareRevenueEnds, day),
        OutlinedButton(
          onPressed: () => context.push('/share/cars/${car.id}'),
          child: Text(texts.shareCarPapers, textAlign: TextAlign.center, semanticsLabel: '${texts.shareCarPapers}: ${car.registrationNumber}'),
        ),
        if (status != 'SUSPENDED' && status != 'PENDING')
          OutlinedButton(
            onPressed: () => context.push('/share/cars/${car.id}/features'),
            child: Text(last, semanticsLabel: '$last: ${car.registrationNumber}'),
          ),
      ],
    );
  }
}
