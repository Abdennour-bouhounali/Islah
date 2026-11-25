import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/features/users/user_form_page.dart';
import 'package:islah/features/users/users_page.dart';
import 'package:islah/l10n/app_localizations.dart';

class _FakeAdmin implements UserAdmin {
  final calls = <String>[];
  Object? failWith;
  Map<String, Object?> lastCreate = {};

  @override
  Future<AppUser> create({
    required Actor by,
    required String displayName,
    required String username,
    required String phone,
    required UserRole role,
    required String password,
  }) async {
    if (failWith != null) throw failWith!;
    calls.add('create');
    lastCreate = {
      'by': by.uid,
      'name': displayName,
      'username': username,
      'phone': phone,
      'role': role,
      'pw': password,
    };
    return AppUser(
      uid: 'new',
      displayName: displayName,
      username: username,
      phone: phone,
      role: role,
    );
  }

  @override
  Future<void> update({
    required Actor by,
    required String uid,
    String? displayName,
    String? phone,
    UserRole? role,
  }) async => calls.add('update:$uid:$displayName:$role');

  @override
  Future<void> setActive({
    required Actor by,
    required String uid,
    required bool active,
  }) async => calls.add('setActive:$uid:$active');

  @override
  Future<void> softDelete({required Actor by, required String uid}) async =>
      calls.add('softDelete:$uid');
}

const _admin = AppUser(
  uid: 'a1',
  displayName: 'Admin One',
  username: 'admin',
  phone: '',
  role: UserRole.admin,
);
const _agent = AppUser(
  uid: 'g1',
  displayName: 'Agent One',
  username: 'agent1',
  phone: '',
  role: UserRole.agent,
);

Future<(FakeFirebaseFirestore, _FakeAdmin)> _pump(
  WidgetTester tester,
  Widget page, {
  AppUser? me = _admin,
  String lang = 'fr',
}) async {
  final db = FakeFirebaseFirestore();
  for (final u in [_admin, _agent]) {
    await db.collection('users').doc(u.uid).set(u.toMap());
  }
  final admin = _FakeAdmin();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () =>
                  Navigator.of(c)
                      .push(MaterialPageRoute<void>(builder: (_) => page)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/users/new',
        builder: (_, _) => const Scaffold(body: Text('NEW-ROUTE')),
      ),
      GoRoute(
        path: '/users/:uid',
        builder: (_, s) =>
            Scaffold(body: Text('EDIT-${s.pathParameters['uid']}')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        currentUserProvider.overrideWithValue(me),
        userAdminProvider.overrideWithValue(admin),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        locale: Locale(lang),
        supportedLocales: const [Locale('ar'), Locale('fr')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return (db, admin);
}

void main() {
  testWidgets('agent sees "not allowed" on list and form', (tester) async {
    await _pump(tester, const UsersPage(), me: _agent);
    expect(find.byKey(const Key('users-not-allowed')), findsOneWidget);
    expect(find.text('Admin One'), findsNothing);
  });

  testWidgets('agent sees "not allowed" on the form', (tester) async {
    await _pump(tester, const UserFormPage(), me: _agent);
    expect(find.byKey(const Key('users-not-allowed')), findsOneWidget);
    expect(find.byKey(const Key('uf-save')), findsNothing);
  });

  testWidgets('list shows accounts, add and tap navigate', (tester) async {
    await _pump(tester, const UsersPage());
    expect(find.text('Agent One'), findsOneWidget);
    expect(find.text('@agent1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('user-g1')));
    await tester.pumpAndSettle();
    expect(find.text('EDIT-g1'), findsOneWidget);
  });

  testWidgets('add button goes to the create route', (tester) async {
    await _pump(tester, const UsersPage());
    await tester.tap(find.byKey(const Key('user-add')));
    await tester.pumpAndSettle();
    expect(find.text('NEW-ROUTE'), findsOneWidget);
  });

  testWidgets('create validates username and password', (tester) async {
    final (_, admin) = await _pump(tester, const UserFormPage());
    await tester.enterText(find.byKey(const Key('uf-name')), 'Karim');
    await tester.enterText(find.byKey(const Key('uf-username')), 'ab');
    await tester.enterText(find.byKey(const Key('uf-password')), '123');
    await tester.tap(find.byKey(const Key('uf-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('3 à 20'), findsOneWidget);
    expect(find.text('10 caractères minimum'), findsOneWidget);
    expect(admin.calls, isEmpty);
  });

  testWidgets('a 9-character password is refused, 10 is accepted', (tester) async {
    final (_, admin) = await _pump(tester, const UserFormPage());
    await tester.enterText(find.byKey(const Key('uf-name')), 'Karim');
    await tester.enterText(find.byKey(const Key('uf-username')), 'karim');
    await tester.enterText(find.byKey(const Key('uf-password')), '123456789');
    await tester.tap(find.byKey(const Key('uf-save')));
    await tester.pumpAndSettle();
    expect(find.text('10 caractères minimum'), findsOneWidget);
    expect(admin.calls, isEmpty);
    await tester.enterText(find.byKey(const Key('uf-password')), '1234567890');
    await tester.tap(find.byKey(const Key('uf-save')));
    await tester.pumpAndSettle();
    expect(admin.calls, ['create']);
  });

  testWidgets('Arabic-Indic digits typed in the phone field become 0-9', (tester) async {
    await _pump(tester, const UserFormPage());
    await tester.enterText(find.byKey(const Key('uf-phone')), '٠٥٥٥٠٠٠٠٠٠');
    await tester.pump();
    expect(tester.widget<TextField>(find.byKey(const Key('uf-phone'))).controller!.text, '0555000000');
  });

  testWidgets('create calls the service and returns with a snackbar', (
    tester,
  ) async {
    final (_, admin) = await _pump(tester, const UserFormPage());
    await tester.enterText(find.byKey(const Key('uf-name')), 'Karim B');
    await tester.enterText(find.byKey(const Key('uf-username')), 'Karim.B');
    await tester.enterText(find.byKey(const Key('uf-phone')), '0555000000');
    await tester.enterText(find.byKey(const Key('uf-password')), 'secret12345');
    await tester.tap(find.text('Admin'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('uf-save')));
    await tester.pumpAndSettle();
    expect(admin.calls, ['create']);
    expect(admin.lastCreate, {
      'by': 'a1',
      'name': 'Karim B',
      'username': 'karim.b',
      'phone': '0555000000',
      'role': UserRole.admin,
      'pw': 'secret12345',
    });
    expect(
      find.byKey(const Key('uf-save')),
      findsNothing,
      reason: 'form closed',
    );
    expect(find.text('Enregistré'), findsOneWidget);
  });

  testWidgets('usernameTaken maps to a field error', (tester) async {
    final (_, admin) = await _pump(tester, const UserFormPage());
    admin.failWith = const WorkflowError(
      WorkflowErrorCode.invalidInput,
      'usernameTaken',
    );
    await tester.enterText(find.byKey(const Key('uf-name')), 'Karim');
    await tester.enterText(find.byKey(const Key('uf-username')), 'agent1');
    await tester.enterText(find.byKey(const Key('uf-password')), 'secret12345');
    await tester.tap(find.byKey(const Key('uf-save')));
    await tester.pumpAndSettle();
    expect(find.text('Identifiant déjà utilisé'), findsOneWidget);
    expect(find.byKey(const Key('uf-save')), findsOneWidget);
  });

  testWidgets('password show/hide', (tester) async {
    await _pump(tester, const UserFormPage());
    EditableText field() => tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('uf-password')),
        matching: find.byType(EditableText),
      ),
    );
    expect(field().obscureText, isTrue);
    await tester.tap(find.byKey(const Key('uf-pw-toggle')));
    await tester.pump();
    expect(field().obscureText, isFalse);
  });

  testWidgets('self cannot be disabled, deleted or demoted', (tester) async {
    await _pump(tester, const UserFormPage(uid: 'a1'));
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('uf-active')))
          .onChanged,
      isNull,
    );
    expect(
      tester.widget<ListTile>(find.byKey(const Key('uf-delete'))).enabled,
      isFalse,
    );
    expect(
      tester
          .widget<SegmentedButton<UserRole>>(find.byKey(const Key('uf-role')))
          .onSelectionChanged,
      isNull,
    );
    expect(find.byKey(const Key('uf-self-note')), findsOneWidget);
    expect(
      find.byKey(const Key('uf-no-reset-note'), skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('disable another account calls setActive', (tester) async {
    final (_, admin) = await _pump(tester, const UserFormPage(uid: 'g1'));
    expect(find.byKey(const Key('uf-username')), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byKey(const Key('uf-username'))).enabled,
      isFalse,
    );
    await tester.tap(find.byKey(const Key('uf-active')));
    await tester.pumpAndSettle();
    expect(admin.calls, ['setActive:g1:false']);
  });

  testWidgets('delete asks for confirmation first', (tester) async {
    final (_, admin) = await _pump(tester, const UserFormPage(uid: 'g1'));
    await tester.ensureVisible(find.byKey(const Key('uf-delete')));
    await tester.tap(find.byKey(const Key('uf-delete')));
    await tester.pumpAndSettle();
    expect(admin.calls, isEmpty);
    expect(find.byKey(const Key('user-delete-confirm')), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(admin.calls, isEmpty);

    await tester.tap(find.byKey(const Key('uf-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('user-delete-confirm')));
    await tester.pumpAndSettle();
    expect(admin.calls, ['softDelete:g1']);
  });

  testWidgets('edit saves name and role', (tester) async {
    final (_, admin) = await _pump(tester, const UserFormPage(uid: 'g1'));
    await tester.enterText(find.byKey(const Key('uf-name')), 'Agent Two');
    await tester.tap(find.byKey(const Key('uf-save')));
    await tester.pumpAndSettle();
    expect(admin.calls, ['update:g1:Agent Two:UserRole.agent']);
  });

  testWidgets('Arabic renders RTL', (tester) async {
    await _pump(tester, const UsersPage(), lang: 'ar');
    expect(
      Directionality.of(tester.element(find.byKey(const Key('user-add')))),
      TextDirection.rtl,
    );
    expect(find.textContaining('مدير'), findsOneWidget);
    expect(find.textContaining('أنت', findRichText: true), findsOneWidget);
  });
}
