import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/app/router.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/features/auth/session_controller.dart';

AsyncValue<Session> _in(UserRole role) => AsyncData(
  Session.signedIn(
    AppUser(
      uid: 'u1',
      displayName: 'Karim B',
      username: 'karim',
      phone: '0555000000',
      role: role,
    ),
  ),
);

void main() {
  group('appRedirect', () {
    test('loading goes to splash', () {
      expect(appRedirect(const AsyncLoading(), Routes.home), Routes.splash);
      expect(appRedirect(const AsyncLoading(), Routes.splash), isNull);
    });

    test('signed out goes to login from anywhere', () {
      const out = AsyncData(Session.signedOut());
      expect(appRedirect(out, Routes.home), Routes.login);
      expect(appRedirect(out, Routes.users), Routes.login);
      expect(appRedirect(out, Routes.login), isNull);
    });

    test('signed in leaves login and splash', () {
      expect(appRedirect(_in(UserRole.agent), Routes.login), Routes.home);
      expect(appRedirect(_in(UserRole.agent), Routes.splash), Routes.home);
      expect(appRedirect(_in(UserRole.agent), Routes.tickets), isNull);
    });

    test('agent is kept out of /users routes', () {
      final agent = _in(UserRole.agent);
      expect(appRedirect(agent, Routes.users), Routes.more);
      expect(appRedirect(agent, Routes.userNew), Routes.more);
      expect(appRedirect(agent, Routes.user('abc')), Routes.more);
      expect(appRedirect(agent, Routes.customers), isNull);
    });

    test('admin may open /users routes', () {
      final admin = _in(UserRole.admin);
      expect(appRedirect(admin, Routes.users), isNull);
      expect(appRedirect(admin, Routes.userNew), isNull);
      expect(appRedirect(admin, Routes.user('abc')), isNull);
    });
  });

  group('sessionProvider', () {
    Future<Session> sessionFor(Map<String, dynamic>? userDoc) async {
      final db = FakeFirebaseFirestore();
      if (userDoc != null) await db.collection('users').doc('u1').set(userDoc);
      final auth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'u1'),
      );
      final c = ProviderContainer(
        overrides: [
          firebaseAuthProvider.overrideWithValue(auth),
          firestoreProvider.overrideWithValue(db),
        ],
      );
      addTearDown(c.dispose);
      c.listen(sessionProvider, (_, _) {});
      for (var i = 0; i < 50 && !c.read(sessionProvider).hasValue; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      return c.read(sessionProvider).requireValue;
    }

    const base = {
      'displayName': 'K',
      'username': 'karim',
      'role': 'agent',
      'active': true,
      'deleted': false,
    };

    test('active user is signed in', () async {
      final s = await sessionFor(base);
      expect(s.user?.uid, 'u1');
    });

    test(
      'missing document, inactive or deleted user are signed out as disabled',
      () async {
        for (final doc in [
          null,
          {...base, 'active': false},
          {...base, 'deleted': true},
        ]) {
          final s = await sessionFor(doc);
          expect(s.user, isNull);
          expect(s.accountDisabled, isTrue);
        }
      },
    );
  });
}
