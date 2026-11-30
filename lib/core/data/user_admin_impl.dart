/// Admin account management on the free Firebase plan (no Cloud Functions).
///
/// Creating an Auth account with the client SDK signs the new user in and
/// would replace the admin's session. The account is therefore created on a
/// throw-away secondary [FirebaseApp]; the admin's primary session is never
/// touched. The `users/{uid}` document and its log line are then written with
/// the admin's primary Firestore instance, in one batch.
///
/// Password reset by an admin is NOT possible on the free plan: changing
/// another user's password needs the Admin SDK (Cloud Functions). Instead the
/// admin disables the account and creates a new one, or the user changes their
/// own password while signed in (`User.updatePassword`).
///
/// Error reasons (`WorkflowError(invalidInput, reason)`):
/// `notAdmin`, `displayName`, `username`, `usernameTaken`, `password`,
/// `self` (disable / delete / demote oneself), `deleted` (account already
/// soft-deleted). Unknown uid -> `WorkflowError(notFound)`.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/people.dart';
import '../models/soficlef_docs.dart';
import 'account_service.dart' show loginsCol;
import 'contracts.dart';
import 'emulator_config.dart';

/// A [FirebaseAuth] that is not the admin's session, plus how to dispose it.
class SecondaryAuth {
  const SecondaryAuth({required this.auth, required this.dispose});
  final FirebaseAuth auth;
  final Future<void> Function() dispose;
}

typedef SecondaryAuthFactory = Future<SecondaryAuth> Function();

/// Default factory: a fresh secondary app with the primary app's options.
///
/// With `USE_EMULATOR` the primary app is initialised with the demo options
/// (lib/main.dart), so `Firebase.app().options` is already `demo-islah`; the
/// secondary Auth must also be pointed at the Auth emulator, otherwise
/// creating an account would call the real Auth backend.
Future<SecondaryAuth> openSecondaryAuth() async {
  final app = await Firebase.initializeApp(
    name: 'userAdmin-${DateTime.now().microsecondsSinceEpoch}',
    options: Firebase.app().options,
  );
  final auth = FirebaseAuth.instanceFor(app: app);
  if (useEmulator) {
    try {
      await auth.useAuthEmulator(emulatorHost(), authEmulatorPort);
    } catch (_) {
      await app.delete();
      rethrow;
    }
  }
  return SecondaryAuth(auth: auth, dispose: app.delete);
}

/// Shortest password accepted for a new account (the form enforces the same).
const int minPasswordLength = 10;

final _usernameRe = RegExp(r'^[a-z0-9._-]{3,20}$');

class FirestoreUserAdmin implements UserAdmin {
  FirestoreUserAdmin(this._db, {SecondaryAuthFactory? secondaryAuth})
      : _openSecondary = secondaryAuth ?? openSecondaryAuth;

  final FirebaseFirestore _db;
  final SecondaryAuthFactory _openSecondary;

  CollectionReference<Map<String, dynamic>> get _users => _db.collection(Col.users);

  static WorkflowError _invalid(String reason) => WorkflowError(WorkflowErrorCode.invalidInput, reason);

  static void _requireAdmin(Actor by) {
    if (by.role != UserRole.admin) throw _invalid('notAdmin');
  }

  @override
  Future<AppUser> create({
    required Actor by,
    required String displayName,
    required String username,
    required String phone,
    required UserRole role,
    required String password,
  }) async {
    _requireAdmin(by);
    final name = displayName.trim();
    final login = username.trim().toLowerCase();
    if (name.isEmpty) throw _invalid('displayName');
    if (!_usernameRe.hasMatch(login)) throw _invalid('username');
    if (password.length < minPasswordLength) throw _invalid('password');

    final taken = await _users.where('username', isEqualTo: login).limit(1).get();
    if (taken.docs.isNotEmpty) throw _invalid('usernameTaken');
    // A username another account used before renaming itself stays reserved.
    if ((await _db.collection(loginsCol).doc(login).get()).exists) throw _invalid('usernameTaken');

    final secondary = await _openSecondary();
    try {
      final UserCredential cred;
      try {
        cred = await secondary.auth.createUserWithEmailAndPassword(
          email: usernameToEmail(login),
          password: password,
        );
      } on FirebaseAuthException catch (e) {
        switch (e.code) {
          case 'email-already-in-use':
            throw _invalid('usernameTaken');
          case 'weak-password':
            throw _invalid('password');
          case 'invalid-email':
            throw _invalid('username');
        }
        rethrow;
      }
      final newUser = cred.user!;
      final user = AppUser(
        uid: newUser.uid,
        displayName: name,
        username: login,
        phone: phone.trim(),
        role: role,
        createdBy: by.uid,
      );

      final batch = _db.batch();
      batch.set(_users.doc(user.uid), {
        ...user.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(_db.collection(loginsCol).doc(login), {
        'uid': user.uid,
        'email': usernameToEmail(login),
        'active': true,
      });
      batch.set(_db.collection(Col.logs).doc(), _log(
        by: by,
        action: LogAction.userCreate,
        user: user,
        data: {'username': login, 'role': role.name, 'displayName': name},
      ));
      try {
        await batch.commit();
      } catch (_) {
        // Do not leave an Auth account without its users doc.
        try {
          await newUser.delete();
        } catch (_) {}
        rethrow;
      }
      await secondary.auth.signOut();
      return user;
    } finally {
      await secondary.dispose();
    }
  }

  @override
  Future<void> update({
    required Actor by,
    required String uid,
    String? displayName,
    String? phone,
    UserRole? role,
  }) async {
    _requireAdmin(by);
    final current = await _load(uid);
    if (uid == by.uid && role != null && role != UserRole.admin) throw _invalid('self');

    final patch = <String, dynamic>{};
    final changes = <String, dynamic>{};
    void put(String key, Object? before, Object? after) {
      if (after == null || after == before) return;
      patch[key] = after;
      changes[key] = [before, after];
    }

    final name = displayName?.trim();
    if (name != null && name.isEmpty) throw _invalid('displayName');
    put('displayName', current.displayName, name);
    put('phone', current.phone, phone?.trim());
    put('role', current.role.name, role?.name);
    if (patch.isEmpty) return;

    await _write(current, patch, _log(by: by, action: LogAction.userUpdate, user: current, changes: changes));
  }

  @override
  Future<void> setActive({required Actor by, required String uid, required bool active}) async {
    _requireAdmin(by);
    final current = await _load(uid);
    if (uid == by.uid && !active) throw _invalid('self');
    if (current.deleted && active) throw _invalid('deleted');
    if (current.active == active) return;

    await _write(
      current,
      {'active': active},
      _log(
        by: by,
        action: active ? LogAction.userEnable : LogAction.userDisable,
        user: current,
        changes: {
          'active': [current.active, active],
        },
      ),
    );
  }

  @override
  Future<void> softDelete({required Actor by, required String uid}) async {
    _requireAdmin(by);
    final current = await _load(uid);
    if (uid == by.uid) throw _invalid('self');
    if (current.deleted) return;

    await _write(
      current,
      {'deleted': true, 'active': false},
      _log(
        by: by,
        action: LogAction.userDelete,
        user: current,
        changes: {
          'deleted': [false, true],
          'active': [current.active, false],
        },
      ),
    );
  }

  Future<AppUser> _load(String uid) async {
    final snap = await _users.doc(uid).get();
    final data = snap.data();
    if (!snap.exists || data == null) throw const WorkflowError(WorkflowErrorCode.notFound);
    return AppUser.fromMap(uid, data);
  }

  Future<void> _write(AppUser user, Map<String, dynamic> patch, Map<String, dynamic> log) {
    final batch = _db.batch();
    batch.update(_users.doc(user.uid), patch);
    batch.set(_db.collection(Col.logs).doc(), log);
    return batch.commit();
  }

  static Map<String, dynamic> _log({
    required Actor by,
    required String action,
    required AppUser user,
    Map<String, dynamic> data = const {},
    Map<String, dynamic> changes = const {},
  }) =>
      {
        'at': FieldValue.serverTimestamp(),
        'by': by.toMap(),
        'action': action,
        'entity': {'type': 'user', 'id': user.uid, 'label': user.username},
        'ticketIds': const <String>[],
        'data': data,
        'changes': changes,
      };
}
