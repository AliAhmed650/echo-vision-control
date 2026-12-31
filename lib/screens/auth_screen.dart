import 'package:flutter/material.dart';
import '../auth/auth_service.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthState();
}

class _AuthState extends State<AuthScreen> {
  final _mail = TextEditingController(), _pass = TextEditingController(), _pass2 = TextEditingController();
  bool _signup = false, _busy = false, _hide = true;
  String? _error, _info;

  @override
  void dispose() {
    _mail.dispose();
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  String? _validate() {
    final m = _mail.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(m)) return 'اكتب بريداً إلكترونياً صحيحاً.';
    if (_pass.text.length < 6) return 'كلمة المرور 6 أحرف على الأقل.';
    if (_signup && _pass.text != _pass2.text) return 'كلمتا المرور غير متطابقتين.';
    return null;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final v = _validate();
    if (v != null) {
      setState(() {
        _error = v;
        _info = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      if (_signup) {
        final signedIn = await auth.signUp(_mail.text, _pass.text);
        if (!signedIn && mounted) {
          setState(() {
            _signup = false;
            _info = 'تم إنشاء الحساب. أرسلنا رسالة تأكيد إلى بريدك. اضغط الرابط فيها ثم سجّل الدخول.';
          });
        }
      } else {
        await auth.signIn(_mail.text, _pass.text);
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'حدث خطأ. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(
                      child: CircleAvatar(
                          radius: 34, backgroundColor: cs.primaryContainer, child: Icon(Icons.sign_language, size: 36, color: cs.onPrimaryContainer))),
                  const SizedBox(height: 14),
                  const Text('Echo Vision', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(_signup ? 'أنشئ حساباً جديداً' : 'سجّل الدخول للمتابعة', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 22),
                  SegmentedButton<bool>(
                    segments: const [ButtonSegment(value: false, label: Text('تسجيل الدخول')), ButtonSegment(value: true, label: Text('حساب جديد'))],
                    selected: {_signup},
                    onSelectionChanged: _busy ? null : (s) => setState(() {
                          _signup = s.first;
                          _error = null;
                          _info = null;
                        }),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _mail,
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'البريد الإلكتروني', prefixIcon: Icon(Icons.mail_outline), border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pass,
                    obscureText: _hide,
                    textDirection: TextDirection.ltr,
                    autofillHints: [_signup ? AutofillHints.newPassword : AutofillHints.password],
                    textInputAction: _signup ? TextInputAction.next : TextInputAction.done,
                    onSubmitted: (_) => _signup ? null : _submit(),
                    decoration: InputDecoration(
                      labelText: 'كلمة المرور',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _hide = !_hide)),
                    ),
                  ),
                  if (_signup) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _pass2,
                      obscureText: _hide,
                      textDirection: TextDirection.ltr,
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(labelText: 'تأكيد كلمة المرور', prefixIcon: Icon(Icons.lock_outline), border: OutlineInputBorder()),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: cs.error)),
                  ],
                  if (_info != null) ...[
                    const SizedBox(height: 12),
                    Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
                        child: Text(_info!, style: TextStyle(color: cs.onPrimaryContainer))),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    child: _busy
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : Text(_signup ? 'إنشاء الحساب' : 'دخول'),
                  ),
                  const SizedBox(height: 14),
                  Text('بياناتك (السجل والإعدادات والأفاتار) مرتبطة بحسابك فقط.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
