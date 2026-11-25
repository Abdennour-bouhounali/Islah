import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/reception_service_impl.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';

const yacine = Actor(uid: 'u-yacine', name: 'Yacine Meziane', role: UserRole.agent);

const kamel = CustomerInput(
  name: '  Kamel Touati ',
  phone: '0558 47 12 66',
  hasWhatsapp: true,
  wilaya: 16,
  commune: 'El Harrach',
);

Matcher throwsWorkflow(WorkflowErrorCode code, [String? detail]) => throwsA(
      isA<WorkflowError>()
          .having((e) => e.code, 'code', code)
          .having((e) => e.detail, 'detail', detail ?? anything),
    );

Future<Map<String, dynamic>> data(FirebaseFirestore db, String col, String id) async =>
    (await db.collection(col).doc(id).get()).data()!;

Future<void> expectLastLogExists(FirebaseFirestore db, String col, String id) async {
  final d = await data(db, col, id);
  final logId = d['lastLogId'] as String?;
  expect(logId, isNotNull, reason: '$col/$id has no lastLogId');
  final log = await db.collection(Col.logs).doc(logId).get();
  expect(log.exists, isTrue, reason: '$col/$id lastLogId $logId does not exist');
  expect(log.data()!['by']['uid'], yacine.uid);
}

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreReceptionService service;

  setUp(() {
    db = FakeFirebaseFirestore();
    service = FirestoreReceptionService(db, clock: () => DateTime(2026, 11, 24, 10));
  });

  test('numbers receptions per year across two receptions and starts at 1', () async {
    final a = await service.create(by: yacine, newCustomer: kamel, lines: const [
      ReceptionLineInput(ref: 'dcd-771', qty: 1),
    ]);
    final b = await service.create(by: yacine, customerId: a.customer.id, lines: const [
      ReceptionLineInput(ref: 'dcd-771', qty: 2),
    ]);
    expect(a.number, 'R26-0001');
    expect(b.number, 'R26-0002');
    expect((await data(db, Col.counters, 'receptions-2026'))['next'], 3);

    final next = FirestoreReceptionService(db, clock: () => DateTime(2027, 1, 2));
    final c = await next.create(by: yacine, customerId: a.customer.id, lines: const [
      ReceptionLineInput(ref: 'X', qty: 1),
    ]);
    expect(c.number, 'R27-0001');
  });

  test('5 + 2 lines make 7 tickets numbered -1..-7 in line order', () async {
    final r = await service.create(by: yacine, newCustomer: kamel, lines: const [
      ReceptionLineInput(ref: ' dcd-771 ', qty: 5, fault: ' ne charge pas '),
      ReceptionLineInput(ref: 'DCD-791', qty: 2),
    ]);
    expect(r.ticketIds, hasLength(7));
    expect(r.counts, {'received': 7});
    expect(r.lines.map((l) => (l.ref, l.qty, l.fault)), [('DCD-771', 5, 'ne charge pas'), ('DCD-791', 2, null)]);

    final rec = await data(db, Col.receptions, r.id);
    expect(rec['number'], 'R26-0001');
    expect(rec['counts'], {'received': 7});
    expect(rec['ticketIds'], r.ticketIds);
    expect(rec['createdBy'], yacine.uid);
    expect(rec['customer']['phone'], '0558471266');
    expect(rec['lines'], hasLength(2));

    for (var i = 0; i < 7; i++) {
      final t = await data(db, Col.tickets, r.ticketIds[i]);
      expect(t['number'], 'R26-0001-${i + 1}');
      expect(t['index'], i + 1);
      expect(t['receptionId'], r.id);
      expect(t['receptionNumber'], 'R26-0001');
      expect(t['status'], 'received');
      expect(t['missing'], false);
      expect(t['productRef'], i < 5 ? 'DCD-771' : 'DCD-791');
      expect(t['fault'], i < 5 ? 'ne charge pas' : null);
      expect(t['cycles'], isEmpty);
      expect(t['cycleCount'], 0);
      expect(t['currentBon'], isNull);
      expect(t['shopCheck'], isNull);
      expect(t['customer']['name'], 'Kamel Touati');
      expect(t['createdBy'], yacine.uid);
      expect(t['updatedBy'], yacine.uid);
      expect(t['receivedAt'], isA<Timestamp>());
      expect(t['search'], containsAll(['r26-0001-${i + 1}', 'r26-0001', 'r26', 'r260001', '0001', 'kamel', '1266', 'dcd7']));
      await expectLastLogExists(db, Col.tickets, r.ticketIds[i]);
    }
    await expectLastLogExists(db, Col.receptions, r.id);

    expect((await data(db, Col.productRefs, 'DCD-771')), {'ref': 'DCD-771', 'count': 1});
    expect((await data(db, Col.productRefs, 'DCD-791')), {'ref': 'DCD-791', 'count': 1});
  });

  test('new customer: customer, phone index and two log lines', () async {
    final r = await service.create(by: yacine, newCustomer: kamel, lines: const [
      ReceptionLineInput(ref: 'A', qty: 3),
    ]);
    final cid = r.customer.id;
    final c = await data(db, Col.customers, cid);
    expect(c['name'], 'Kamel Touati');
    expect(c['phone'], '0558471266');
    expect(c['hasWhatsapp'], true);
    expect(c['wilaya'], 16);
    expect(c['commune'], 'El Harrach');
    expect(c['receptionCount'], 1);
    expect(c['lastVisitAt'], isA<Timestamp>());
    expect(c['search'], containsAll(['ka', 'kamel', 'touati', '0558', '1266', 'harrach']));
    expect(await data(db, Col.customerPhones, '0558471266'), {'customerId': cid});
    await expectLastLogExists(db, Col.customers, cid);

    final logs = (await db.collection(Col.logs).get()).docs.map((d) => LogEntry.fromMap(d.id, d.data())).toList();
    expect(logs, hasLength(2));
    final rl = logs.singleWhere((l) => l.action == LogAction.receptionCreate);
    expect(rl.by.uid, yacine.uid);
    expect(rl.by.name, yacine.name);
    expect(rl.at, isNotNull);
    expect(rl.ticketIds, r.ticketIds);
    expect((rl.entityType, rl.entityId, rl.entityLabel), ('reception', r.id, 'R26-0001'));
    expect(rl.data, {'number': 'R26-0001', 'customer': 'Kamel Touati', 'units': 3});
    final cl = logs.singleWhere((l) => l.action == LogAction.customerCreate);
    expect(cl.by.uid, yacine.uid);
    expect(cl.ticketIds, isEmpty);
    expect((cl.entityType, cl.entityId), ('customer', cid));
    expect(cl.data, {'name': 'Kamel Touati', 'phone': '0558471266', 'commune': 'El Harrach'});
    expect(c['lastLogId'], cl.id);
    expect((await data(db, Col.receptions, r.id))['lastLogId'], rl.id);
  });

  test('duplicate phone throws phoneExists with the existing id and writes nothing', () async {
    final first = await service.create(by: yacine, newCustomer: kamel, lines: const [
      ReceptionLineInput(ref: 'A', qty: 1),
    ]);
    final logsBefore = (await db.collection(Col.logs).get()).size;
    await expectLater(
      service.create(
        by: yacine,
        newCustomer: const CustomerInput(
            name: 'Other', phone: '0558-471-266', hasWhatsapp: false, wilaya: 35, commune: 'Boumerdès'),
        lines: const [ReceptionLineInput(ref: 'A', qty: 1)],
      ),
      throwsWorkflow(WorkflowErrorCode.phoneExists, first.customer.id),
    );
    expect((await db.collection(Col.logs).get()).size, logsBefore);
    expect((await db.collection(Col.receptions).get()).size, 1);
    expect((await db.collection(Col.customers).get()).size, 1);
    expect((await data(db, Col.counters, 'receptions-2026'))['next'], 2);
  });

  test('existing customer: bumps receptionCount, one log line, snapshot copied', () async {
    final first = await service.create(by: yacine, newCustomer: kamel, lines: const [
      ReceptionLineInput(ref: 'A', qty: 1),
    ]);
    final second = await service.create(by: yacine, customerId: first.customer.id, lines: const [
      ReceptionLineInput(ref: 'a', qty: 2),
    ]);
    final c = await data(db, Col.customers, first.customer.id);
    expect(c['receptionCount'], 2);
    expect(second.customer.name, 'Kamel Touati');
    expect(second.customer.phone, '0558471266');
    await expectLastLogExists(db, Col.customers, first.customer.id);
    expect(c['lastLogId'], isNot((await data(db, Col.receptions, first.id))['lastLogId']));
    expect(c['lastLogId'], (await data(db, Col.receptions, second.id))['lastLogId']);

    final logs = await db.collection(Col.logs).where('action', isEqualTo: LogAction.receptionCreate).get();
    expect(logs.size, 2);
    // productRefs count: one per line, accumulated across receptions.
    expect((await data(db, Col.productRefs, 'A'))['count'], 2);
  });

  test('unknown customer id throws notFound', () async {
    await expectLater(
      service.create(by: yacine, customerId: 'nope', lines: const [ReceptionLineInput(ref: 'A', qty: 1)]),
      throwsWorkflow(WorkflowErrorCode.notFound, 'nope'),
    );
  });

  test('refs containing "/" get a safe doc id and keep the real ref', () async {
    await service.create(by: yacine, newCustomer: kamel, lines: const [
      ReceptionLineInput(ref: 'pcm9-35/3', qty: 1),
      ReceptionLineInput(ref: 'PCM9-35/3', qty: 1),
    ]);
    final id = productRefDocId('PCM9-35/3');
    expect(id, isNot(contains('/')));
    expect(await data(db, Col.productRefs, id), {'ref': 'PCM9-35/3', 'count': 2});
    expect(productRefDocId('A.B'), isNot(productRefDocId('A%2EB')));
    expect(productRefDocId('..'), isNot(anyOf('.', '..')));
    expect(productRefDocId('__X__'), isNot(matches(RegExp(r'^__.*__$'))));
  });

  group('photos', () {
    final p1 = Uint8List.fromList(List.generate(1000, (i) => i % 256));
    final p2 = Uint8List.fromList(List.generate(500, (i) => 255 - i % 256));

    Future<void> checkPhotos(FirestoreReceptionService s) async {
      final r = await s.create(by: yacine, newCustomer: kamel, lines: [
        ReceptionLineInput(ref: 'A', qty: 2, photos: [p1, p2]),
        const ReceptionLineInput(ref: 'B', qty: 1),
      ]);
      final ids = r.lines.first.photoIds;
      expect(ids, hasLength(2));
      expect(r.lines.last.photoIds, isEmpty);
      for (final tid in r.ticketIds.take(2)) {
        expect((await data(db, Col.tickets, tid))['photoIds'], ids);
      }
      expect((await data(db, Col.tickets, r.ticketIds.last))['photoIds'], isEmpty);
      expect((await data(db, Col.receptions, r.id))['lines'][0]['photoIds'], ids);
      final photo = await data(db, Col.photos, ids.first);
      expect(photo['kind'], 'device');
      expect(photo['receptionId'], r.id);
      expect(photo['createdBy'], yacine.uid);
      expect((photo['bytes'] as Blob).bytes, p1);
      expect(((await data(db, Col.photos, ids.last))['bytes'] as Blob).bytes, p2);
    }

    test('small photos are written inside the transaction', () => checkPhotos(service));

    test('large photos are written in batches before the transaction', () {
      final s = FirestoreReceptionService(db, inlinePhotoBytesLimit: 1200, clock: () => DateTime(2026));
      return checkPhotos(s);
    });
  });

  group('validation -> invalidInput', () {
    Future<void> bad({String? customerId, CustomerInput? newCustomer, required List<ReceptionLineInput> lines}) =>
        expectLater(
          service.create(by: yacine, customerId: customerId, newCustomer: newCustomer, lines: lines),
          throwsWorkflow(WorkflowErrorCode.invalidInput),
        );
    const ok = [ReceptionLineInput(ref: 'A', qty: 1)];

    test('no line', () => bad(newCustomer: kamel, lines: const []));
    test('qty 0', () => bad(newCustomer: kamel, lines: const [ReceptionLineInput(ref: 'A', qty: 0)]));
    test('qty 51', () => bad(newCustomer: kamel, lines: const [ReceptionLineInput(ref: 'A', qty: 51)]));
    test('blank ref', () => bad(newCustomer: kamel, lines: const [ReceptionLineInput(ref: '  ', qty: 1)]));
    test('neither customer', () => bad(lines: ok));
    test('both customers', () => bad(customerId: 'c1', newCustomer: kamel, lines: ok));
    test('blank name', () => bad(
        newCustomer: const CustomerInput(name: ' ', phone: '0558', hasWhatsapp: false, wilaya: 16, commune: 'X'),
        lines: ok));
    test('phone that the customerPhones rule would refuse (not 9-10 digits)', () async {
      for (final phone in ['0558', '+213 558 47 12 66', '']) {
        await bad(
            newCustomer: CustomerInput(name: 'Ali', phone: phone, hasWhatsapp: false, wilaya: 16, commune: 'X'),
            lines: ok);
      }
    });
    test('nothing written on invalid input', () async {
      await bad(newCustomer: kamel, lines: const [ReceptionLineInput(ref: 'A', qty: 0)]);
      expect((await db.collection(Col.logs).get()).size, 0);
      expect((await db.collection(Col.counters).get()).size, 0);
    });
    test('qty 50 is accepted', () async {
      final r = await service.create(by: yacine, newCustomer: kamel, lines: const [
        ReceptionLineInput(ref: 'A', qty: 50),
      ]);
      expect(r.ticketIds, hasLength(50));
    });
  });
}
