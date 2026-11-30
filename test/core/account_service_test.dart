import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/account_service.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/user_admin_impl.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';

Matcher invalid(String reason) => isA<WorkflowError>()
    .having((e) => e.code, 'code', WorkflowErrorCode.invalidInput)
    .having((e) => e.detail, 'detail', reason);

void main() {
  late FakeFirebaseFirestore db;
  late MockUser fbUser;
  late MockFirebaseAuth auth;
  late AccountService service;

  const me = AppUser(
    uid: 'agent1',
    displayName: 'Yacine',
    username: 'yacine',
    phone: '0550000000',
    role: UserRole.agent,
    createdBy: 'admin1',
  );

  Future<void> seedUser(String uid, String username) => db.collection(Col.users).doc(uid).set({
        'displayName': username,
        'username': username,
        'phone': '0550000000',
        'role': 'agent',
        'active': true,
        'deleted': false,
        'lang': 'ar',
        'createdBy': 'admin1',
      });

  /// The signed-in user now rejects the current password with [code].
  void useWrongPassword(String code) {
    fbUser = _RejectingUser(code);
    auth = MockFirebaseAuth(signedIn: true, mockUser: fbUser);
    service = AccountService(auth, db);
  }

  Future<Map<String, dynamic>?> login(String name) async => (await db.collection(loginsCol).doc(name).get()).data();

  setUp(() async {
    db = FakeFirebaseFirestore();
    fbUser = MockUser(uid: 'agent1', email: 'yacine@islah.local');
    auth = MockFirebaseAuth(signedIn: true, mockUser: fbUser);
    service = AccountService(auth, db);
    await seedUser('agent1', 'yacine');
    await seedUser('agent2', 'karim');
  });

  group('loginEmailFor', () {
    test('no lookup doc: the username is the email', () async {
      expect(await loginEmailFor(db, ' Yacine '), 'yacine@islah.local');
    });

    test('renamed: the fixed email; retired: refused', () async {
      await db.collection(loginsCol).doc('yacine.m').set({'uid': 'agent1', 'email': 'yacine@islah.local', 'active': true});
      await db.collection(loginsCol).doc('yacine').set({'uid': 'agent1', 'email': 'yacine@islah.local', 'active': false});
      expect(await loginEmailFor(db, 'yacine.m'), 'yacine@islah.local');
      expect(await loginEmailFor(db, 'yacine'), isNull);
    });
  });

  group('changeUsername', () {
    test('writes the new and retired lookups, the users doc and a log line', () async {
      await service.changeUsername(me: me, currentPassword: 'secret1234', newUsername: ' Yacine.M ');

      expect(await login('yacine.m'), {'uid': 'agent1', 'email': 'yacine@islah.local', 'active': true});
      expect(await login('yacine'), {'uid': 'agent1', 'email': 'yacine@islah.local', 'active': false});
      expect((await db.collection(Col.users).doc('agent1').get()).data()!['username'], 'yacine.m');
      final logs = (await db.collection(Col.logs).get()).docs.map((d) => d.data()).toList();
      expect(logs, hasLength(1));
      expect(logs.single['action'], LogAction.userUpdate);
      expect(logs.single['entity'], {'type': 'user', 'id': 'agent1', 'label': 'yacine'});
      expect(logs.single['changes'], {
        'username': ['yacine', 'yacine.m'],
      });
    });

    test('a second rename keeps the same Auth email and can take back the old name', () async {
      await service.changeUsername(me: me, currentPassword: 'secret1234', newUsername: 'yacine.m');
      const renamed = AppUser(
        uid: 'agent1',
        displayName: 'Yacine',
        username: 'yacine.m',
        phone: '0550000000',
        role: UserRole.agent,
        createdBy: 'admin1',
      );
      await service.changeUsername(me: renamed, currentPassword: 'secret1234', newUsername: 'yacine');
      expect(await login('yacine'), {'uid': 'agent1', 'email': 'yacine@islah.local', 'active': true});
      expect(await login('yacine.m'), {'uid': 'agent1', 'email': 'yacine@islah.local', 'active': false});
    });

    test('refuses a name used by another account', () async {
      await expectLater(
        service.changeUsername(me: me, currentPassword: 'x', newUsername: 'karim'),
        throwsA(invalid('usernameTaken')),
      );
      await db.collection(loginsCol).doc('old.name').set({'uid': 'agent2', 'email': 'karim@islah.local', 'active': false});
      await expectLater(
        service.changeUsername(me: me, currentPassword: 'x', newUsername: 'old.name'),
        throwsA(invalid('usernameTaken')),
      );
    });

    test('refuses an invalid or unchanged name', () async {
      await expectLater(
        service.changeUsername(me: me, currentPassword: 'x', newUsername: 'a b'),
        throwsA(invalid('username')),
      );
      await expectLater(
        service.changeUsername(me: me, currentPassword: 'x', newUsername: 'YACINE'),
        throwsA(invalid('same')),
      );
    });

    test('a wrong current password changes nothing', () async {
      useWrongPassword('invalid-credential');
      await expectLater(
        service.changeUsername(me: me, currentPassword: 'bad', newUsername: 'yacine.m'),
        throwsA(invalid('currentPassword')),
      );
      expect(await login('yacine.m'), isNull);
      expect((await db.collection(Col.users).doc('agent1').get()).data()!['username'], 'yacine');
    });
  });

  group('changePassword', () {
    test('too short, or unchanged', () async {
      await expectLater(
        service.changePassword(me: me, currentPassword: 'secret1234', newPassword: 'short'),
        throwsA(invalid('password')),
      );
      await expectLater(
        service.changePassword(me: me, currentPassword: 'secret1234', newPassword: 'secret1234'),
        throwsA(invalid('same')),
      );
    });

    test('changes it and logs it', () async {
      await service.changePassword(me: me, currentPassword: 'secret1234', newPassword: 'another-secret');
      final logs = (await db.collection(Col.logs).get()).docs.map((d) => d.data()).toList();
      expect(logs.single['action'], LogAction.userUpdate);
      expect(logs.single['data'], {'password': 'changed'});
    });

    test('a wrong current password is reported', () async {
      useWrongPassword('wrong-password');
      await expectLater(
        service.changePassword(me: me, currentPassword: 'bad', newPassword: 'another-secret'),
        throwsA(invalid('currentPassword')),
      );
    });
  });

  group('admin create', () {
    const admin = Actor(uid: 'admin1', name: 'Admin', role: UserRole.admin);
    late FirestoreUserAdmin users;

    setUp(() {
      users = FirestoreUserAdmin(
        db,
        secondaryAuth: () async => SecondaryAuth(auth: MockFirebaseAuth(), dispose: () async {}),
      );
    });

    Future<AppUser> create(String username) => users.create(
          by: admin,
          displayName: 'New',
          username: username,
          phone: '0550000000',
          role: UserRole.agent,
          password: 'secret1234',
        );

    test('writes the login doc of the new account', () async {
      final u = await create('nadia');
      expect(await login('nadia'), {'uid': u.uid, 'email': 'nadia@islah.local', 'active': true});
    });

    test('a name retired by a rename stays reserved', () async {
      await db.collection(loginsCol).doc('old.name').set({'uid': 'agent2', 'email': 'karim@islah.local', 'active': false});
      await expectLater(create('old.name'), throwsA(invalid('usernameTaken')));
    });
  });
}

// ignore: must_be_immutable
class _RejectingUser extends MockUser {
  _RejectingUser(this.code) : super(uid: 'agent1', email: 'yacine@islah.local');
  final String code;

  @override
  Future<UserCredential> reauthenticateWithCredential(AuthCredential? credential) =>
      Future.error(FirebaseAuthException(code: code));
}
