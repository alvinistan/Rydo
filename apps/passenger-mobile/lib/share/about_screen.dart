import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'parts.dart';
import 'registration.dart';

/// Step 1: the person, the emergency contact and the identity card.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ShareScaffold(
    title: Texts.of(context).shareAbout,
    step: 1,
    children: [Loaded(ref.watch(registrationProvider), retry: () => ref.invalidate(registrationProvider), builder: _About.new)],
  );
}

class _About extends ConsumerStatefulWidget {
  const _About(this.registration);

  final Registration registration;

  @override
  ConsumerState<_About> createState() => _AboutState();
}

class _AboutState extends ConsumerState<_About> with Saving {
  late final _name = TextEditingController(text: widget.registration.company?.fullName);
  late final _phone = TextEditingController(text: widget.registration.sharing.emergencyPhone);
  final _identity = TextEditingController();
  bool _editing = false;
  bool _checked = false;

  @override
  get changes => registrationProvider;

  /// Checked details and those of a van company stay as they are.
  bool get _person => switch (widget.registration.company) {
    null => true,
    final company => company.carSharingOnly && isOpen(company.status.value),
  };
  String get _identityNumber => _identity.text.replaceAll(RegExp(r'\s'), '').toUpperCase();
  bool get _nameFine => !_person || _name.text.trim().isNotEmpty;
  bool get _identityFine => !_person || RegExp(r'^(\d{9}[VX]|\d{12})$').hasMatch(_identityNumber);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _identity.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _checked = true);
    final emergency = parseMobileNumber(_phone.text);
    if (!_nameFine || !_identityFine || emergency == null) return;
    final api = ref.read(apiProvider);
    final Registration(:company, :driver) = widget.registration;
    final name = _name.text.trim();
    final saved = await run(() async {
      var phone = company?.phone;
      if (_person) {
        final body = CompanyInput(type: CompanyInputType.individual, fullName: name, identityNumber: _identityNumber, carSharingOnly: true);
        phone = (await (company == null ? api.myCompany.registerCompany(body: body) : api.myCompany.updateCompany(body: body))).phone;
      }
      await api.carSharingOwner.saveMyEmergencyContact(body: EmergencyContactInput(phone: emergency));
      // The owner drives, with the own number.
      if (driver == null && !widget.registration.worksElsewhere) {
        await api.drivers.inviteDriver(body: DriverInvitation(fullName: name, phone: phone!));
      }
    });
    if (saved) setState(() => _editing = false);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final Registration(:company, :sharing) = widget.registration;
    final form = company == null || sharing.emergencyPhone == null || _editing;
    // A van owner is registered already. Only what is missing there is asked for too.
    final papers = {'IDENTITY_FRONT', 'IDENTITY_BACK', ...?company?.missing};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        if (company?.message case final message?) AdminMessage(message),
        Panel(
          title: texts.ownDetails,
          children: form
              ? [
                  if (_person) ...[
                    Entry(
                      _name,
                      label: texts.ownNameHint,
                      capitals: TextCapitalization.words,
                      onChanged: () => setState(() {}),
                      error: _checked && !_nameFine ? texts.errorNeeded : null,
                    ),
                    Entry(
                      _identity,
                      label: texts.ownIdentityNumber,
                      maxLength: 15,
                      capitals: TextCapitalization.characters,
                      onChanged: () => setState(() {}),
                      error: _checked && !_identityFine ? texts.errorIdentity : null,
                    ),
                  ],
                  Entry(
                    _phone,
                    label: texts.shareEmergency,
                    maxLength: 20,
                    keyboard: TextInputType.phone,
                    onChanged: () => setState(() {}),
                    error: _checked && parseMobileNumber(_phone.text) == null ? texts.errorPhone : null,
                  ),
                  Text(texts.shareEmergencyHint, style: const TextStyle(color: AppColors.muted)),
                  FilledButton(onPressed: busy ? null : _save, child: Text(texts.save)),
                ]
              : [
                  Fact(texts.fullName, company.fullName),
                  Fact(texts.ownPhone, company.phone),
                  Fact(texts.shareEmergency, sharing.emergencyPhone!),
                  OutlinedButton(onPressed: busy ? null : () => setState(() => _editing = true), child: Text(texts.ownEdit)),
                ],
        ),
        if (company != null) ...[
          Panel(
            title: texts.shareIdentity,
            children: [
              for (final type in AddCompanyDocumentType.values)
                if (papers.contains(type.value))
                  PaperTile(
                    name: switch (type) {
                      AddCompanyDocumentType.identityFront => texts.docIdentityFront,
                      AddCompanyDocumentType.identityBack => texts.docIdentityBack,
                      AddCompanyDocumentType.businessRegistration => texts.docBusiness,
                      AddCompanyDocumentType.addressProof => texts.docAddress,
                      AddCompanyDocumentType.bankProof => texts.docBankProof,
                      AddCompanyDocumentType.other => texts.docOther,
                    },
                    type: type.value,
                    papers: company.documents,
                    busy: busy,
                    canSend: isOpen(company.status.value),
                    run: run,
                    send: (file, _) => ref.read(apiProvider).myCompany.addCompanyDocument(type: type, body: file),
                  ),
            ],
          ),
          NextButton(texts.shareNextLicence, '/share/licence'),
        ],
      ],
    );
  }
}
