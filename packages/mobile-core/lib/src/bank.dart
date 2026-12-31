import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'api/marketplace_api.dart';
import 'backend.dart';
import 'forms.dart';
import 'papers.dart';
import 'saving.dart';
import 'screens.dart';
import 'theme.dart';

final banksProvider = FutureProvider.autoDispose<List<Bank>>((ref) => ref.watch(apiProvider).myCompany.listBanks(), retry: (_, _) => null);

/// The accounts of the owner, and a form for a new one while none is being checked.
class BankAccounts extends StatelessWidget {
  const BankAccounts(this.company, {super.key, required this.changes});

  final Company company;

  /// What to load again after a change.
  final ProviderOrFamily changes;

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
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
        if (!company.bankAccounts.any((account) => account.status == BankAccountStatus.pending)) _BankForm(company, changes),
      ],
    );
  }
}

class _BankForm extends ConsumerStatefulWidget {
  const _BankForm(this.company, this.changes);

  final Company company;
  final ProviderOrFamily changes;

  @override
  ConsumerState<_BankForm> createState() => _BankFormState();
}

class _BankFormState extends ConsumerState<_BankForm> with Saving {
  final _branch = TextEditingController();
  final _branchCode = TextEditingController();
  final _account = TextEditingController();
  final _holder = TextEditingController();
  String? _bank;
  bool _checked = false;

  @override
  get changes => widget.changes;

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
