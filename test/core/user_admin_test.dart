import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/user_admin_impl.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';

const admin = Actor(uid: 'admin1', name: 'Admin', role: UserRole.admin);
const agentActor = Actor(uid: 'agent1', name: 'Agent', role: UserRole.agent);

Matcher invalid(String reason) => isA<WorkflowError>()
    .having((e) => e.code, 'code', WorkflowErrorCode.invalidInput)
    .having((e) => e.detail, 'detail', reason);

void main() {
  late FakeFirebaseFirestore db;
  late MockFirebaseAuth secondaryAuth;
  late int opened;
  late int disposed;
  late FirestoreUserAdmin users;

  Future<void> seedUser(String uid, String username, {String role = 'agent', bool active = true}) =>
      db.collection(Col.users).doc(uid).set({
        'displayName': username,
        'username': username,
        'phone': '0550000000',
        'role': role,
        'active': active,
        'deleted': false,
        'lang': 'ar',
        'createdBy': 'admin1',
      });

  Future<List<Map<String, dynamic>>> logs() async =>
      (await db.collection(Col.logs).get()).docs.map((d) => d.data()).toList();

  setUp(() async {
    db = FakeFirebaseFirestore();
    secondaryAuth = MockFirebaseAuth();
    opened = 0;
    disposed = 0;
    users = FirestoreUserAdmin(db, secondaryAuth: () async {
      opened++;
      return SecondaryAuth(auth: secondaryAuth, dispose: () async => disposed++);
    });
    await seedUser('admin1', 'boss', role: 'admin');
    await seedUser('agent1', 'yacine');
  });

  Future<AppUser> createAgent({String username = 'karim', String password = 'secret1234'}) => users.create(
        by: admin,
        displayName: ' Karim Benali ',
        username: username,
        phone: '0558471266',
        role: UserRole.agent,
        password: password,
      );

  group('create', () {
    test('writes users doc and user.create log line, uses and disposes the secondary app', () async {
      final user = await createAgent(username: 'Karim.B');

      expect(user.username, 'karim.b');
      expect(user.displayName, 'Karim Benali');
      final doc = (await db.collection(Col.users).doc(user.uid).get()).data()!;
      expect(doc['username'], 'karim.b');
      expect(doc['role'], 'agent');
      expect(doc['active'], true);
      expect(doc['deleted'], false);
      expect(doc['createdBy'], 'admin1');
      expect(doc['createdAt'], isNotNull);

      final created = (await logs()).single;
      expect(created['action'], LogAction.userCreate);
      expect(created['by'], admin.toMap());
      expect(created['entity'], {'type': 'user', 'id': user.uid, 'label': 'karim.b'});
      expect(created['ticketIds'], isEmpty);
      expect(created['at'], isNotNull);

      expect(opened, 1);
      expect(disposed, 1);
      expect(secondaryAuth.currentUser, isNull, reason: 'secondary session signed out');
    });

    test('rejects bad usernames', () async {
      for (final u in ['ab', 'with space', 'a' * 21, 'élan', 'x/y']) {
        await expectLater(createAgent(username: u), throwsA(invalid('username')), reason: u);
      }
      expect(opened, 0);
    });

    test('rejects short password (minimum 10)', () async {
      await expectLater(createAgent(password: '12345'), throwsA(invalid('password')));
      await expectLater(createAgent(password: '123456789'), throwsA(invalid('password')));
      expect(minPasswordLength, 10);
      expect(opened, 0);
    });

    test('rejects empty display name', () async {
      await expectLater(
        users.create(
            by: admin, displayName: '  ', username: 'karim', phone: '', role: UserRole.agent, password: 'secret1234'),
        throwsA(invalid('displayName')),
      );
    });

    test('rejects duplicate username (case-insensitive)', () async {
      await expectLater(createAgent(username: 'Yacine'), throwsA(invalid('usernameTaken')));
      expect(opened, 0);
      expect(await logs(), isEmpty);
    });

    test('refuses non-admin actor', () async {
      await expectLater(
        users.create(
            by: agentActor, displayName: 'X', username: 'xxxx', phone: '', role: UserRole.agent, password: 'secret1234'),
        throwsA(invalid('notAdmin')),
      );
    });
  });

  group('update', () {
    test('writes only changed fields and a user.update log with changes', () async {
      await users.update(by: admin, uid: 'agent1', displayName: 'Yacine M', phone: '0550000000', role: UserRole.admin);

      final doc = (await db.collection(Col.users).doc('agent1').get()).data()!;
      expect(doc['displayName'], 'Yacine M');
      expect(doc['role'], 'admin');
      final log = (await logs()).single;
      expect(log['action'], LogAction.userUpdate);
      expect(log['changes'], {
        'displayName': ['yacine', 'Yacine M'],
        'role': ['agent', 'admin'],
      });
    });

    test('no change writes nothing', () async {
      await users.update(by: admin, uid: 'agent1', phone: '0550000000');
      expect(await logs(), isEmpty);
    });

    test('admin cannot demote self', () async {
      await expectLater(users.update(by: admin, uid: 'admin1', role: UserRole.agent), throwsA(invalid('self')));
      expect(await logs(), isEmpty);
    });

    test('admin can rename self', () async {
      await users.update(by: admin, uid: 'admin1', displayName: 'Chef');
      expect((await logs()).single['action'], LogAction.userUpdate);
    });

    test('unknown uid is notFound', () async {
      await expectLater(
        users.update(by: admin, uid: 'nope', displayName: 'x'),
        throwsA(isA<WorkflowError>().having((e) => e.code, 'code', WorkflowErrorCode.notFound)),
      );
    });
  });

  group('setActive / softDelete', () {
    test('disable then enable log user.disable / user.enable', () async {
      await users.setActive(by: admin, uid: 'agent1', active: false);
      expect((await db.collection(Col.users).doc('agent1').get()).data()!['active'], false);
      await users.setActive(by: admin, uid: 'agent1', active: true);
      expect((await db.collection(Col.users).doc('agent1').get()).data()!['active'], true);

      final actions = (await logs()).map((l) => l['action']).toSet();
      expect(actions, {LogAction.userDisable, LogAction.userEnable});
    });

    test('admin cannot disable self', () async {
      await expectLater(users.setActive(by: admin, uid: 'admin1', active: false), throwsA(invalid('self')));
      expect(await logs(), isEmpty);
    });

    test('softDelete sets deleted and inactive, logs user.delete', () async {
      await users.softDelete(by: admin, uid: 'agent1');
      final doc = (await db.collection(Col.users).doc('agent1').get()).data()!;
      expect(doc['deleted'], true);
      expect(doc['active'], false);
      final log = (await logs()).single;
      expect(log['action'], LogAction.userDelete);
      expect(log['entity'], {'type': 'user', 'id': 'agent1', 'label': 'yacine'});
    });

    test('admin cannot delete self', () async {
      await expectLater(users.softDelete(by: admin, uid: 'admin1'), throwsA(invalid('self')));
    });

    test('a deleted account cannot be re-enabled', () async {
      await users.softDelete(by: admin, uid: 'agent1');
      await expectLater(users.setActive(by: admin, uid: 'agent1', active: true), throwsA(invalid('deleted')));
    });

    test('agent cannot manage accounts', () async {
      await expectLater(users.setActive(by: agentActor, uid: 'admin1', active: false), throwsA(invalid('notAdmin')));
      await expectLater(users.softDelete(by: agentActor, uid: 'admin1'), throwsA(invalid('notAdmin')));
    });
  });
}
