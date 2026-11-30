import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/data/account_service.dart';
import '../../core/data/contracts.dart';
import '../../core/data/providers.dart';
import '../../core/data/user_admin_impl.dart' show minPasswordLength;
import '../../core/widgets/bottom_action.dart';
import '../../l10n/app_localizations.dart';

enum AccountEdit { username, password }

/// The signed-in user changes their own username or password (agents and
/// admins alike). Both need the current password.
class AccountPage extends ConsumerStatefulWidget {
  const AccountPage({super.key, required this.mode});

  final AccountEdit mode;

  @override
  ConsumerState<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends ConsumerState<AccountPage> {
  final _username = TextEditingController();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _next2 = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String? _userErr, _curErr, _nextErr, _next2Err, _formErr;

  bool get _isUser => widget.mode == AccountEdit.username;

  @override
  void dispose() {
    _username.dispose();
    _current.dispose();
    _next.dispose();
    _next2.dispose();
    super.dispose();
  }

  bool _validate(AppLocalizations t) {
    setState(() {
      _formErr = null;
      _curErr = _current.text.isEmpty ? t.errReq : null;
      if (_isUser) {
        _userErr = usernamePattern.hasMatch(_username.text.trim().toLowerCase()) ? null : t.errUserFormat;
      } else {
        _nextErr = _next.text.length >= minPasswordLength ? null : t.pwMin(minPasswordLength);
        _next2Err = _next2.text == _next.text ? null : t.errPwMatch;
      }
    });
    return _curErr == null && _userErr == null && _nextErr == null && _next2Err == null;
  }

  Future<void> _submit() async {
    final t = AppLocalizations.of(context);
    final me = ref.read(currentUserProvider);
    if (me == null || !_validate(t)) return;
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(accountServiceProvider);
    setState(() => _busy = true);
    try {
      if (_isUser) {
        await service.changeUsername(me: me, currentPassword: _current.text, newUsername: _username.text);
      } else {
        await service.changePassword(me: me, currentPassword: _current.text, newPassword: _next.text);
      }
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(_isUser ? t.accUserDone : t.accPwDone)));
      context.pop();
    } on WorkflowError catch (e) {
      if (!mounted) return;
      setState(() {
        switch (e.detail) {
          case 'currentPassword':
            _curErr = t.errCurPw;
          case 'username':
            _userErr = t.errUserBad;
          case 'usernameTaken':
            _userErr = t.errUn;
          case 'password':
            _nextErr = t.pwMin(minPasswordLength);
          case 'same':
            _formErr = t.errNoChange;
          case 'network':
            _formErr = t.errNetwork;
          default:
            _formErr = t.errGeneric;
        }
      });
    } catch (e, st) {
      debugPrint('$e\n$st');
      if (mounted) setState(() => _formErr = t.errGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _pw(String key, TextEditingController c, String label, String? err, {bool last = false}) => Padding(
        padding: const EdgeInsetsDirectional.only(top: 12),
        child: TextField(
          key: Key(key),
          controller: c,
          obscureText: !_show,
          textDirection: TextDirection.ltr,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: last ? TextInputAction.done : TextInputAction.next,
          onSubmitted: last ? (_) => _submit() : null,
          decoration: InputDecoration(
            labelText: label,
            errorText: err,
            suffixIcon: IconButton(
              icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              onPressed: () => setState(() => _show = !_show),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final me = ref.watch(currentUserProvider);
    if (me == null) return const SizedBox.shrink();

    return Scaffold(
      appBar: AppBar(title: Text(_isUser ? t.accUsername : t.accPassword)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: [
          if (_isUser) ...[
            InputDecorator(
              decoration: InputDecoration(labelText: t.fUser),
              child: Text('@${me.username}', textDirection: TextDirection.ltr, style: TextStyle(color: c.muted)),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('acc-username'),
              controller: _username,
              textDirection: TextDirection.ltr,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: t.fNewUser, errorText: _userErr),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 6),
              child: Text(t.accUserNote, style: TextStyle(color: c.muted, fontSize: 12)),
            ),
            _pw('acc-current', _current, t.fCurPw, _curErr, last: true),
          ] else ...[
            _pw('acc-current', _current, t.fCurPw, _curErr),
            _pw('acc-new', _next, t.fNewPw, _nextErr),
            _pw('acc-new2', _next2, t.fNewPw2, _next2Err, last: true),
          ],
          if (_formErr != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 12),
              child: Text(
                _formErr!,
                key: const Key('acc-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 12),
          child: SizedBox(
            height: 52,
            child: BottomAction(
              key: const Key('acc-save'),
              label: t.save,
              busy: _busy,
              onPressed: _submit,
            ),
          ),
        ),
      ),
    );
  }
}
