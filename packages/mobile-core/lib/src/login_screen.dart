import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/texts.dart';
import 'errors.dart';
import 'home_screen.dart';
import 'language.dart';
import 'phone.dart';
import 'session.dart';
import 'theme.dart';

/// Login with a mobile number and an SMS code. A new number gets an account.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _number = TextEditingController();
  final _code = TextEditingController();
  Timer? _timer;
  String? _phone;
  int _seconds = 0;
  bool _busy = false;
  bool _badNumber = false;
  Object? _error;

  String get _locale => ref.read(localeProvider).languageCode;

  @override
  void dispose() {
    _timer?.cancel();
    _number.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _send(String? phone) async {
    setState(() => _badNumber = phone == null);
    if (phone == null) return;
    await _run(() async {
      final sent = await ref.read(sessionProvider.notifier).requestCode(phone, _locale);
      if (!mounted) return;
      _code.clear();
      setState(() {
        _phone = phone;
        _seconds = sent.resendAfterSeconds;
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() => _seconds--);
        if (_seconds <= 0) timer.cancel();
      });
    });
  }

  Future<void> _confirm() => _run(() async {
    await ref.read(sessionProvider.notifier).logIn(_phone!, _code.text, _locale);
    if (!mounted) return;
    // Back to what the person was doing.
    context.canPop() ? context.pop() : context.go('/');
  });

  @override
  Widget build(BuildContext context) {
    final texts = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(texts.signInOrRegister), actions: const [LanguageMenu()]),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: _phone == null ? _phoneStep(texts) : _codeStep(texts, _phone!),
        ),
      ),
    );
  }

  TextStyle? get _title => Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600);

  List<Widget> _phoneStep(Texts texts) => [
    Text(texts.phoneTitle, style: _title),
    const SizedBox(height: 12),
    Text(texts.phoneHelp, style: const TextStyle(color: AppColors.muted)),
    const SizedBox(height: 24),
    TextField(
      controller: _number,
      keyboardType: TextInputType.phone,
      autofillHints: const [AutofillHints.telephoneNumber],
      onSubmitted: (_) => _send(parseMobileNumber(_number.text)),
      decoration: InputDecoration(
        labelText: texts.phoneNumber,
        prefixText: '+94 ',
        errorText: _badNumber ? texts.errorPhone : _failure(texts),
      ),
    ),
    const SizedBox(height: 24),
    FilledButton(onPressed: _busy ? null : () => _send(parseMobileNumber(_number.text)), child: Text(texts.sendCode)),
  ];

  List<Widget> _codeStep(Texts texts, String phone) => [
    Text(texts.codeTitle, style: _title),
    const SizedBox(height: 12),
    Text(texts.codeSentTo(phone), style: const TextStyle(color: AppColors.muted)),
    Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        onPressed: _busy
            ? null
            : () {
                _timer?.cancel();
                setState(() {
                  _phone = null;
                  _error = null;
                });
              },
        child: Text(texts.changeNumber),
      ),
    ),
    const SizedBox(height: 12),
    TextField(
      controller: _code,
      autofocus: true,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 26, letterSpacing: 12),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: texts.codeLabel, errorText: _failure(texts)),
    ),
    const SizedBox(height: 16),
    if (_seconds > 0)
      Text(texts.codeWait('$_seconds'), style: const TextStyle(color: AppColors.muted))
    else
      OutlinedButton(onPressed: _busy ? null : () => _send(phone), child: Text(texts.codeAgain)),
    const SizedBox(height: 24),
    FilledButton(onPressed: _busy || _code.text.length != 6 ? null : _confirm, child: Text(texts.confirm)),
  ];

  String? _failure(Texts texts) => _error == null ? null : errorText(texts, _error!);
}
