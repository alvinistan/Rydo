import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'api/marketplace_api.dart';
import 'theme.dart';

/// Whether the person can still change something with this state and send it.
bool isOpen(String status) => const {'DRAFT', 'MORE_INFO', 'REJECTED'}.contains(status);

/// A short state next to a name.
class StateLabel extends StatelessWidget {
  const StateLabel._(this.text, this.colour);

  factory StateLabel.check(Texts texts, String status) => switch (status) {
    'SUSPENDED' => StateLabel._(texts.checkSuspended, AppColors.danger),
    'PENDING' => StateLabel._(texts.checkPending, AppColors.orangeText),
    'MORE_INFO' => StateLabel._(texts.checkMoreInfo, AppColors.danger),
    'VERIFIED' => StateLabel._(texts.checkVerified, AppColors.greenText),
    'REJECTED' => StateLabel._(texts.checkRejected, AppColors.danger),
    _ => StateLabel._(texts.checkDraft, AppColors.muted),
  };

  factory StateLabel.paper(Texts texts, DocumentStatus? status) => switch (status) {
    null => StateLabel._(texts.paperNeeded, AppColors.muted),
    DocumentStatus.pending => StateLabel._(texts.paperReceived, AppColors.orangeText),
    DocumentStatus.accepted => StateLabel._(texts.paperAccepted, AppColors.greenText),
    DocumentStatus.rejected => StateLabel._(texts.paperRejected, AppColors.danger),
    DocumentStatus.expired => StateLabel._(texts.paperExpired, AppColors.danger),
  };

  final String text;
  final Color colour;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: colour.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Text(text, style: TextStyle(color: colour, fontWeight: FontWeight.w600)),
    ),
  );
}

/// A name with its state. The state moves below a long name.
class StateRow extends StatelessWidget {
  const StateRow(this.name, this.state, {super.key});

  final Widget name;
  final StateLabel state;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 8,
    runSpacing: 4,
    children: [name, state],
  );
}

String dayText(BuildContext context, String date) => MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(date));

/// Lets the person take or choose a picture. [work] gets it as a form, ready to send.
Future<void> choosePicture(BuildContext context, Future<void> Function(Future<FormData?> Function() read) work) async {
  final texts = Texts.of(context);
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
  if (source == null || !context.mounted) return;
  await work(() async {
    // Smaller pictures arrive on a slow connection and are still easy to read.
    final picture = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
    if (picture == null) return null;
    return FormData.fromMap({'file': MultipartFile.fromBytes(await picture.readAsBytes(), filename: 'file')});
  });
}

/// One paper with its state, and a button to send it while that is possible.
class PaperTile extends StatelessWidget {
  const PaperTile({
    super.key,
    required this.name,
    required this.type,
    required this.papers,
    required this.busy,
    required this.canSend,
    required this.run,
    required this.send,
    this.ends = false,
    this.optional = false,
  });

  final String name;
  final String type;
  final List<Document> papers;
  final bool busy;
  final bool canSend;

  /// The paper has an end date that must be sent with it.
  final bool ends;

  /// Not everybody needs this paper, so nothing says that it is missing.
  final bool optional;
  final Future<void> Function(Future<void> Function() work) run;
  final Future<void> Function(FormData file, String? expiresOn) send;

  Future<void> _send(BuildContext context) async {
    String? date;
    if (ends) {
      final now = DateTime.now();
      final day = await showDatePicker(
        context: context,
        helpText: Texts.of(context).paperEndDate,
        firstDate: DateTime(now.year, now.month, now.day),
        lastDate: DateTime(now.year + 20),
      );
      if (day == null || !context.mounted) return;
      date = day.toIso8601String().substring(0, 10);
    }
    await choosePicture(
      context,
      (read) => run(() async {
        if (await read() case final file?) await send(file, date);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    final paper = papers.where((paper) => paper.type == type).firstOrNull;
    final action = paper == null ? texts.paperUpload : texts.paperReplace;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (paper == null && optional)
          Text(name, style: const TextStyle(fontWeight: FontWeight.w600))
        else
          StateRow(Text(name, style: const TextStyle(fontWeight: FontWeight.w600)), StateLabel.paper(texts, paper?.status)),
        if (paper?.expiresOn case final date?) Text(texts.paperEnds(dayText(context, date))),
        if (canSend)
          OutlinedButton(
            onPressed: busy ? null : () => _send(context),
            child: Text(action, semanticsLabel: '$action: $name'),
          ),
      ],
    );
  }
}
