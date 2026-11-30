import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/account_service.dart';
import '../../core/data/providers.dart';
import '../../core/models/people.dart';

/// Result of the auth stream combined with the `users/{uid}` document.
class Session {
  const Session.signedOut({this.accountDisabled = false, this.loadFailed = false}) : user = null;
  const Session.signedIn(AppUser this.user)
      : accountDisabled = false,
        loadFailed = false;

  final AppUser? user;

  /// True when the last sign-in was refused because the account is missing,
  /// inactive or deleted. The login page shows the "account disabled" message.
  final bool accountDisabled;

  /// True when the `users/{uid}` document could not be read (the listener
  /// failed — rules denial, network — or the phone is offline and the
  /// document is not in the cache). The session is signed out instead of
  /// staying "loading" forever, so the router shows the login page; it should
  /// show a network / try-again message.
  final bool loadFailed;

  bool get isSignedIn => user != null;
}

enum AuthFailure { wrongCredentials, network, disabled, unknown }

bool _usable(AppUser u) => u.active && !u.deleted;

/// Loading / signed out / signed in.
final sessionProvider = StreamProvider<Session>((ref) {
  final db = ref.watch(firestoreProvider);
  return sessionStream(
    ref.watch(firebaseAuthProvider),
    (uid) => db.collection('users').doc(uid).snapshots(),
  );
});

/// The auth state combined with the `users/{uid}` document of the signed-in
/// user, read through [userDoc]. Exposed for tests.
///
///  * document missing, inactive or deleted: signed out with
///    `accountDisabled`, and the Auth session is closed;
///  * document listener fails while this user is still signed in (rules
///    denial, network): signed out with `loadFailed`, and the Auth session is
///    closed so that the next sign-in starts a fresh listener;
///  * document not found in the offline cache: signed out with `loadFailed`
///    but still listening, so the session opens as soon as the server answers.
Stream<Session> sessionStream(
  FirebaseAuth auth,
  Stream<DocumentSnapshot<Map<String, dynamic>>> Function(String uid) userDoc,
) {
  final out = StreamController<Session>();
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? docSub;
  var disabled = false;
  var failed = false;

  final authSub = auth.authStateChanges().listen((fbUser) {
    docSub?.cancel();
    docSub = null;
    if (fbUser == null) {
      out.add(Session.signedOut(accountDisabled: disabled, loadFailed: failed));
      return;
    }
    docSub = userDoc(fbUser.uid).listen((snap) {
      final data = snap.data();
      if (data == null && snap.metadata.isFromCache) {
        // Offline and never cached: unknown yet, not "disabled".
        out.add(const Session.signedOut(loadFailed: true));
        return;
      }
      final user = data == null ? null : AppUser.fromMap(snap.id, data);
      failed = false;
      if (user == null || !_usable(user)) {
        disabled = true;
        out.add(const Session.signedOut(accountDisabled: true));
        auth.signOut();
      } else {
        disabled = false;
        out.add(Session.signedIn(user));
      }
    }, onError: (Object e) {
      // After a sign out the rules deny the read before this listener is
      // cancelled: that error is expected and ignored.
      final current = auth.currentUser;
      if (current == null || current.uid != fbUser.uid) return;
      debugPrint('islah: users/${fbUser.uid} listener failed: $e');
      disabled = false;
      failed = true;
      out.add(const Session.signedOut(loadFailed: true));
      auth.signOut();
    });
  }, onError: (Object e, StackTrace s) => out.addError(e, s));

  out.onCancel = () async {
    await authSub.cancel();
    await docSub?.cancel();
  };
  return out.stream;
}

final sessionControllerProvider = Provider<SessionController>((ref) => SessionController(ref));

class SessionController {
  SessionController(this._ref);
  final Ref _ref;

  FirebaseAuth get _auth => _ref.read(firebaseAuthProvider);
  FirebaseFirestore get _db => _ref.read(firestoreProvider);

  /// Returns null on success, otherwise the reason the sign-in failed.
  Future<AuthFailure?> signIn(String username, String password) async {
    try {
      // The username may have been changed: logins/{username} gives the
      // account's fixed Auth email (account_service.dart).
      final email = await loginEmailFor(_db, username);
      if (email == null) return AuthFailure.wrongCredentials;
      final cred = await _auth.signInWithEmailAndPassword(email: email, password: password);
      final uid = cred.user!.uid;
      final snap = await _db.collection('users').doc(uid).get();
      final data = snap.data();
      final user = data == null ? null : AppUser.fromMap(uid, data);
      if (user == null || !_usable(user)) {
        await _auth.signOut();
        return AuthFailure.disabled;
      }
      await ensureLoginDoc(_db, user, cred.user!.email);
      try {
        await _db.collection('logs').add({
          'at': FieldValue.serverTimestamp(),
          'by': Actor.of(user).toMap(),
          'action': 'auth.login',
          'entity': {'type': 'user', 'id': uid, 'label': user.username},
          'ticketIds': <String>[],
          'data': <String, dynamic>{},
        });
      } catch (_) {
        // A missing log line must not block the login.
      }
      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'user-disabled':
          return AuthFailure.disabled;
        case 'network-request-failed':
          return AuthFailure.network;
        case 'invalid-credential':
        case 'invalid-email':
        case 'user-not-found':
        case 'wrong-password':
          return AuthFailure.wrongCredentials;
        default:
          return AuthFailure.unknown;
      }
    } on FirebaseException catch (e) {
      return e.code == 'unavailable' ? AuthFailure.network : AuthFailure.unknown;
    }
  }

  Future<void> signOut() => _auth.signOut();
}

/// Current UI language. Before login it is kept in memory; after login it
/// follows `users/{uid}.lang`, and changing it writes to the user document.
final localeProvider = NotifierProvider<LocaleController, Locale>(LocaleController.new);

class LocaleController extends Notifier<Locale> {
  String _preLogin = 'ar';

  @override
  Locale build() {
    final user = ref.watch(currentUserProvider);
    if (user != null) _preLogin = user.lang == 'fr' ? 'fr' : 'ar';
    return Locale(_preLogin);
  }

  Future<void> setLang(String lang) async {
    final code = lang == 'fr' ? 'fr' : 'ar';
    final user = ref.read(currentUserProvider);
    state = Locale(code);
    if (user == null) {
      _preLogin = code;
      return;
    }
    await ref.read(firestoreProvider).collection('users').doc(user.uid).update({'lang': code});
  }
}
