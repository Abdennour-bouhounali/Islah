import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/features/auth/session_controller.dart';

typedef _Snap = DocumentSnapshot<Map<String, dynamic>>;

Map<String, dynamic> _user({bool active = true}) => {
      'displayName': 'Karim B',
      'username': 'karim',
      'phone': '0555000000',
      'role': 'agent',
      'active': active,
      'deleted': false,
      'lang': 'ar',
    };

void main() {
  late FakeFirebaseFirestore db;
  late MockFirebaseAuth auth;
  late StreamController<_Snap> doc;
  late StreamSubscription<Session> sub;
  late List<Session> seen;

  Future<void> settle() => pumpEventQueue();

  setUp(() {
    db = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'u1'));
    // sync: an error is delivered at once, before the auth event of a sign out.
    doc = StreamController<_Snap>(sync: true);
    seen = [];
    sub = sessionStream(auth, (uid) => doc.stream).listen(seen.add);
  });

  tearDown(() => sub.cancel());

  Future<_Snap> snapOf(Map<String, dynamic> data) async {
    await db.collection('users').doc('u1').set(data);
    return db.collection('users').doc('u1').get();
  }

  test('a readable active account signs in', () async {
    doc.add(await snapOf(_user()));
    await settle();
    expect(seen.last.isSignedIn, isTrue);
    expect(seen.last.user!.displayName, 'Karim B');
  });

  test('a listener error does not leave the session loading: signed out with loadFailed', () async {
    doc.addError(FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'));
    await settle();
    expect(seen, isNotEmpty);
    expect(seen.last.isSignedIn, isFalse);
    expect(seen.last.loadFailed, isTrue);
    expect(seen.last.accountDisabled, isFalse);
    // The Auth session is closed, so the next sign-in starts a fresh listener,
    // and the signed-out session after it keeps the loadFailed flag.
    expect(auth.currentUser, isNull);
    expect(seen.last.loadFailed, isTrue);
  });

  test('an error after the user signed out is ignored (rules deny the read)', () async {
    doc.add(await snapOf(_user()));
    await settle();
    final signingOut = auth.signOut();
    expect(auth.currentUser, isNull);
    if (doc.hasListener) doc.addError(FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'));
    await signingOut;
    await settle();
    expect(seen.last.isSignedIn, isFalse);
    expect(seen.last.loadFailed, isFalse);
    expect(seen.last.accountDisabled, isFalse);
  });

  test('a disabled account is signed out with accountDisabled', () async {
    doc.add(await snapOf(_user(active: false)));
    await settle();
    expect(seen.last.isSignedIn, isFalse);
    expect(seen.last.accountDisabled, isTrue);
    expect(seen.last.loadFailed, isFalse);
    expect(auth.currentUser, isNull);
  });
}
