import 'dart:typed_data';

import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'profile.dart';
import 'state_label.dart';

/// Joining a company as a driver: name, licence and photos, then the check by an admin.
class PapersScreen extends ConsumerWidget {
  const PapersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final texts = Texts.of(context);
    // The session can also end while this screen is open.
    ref.listen(sessionProvider, (_, session) {
      if (session.value == false) context.go('/');
    });
    return Scaffold(
      appBar: AppBar(title: Text(texts.driverPapers)),
      body: SafeArea(
        child: switch (ref.watch(driverProfileProvider)) {
          // While it loads again, the form stays with what was typed.
          AsyncValue(value: final driver?) => _Papers(driver),
          AsyncData() => _Message(texts.driverNoCompany, detail: texts.driverNoCompanyHelp),
          AsyncError(:final error) => _Message(errorText(texts, error)),
          _ => Center(child: CircularProgressIndicator(semanticsLabel: texts.loading)),
        },
      ),
    );
  }
}

class _Message extends ConsumerWidget {
  const _Message(this.text, {this.detail});

  final String text;
  final String? detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (detail case final detail?) Text(detail, textAlign: TextAlign.center),
          OutlinedButton(onPressed: () => ref.invalidate(driverProfileProvider), child: Text(Texts.of(context).tryAgain)),
        ],
      ),
    ),
  );
}

class _Papers extends ConsumerStatefulWidget {
  const _Papers(this.driver);

  final DriverProfile driver;

  @override
  ConsumerState<_Papers> createState() => _PapersState();
}

class _PapersState extends ConsumerState<_Papers> {
  static const _papers = [AddDriverDocumentType.licenceFront, AddDriverDocumentType.licenceBack, AddDriverDocumentType.photo];

  late final _name = TextEditingController(text: widget.driver.fullName);
  late final _licence = TextEditingController(text: widget.driver.licenceNumber);
  bool _busy = false;
  bool _checked = false;

  String get _licenceNumber => _licence.text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  bool get _licenceFine => RegExp(r'^[A-Z0-9]{5,15}$').hasMatch(_licenceNumber);

  @override
  void dispose() {
    _name.dispose();
    _licence.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work) async {
    final messenger = ScaffoldMessenger.of(context);
    final texts = Texts.of(context);
    setState(() => _busy = true);
    try {
      await work();
      ref.invalidate(driverProfileProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(texts, e))));
    }
    if (mounted) setState(() => _busy = false);
  }

  void _save() {
    setState(() => _checked = true);
    if (_name.text.trim().isEmpty || !_licenceFine) return;
    _run(
      () => ref.read(apiProvider).drivers.saveDriverProfile(
        body: DriverProfileInput(fullName: _name.text.trim(), licenceNumber: _licenceNumber),
      ),
    );
  }

  Future<void> _send(AddDriverDocumentType type) async {
    final texts = Texts.of(context);
    String? ends;
    if (type == AddDriverDocumentType.licenceFront) {
      final now = DateTime.now();
      final date = await showDatePicker(
        context: context,
        helpText: texts.paperEndDate,
        firstDate: DateTime(now.year, now.month, now.day),
        lastDate: DateTime(now.year + 20),
      );
      if (date == null || !mounted) return;
      ends = date.toIso8601String().substring(0, 10);
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(texts.takePhoto),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(texts.choosePhoto),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    await _run(() async {
      // Smaller pictures arrive on a slow connection and are still easy to read.
      final picture = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
      if (picture == null) return;
      final Uint8List bytes = await picture.readAsBytes();
      await ref.read(apiProvider).drivers.addDriverDocument(
        type: type,
        expiresOn: ends,
        body: FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: 'file')}),
      );
    });
  }

  String _day(String date) => MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(date));

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final driver = widget.driver;
    final titles = Theme.of(context).textTheme.titleMedium;
    final status = driver.verificationStatus;
    final suspended = driver.state == DriverProfileState.suspended;
    final open = const {'DRAFT', 'MORE_INFO', 'REJECTED'}.contains(status) && !suspended;
    final canSend = driver.joined && status != 'PENDING' && !suspended;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(driver.joined ? driver.company : texts.driverAdded(driver.company), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (driver.joined) Align(alignment: AlignmentDirectional.centerStart, child: StateLabel.driver(texts, driver)),
        if (driver.message case final message?) ...[
          const SizedBox(height: 12),
          Text(message, style: const TextStyle(color: AppColors.orangeText, fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 20),
        if (open) ...[
          TextField(
            controller: _name,
            maxLength: 100,
            autofillHints: const [AutofillHints.name],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: texts.fullName,
              errorText: _checked && _name.text.trim().isEmpty ? texts.errorFullName : null,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _licence,
            maxLength: 20,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: texts.licenceNumber,
              errorText: _checked && !_licenceFine ? texts.errorLicence : null,
            ),
          ),
          const SizedBox(height: 12),
          if (driver.joined)
            OutlinedButton(onPressed: _busy ? null : _save, child: Text(texts.save))
          else
            FilledButton(onPressed: _busy ? null : _save, child: Text(texts.driverJoin)),
          const SizedBox(height: 24),
        ],
        if (driver.joined)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: [
                  Text(texts.driverPapers, style: titles),
                  for (final type in _papers) _paper(texts, type, canSend: canSend),
                ],
              ),
            ),
          ),
        if (open && driver.joined) ...[
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy || driver.missing.isNotEmpty
                ? null
                : () => _run(() => ref.read(apiProvider).drivers.submitDriver()),
            child: Text(texts.sendForCheck),
          ),
          if (driver.missing.isNotEmpty) ...[const SizedBox(height: 8), Text(texts.errorPapersMissing)],
        ],
        if (status == 'PENDING') ...[const SizedBox(height: 20), Text(texts.driverChecking)],
        if (status == 'VERIFIED' && !suspended) ...[const SizedBox(height: 20), Text(texts.driverReady)],
        if (driver.joined) ...[
          const SizedBox(height: 24),
          Text(texts.daysOff, style: titles),
          const SizedBox(height: 8),
          if (driver.leave.isEmpty) Text(texts.daysOffNone),
          for (final leave in driver.leave) Text('${_day(leave.from)} – ${_day(leave.to)}'),
        ],
        const SizedBox(height: 24),
        Text(texts.driverJoinNote, style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }

  Widget _paper(Texts texts, AddDriverDocumentType type, {required bool canSend}) {
    final paper = widget.driver.documents.where((document) => document.type == type.value).firstOrNull;
    final name = switch (type) {
      AddDriverDocumentType.licenceFront => texts.docLicenceFront,
      AddDriverDocumentType.licenceBack => texts.docLicenceBack,
      _ => texts.docPhoto,
    };
    final action = paper == null ? texts.paperUpload : texts.paperReplace;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
            StateLabel.paper(texts, paper),
          ],
        ),
        if (paper?.expiresOn case final date?) Text(texts.paperEnds(_day(date))),
        if (canSend)
          OutlinedButton(
            onPressed: _busy ? null : () => _send(type),
            child: Text(action, semanticsLabel: '$action: $name'),
          ),
      ],
    );
  }
}
