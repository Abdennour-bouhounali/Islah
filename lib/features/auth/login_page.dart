import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islah/l10n/app_localizations.dart';

import 'session_controller.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

enum _Err { required, wrong, network, disabled, unknown }

class _LoginPageState extends ConsumerState<LoginPage> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  _Err? _err;
  bool _busy = false;
  bool _showPw = false;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final username = _user.text.trim();
    if (username.isEmpty || _pass.text.isEmpty) {
      setState(() => _err = _Err.required);
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    final failure = await ref.read(sessionControllerProvider).signIn(username, _pass.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _err = switch (failure) {
        null => null,
        AuthFailure.wrongCredentials => _Err.wrong,
        AuthFailure.network => _Err.network,
        AuthFailure.disabled => _Err.disabled,
        AuthFailure.unknown => _Err.unknown,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final lang = ref.watch(localeProvider).languageCode;
    final session = ref.watch(sessionProvider).value;
    final accountDisabled = session?.accountDisabled ?? false;
    // The account could not be loaded (offline, or the read was refused).
    final loadFailed = session?.loadFailed ?? false;

    final err = _err ?? (accountDisabled ? _Err.disabled : (loadFailed ? _Err.network : null));
    final message = switch (err) {
      null => null,
      _Err.required => t.errReq,
      _Err.wrong => t.errLogin,
      _Err.network => t.errNetwork,
      _Err.disabled => t.accountDisabled,
      _Err.unknown => t.errGeneric,
    };

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsetsDirectional.symmetric(horizontal: 20, vertical: 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              key: const Key('lang-ar'),
                              label: const Text('العربية'),
                              selected: lang == 'ar',
                              onSelected: (_) => ref.read(localeProvider.notifier).setLang('ar'),
                            ),
                            ChoiceChip(
                              key: const Key('lang-fr'),
                              label: const Text('Français'),
                              selected: lang == 'fr',
                              onSelected: (_) => ref.read(localeProvider.notifier).setLang('fr'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.asset(
                              'assets/images/sav_logo.png',
                              key: const Key('login-logo'),
                              height: 120,
                              semanticLabel: t.app,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(t.loginS, textAlign: TextAlign.center),
                        const SizedBox(height: 24),
                        TextField(
                          key: const Key('login-username'),
                          controller: _user,
                          textDirection: TextDirection.ltr,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.username],
                          decoration: InputDecoration(labelText: t.fUser),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('login-password'),
                          controller: _pass,
                          obscureText: !_showPw,
                          autocorrect: false,
                          enableSuggestions: false,
                          textDirection: TextDirection.ltr,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onSubmitted: (_) => _busy ? null : _submit(),
                          decoration: InputDecoration(
                            labelText: t.fPass,
                            suffixIcon: IconButton(
                              key: const Key('login-pw-toggle'),
                              icon: Icon(
                                _showPw
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _showPw = !_showPw),
                            ),
                          ),
                        ),
                        if (message != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            message,
                            key: const Key('login-error'),
                            style: TextStyle(color: scheme.error),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  key: const Key('login-submit'),
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(t.login),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
