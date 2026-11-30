/// Self-service account changes: every user (agents and admins) can change
/// their own username and password.
///
/// Free plan, client SDK only. The Auth email of an account is fixed at
/// creation (`<first username>@islah.local`): changing it needs a verified
/// inbox (`verifyBeforeUpdateEmail`), which `@islah.local` cannot have. The
/// username is therefore decoupled from the Auth email through
/// `logins/{username}` = `{uid, email, active}`:
///
///  * the login page reads `logins/{typed}` before signing in; a missing doc
///    means the username was never changed and the email is
///    [usernameToEmail]; `active: false` marks a retired username, which can
///    no longer sign in (and stays reserved);
///  * a rename writes, in one batch: `logins/{new}` (active), `logins/{old}`
///    (retired), `users/{uid}.username` and a `user.update` log line.
///
/// Error reasons (`WorkflowError(invalidInput, reason)`): `currentPassword`
/// (wrong current password), `password` (new one too short), `username`
/// (invalid format), `usernameTaken`, `same` (nothing changes), `network`.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/people.dart';
import '../models/soficlef_docs.dart';
import 'contracts.dart';
import 'user_admin_impl.dart' show minPasswordLength;

/// Collection of the username -> Auth email lookup.
const String loginsCol = 'logins';

final RegExp usernamePattern = RegExp(r'^[a-z0-9._-]{3,20}$');

/// The Auth email to sign in with for [username], read from `logins`.
/// Returns null when the username is retired (it must not sign in).
/// Falls back to [usernameToEmail] when there is no lookup doc or it cannot
/// be read.
Future<String?> loginEmailFor(FirebaseFirestore db, String username) async {
  final login = username.trim().toLowerCase();
  final fallback = usernameToEmail(login);
  if (!usernamePattern.hasMatch(login)) return fallback;
  try {
    final data = (await db.collection(loginsCol).doc(login).get()).data();
    if (data == null) return fallback;
    if (data['active'] != true) return null;
    final email = data['email'];
    return email is String && email.isNotEmpty ? email : fallback;
  } catch (_) {
    return fallback;
  }
}

/// Makes sure `logins/{user.username}` exists for an account created before
/// the lookup existed. Best effort: a failure changes nothing.
Future<void> ensureLoginDoc(FirebaseFirestore db, AppUser user, String? email) async {
  if (email == null || !usernamePattern.hasMatch(user.username)) return;
  try {
    final ref = db.collection(loginsCol).doc(user.username);
    if ((await ref.get()).exists) return;
    await ref.set({'uid': user.uid, 'email': email, 'active': true});
  } catch (_) {}
}

class AccountService {
  AccountService(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  static WorkflowError _invalid(String reason) => WorkflowError(WorkflowErrorCode.invalidInput, reason);

  /// Checks [password] against the signed-in account (Firebase requires a
  /// recent sign-in before a sensitive change). Returns the Auth user.
  Future<User> _reauth(String password) async {
    final fb = _auth.currentUser;
    final email = fb?.email;
    if (fb == null || email == null) throw const WorkflowError(WorkflowErrorCode.notFound);
    try {
      await fb.reauthenticateWithCredential(EmailAuthProvider.credential(email: email, password: password));
    } on FirebaseAuthException catch (e) {
      throw _invalid(_authReason(e));
    }
    return fb;
  }

  static String _authReason(FirebaseAuthException e) => switch (e.code) {
        'wrong-password' ||
        'invalid-credential' ||
        'invalid-login-credentials' ||
        'user-mismatch' ||
        'too-many-requests' =>
          'currentPassword',
        'weak-password' => 'password',
        'network-request-failed' => 'network',
        _ => e.code,
      };

  Future<void> changePassword({
    required AppUser me,
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < minPasswordLength) throw _invalid('password');
    if (newPassword == currentPassword) throw _invalid('same');
    final fb = await _reauth(currentPassword);
    try {
      await fb.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw _invalid(_authReason(e));
    }
    try {
      await _db.collection(Col.logs).add(_log(me, data: {'password': 'changed'}));
    } catch (_) {
      // The password is changed; a missing log line must not report a failure.
    }
  }

  Future<void> changeUsername({
    required AppUser me,
    required String currentPassword,
    required String newUsername,
  }) async {
    final next = newUsername.trim().toLowerCase();
    final old = me.username;
    if (!usernamePattern.hasMatch(next)) throw _invalid('username');
    if (next == old) throw _invalid('same');
    final fb = await _reauth(currentPassword);
    final email = fb.email!;

    final logins = _db.collection(loginsCol);
    final nextData = (await logins.doc(next).get()).data();
    if (nextData != null && nextData['uid'] != me.uid) throw _invalid('usernameTaken');
    // Accounts that never changed their username have no lookup doc.
    final taken = await _db.collection(Col.users).where('username', isEqualTo: next).limit(1).get();
    if (taken.docs.any((d) => d.id != me.uid)) throw _invalid('usernameTaken');
    final oldExists = (await logins.doc(old).get()).exists;

    final batch = _db.batch();
    if (nextData == null) {
      batch.set(logins.doc(next), {'uid': me.uid, 'email': email, 'active': true});
    } else {
      batch.update(logins.doc(next), {'active': true});
    }
    if (oldExists) {
      batch.update(logins.doc(old), {'active': false});
    } else {
      batch.set(logins.doc(old), {'uid': me.uid, 'email': email, 'active': false});
    }
    batch.update(_db.collection(Col.users).doc(me.uid), {'username': next});
    batch.set(
      _db.collection(Col.logs).doc(),
      _log(me, label: old, changes: {
        'username': [old, next],
      }),
    );
    await batch.commit();
  }

  static Map<String, dynamic> _log(
    AppUser me, {
    String? label,
    Map<String, dynamic> data = const {},
    Map<String, dynamic> changes = const {},
  }) =>
      {
        'at': FieldValue.serverTimestamp(),
        'by': Actor.of(me).toMap(),
        'action': LogAction.userUpdate,
        'entity': {'type': 'user', 'id': me.uid, 'label': label ?? me.username},
        'ticketIds': const <String>[],
        'data': data,
        'changes': changes,
      };
}
