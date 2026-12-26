import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/providers/firebase_provider.dart';

/// Public entry is testable without any Firebase network request. In production
/// the callback below invokes Firebase Auth's real password reset email.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.initialEmail = '', this.sendReset});
  final String initialEmail;
  final Future<void> Function(String)? sendReset;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  bool _sending = false;
  String? _result;
  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String ar, String en) => _ar ? ar : en;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending || !_formKey.currentState!.validate()) return;
    final address = _email.text.trim();
    setState(() {
      _sending = true;
      _result = null;
    });
    try {
      final sender =
          widget.sendReset ?? context.read<FirebaseProvider>().resetPassword;
      await sender(address);
      if (mounted)
        setState(() {
          _result = _tr(
            'إذا كان البريد مرتبطاً بحساب، سيصلك رابط إعادة تعيين كلمة المرور. تحقق أيضاً من البريد غير المرغوب.',
            'If this address is registered, you will receive a password reset link. Check your spam folder too.',
          );
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _result = _tr(
            'تعذر إرسال رابط الاستعادة الآن. حاول مجدداً لاحقاً.',
            'Could not request a reset link now. Please try again later.',
          );
        });
    } finally {
      if (mounted)
        setState(() {
          _sending = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_tr('استعادة كلمة المرور', 'Reset password'))),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            _tr(
              'أدخل بريد حسابك لإرسال رابط آمن لإعادة تعيين كلمة المرور.',
              'Enter your account email to request a secure reset link.',
            ),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 24),
          Form(
            key: _formKey,
            child: TextFormField(
              key: const ValueKey('reset-email'),
              controller: _email,
              enabled: !_sending,
              autofillHints: const [AutofillHints.email],
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: _tr('البريد الإلكتروني', 'Email'),
                border: const OutlineInputBorder(),
              ),
              validator: (value) =>
                  RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                      .hasMatch(value?.trim() ?? '')
                  ? null
                  : _tr(
                      'أدخل بريداً إلكترونياً صالحاً.',
                      'Enter a valid email address.',
                    ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _sending ? null : _send,
            child: Text(
              _sending
                  ? _tr('جاري الطلب...', 'Requesting...')
                  : _tr('إرسال رابط الاستعادة', 'Send reset link'),
            ),
          ),
          if (_result != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(_result!),
            ),
        ],
      ),
    ),
  );
}
