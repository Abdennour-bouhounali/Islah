import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/providers.dart';
import 'package:islah/core/data/queries.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/core/models/ticket_status.dart';

final _t0 = DateTime(2026, 11, 1);

Map<String, dynamic> _ticket({
  required String reception,
  required int index,
  String status = 'received',
  bool missing = false,
  int minutes = 0,
}) =>
    {
      'number': '$reception-$index',
      'receptionId': 'rec-$reception',
      'receptionNumber': reception,
      'index': index,
      'status': status,
      'missing': missing,
      'customer': {'id': 'c1', 'name': 'Kamel', 'phone': '0558471266', 'hasWhatsapp': true, 'wilaya': 16, 'commune': 'X'},
      'productRef': 'DCD-771',
      'receivedAt': Timestamp.fromDate(_t0),
      'cycles': const <Object>[],
      'search': const <String>[],
      'updatedAt': Timestamp.fromDate(_t0.add(Duration(minutes: minutes))),
    };

void main() {
  late FakeFirebaseFirestore db;
  late ProviderContainer container;

  setUp(() {
    db = FakeFirebaseFirestore();
    container = ProviderContainer(overrides: [firestoreProvider.overrideWithValue(db)]);
  });

  tearDown(() => container.dispose());

  /// First value of a (family) StreamProvider / FutureProvider, kept alive while read.
  Future<T> first<T>(dynamic provider) async {
    container.listen(provider, (_, _) {});
    return await container.read(provider.future) as T;
  }

  Future<List<Ticket>> tickets(DisplayStatus? status, {int limit = 30}) =>
      first<List<Ticket>>(ticketListProvider((status: status, search: '', limit: limit)));

  group('ticketListProvider: missing / at SOFICLEF split in the query', () {
    setUp(() async {
      // 40 devices at SOFICLEF updated recently, 3 NO LIVRE ones updated earlier.
      for (var i = 1; i <= 40; i++) {
        await db.collection(Col.tickets).doc('a$i').set(_ticket(reception: 'R26-0001', index: i, status: 'at_soficlef', minutes: 100 + i));
      }
      for (var i = 1; i <= 3; i++) {
        await db
            .collection(Col.tickets)
            .doc('m$i')
            .set(_ticket(reception: 'R26-0002', index: i, status: 'at_soficlef', missing: true, minutes: i));
      }
    });

    test('the missing chip finds missing devices beyond the newest 30', () async {
      final list = await tickets(DisplayStatus.missing);
      expect(list.map((t) => t.id).toSet(), {'m1', 'm2', 'm3'});
    });

    test('the at SOFICLEF chip fills its limit with non-missing devices only', () async {
      final list = await tickets(DisplayStatus.atSoficlef);
      expect(list, hasLength(30));
      expect(list.every((t) => !t.missing), isTrue);
    });
  });

  test('a document that does not parse is skipped, the list still loads', () async {
    await db.collection(Col.tickets).doc('ok').set(_ticket(reception: 'R26-0001', index: 1));
    await db.collection(Col.tickets).doc('bad').set(_ticket(reception: 'R26-0001', index: 2, status: 'from_the_future'));
    final list = await tickets(null);
    expect(list.map((t) => t.id), ['ok']);
  });

  group('label order: reception, then index as numbers', () {
    test('ticketsInStatusesProvider', () async {
      final docs = {
        'x10': _ticket(reception: 'R26-0052', index: 10),
        'x2': _ticket(reception: 'R26-0052', index: 2),
        'x1': _ticket(reception: 'R26-0052', index: 1),
        'y1': _ticket(reception: 'R26-10000', index: 1),
        'z1': _ticket(reception: 'R25-0900', index: 1),
        'w3': _ticket(reception: 'R26-0007', index: 3, status: 'to_resend'),
      };
      for (final e in docs.entries) {
        await db.collection(Col.tickets).doc(e.key).set(e.value);
      }
      final list = await first<List<Ticket>>(
        ticketsInStatusesProvider(statusesKey([TicketStatus.received, TicketStatus.toResend])),
      );
      expect(list.map((t) => t.number), [
        'R25-0900-1',
        'R26-0007-3',
        'R26-0052-1',
        'R26-0052-2',
        'R26-0052-10',
        'R26-10000-1',
      ]);
    });

    test('shipmentTicketsProvider', () async {
      for (final i in [10, 2, 1]) {
        await db.collection(Col.tickets).doc('t$i').set(_ticket(reception: 'R26-0052', index: i, status: 'at_soficlef'));
      }
      await db.collection(Col.shipments).doc('B-1').set({
        'ticketIds': ['t10', 't2', 't1'],
      });
      final list = await first<List<Ticket>>(shipmentTicketsProvider('B-1'));
      expect(list.map((t) => t.index), [1, 2, 10]);
    });
  });

  test('ticketsInStatusesProvider is capped', () {
    expect(ticketsInStatusesLimit, 500);
  });

  test('shipmentListProvider(true) finds open bons older than the newest 100', () async {
    for (var i = 0; i < 105; i++) {
      await db.collection(Col.shipments).doc('C-$i').set({
        'date': Timestamp.fromDate(_t0.add(Duration(days: 10, minutes: i))),
        'status': 'closed',
        'ticketIds': ['x'],
      });
    }
    await db.collection(Col.shipments).doc('O-1').set({
      'date': Timestamp.fromDate(_t0),
      'status': 'open',
      'ticketIds': ['y'],
    });
    final open = await first(shipmentListProvider(true));
    expect((open as List).map((s) => s.bonNumber), ['O-1']);
    final all = await first(shipmentListProvider(false));
    expect((all as List), hasLength(100));
  });

  test('customerListProvider filters the wilaya in the query and orders by name', () async {
    for (var i = 0; i < 105; i++) {
      await db.collection(Col.customers).doc('a$i').set({'name': 'A$i', 'phone': '', 'wilaya': 16});
    }
    for (final n in ['Zohra', 'Bilal', 'Malik']) {
      await db.collection(Col.customers).doc(n).set({'name': n, 'phone': '', 'wilaya': 35});
    }
    final list = await first(customerListProvider((wilaya: 35, search: '')));
    expect((list as List).map((c) => c.name), ['Bilal', 'Malik', 'Zohra']);
    final all = await first(customerListProvider((wilaya: null, search: '')));
    expect((all as List), hasLength(100));
    expect(all.first.name, 'A0');
  });
}
