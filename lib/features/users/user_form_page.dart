import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/data/contracts.dart';
import '../../core/data/providers.dart';
import '../../core/models/people.dart';
import '../../core/widgets/bottom_action.dart';
import '../../core/widgets/phone_actions.dart' show LatinDigitsFormatter;
import '../../l10n/app_localizations.dart';
import '../admin/hard_delete.dart';

/// One account, private to this screen (`users/{uid}`, live).
final _userDocProvider = StreamProvider.autoDispose.family<AppUser?, String>((
  ref,
  uid,
) {
  return ref
      .watch(firestoreProvider)
      .collection(Col.users)
      .doc(uid)
      .snapshots()
      .map((d) => d.exists ? AppUser.fromMap(d.id, d.data()!) : null);
});

/// Minimum password length (the service enforces the same).
const int _minPassword = 10;

final _usernameRe = RegExp(r'^[a-z0-9._-]{3,20}$');

/// Admin: create (`uid == null`) or edit an account (`V.uform`).
class UserFormPage extends ConsumerWidget {
  const UserFormPage({super.key, this.uid});

  final String? uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final me = ref.watch(currentUserProvider);
    if (me == null || !me.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: Text(t.tUsers)),
        body: Center(
          key: const Key('users-not-allowed'),
          child: Text(t.adminOnly),
        ),
      );
    }
    final id = uid;
    if (id == null) return _Form(me: me);
    return ref
        .watch(_userDocProvider(id))
        .when(
          loading: () => Scaffold(
            appBar: AppBar(),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(t.errGeneric)),
          ),
          data: (u) => u == null || u.deleted
              ? Scaffold(
                  appBar: AppBar(),
                  body: Center(child: Text(t.none)),
                )
              : _Form(me: me, user: u, key: ValueKey(u.uid)),
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({super.key, required this.me, this.user});
  final AppUser me;
  final AppUser? user;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _name = TextEditingController(
    text: widget.user?.displayName ?? '',
  );
  late final _username = TextEditingController(
    text: widget.user?.username ?? '',
  );
  late final _phone = TextEditingController(text: widget.user?.phone ?? '');
  final _password = TextEditingController();
  late UserRole _role = widget.user?.role ?? UserRole.agent;
  bool _showPw = false;
  bool _busy = false;
  String? _nameErr, _userErr, _pwErr, _formErr;

  bool get _editing => widget.user != null;
  bool get _isSelf => widget.user?.uid == widget.me.uid;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  bool _validate() {
    final t = AppLocalizations.of(context);
    setState(() {
      _formErr = null;
      _nameErr = _name.text.trim().isEmpty ? t.errReq : null;
      if (_editing) {
        _userErr = null;
        _pwErr = null;
      } else {
        _userErr = _usernameRe.hasMatch(_username.text.trim())
            ? null
            : t.errUserFormat;
        _pwErr = _password.text.length >= _minPassword
            ? null
            : t.pwMin(_minPassword);
      }
    });
    return _nameErr == null && _userErr == null && _pwErr == null;
  }

  void _mapError(Object e) {
    final t = AppLocalizations.of(context);
    setState(() {
      if (e is WorkflowError && e.code == WorkflowErrorCode.invalidInput) {
        switch (e.detail) {
          case 'displayName':
            _nameErr = t.errReq;
          case 'username':
            _userErr = t.errUserBad;
          case 'usernameTaken':
            _userErr = t.errUn;
          case 'password':
            _pwErr = t.pwMin(_minPassword);
          case 'self':
            _formErr = t.errSelfAction;
          case 'deleted':
            _formErr = t.none;
          case 'notAdmin':
            _formErr = t.adminOnly;
          default:
            _formErr = t.errGeneric;
        }
      } else if (e is WorkflowError && e.code == WorkflowErrorCode.notFound) {
        _formErr = t.none;
      } else {
        _formErr = t.errGeneric;
      }
    });
  }

  Future<void> _save() async {
    if (_busy || !_validate()) return;
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final admin = ref.read(userAdminProvider);
    final by = ref.read(actorProvider);
    setState(() => _busy = true);
    try {
      if (_editing) {
        await admin.update(
          by: by,
          uid: widget.user!.uid,
          displayName: _name.text.trim(),
          phone: _phone.text.trim(),
          role: _role,
        );
      } else {
        await admin.create(
          by: by,
          displayName: _name.text.trim(),
          username: _username.text.trim().toLowerCase(),
          phone: _phone.text.trim(),
          role: _role,
          password: _password.text,
        );
      }
      messenger.showSnackBar(SnackBar(content: Text(t.okSaved)));
      nav.maybePop();
    } catch (e, st) {
      debugPrint('$e\n$st');
      if (mounted) _mapError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleActive(bool active) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(userAdminProvider)
          .setActive(
            by: ref.read(actorProvider),
            uid: widget.user!.uid,
            active: active,
          );
      messenger.showSnackBar(SnackBar(content: Text(t.okSaved)));
    } catch (e, st) {
      debugPrint('$e\n$st');
      if (mounted) _mapError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete() async {
    final t = AppLocalizations.of(context);
    final u = widget.user!;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.uDelete, style: Theme.of(sheet).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(t.delS(u.displayName)),
              const SizedBox(height: 16),
              SizedBox(
                height: 52,
                child: FilledButton(
                  key: const Key('user-delete-confirm'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(sheet).colorScheme.error,
                  ),
                  onPressed: () => Navigator.of(sheet).pop(true),
                  child: Text(t.uDelete),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: TextButton(
                  onPressed: () => Navigator.of(sheet).pop(false),
                  child: Text(t.cancel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(userAdminProvider)
          .softDelete(by: ref.read(actorProvider), uid: u.uid);
      messenger.showSnackBar(SnackBar(content: Text(t.okSaved)));
      nav.maybePop();
    } catch (e, st) {
      debugPrint('$e\n$st');
      if (mounted) _mapError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Removes the account document for good (the journal keeps its name).
  Future<void> _hardDelete() async {
    final u = widget.user!;
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final gone = await confirmHardDelete(
        context,
        AppLocalizations.of(context).hdUser(u.displayName),
        (service, by) => service.user(by: by, uid: u.uid),
      );
      if (gone) nav.maybePop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = context.colors;
    final u = widget.user;
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? t.tUedit : t.tUnew)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: [
          TextField(
            key: const Key('uf-name'),
            controller: _name,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: '${t.fName} *',
              errorText: _nameErr,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('uf-username'),
            controller: _username,
            readOnly: _editing,
            enabled: !_editing,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            keyboardType: TextInputType.visiblePassword,
            inputFormatters: [
              FilteringTextInputFormatter.deny(RegExp(r'\s')),
              TextInputFormatter.withFunction(
                (o, n) => n.copyWith(text: n.text.toLowerCase()),
              ),
            ],
            decoration: InputDecoration(
              labelText: '${t.fUser} *',
              errorText: _userErr,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('uf-phone'),
            controller: _phone,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.phone,
            inputFormatters: const [LatinDigitsFormatter()],
            decoration: InputDecoration(labelText: t.fPhone),
          ),
          const SizedBox(height: 12),
          Text(t.fRole, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 6),
          SegmentedButton<UserRole>(
            key: const Key('uf-role'),
            segments: [
              ButtonSegment(value: UserRole.agent, label: Text(t.rAgent)),
              ButtonSegment(value: UserRole.admin, label: Text(t.rAdmin)),
            ],
            selected: {_role},
            // An admin cannot demote their own account.
            onSelectionChanged: _isSelf
                ? null
                : (s) => setState(() => _role = s.first),
          ),
          if (_isSelf)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 6),
              child: Text(
                t.ufSelfNote,
                key: const Key('uf-self-note'),
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
            ),
          if (!_editing) ...[
            const SizedBox(height: 12),
            TextField(
              key: const Key('uf-password'),
              controller: _password,
              obscureText: !_showPw,
              textDirection: TextDirection.ltr,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: '${t.fPw} *',
                errorText: _pwErr,
                suffixIcon: IconButton(
                  key: const Key('uf-pw-toggle'),
                  icon: Icon(
                    _showPw
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: () => setState(() => _showPw = !_showPw),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 6),
              child: Text(
                t.ufHandoverNote,
                key: const Key('uf-handover-note'),
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
            ),
          ],
          if (_formErr != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 12),
              child: Text(
                _formErr!,
                key: const Key('uf-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (u != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    key: const Key('uf-active'),
                    title: Text(u.active ? t.uDisable : t.uEnable),
                    subtitle: Text(u.active ? t.active : t.disabled),
                    value: u.active,
                    onChanged: _isSelf || _busy ? null : _toggleActive,
                  ),
                  ListTile(
                    key: const Key('uf-delete'),
                    enabled: !_isSelf && !_busy,
                    leading: Icon(
                      Icons.delete_outline,
                      color: _isSelf
                          ? c.muted
                          : Theme.of(context).colorScheme.error,
                    ),
                    title: Text(
                      t.uDelete,
                      style: TextStyle(
                        color: _isSelf
                            ? c.muted
                            : Theme.of(context).colorScheme.error,
                      ),
                    ),
                    onTap: _isSelf || _busy ? null : _confirmDelete,
                  ),
                  ListTile(
                    key: const Key('uf-hard-delete'),
                    enabled: !_isSelf && !_busy,
                    leading: Icon(
                      Icons.delete_forever_outlined,
                      color: _isSelf ? c.muted : Theme.of(context).colorScheme.error,
                    ),
                    title: Text(
                      t.hdDelete,
                      style: TextStyle(
                        color: _isSelf ? c.muted : Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: _isSelf || _busy ? null : _hardDelete,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 8),
              child: Text(
                t.ufNoResetNote,
                key: const Key('uf-no-reset-note'),
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 12),
          child: SizedBox(
            height: 52,
            child: BottomAction(
              key: const Key('uf-save'),
              label: t.save,
              icon: Icons.check,
              busy: _busy,
              onPressed: _save,
            ),
          ),
        ),
      ),
    );
  }
}
