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
        for (final account in company.bankAccounts)
          Panel(
            title: texts.ownBankEnding(account.bankName, account.lastDigits),
            state: StateLabel.check(texts, account.status.value),
            children: [
              Text('${account.holderName}, ${account.branchName}'),
              if (account.reason case final reason? when account.status == BankAccountStatus.rejected)
                Text(reason, style: const TextStyle(color: AppColors.danger)),
            ],
          ),
        if (!company.bankAccounts.any((account) => account.status == BankAccountStatus.pending)) _Bank(company),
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

class _Bank extends ConsumerStatefulWidget {
  const _Bank(this.company);

  final Company company;

  @override
  ConsumerState<_Bank> createState() => _BankState();
}

class _BankState extends ConsumerState<_Bank> with Saving {
  final _branch = TextEditingController();
  final _branchCode = TextEditingController();
  final _account = TextEditingController();
  final _holder = TextEditingController();
  String? _bank;
  bool _checked = false;

  @override
  get changes => registrationProvider;

  String get _number => _account.text.replaceAll(RegExp(r'[\s-]'), '');
  bool get _codeFine => RegExp(r'^\d{3}$').hasMatch(_branchCode.text);
  bool get _numberFine => RegExp(r'^\d{5,20}$').hasMatch(_number);

  @override
  void dispose() {
    for (final field in [_branch, _branchCode, _account, _holder]) {
      field.dispose();
    }
    super.dispose();
  }

  void _send() {
    setState(() => _checked = true);
    if (_bank == null || !_codeFine || !_numberFine || _branch.text.trim().isEmpty || _holder.text.trim().isEmpty) return;
    run(
      () => ref.read(apiProvider).myCompany.addBankAccount(
        body: BankAccountInput(
          bankCode: _bank!,
          branchCode: _branchCode.text,
          branchName: _branch.text.trim(),
          accountNumber: _number,
          holderName: _holder.text.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    // A proof that was accepted belongs to an earlier account.
    final proofs = [
      for (final paper in widget.company.documents)
        if (paper.type == AddCompanyDocumentType.bankProof.value && paper.status != DocumentStatus.accepted) paper,
    ];
    final proof = proofs.any((paper) => paper.status == DocumentStatus.pending);
    String? needed(TextEditingController field) => _checked && field.text.trim().isEmpty ? texts.errorNeeded : null;
    void changed() => setState(() {});
    return Panel(
      title: texts.ownBankTitle,
      children: [
        Text(texts.ownHolderHint, style: const TextStyle(color: AppColors.muted)),
        PaperTile(
          name: texts.docBankProof,
          type: AddCompanyDocumentType.bankProof.value,
          papers: proofs,
          busy: busy,
          canSend: true,
          run: run,
          send: (file, _) => ref.read(apiProvider).myCompany.addCompanyDocument(type: AddCompanyDocumentType.bankProof, body: file),
        ),
        Loaded(
          ref.watch(banksProvider),
          retry: () => ref.invalidate(banksProvider),
          builder: (banks) => Choice(
            label: texts.ownBankName,
            value: _bank,
            options: {for (final bank in banks) bank.code: bank.name},
            onChanged: (code) => setState(() => _bank = code),
            error: _checked && _bank == null ? texts.errorNeeded : null,
          ),
        ),
        Entry(_branch, label: texts.ownBranch, onChanged: changed, error: needed(_branch)),
        Entry(
          _branchCode,
          label: texts.ownBranchCode,
          maxLength: 3,
          keyboard: TextInputType.number,
          onChanged: changed,
          error: _checked && !_codeFine ? texts.errorDigits : null,
        ),
        Entry(
          _account,
          label: texts.ownAccountNumber,
          maxLength: 30,
          keyboard: TextInputType.number,
          onChanged: changed,
          error: _checked && !_numberFine ? texts.errorDigits : null,
        ),
        Entry(_holder, label: texts.ownHolder, onChanged: changed, error: needed(_holder)),
        FilledButton(
          onPressed: busy || !proof ? null : _send,
          child: Text(texts.sendForCheck, semanticsLabel: '${texts.sendForCheck}: ${texts.ownBank}'),
        ),
      ],
    );
  }
}
