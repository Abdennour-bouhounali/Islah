import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/customer_edit.dart';
import 'package:islah/core/data/search_index.dart';
import 'package:islah/core/models/people.dart';

const _by = Actor(uid: 'u1', name: 'Karim', role: UserRole.agent);
final _stamp = Timestamp.fromDate(DateTime(2026, 1, 5));

Map<String, dynamic> _copy(String id, String name, String phone) => {
      'id': id,
      'name': name,
      'phone': phone,
      'hasWhatsapp': true,
      'wilaya': 16,
      'commune': 'Hydra',
    };

Future<FakeFirebaseFirestore> _seed() async {
  final db = FakeFirebaseFirestore();
  await db.collection('customers').doc('c1').set({
    'name': 'Samir Hadad',
    'phone': '0558471266',
    'hasWhatsapp': true,
    'wilaya': 16,
    'commune': 'Hydra',
    'receptionCount': 1,
    'search': customerTokens(name: 'Samir Hadad', phone: '0558471266', commune: 'Hydra'),
    'createdBy': 'u0',
  });
  await db.collection('customerPhones').doc('0558471266').set({'customerId': 'c1'});
  await db.collection('customers').doc('c2').set({'name': 'Leila', 'phone': '0661000111'});
  await db.collection('customerPhones').doc('0661000111').set({'customerId': 'c2'});
  await db.collection('receptions').doc('r1').set({
    'number': 'R26-0001',
    'customer': _copy('c1', 'Samir Hadad', '0558471266'),
    'updatedAt': _stamp,
  });
  for (final i in [1, 2]) {
    await db.collection('tickets').doc('t$i').set({
      'number': 'R26-0001-$i',
      'receptionNumber': 'R26-0001',
      'productRef': 'DCD-771',
      'status': 'ready',
      'customer': _copy('c1', 'Samir Hadad', '0558471266'),
      'search': ['old'],
      'updatedAt': _stamp,
    });
  }
  await db.collection('tickets').doc('other').set({
    'number': 'R26-0002-1',
    'receptionNumber': 'R26-0002',
    'productRef': 'X',
    'customer': _copy('c2', 'Leila', '0661000111'),
    'search': ['old'],
  });
  return db;
}

CustomerInput _input({
  String name = 'Samir Hadad',
  String phone = '0558471266',
  bool wa = true,
  int wilaya = 16,
  String commune = 'Hydra',
}) =>
    CustomerInput(name: name, phone: phone, hasWhatsapp: wa, wilaya: wilaya, commune: commune);

void main() {
  test('a corrected name reaches the customer, its orders, devices and search', () async {
    final db = await _seed();
    await FirestoreCustomerEditor(db).update(by: _by, customerId: 'c1', input: _input(name: ' Samir Haddad '));

    final c = (await db.collection('customers').doc('c1').get()).data()!;
    expect(c['name'], 'Samir Haddad');
    expect(c['search'], contains('haddad'));
    expect(c['updatedBy'], 'u1');
    expect(c['createdBy'], 'u0');
    expect(c['receptionCount'], 1);

    final r = (await db.collection('receptions').doc('r1').get()).data()!;
    expect(r['customer']['name'], 'Samir Haddad');

    for (final id in ['t1', 't2']) {
      final t = (await db.collection('tickets').doc(id).get()).data()!;
      expect(t['customer'], _copy('c1', 'Samir Haddad', '0558471266'));
      expect(t['search'], contains('haddad'));
      expect(t['search'], contains('r26-0001'));
      expect(t['status'], 'ready');
      // The device does not move in the lists.
      expect(t['updatedAt'], _stamp);
    }
    final other = (await db.collection('tickets').doc('other').get()).data()!;
    expect(other['customer']['name'], 'Leila');
    expect(other['search'], ['old']);

    final logs = await db.collection('logs').get();
    expect(logs.docs, hasLength(1));
    final log = logs.docs.single.data();
    expect(log['action'], 'customer.update');
    expect(log['entity'], {'type': 'customer', 'id': 'c1', 'label': 'Samir Haddad'});
    expect(log['changes'], {
      'name': ['Samir Hadad', 'Samir Haddad'],
    });
    expect(log['by']['uid'], 'u1');
    expect(c['lastLogId'], logs.docs.single.id);
  });

  test('a new phone moves the phone index and is searchable on the devices', () async {
    final db = await _seed();
    await FirestoreCustomerEditor(db).update(by: _by, customerId: 'c1', input: _input(phone: '0770 12 34 56'));

    expect((await db.collection('customerPhones').doc('0558471266').get()).exists, isFalse);
    expect((await db.collection('customerPhones').doc('0770123456').get()).data(), {'customerId': 'c1'});
    expect((await db.collection('customers').doc('c1').get()).data()!['phone'], '0770123456');
    final t = (await db.collection('tickets').doc('t1').get()).data()!;
    expect(t['customer']['phone'], '0770123456');
    expect(t['search'], contains('0770'));
    expect(t['search'], isNot(contains('0558')));
    final log = (await db.collection('logs').get()).docs.single.data();
    expect(log['changes'], {
      'phone': ['0558471266', '0770123456'],
    });
  });

  test('WhatsApp, wilaya and commune are corrected too', () async {
    final db = await _seed();
    await FirestoreCustomerEditor(db)
        .update(by: _by, customerId: 'c1', input: _input(wa: false, wilaya: 35, commune: 'Boumerdès'));
    final t = (await db.collection('tickets').doc('t2').get()).data()!;
    expect(t['customer']['hasWhatsapp'], isFalse);
    expect(t['customer']['wilaya'], 35);
    expect(t['customer']['commune'], 'Boumerdès');
  });

  test("another customer's phone is refused and nothing is written", () async {
    final db = await _seed();
    await expectLater(
      FirestoreCustomerEditor(db).update(by: _by, customerId: 'c1', input: _input(phone: '0661000111')),
      throwsA(isA<WorkflowError>()
          .having((e) => e.code, 'code', WorkflowErrorCode.phoneExists)
          .having((e) => e.detail, 'detail', 'c2')),
    );
    expect((await db.collection('customers').doc('c1').get()).data()!['phone'], '0558471266');
    expect((await db.collection('logs').get()).docs, isEmpty);
  });

  test('no change writes nothing', () async {
    final db = await _seed();
    await FirestoreCustomerEditor(db).update(by: _by, customerId: 'c1', input: _input());
    expect((await db.collection('logs').get()).docs, isEmpty);
    expect((await db.collection('customers').doc('c1').get()).data()!.containsKey('updatedBy'), isFalse);
  });

  test('invalid input and unknown customer', () async {
    final db = await _seed();
    final editor = FirestoreCustomerEditor(db);
    Matcher invalid(String detail) => throwsA(isA<WorkflowError>()
        .having((e) => e.code, 'code', WorkflowErrorCode.invalidInput)
        .having((e) => e.detail, 'detail', detail));
    expect(() => editor.update(by: _by, customerId: 'c1', input: _input(name: '  ')), invalid('name'));
    expect(() => editor.update(by: _by, customerId: 'c1', input: _input(phone: '0558')), invalid('phone'));
    expect(() => editor.update(by: _by, customerId: 'c1', input: _input(commune: '')), invalid('commune'));
    await expectLater(
      editor.update(by: _by, customerId: 'nope', input: _input(name: 'X')),
      throwsA(isA<WorkflowError>().having((e) => e.code, 'code', WorkflowErrorCode.notFound)),
    );
  });
}
