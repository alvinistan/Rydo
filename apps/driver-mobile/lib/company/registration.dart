import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import '../profile.dart';
import 'data.dart';

/// A page of the registration. With [step], one of its three steps.
class _Page extends ConsumerWidget {
  const _Page({required this.title, this.step, required this.builder});

  final String title;
  final int? step;
  final List<Widget> Function(OwnCompany? own) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    // The session can also end while this screen is open.
    ref.listen(sessionProvider, (_, session) {
      if (session.value == false) context.go('/');
    });
    final value = ref.watch(ownCompanyProvider);
    return StepScaffold(
      title: title,
      subtitle: step == null ? null : texts.companyStep('$step'),
      top: step == null ? null : ExcludeSemantics(child: LinearProgressIndicator(value: step! / 3, minHeight: 6)),
      children: switch (value) {
        AsyncValue(hasValue: true, value: final own) => builder(own),
        _ => [Loaded(value, retry: () => ref.invalidate(ownCompanyProvider), builder: (_) => const SizedBox.shrink())],
      },
    );
  }
}

/// How far everything is, and the way to each part.
class CompanyScreen extends StatelessWidget {
  const CompanyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return _Page(
      title: texts.ownRegistration,
      builder: (own) {
        if (own == null) return [Text(texts.ownOneAccountHelp), NextButton(texts.ownRegisterTitle, '/company/about')];
        final OwnCompany(:company, :vehicles, :me) = own;
        return [
          Text(texts.companyReady, style: const TextStyle(color: AppColors.muted)),
          _Part(texts.ownDetails, company.displayName, StateLabel.check(texts, company.status.value), '/company/about'),
          if (me != null) _Part(texts.driverPapers, me.fullName, StateLabel.check(texts, me.state == DriverState.suspended ? 'SUSPENDED' : me.verificationStatus), '/papers'),
          for (final vehicle in vehicles)
            _Part(
              '${vehicle.title}, ${vehicle.registrationNumber}',
              vehicle.verifiedSeats == null ? texts.ownSeatsNotVerified : texts.ownSeatsVerified('${vehicle.verifiedSeats}'),
              StateLabel.check(texts, vehicle.suspended ? 'SUSPENDED' : vehicle.verificationStatus.value),
              '/company/vans/${vehicle.id}',
            ),
          OutlinedButton(onPressed: () => context.push('/company/new-van'), child: Text(texts.ownVehicleAdd)),
          if (company.bankAccounts.firstOrNull case final account?)
            _Part(texts.ownBank, texts.ownBankEnding(account.bankName, account.lastDigits), StateLabel.check(texts, account.status.value), '/company/bank')
          else
            _Part(texts.ownBank, texts.ownTodoBank, StateLabel.check(texts, 'DRAFT'), '/company/bank'),
          Text(texts.companyOnWebsite, style: const TextStyle(color: AppColors.muted)),
        ];
      },
    );
  }
}

class _Part extends StatelessWidget {
  const _Part(this.name, this.detail, this.state, this.path);

  final String name;
  final String detail;
  final StateLabel state;
  final String path;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push(path),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            StateRow(Text(name, style: const TextStyle(fontWeight: FontWeight.w600)), state),
            Text(detail, style: const TextStyle(color: AppColors.muted)),
          ],
        ),
      ),
    ),
  );
}

/// Step 1: who owns the vans, and the papers of the owner.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => _Page(title: Texts.of(context).shareAbout, step: 1, builder: (own) => [_About(own)]);
}

class _About extends ConsumerStatefulWidget {
  const _About(this.own);

  final OwnCompany? own;

  @override
  ConsumerState<_About> createState() => _AboutState();
}

class _AboutState extends ConsumerState<_About> with Saving {
  late final _name = TextEditingController(text: _company?.fullName);
  final _identity = TextEditingController();
  late final _businessName = TextEditingController(text: _company?.businessName);
  late final _businessNumber = TextEditingController(text: _company?.businessRegistrationNumber);
  late final _address = TextEditingController(text: _company?.address);
  late final _town = TextEditingController(text: _company?.town);
  late bool _business = _company?.type == CompanyType.business;
  bool _drives = true;
  bool _checked = false;
  bool _editing = false;

  Company? get _company => widget.own?.company;
  String get _identityNumber => _identity.text.replaceAll(RegExp(r'\s'), '').toUpperCase();
  bool get _identityFine => RegExp(r'^(\d{9}[VX]|\d{12})$').hasMatch(_identityNumber);

  @override
  get changes => ownCompanyProvider;

  @override
  String explain(Texts texts, Object error) => companyError(texts, error);

  @override
  void dispose() {
    for (final field in [_name, _identity, _businessName, _businessNumber, _address, _town]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _checked = true);
    final needed = [_name, _address, _town, if (_business) ...[_businessName, _businessNumber]];
    if (!_identityFine || needed.any((field) => field.text.trim().isEmpty)) return;
    final api = ref.read(apiProvider);
    final body = CompanyInput(
      type: _business ? CompanyInputType.business : CompanyInputType.individual,
      fullName: _name.text.trim(),
      identityNumber: _identityNumber,
      businessName: _business ? _businessName.text.trim() : null,
      businessRegistrationNumber: _business ? _businessNumber.text.trim() : null,
      address: _address.text.trim(),
      town: _town.text.trim(),
    );
    final saved = await run(() async {
      final company = await (_company == null ? api.myCompany.registerCompany(body: body) : api.myCompany.updateCompany(body: body));
      if (_company == null && _drives) {
        try {
          await api.drivers.inviteDriver(body: DriverInvitation(fullName: company.fullName, phone: company.phone));
        } catch (e) {
          // Drives for another company. The own company is registered all the same.
          if (errorCode(e) != 'DRIVER_HAS_COMPANY') rethrow;
        }
        ref.invalidate(driverProfileProvider);
      }
    });
    if (saved) setState(() => _editing = false);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final company = _company;
    if (company == null || _editing) return _form(texts);
    final open = isOpen(company.status.value);
    final addsVans = company.carSharingOnly && company.status != CompanyStatus.suspended;
    final papers = [
      (AddCompanyDocumentType.identityFront, texts.docIdentityFront),
      (AddCompanyDocumentType.identityBack, texts.docIdentityBack),
      if (!company.carSharingOnly) (AddCompanyDocumentType.addressProof, texts.docAddress),
      if (company.type == CompanyType.business) (AddCompanyDocumentType.businessRegistration, texts.docBusiness),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (company.message case final message?) AdminMessage(message),
        if (company.status == CompanyStatus.pending) Text(texts.ownChecking),
        if (addsVans) Text(texts.ownAddVans),
        Panel(
          title: texts.ownDetails,
          state: StateLabel.check(texts, company.status.value),
          children: [
            for (final (name, value) in [
              (texts.fullName, company.fullName),
              (texts.ownBusinessName, company.businessName),
              (texts.ownBusinessNumber, company.businessRegistrationNumber),
              (texts.ownAddress, company.address),
              (texts.ownTown, company.town),
              (texts.ownPhone, company.phone),
            ])
              if (value != null) Fact(name, value),
            if (open || (addsVans && company.status == CompanyStatus.verified))
              OutlinedButton(onPressed: () => setState(() => _editing = true), child: Text(texts.ownEdit)),
          ],
        ),
        Panel(
          title: texts.ownPapers,
          children: [
            for (final (type, name) in papers)
              PaperTile(
                name: name,
                type: type.value,
                papers: company.documents,
                busy: busy,
                canSend: open,
                run: run,
                send: (file, _) => ref.read(apiProvider).myCompany.addCompanyDocument(type: type, body: file),
              ),
          ],
        ),
        if (widget.own?.me == null)
          Panel(
            title: texts.ownIDrive,
            children: [
              Text(texts.ownIDriveHelp),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => run(() async {
                        await ref.read(apiProvider).drivers.inviteDriver(body: DriverInvitation(fullName: company.fullName, phone: company.phone));
                        ref.invalidate(driverProfileProvider);
                      }),
                child: Text(texts.ownIDrive),
              ),
            ],
          )
        else
          OutlinedButton(onPressed: () => context.push('/papers'), child: Text(texts.driverPapers)),
        if (open) ...[
          if (company.missing.isNotEmpty) Text(texts.errorPapersMissing, style: const TextStyle(color: AppColors.muted)),
          OutlinedButton(
            onPressed: busy || company.missing.isNotEmpty ? null : () => run(() => ref.read(apiProvider).myCompany.submitCompany()),
            child: Text(texts.sendForCheck),
          ),
        ],
        if (company.status != CompanyStatus.suspended)
          NextButton(texts.companyNextVan, switch (widget.own!.vehicles.firstOrNull) {
            final van? => '/company/vans/${van.id}',
            null => '/company/new-van',
          }),
      ],
    );
  }

  Widget _form(Texts texts) {
    String? needed(TextEditingController field) => _checked && field.text.trim().isEmpty ? texts.errorNeeded : null;
    void changed() => setState(() {});
    Entry entry(TextEditingController field, String label, {int maxLength = 100}) =>
        Entry(field, label: label, maxLength: maxLength, capitals: TextCapitalization.words, onChanged: changed, error: needed(field));
    return Panel(
      title: texts.ownDetails,
      children: [
        Text(texts.ownWho, style: const TextStyle(fontWeight: FontWeight.w600)),
        RadioGroup<bool>(
          groupValue: _business,
          onChanged: (business) => setState(() => _business = business!),
          child: Column(
            children: [
              for (final (business, name) in [(false, texts.ownPrivate), (true, texts.ownBusiness)])
                RadioListTile<bool>(value: business, title: Text(name), contentPadding: EdgeInsets.zero),
            ],
          ),
        ),
        entry(_name, texts.ownNameHint),
        Entry(
          _identity,
          label: texts.ownIdentityNumber,
          maxLength: 15,
          capitals: TextCapitalization.characters,
          onChanged: changed,
          error: _checked && !_identityFine ? texts.errorIdentity : null,
        ),
        if (_business) ...[entry(_businessName, texts.ownBusinessName), entry(_businessNumber, texts.ownBusinessNumber, maxLength: 50)],
        entry(_address, texts.ownAddress, maxLength: 300),
        entry(_town, texts.ownTown),
        if (_company == null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(texts.ownIDrive),
            value: _drives,
            onChanged: (drives) => setState(() => _drives = drives),
          ),
        FilledButton(onPressed: busy ? null : _save, child: Text(texts.save)),
        if (_editing) OutlinedButton(onPressed: busy ? null : () => setState(() => _editing = false), child: Text(texts.ownCancel)),
      ],
    );
  }
}

/// Step 2 for a van that is not saved yet.
class NewVanScreen extends StatelessWidget {
  const NewVanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return _Page(
      title: texts.ownVan,
      step: 2,
      builder: (own) => own == null
          ? [Text(texts.ownTodoStart), NextButton(texts.ownRegisterTitle, '/company/about')]
          : [
              Panel(title: texts.ownVehicleDetails, children: [VehicleForm(changes: ownCompanyProvider, onDone: (id) => context.pushReplacement('/company/vans/$id'))]),
              Text(texts.ownOneAccountHelp, style: const TextStyle(color: AppColors.muted)),
            ],
    );
  }
}

/// Step 2: details, driver, papers and photos of one van.
class VanScreen extends StatelessWidget {
  const VanScreen(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => _Page(
    title: Texts.of(context).ownVan,
    step: 2,
    builder: (own) => [
      switch (own?.vehicle(id)) {
        final van? => _Van(own!, van, key: ValueKey(id)),
        // A van that was just added is not in the old list, which stays while the new one loads.
        null => _Missing(id),
      },
    ],
  );
}

class _Missing extends ConsumerWidget {
  const _Missing(this.id);

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    return ref.watch(ownCompanyProvider).isLoading
        ? Center(child: CircularProgressIndicator(semanticsLabel: texts.loading))
        : Text(texts.notFoundTitle);
  }
}

class _Van extends ConsumerStatefulWidget {
  const _Van(this.own, this.van, {super.key});

  final OwnCompany own;
  final Vehicle van;

  @override
  ConsumerState<_Van> createState() => _VanState();
}

class _VanState extends ConsumerState<_Van> with Saving {
  bool _editing = false;

  @override
  get changes => ownCompanyProvider;

  @override
  String explain(Texts texts, Object error) => switch (errorCode(error)) {
    'DRIVER_BUSY' => texts.errorDriverBusy,
    _ => companyError(texts, error),
  };

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final van = widget.van;
    final me = widget.own.me;
    final main = van.drivers.where((driver) => driver.current && driver.role == 'PRIMARY').firstOrNull;
    final plan = vanPlan(van.seats);
    final photosMissing = SaveVehiclePhotoView.values.length - van.photos.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (van.message case final message?) AdminMessage(message),
        if (van.verificationStatus == VehicleVerificationStatus.pending) Text(texts.ownVehicleChecking),
        Panel(
          title: '${van.title}, ${van.registrationNumber}',
          state: StateLabel.check(texts, van.suspended ? 'SUSPENDED' : van.verificationStatus.value),
          children: _editing && van.open
              ? [
                  VehicleForm(vehicle: van, changes: ownCompanyProvider, onDone: (_) => setState(() => _editing = false)),
                  OutlinedButton(onPressed: () => setState(() => _editing = false), child: Text(texts.ownCancel)),
                ]
              : [
                  Fact(texts.ownYear, '${van.manufactureYear}'),
                  Fact(texts.ownDeclared, '${van.declaredSeats}'),
                  Fact(texts.ownConfirmed, van.verifiedSeats == null ? texts.ownNotYet : '${van.verifiedSeats}'),
                  if (van.open) OutlinedButton(onPressed: () => setState(() => _editing = true), child: Text(texts.ownEdit)),
                ],
        ),
        if (!_editing)
          Panel(
            title: texts.ownLayout,
            children: [
              Text(templateName(texts, van.seatTemplate).$1, style: const TextStyle(fontWeight: FontWeight.w600)),
              SeatPlan(seats: plan),
              Text(seatSum(texts, plan), textAlign: TextAlign.center),
            ],
          ),
        Panel(
          title: texts.ownWhoDrives,
          children: [
            Text(switch (main) {
              null => texts.ownNoDriver,
              VehicleDriver(:final driverId, :final name) when driverId == me?.id => texts.companyMe(name),
              VehicleDriver(:final name) => texts.ownDriverIs(name),
            }),
            if (me != null && me.state != DriverState.suspended && main?.driverId != me.id)
              OutlinedButton(
                onPressed: busy ? null : () => run(() => ref.read(apiProvider).vehicles.assignMainDriver(id: van.id, body: VehicleDriverInput(driverId: me.id))),
                child: Text(texts.companyIDriveThis),
              ),
          ],
        ),
        VehiclePapersPanel(
          van,
          changes: ownCompanyProvider,
          optional: [
            (AddVehicleDocumentType.fitness, '${texts.docFitness} (${texts.companyIfNeeded})'),
            (AddVehicleDocumentType.passengerPermit, '${texts.docPermit} (${texts.companyIfNeeded})'),
          ],
        ),
        VehiclePhotosPanel(van, changes: ownCompanyProvider),
        if (van.open) ...[
          if (van.missingDocuments.isNotEmpty) Text(texts.errorPapersMissing, style: const TextStyle(color: AppColors.muted)),
          if (photosMissing > 0) Text(texts.ownPhotosMissing('$photosMissing'), style: const TextStyle(color: AppColors.muted)),
          OutlinedButton(
            onPressed: busy || !van.complete || _editing ? null : () => run(() => ref.read(apiProvider).vehicles.submitVehicle(id: van.id)),
            child: Text(texts.sendForCheck),
          ),
        ],
        NextButton(texts.companyNextBank, '/company/bank'),
      ],
    );
  }
}

/// Step 3: where the earnings go.
class BankScreen extends StatelessWidget {
  const BankScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return _Page(
      title: texts.ownBank,
      step: 3,
      builder: (own) => own == null
          ? [Text(texts.ownTodoStart), NextButton(texts.ownRegisterTitle, '/company/about')]
          : [
              BankAccounts(own.company, changes: ownCompanyProvider),
              Text(texts.ownPayoutsHelp, style: const TextStyle(color: AppColors.muted)),
              NextButton(texts.companySee, '/company'),
            ],
    );
  }
}
