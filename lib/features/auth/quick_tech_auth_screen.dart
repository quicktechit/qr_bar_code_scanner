import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../core/theme/quick_tech_app_theme.dart';
import '../../providers/quick_tech_auth_provider.dart';
import '../../providers/quick_tech_core_providers.dart';
import '../../widgets/quick_tech_common.dart';

/// Optional sign-in / sign-up. Pops with `true` on success.
/// Open with: Navigator.push(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.startAsRegister = false});
  final bool startAsRegister;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  late bool _register = widget.startAsRegister;
  bool _obscure = true;

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final n = ref.read(authProvider.notifier);
    final ok = _register
        ? await n.register(_email.text, _password.text, _name.text)
        : await n.login(_email.text, _password.text);
    if (ok && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final auth = ref.watch(authProvider);

    InputDecoration deco(String label, IconData icon, {Widget? suffix}) => InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 18),
          suffixIcon: suffix,
          filled: true,
          fillColor: context.chipColor,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        );

    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: [
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(gradient: AppColors.scanGradient, borderRadius: BorderRadius.circular(20)),
                child: const Icon(Icons.qr_code_scanner, color: Colors.white, size: 32),
              ),
            ),
            const SizedBox(height: 16),
            Text(_register ? s.t('sign_up') : s.t('sign_in'),
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(s.t('account_optional'),
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: context.muted)),
            const SizedBox(height: 24),
            Form(
              key: _form,
              child: Column(children: [
                if (_register) ...[
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.name],
                    decoration: deco(s.t('full_name'), Icons.person_outline),
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: deco(s.t('email'), Icons.mail_outline),
                  validator: (v) => _emailRe.hasMatch((v ?? '').trim()) ? null : s.t('invalid_email'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                  onFieldSubmitted: (_) => _submit(),
                  decoration: deco(
                    s.t('password'),
                    Icons.lock_outline,
                    suffix: IconButton(
                      icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility, size: 18),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) {
                    final p = v ?? '';
                    if (!_register) return p.isEmpty ? s.t('pw_hint') : null;
                    final ok = p.length >= 8 && RegExp(r'[A-Za-z]').hasMatch(p) && RegExp(r'\d').hasMatch(p);
                    return ok ? null : s.t('pw_hint');
                  },
                ),
              ]),
            ),
            if (auth.error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.rose.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(children: [
                  const Icon(Icons.error_outline, size: 16, color: AppColors.rose),
                  const SizedBox(width: 8),
                  Expanded(child: Text(auth.error!, style: const TextStyle(fontSize: 12, color: AppColors.rose))),
                ]),
              ),
            ],
            const SizedBox(height: 20),
            GradientButton(
              label: auth.busy ? '...' : (_register ? s.t('sign_up') : s.t('sign_in')),
              onPressed: auth.busy ? null : _submit,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: auth.busy
                  ? null
                  : () {
                      ref.read(authProvider.notifier).clearError();
                      setState(() => _register = !_register);
                    },
              child: Text(_register ? s.t('have_account') : s.t('no_account')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(s.t('continue_without'), style: TextStyle(color: context.muted)),
            ),
          ],
        ),
      ),
    );
  }
}
