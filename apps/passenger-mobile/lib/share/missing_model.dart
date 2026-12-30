import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

import 'parts.dart';
import 'registration.dart';

/// For owners whose car model is not in the list. An admin adds it.
class MissingModel extends ConsumerStatefulWidget {
  const MissingModel({super.key});

  @override
  ConsumerState<MissingModel> createState() => _MissingModelState();
}

class _MissingModelState extends ConsumerState<MissingModel> with Saving {
  final _model = TextEditingController();
  bool _checked = false;

  @override
  get changes => modelRequestsProvider;

  bool get _fine => _model.text.trim().length >= 2;

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    setState(() => _checked = true);
    if (!_fine) return;
    final sent = await run(() => ref.read(apiProvider).carSharingOwner.requestCarModel(body: ModelRequestInput(model: _model.text.trim())));
    if (!sent) return;
    _model.clear();
    setState(() => _checked = false);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Panel(
      title: texts.shareNoModel,
      children: [
        Loaded(
          ref.watch(modelRequestsProvider),
          retry: () => ref.invalidate(modelRequestsProvider),
          builder: (requests) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              for (final request in requests)
                Fact(switch (request.status) {
                  ModelRequestStatus.open => texts.shareModelOpen,
                  ModelRequestStatus.added => texts.shareModelAdded,
                  ModelRequestStatus.refused => texts.shareModelRefused,
                }, request.model),
            ],
          ),
        ),
        Entry(_model, label: texts.shareModelName, onChanged: () => setState(() {}), error: _checked && !_fine ? texts.errorNeeded : null),
        OutlinedButton(onPressed: busy ? null : _ask, child: Text(texts.shareModelAsk)),
      ],
    );
  }
}
