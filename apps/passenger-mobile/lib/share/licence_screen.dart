import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'parts.dart';
import 'registration.dart';

/// Step 2: the driving licence, the photo and the bank account.
class LicenceScreen extends ConsumerWidget {
  const LicenceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ShareScaffold(
    title: Texts.of(context).shareLicence,
    step: 2,
    children: [
      Loaded(ref.watch(registrationProvider), retry: () => ref.invalidate(registrationProvider), builder: (registration) => _content(context, registration)),
    ],
  );

  Widget _content(BuildContext context, Registration registration) {
    final texts = Texts.of(context);
    final Registration(:company, :driver, :vehicles) = registration;
    if (company == null) return NextButton(texts.shareAbout, '/share/about');
    final car = vehicles.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        if (driver == null) _IDrive(registration) else _Licence(driver),
        Text(texts.ownBank, style: Theme.of(context).textTheme.titleLarge),
        BankAccounts(company, changes: registrationProvider),
        NextButton(texts.shareNextCar, car == null ? '/share/cars/new' : '/share/cars/${car.id}'),
      ],
    );
  }
}

/// For owners who are not yet a driver of their own cars.
class _IDrive extends ConsumerStatefulWidget {
  const _IDrive(this.registration);

  final Registration registration;

  @override
  ConsumerState<_IDrive> createState() => _IDriveState();
}

class _IDriveState extends ConsumerState<_IDrive> with Saving {
  @override
  get changes => registrationProvider;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final company = widget.registration.company!;
    return Panel(
      title: texts.shareDrivingLicence,
      children: [
        if (widget.registration.worksElsewhere)
          Text(texts.errorDriverTaken, style: const TextStyle(color: AppColors.danger))
        else
          OutlinedButton(
            onPressed: busy
                ? null
                : () => run(() => ref.read(apiProvider).drivers.inviteDriver(body: DriverInvitation(fullName: company.fullName, phone: company.phone))),
            child: Text(texts.ownIDrive),
          ),
      ],
    );
  }
}

class _Licence extends ConsumerStatefulWidget {
  const _Licence(this.driver);

  final DriverProfile driver;

  @override
  ConsumerState<_Licence> createState() => _LicenceState();
}

class _LicenceState extends ConsumerState<_Licence> with Saving {
  late final _licence = TextEditingController(text: widget.driver.licenceNumber);
  bool _checked = false;

  @override
  get changes => registrationProvider;

  String get _number => _licence.text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  bool get _fine => RegExp(r'^[A-Z0-9]{5,15}$').hasMatch(_number);

  @override
  void dispose() {
    _licence.dispose();
    super.dispose();
  }

  void _save() {
    setState(() => _checked = true);
    if (!_fine) return;
    run(() => ref.read(apiProvider).drivers.saveDriverProfile(body: DriverProfileInput(fullName: widget.driver.fullName, licenceNumber: _number)));
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final driver = widget.driver;
    final status = driver.state == DriverProfileState.suspended ? 'SUSPENDED' : driver.verificationStatus;
    return Panel(
      title: texts.shareDrivingLicence,
      state: StateLabel.check(texts, status),
      children: [
        if (driver.message case final message?) AdminMessage(message),
        Text(texts.sharePhotoHint, style: const TextStyle(color: AppColors.muted)),
        if (isOpen(status)) ...[
          Entry(
            _licence,
            label: texts.licenceNumber,
            maxLength: 20,
            capitals: TextCapitalization.characters,
            onChanged: () => setState(() {}),
            error: _checked && !_fine ? texts.errorLicence : null,
          ),
          OutlinedButton(
            onPressed: busy ? null : _save,
            child: Text(texts.save, semanticsLabel: '${texts.save}: ${texts.licenceNumber}'),
          ),
        ],
        if (driver.joined)
          for (final (type, name) in [
            (AddDriverDocumentType.licenceFront, texts.docLicenceFront),
            (AddDriverDocumentType.licenceBack, texts.docLicenceBack),
            (AddDriverDocumentType.photo, texts.docPhoto),
          ])
            PaperTile(
              name: name,
              type: type.value,
              papers: driver.documents,
              ends: type == AddDriverDocumentType.licenceFront,
              busy: busy,
              canSend: status != 'PENDING' && status != 'SUSPENDED',
              run: run,
              send: (file, ends) => ref.read(apiProvider).drivers.addDriverDocument(type: type, expiresOn: ends, body: file),
            ),
      ],
    );
  }
}
