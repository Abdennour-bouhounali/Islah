import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/features/auth/login_page.dart';
import 'package:islah/features/auth/session_controller.dart';
import 'package:islah/l10n/app_localizations.dart';

class _RejectingAuth extends MockFirebaseAuth {
  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) => Future.error(FirebaseAuthException(code: 'invalid-credential'));
}

class _Harness extends ConsumerWidget {
  const _Harness();
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    locale: ref.watch(localeProvider),
    supportedLocales: const [Locale('ar'), Locale('fr')],
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: const LoginPage(),
  );
}

Future<FakeFirebaseFirestore> _pump(
  WidgetTester tester, {
  MockFirebaseAuth? auth,
}) async {
  final db = FakeFirebaseFirestore();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firebaseAuthProvider.overrideWithValue(auth ?? MockFirebaseAuth()),
        firestoreProvider.overrideWithValue(db),
      ],
      child: const _Harness(),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

TextDirection _dir(WidgetTester tester) =>
    Directionality.of(tester.element(find.byType(LoginPage)));

void main() {
  testWidgets('starts in Arabic, RTL', (tester) async {
    await _pump(tester);
    expect(_dir(tester), TextDirection.rtl);
  });

  testWidgets('empty fields show the required-fields error', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-error')), findsOneWidget);
  });

  testWidgets('the eye button shows and hides the password', (tester) async {
    await _pump(tester);
    bool hidden() => tester
        .widget<TextField>(find.byKey(const Key('login-password')))
        .obscureText;
    expect(hidden(), isTrue);
    await tester.tap(find.byKey(const Key('login-pw-toggle')));
    await tester.pump();
    expect(hidden(), isFalse);
    await tester.tap(find.byKey(const Key('login-pw-toggle')));
    await tester.pump();
    expect(hidden(), isTrue);
  });

  testWidgets('wrong credentials show an error line', (tester) async {
    final auth = _RejectingAuth();
    await _pump(tester, auth: auth);
    await tester.enterText(find.byKey(const Key('login-username')), 'karim');
    await tester.enterText(find.byKey(const Key('login-password')), 'bad');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-error')), findsOneWidget);
  });

  testWidgets('language switch flips direction and texts', (tester) async {
    await _pump(tester);
    expect(find.text('Se connecter'), findsNothing);
    await tester.tap(find.byKey(const Key('lang-fr')));
    await tester.pumpAndSettle();
    expect(_dir(tester), TextDirection.ltr);
    expect(find.text('Se connecter'), findsOneWidget);
    await tester.tap(find.byKey(const Key('lang-ar')));
    await tester.pumpAndSettle();
    expect(_dir(tester), TextDirection.rtl);
  });

  testWidgets('successful sign-in writes an auth.login log line', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    await db.collection('users').doc('u1').set({
      'displayName': 'Karim B',
      'username': 'karim',
      'role': 'agent',
      'active': true,
      'deleted': false,
    });
    final auth = MockFirebaseAuth(mockUser: MockUser(uid: 'u1'));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(auth),
          firestoreProvider.overrideWithValue(db),
        ],
        child: const _Harness(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('login-username')), 'karim');
    await tester.enterText(find.byKey(const Key('login-password')), 'secret');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    final logs = await db.collection('logs').get();
    expect(logs.docs, hasLength(1));
    expect(logs.docs.first.data()['action'], 'auth.login');
  });
}
