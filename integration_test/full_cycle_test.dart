// End-to-end: the REAL services and query providers, on an Android device,
// against the Firebase emulators with the REAL firestore.rules.
//
// Run with tool/integration_test.sh (wipes the emulators, seeds the first
// admin with tool/seed_emulator.sh, then runs this file with
// --dart-define=USE_EMULATOR=true). The tests below run in order and share state.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:islah/core/data/contracts.dart';
import 'package:islah/core/data/emulator_config.dart';
import 'package:islah/core/data/photo_store_impl.dart';
import 'package:islah/core/data/queries.dart';
import 'package:islah/core/data/reception_service_impl.dart';
import 'package:islah/core/data/return_service_impl.dart';
import 'package:islah/core/data/shipment_service_impl.dart';
import 'package:islah/core/data/ticket_transitions.dart';
import 'package:islah/core/data/ticket_workflow_impl.dart';
import 'package:islah/core/data/user_admin_impl.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/soficlef_docs.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/core/models/ticket_status.dart';
import 'package:islah/firebase_options_demo.dart';

const adminUsername = String.fromEnvironment('ADMIN_USERNAME', defaultValue: 'hamouda');
const adminPassword = String.fromEnvironment('ADMIN_PASSWORD', defaultValue: 'hamouda-123');
const agentPassword = 'agent-pass-2026';

/// 16x16 red JPEG (287 bytes).
final jpeg = Uint8List.fromList(base64Decode(
  '/9j/4AAQSkZJRgABAQAAAAAAAAD/2wBDAAoHBwgHBgoICAgLCgoLDhgQDg0NDh0VFhEYIx8lJCIfIiEmKzcvJik0KSEiMEExNDk7Pj4+JS5ESUM8SDc9Pjv/2wBDAQoLCw4NDhwQEBw7KCIoOzs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozv/wAARCAAQABADASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAX/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFQEBAQAAAAAAAAAAAAAAAAAABQb/xAAUEQEAAAAAAAAAAAAAAAAAAAAA/9oADAMBAAIRAxEAPwCKAHW7/9k=',
));

late FirebaseFirestore db;
late FirebaseAuth auth;

// Unique per run, so a run without --reset does not collide with older data.
final run = (DateTime.now().millisecondsSinceEpoch % 100000000).toString().padLeft(8, '0');
final phone = '05$run';
final bon1 = 'B$run-1';
final bon2 = 'B$run-2';
final agentUsername = 'agent$run';

late String adminUid;
late Actor admin;
late String agentUid;
late Actor agent;
late Reception rec;
late List<String> ids; // the 7 tickets, -1 .. -7
String t(int n) => ids[n - 1];
late String extraTicket; // second reception (existing customer), used for duplicateBon + cancel
late String extraReceptionId;
late String agentDocId; // soficlefAgents id created by shipment 1
late String return1Id;

const soficlefNew = SoficlefAgent(id: '', firstName: 'Karim', lastName: 'Benali', phone: '0661000000');
SoficlefAgent soficlefKnown() =>
    SoficlefAgent(id: agentDocId, firstName: 'Karim', lastName: 'Benali', phone: '0661000000');

// ------------------------------------------------------------------ helpers

Future<Map<String, dynamic>> serverDoc(String col, String id) async {
  final s = await db.collection(col).doc(id).get(const GetOptions(source: Source.server));
  expect(s.exists, isTrue, reason: '$col/$id exists');
  return s.data()!;
}

Future<Ticket> ticket(String id) async => Ticket.fromMap(id, await serverDoc(Col.tickets, id));

Future<void> signIn(String username, String password) async {
  await auth.signOut();
  final cred = await auth.signInWithEmailAndPassword(email: usernameToEmail(username), password: password);
  expect(auth.currentUser?.uid, cred.user!.uid);
}

Future<Actor> actorFor(String uid) async => Actor.of(AppUser.fromMap(uid, await serverDoc(Col.users, uid)));

/// Expected state of one ticket.
typedef T = ({TicketStatus status, bool missing, int cycles});

Future<void> expectTickets(Map<String, T> expected) async {
  for (final e in expected.entries) {
    final tk = await ticket(e.key);
    expect(tk.status, e.value.status, reason: '${tk.number} status');
    expect(tk.missing, e.value.missing, reason: '${tk.number} missing');
    expect(tk.cycles.length, e.value.cycles, reason: '${tk.number} cycles');
    final raw = await serverDoc(Col.tickets, e.key);
    expect(raw['cycleCount'], e.value.cycles, reason: '${tk.number} cycleCount');
  }
}

/// receptions/{id}.counts equals the counts recomputed from its tickets.
Future<void> expectCountsInSync(String receptionId, List<String> ticketIds) async {
  final stored = Reception.fromMap(receptionId, await serverDoc(Col.receptions, receptionId)).counts
    ..removeWhere((_, v) => v == 0);
  final actual = <String, int>{};
  for (final id in ticketIds) {
    final tk = await ticket(id);
    actual[tk.status.wire] = (actual[tk.status.wire] ?? 0) + 1;
    if (tk.missing) actual[missingCountKey] = (actual[missingCountKey] ?? 0) + 1;
  }
  expect(stored, actual, reason: 'reception $receptionId counts');
}

Future<void> expectShipment(String bon, {required int returned, required String status, required int units}) async {
  final d = await serverDoc(Col.shipments, bon);
  expect(d['returnedCount'], returned, reason: '$bon returnedCount');
  expect(d['status'], status, reason: '$bon status');
  expect(d['unitCount'], units, reason: '$bon unitCount');
}

/// The last action left ONE log line, by [by], listing [tickets], and every
/// document it touched points at it.
Future<LogEntry> expectLogged(
  String action, {
  required Actor by,
  required List<String> tickets,
  List<String> receptions = const [],
  List<String> bons = const [],
  String? returnId,
}) async {
  final logId = (await serverDoc(Col.tickets, tickets.first))['lastLogId'] as String;
  final log = LogEntry.fromMap(logId, await serverDoc(Col.logs, logId));
  expect(log.action, action);
  expect(log.by.uid, by.uid);
  expect(log.by.name, by.name);
  expect(log.by.role, by.role);
  expect(log.at, isNotNull);
  expect(log.ticketIds.toSet(), tickets.toSet());
  for (final id in tickets) {
    final d = await serverDoc(Col.tickets, id);
    expect(d['lastLogId'], logId, reason: 'ticket $id lastLogId');
    expect(d['updatedBy'], by.uid);
  }
  for (final r in receptions) {
    expect((await serverDoc(Col.receptions, r))['lastLogId'], logId, reason: 'reception $r lastLogId');
  }
  for (final b in bons) {
    expect((await serverDoc(Col.shipments, b))['lastLogId'], logId, reason: 'shipment $b lastLogId');
  }
  if (returnId != null) {
    expect((await serverDoc(Col.returns, returnId))['lastLogId'], logId, reason: 'return lastLogId');
  }
  return log;
}

Future<void> expectDenied(Future<Object?> Function() op, String what) async {
  try {
    await op();
    fail('$what: expected permission-denied, but it succeeded');
  } on FirebaseException catch (e) {
    expect(e.code, 'permission-denied', reason: '$what: ${e.message}');
  }
}

Future<void> expectWorkflowError(Future<Object?> Function() op, WorkflowErrorCode code) async {
  try {
    await op();
    fail('expected WorkflowError(${code.name})');
  } on WorkflowError catch (e) {
    expect(e.code, code);
  }
}

/// Reads [p] through a fresh ProviderContainer (no retry, like the app) until
/// a value satisfies [ok]. A denied listen arrives as an error, possibly after
/// a value served from the local cache, so the provider is watched a little
/// longer and any error fails the check.
Future<V> readProvider<V>(ProviderListenable<AsyncValue<V>> p, bool Function(V) ok, {String? what}) async {
  final c = ProviderContainer(retry: (_, _) => null);
  final done = Completer<V>();
  V? last;
  Object? error;
  final sub = c.listen<AsyncValue<V>>(p, (_, v) {
    switch (v) {
      case AsyncError(:final error, :final stackTrace) when !v.isLoading:
        if (!done.isCompleted) done.completeError(error, stackTrace);
      case AsyncData(:final value):
        last = value;
        if (ok(value) && !done.isCompleted) done.complete(value);
      default:
        break;
    }
  }, fireImmediately: true, onError: (e, _) => error = e);
  try {
    final v = await done.future.timeout(
      const Duration(seconds: 20),
      onTimeout: () => throw TestFailure('${what ?? p} never matched; last value: $last'),
    );
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final now = c.read(p);
    if (now is AsyncError) throw TestFailure('${what ?? p} errored after a value: ${now.error}');
    if (error != null) throw TestFailure('${what ?? p} errored: $error');
    return v;
  } finally {
    sub.close();
    c.dispose();
  }
}

/// [p] ends in an error (permission-denied).
Future<void> expectProviderDenied<V>(ProviderListenable<AsyncValue<V>> p, String what) async {
  final c = ProviderContainer(retry: (_, _) => null);
  final done = Completer<Object>();
  final sub = c.listen<AsyncValue<V>>(p, (_, v) {
    if (v is AsyncError && !done.isCompleted) done.complete(v.error);
  }, fireImmediately: true);
  try {
    final e = await done.future.timeout(const Duration(seconds: 20),
        onTimeout: () => throw TestFailure('$what: no error, last state ${c.read(p)}'));
    expect(e, isA<FirebaseException>().having((x) => x.code, 'code', 'permission-denied'), reason: what);
  } finally {
    sub.close();
    c.dispose();
  }
}

Set<String> idsOf(List<Ticket> l) => {for (final x in l) x.id};

/// statusCountsProvider equals the counts recomputed from every ticket.
Future<void> expectStatusCounts() async {
  final all = await db.collection(Col.tickets).get(const GetOptions(source: Source.server));
  final expected = {for (final s in DisplayStatus.values) if (s != DisplayStatus.cancelled) s: 0};
  for (final d in all.docs) {
    final tk = Ticket.fromMap(d.id, d.data());
    if (tk.status == TicketStatus.cancelled) continue;
    expected[tk.display] = expected[tk.display]! + 1;
  }
  final got = await readProvider(statusCountsProvider, (_) => true, what: 'statusCountsProvider');
  expect(got, expected);
}

Future<List<String>> logActions(String ticketId, int expectedCount) async {
  final logs = await readProvider(ticketLogsProvider(ticketId), (l) => l.length == expectedCount,
      what: 'ticketLogsProvider($ticketId)');
  return [for (final l in logs) l.action];
}

TicketFilter filter({DisplayStatus? status, String search = ''}) => (status: status, search: search, limit: 100);

// -------------------------------------------------------------------- tests

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // Fail fast: this test must never run against the real project.
    expect(useEmulator, isTrue, reason: 'build with --dart-define=USE_EMULATOR=true');
    // Same initialisation as lib/main.dart with USE_EMULATOR.
    await Firebase.initializeApp(options: demoFirebaseOptions);
    expect(Firebase.app().options.projectId, 'demo-islah');
    expect(Firebase.apps.map((a) => a.options.projectId), everyElement('demo-islah'));
    db = FirebaseFirestore.instance;
    auth = FirebaseAuth.instance;
    db.settings = const Settings(persistenceEnabled: false);
    final host = emulatorHost();
    expect(host, '10.0.2.2');
    await auth.useAuthEmulator(host, authEmulatorPort);
    db.useFirestoreEmulator(host, firestoreEmulatorPort);
  });

  testWidgets('admin creates an agent account and stays signed in', (_) async {
    await signIn(adminUsername, adminPassword);
    adminUid = auth.currentUser!.uid;
    admin = await actorFor(adminUid);
    expect(admin.role, UserRole.admin);

    final created = await FirestoreUserAdmin(db).create(
      by: admin,
      displayName: 'Yacine Meziane',
      username: agentUsername,
      phone: '0770123456',
      role: UserRole.agent,
      password: agentPassword,
    );
    agentUid = created.uid;
    expect(auth.currentUser?.uid, adminUid, reason: 'admin still signed in');
    expect(Firebase.apps.length, 1, reason: 'secondary app disposed');

    final u = await serverDoc(Col.users, agentUid);
    expect(u['username'], agentUsername);
    expect(u['role'], 'agent');
    expect(u['active'], true);
    expect(u['createdBy'], adminUid);
    final logs = await db
        .collection(Col.logs)
        .where('entity.id', isEqualTo: agentUid)
        .get(const GetOptions(source: Source.server));
    expect([for (final d in logs.docs) d['action']], [LogAction.userCreate]);
    expect(logs.docs.single['by']['uid'], adminUid);

    await signIn(agentUsername, agentPassword);
    expect(auth.currentUser!.uid, agentUid);
    agent = await actorFor(agentUid);
    expect(agent.role, UserRole.agent);
  });

  testWidgets('reception: 5 x DCD-771 + 2 x PCM9-35/3 with a photo', (_) async {
    rec = await FirestoreReceptionService(db).create(
      by: agent,
      newCustomer: CustomerInput(name: 'Kamel Touati', phone: phone, hasWhatsapp: true, wilaya: 16, commune: 'El Harrach'),
      lines: [
        ReceptionLineInput(ref: 'DCD-771', qty: 5, fault: 'ne démarre pas', photos: [jpeg]),
        const ReceptionLineInput(ref: 'PCM9-35/3', qty: 2),
      ],
    );
    ids = rec.ticketIds;
    expect(ids, hasLength(7));
    for (var i = 1; i <= 7; i++) {
      final tk = await ticket(t(i));
      expect(tk.number, '${rec.number}-$i');
      expect(tk.index, i);
      expect(tk.productRef, i <= 5 ? 'DCD-771' : 'PCM9-35/3');
      expect(tk.photoIds, hasLength(i <= 5 ? 1 : 0));
    }
    final photoId = (await ticket(t(1))).photoIds.single;
    expect(await FirestorePhotoStore(db).load(photoId), jpeg);

    await expectTickets({for (final id in ids) id: (status: TicketStatus.received, missing: false, cycles: 0)});
    await expectCountsInSync(rec.id, ids);
    await expectLogged(LogAction.receptionCreate, by: agent, tickets: ids, receptions: [rec.id]);
    final customer = await serverDoc(Col.customers, rec.customer.id);
    expect(customer['receptionCount'], 1);
    expect((await serverDoc(Col.customerPhones, phone))['customerId'], rec.customer.id);
    expect((await serverDoc(Col.productRefs, productRefDocId('PCM9-35/3')))['ref'], 'PCM9-35/3');

    // Reads through the providers.
    final received = await readProvider(ticketListProvider(filter(status: DisplayStatus.received)),
        (l) => idsOf(l).containsAll(ids), what: 'ticketListProvider(received)');
    expect(received.every((x) => x.status == TicketStatus.received), isTrue);
    final pcm = await readProvider(ticketListProvider(filter(search: 'PCM9')), (l) => idsOf(l).containsAll([t(6), t(7)]),
        what: 'ticketListProvider(search PCM9)');
    expect(idsOf(pcm).intersection(ids.toSet()), {t(6), t(7)});
    final byPhone = await readProvider(ticketListProvider(filter(status: DisplayStatus.received, search: phone)),
        (l) => idsOf(l).length == 7, what: 'ticketListProvider(received, phone)');
    expect(idsOf(byPhone), ids.toSet());
    await expectStatusCounts();
    final customers = await readProvider(customerSearchProvider('Kamel'), (l) => l.any((c) => c.id == rec.customer.id),
        what: 'customerSearchProvider(Kamel)');
    expect(customers.firstWhere((c) => c.id == rec.customer.id).phone, phone);
    await readProvider(customerSearchProvider(phone.substring(phone.length - 4)), (l) => l.any((c) => c.id == rec.customer.id),
        what: 'customerSearchProvider(last 4 digits)');
    expect(await readProvider(productRefSuggestProvider('pcm'), (l) => l.isNotEmpty), contains('PCM9-35/3'));
    expect(await readProvider(productRefSuggestProvider('DCD'), (l) => l.isNotEmpty), contains('DCD-771'));
    expect(await logActions(t(1), 1), [LogAction.receptionCreate]);
  });

  testWidgets('a second new customer with the same phone fails with phoneExists', (_) async {
    await expectWorkflowError(
      () => FirestoreReceptionService(db).create(
        by: agent,
        newCustomer: CustomerInput(name: 'Autre Client', phone: phone, hasWhatsapp: false, wilaya: 16, commune: 'El Harrach'),
        lines: const [ReceptionLineInput(ref: 'DCD-771', qty: 1)],
      ),
      WorkflowErrorCode.phoneExists,
    );
    expect((await serverDoc(Col.customers, rec.customer.id))['receptionCount'], 1);
    // Existing-customer path: one more device, used for the duplicate-bon check.
    final r2 = await FirestoreReceptionService(db).create(
      by: agent,
      customerId: rec.customer.id,
      lines: const [ReceptionLineInput(ref: 'DCD-771', qty: 1)],
    );
    extraReceptionId = r2.id;
    extraTicket = r2.ticketIds.single;
    expect((await serverDoc(Col.customers, rec.customer.id))['receptionCount'], 2);
    await expectCountsInSync(r2.id, r2.ticketIds);
    await expectLogged(LogAction.receptionCreate, by: agent, tickets: r2.ticketIds, receptions: [r2.id]);
  });

  testWidgets('shipment 1 of the 7 tickets, new SOFICLEF agent, with a scan', (_) async {
    final sh = await FirestoreShipmentService(db).create(
      by: agent,
      bonNumber: bon1,
      date: DateTime.now(),
      agent: soficlefNew,
      ticketIds: ids,
      scan: jpeg,
    );
    agentDocId = sh.agent.id;
    expect(agentDocId, isNotEmpty);
    expect((await serverDoc(Col.soficlefAgents, agentDocId))['lastName'], 'Benali');
    expect([for (final l in sh.lines) (l.ref, l.qty)], [('DCD-771', 5), ('PCM9-35/3', 2)]);

    await expectTickets({for (final id in ids) id: (status: TicketStatus.atSoficlef, missing: false, cycles: 1)});
    for (final id in ids) {
      final tk = await ticket(id);
      expect(tk.currentBon, bon1);
      expect(tk.lastCycle!.n, 1);
      expect(tk.lastCycle!.bonNumber, bon1);
    }
    await expectShipment(bon1, returned: 0, status: 'open', units: 7);
    await expectCountsInSync(rec.id, ids);
    await expectLogged(LogAction.shipmentCreate, by: agent, tickets: ids, receptions: [rec.id], bons: [bon1]);
    final scanId = (await serverDoc(Col.shipments, bon1))['scanPhotoId'] as String;
    expect(await FirestorePhotoStore(db).load(scanId), jpeg);

    final atS = await readProvider(ticketListProvider(filter(status: DisplayStatus.atSoficlef)),
        (l) => idsOf(l).containsAll(ids), what: 'ticketListProvider(atSoficlef)');
    expect(atS.every((x) => x.status == TicketStatus.atSoficlef && !x.missing), isTrue);
    final shipped = await readProvider(shipmentTicketsProvider(bon1), (l) => l.length == 7);
    expect([for (final x in shipped) x.id], ids);
    await expectStatusCounts();
    expect(await logActions(t(7), 2), [LogAction.shipmentCreate, LogAction.receptionCreate]);
  });

  testWidgets('a second shipment with the same bon fails with duplicateBon and changes nothing', (_) async {
    final before = await serverDoc(Col.shipments, bon1);
    final extraBefore = await serverDoc(Col.tickets, extraTicket);
    await expectWorkflowError(
      () => FirestoreShipmentService(db).create(
        by: agent,
        bonNumber: bon1,
        date: DateTime.now(),
        agent: soficlefKnown(),
        ticketIds: [extraTicket],
      ),
      WorkflowErrorCode.duplicateBon,
    );
    expect(await serverDoc(Col.shipments, bon1), before);
    expect(await serverDoc(Col.tickets, extraTicket), extraBefore);
    await expectTickets({extraTicket: (status: TicketStatus.received, missing: false, cycles: 0)});

    // The extra device is then cancelled (customer took it back).
    await FirestoreTicketWorkflow(db).cancel(by: agent, ticketId: extraTicket, reason: 'client a repris');
    await expectTickets({extraTicket: (status: TicketStatus.cancelled, missing: false, cycles: 0)});
    await expectCountsInSync(extraReceptionId, [extraTicket]);
    await expectLogged(LogAction.ticketCancel, by: agent, tickets: [extraTicket], receptions: [extraReceptionId]);
  });

  testWidgets('negative checks as the agent, straight against Firestore', (_) async {
    await expectDenied(() => db.collection(Col.tickets).doc(t(1)).delete(), 'delete a ticket');
    final someLog = (await serverDoc(Col.tickets, t(1)))['lastLogId'] as String;
    await expectDenied(() => db.collection(Col.logs).doc(someLog).update({'action': 'ticket.update'}), 'edit a log');
    await expectDenied(() => db.collection(Col.logs).doc(someLog).delete(), 'delete a log');

    // at_soficlef -> delivered, with an otherwise valid log line in the same batch.
    Future<void> logAndUpdate(Map<String, Object?> ticketPatch) {
      final logRef = db.collection(Col.logs).doc();
      final b = db.batch();
      b.set(logRef, {
        'at': FieldValue.serverTimestamp(),
        'by': agent.toMap(),
        'action': LogAction.ticketUpdate,
        'entity': {'type': 'ticket', 'id': t(5), 'label': '${rec.number}-5'},
        'ticketIds': [t(5)],
        'data': <String, Object?>{},
        'changes': <String, Object?>{},
      });
      b.update(db.collection(Col.tickets).doc(t(5)), {
        ...ticketPatch,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': agent.uid,
        'lastLogId': logRef.id,
      });
      return b.commit();
    }

    await expectDenied(() => logAndUpdate({'status': 'delivered'}), 'jump at_soficlef -> delivered');
    // Control: the same batch without the status jump is accepted, so the
    // denial above is the transition and not the batch shape.
    await logAndUpdate({'status': 'at_soficlef'});
    await expectTickets({t(5): (status: TicketStatus.atSoficlef, missing: false, cycles: 1)});

    await expectDenied(
      () => db.collection(Col.users).doc('intruder$run').set({
        'displayName': 'Intrus',
        'username': 'intruder',
        'phone': '',
        'role': 'admin',
        'active': true,
        'deleted': false,
        'lang': 'ar',
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': agent.uid,
      }),
      'agent creates a user',
    );
    await expectWorkflowError(
      () => FirestoreUserAdmin(db).create(
          by: agent, displayName: 'X', username: 'xxx$run', phone: '', role: UserRole.agent, password: 'long-password'),
      WorkflowErrorCode.invalidInput,
    );
    await expectDenied(
      () => db.collection(Col.logs).add({
        'at': FieldValue.serverTimestamp(),
        'by': agent.toMap(),
        'action': LogAction.userCreate,
        'entity': {'type': 'user', 'id': 'x', 'label': 'x'},
        'ticketIds': <String>[],
      }),
      'agent writes a user.* log line',
    );
  });

  testWidgets('return 1: all six verdicts, one NO LIVRE, with a scan', (_) async {
    ReturnUnit u(int n, Verdict v, [String? i]) =>
        ReturnUnit(ticketId: t(n), bonNumber: bon1, ref: n <= 5 ? 'DCD-771' : 'PCM9-35/3', verdict: v, intervention: i);
    final r = await FirestoreReturnService(db).create(
      by: agent,
      docNumber: 'RT$run-1',
      date: DateTime.now(),
      agent: soficlefKnown(),
      bonNumbers: [bon1],
      units: [
        u(1, Verdict.repar, 'MECANISME'),
        u(2, Verdict.repar, 'BATTERIE'),
        u(3, Verdict.noRepar),
        u(4, Verdict.hg),
        u(5, Verdict.avoir),
        u(6, Verdict.echange),
        u(7, Verdict.noLivre),
      ],
      scans: [jpeg],
    );
    return1Id = r.id;
    await expectTickets({
      t(1): (status: TicketStatus.ready, missing: false, cycles: 1),
      t(2): (status: TicketStatus.ready, missing: false, cycles: 1),
      t(3): (status: TicketStatus.notRepaired, missing: false, cycles: 1),
      t(4): (status: TicketStatus.hg, missing: false, cycles: 1),
      t(5): (status: TicketStatus.avoir, missing: false, cycles: 1),
      t(6): (status: TicketStatus.exchange, missing: false, cycles: 1),
      t(7): (status: TicketStatus.atSoficlef, missing: true, cycles: 1),
    });
    final c1 = (await ticket(t(1))).lastCycle!;
    expect(c1.verdict, Verdict.repar);
    expect(c1.intervention, 'MECANISME');
    expect(c1.returnId, r.id);
    expect(c1.returnedAt, isNotNull);
    final c7 = (await ticket(t(7))).lastCycle!;
    expect(c7.verdict, Verdict.noLivre);
    expect(c7.returnedAt, isNull);
    await expectShipment(bon1, returned: 6, status: 'open', units: 7);
    final rd = await serverDoc(Col.returns, r.id);
    expect((rd['receivedCount'], rd['missingCount']), (6, 1));
    await expectCountsInSync(rec.id, ids);
    await expectLogged(LogAction.returnCreate, by: agent, tickets: ids, receptions: [rec.id], bons: [bon1], returnId: r.id);

    final missing = await readProvider(ticketListProvider(filter(status: DisplayStatus.missing)),
        (l) => idsOf(l).contains(t(7)), what: 'ticketListProvider(missing)');
    expect(idsOf(missing).intersection(ids.toSet()), {t(7)});
    final readyDcd = await readProvider(ticketListProvider(filter(status: DisplayStatus.ready, search: 'dcd')),
        (l) => idsOf(l).containsAll([t(1), t(2)]), what: 'ticketListProvider(ready, dcd)');
    expect(idsOf(readyDcd).intersection(ids.toSet()), {t(1), t(2)});
    await readProvider(ticketListProvider(filter(status: DisplayStatus.atSoficlef)),
        (l) => !idsOf(l).contains(t(7)), what: 'ticketListProvider(atSoficlef) without the missing one');
    await expectStatusCounts();
    final shipped = await readProvider(shipmentTicketsProvider(bon1), (l) => l.length == 7);
    expect(shipped.where((x) => x.missing).map((x) => x.id), [t(7)]);
  });

  testWidgets('shop check ok on one REPAR, ko on the other; resend the NO REPAR', (_) async {
    final wf = FirestoreTicketWorkflow(db);
    await wf.check(by: agent, ticketId: t(1), ok: true);
    await expectTickets({t(1): (status: TicketStatus.ready, missing: false, cycles: 1)});
    final tk1 = await ticket(t(1));
    expect(tk1.shopCheck, 'ok');
    expect(tk1.lastCycle!.shopCheck, 'ok');
    await expectCountsInSync(rec.id, ids);
    await expectLogged(LogAction.ticketCheck, by: agent, tickets: [t(1)], receptions: [rec.id]);

    await wf.check(by: agent, ticketId: t(2), ok: false, note: 'chauffe encore');
    await expectTickets({t(2): (status: TicketStatus.toResend, missing: false, cycles: 1)});
    final tk2 = await ticket(t(2));
    expect(tk2.lastCycle!.shopCheck, 'ko');
    expect(tk2.lastCycle!.shopCheckNote, 'chauffe encore');
    await expectCountsInSync(rec.id, ids);
    await expectLogged(LogAction.ticketCheck, by: agent, tickets: [t(2)], receptions: [rec.id]);

    await wf.resend(by: agent, ticketId: t(3), reason: 'client accepte');
    await expectTickets({t(3): (status: TicketStatus.toResend, missing: false, cycles: 1)});
    await expectCountsInSync(rec.id, ids);
    await expectLogged(LogAction.ticketResend, by: agent, tickets: [t(3)], receptions: [rec.id]);

    final toResend = await readProvider(ticketListProvider(filter(status: DisplayStatus.toResend)),
        (l) => idsOf(l).containsAll([t(2), t(3)]), what: 'ticketListProvider(toResend)');
    expect(idsOf(toResend).intersection(ids.toSet()), {t(2), t(3)});
    await expectStatusCounts();
  });

  testWidgets('shipment 2 (cycle 2) of the two to_resend devices', (_) async {
    final before = await ticket(t(2));
    await FirestoreShipmentService(db).create(
      by: agent,
      bonNumber: bon2,
      date: DateTime.now(),
      agent: soficlefKnown(),
      ticketIds: [t(2), t(3)],
    );
    await expectTickets({
      t(2): (status: TicketStatus.atSoficlef, missing: false, cycles: 2),
      t(3): (status: TicketStatus.atSoficlef, missing: false, cycles: 2),
    });
    final after = await ticket(t(2));
    expect(after.cycles.first.sentAt, before.cycles.first.sentAt, reason: 'cycle 1 unchanged');
    expect(after.cycles.first.verdict, Verdict.repar);
    expect(after.lastCycle!.n, 2);
    expect(after.lastCycle!.bonNumber, bon2);
    expect(after.currentBon, bon2);
    expect(after.shopCheck, isNull);
    await expectShipment(bon2, returned: 0, status: 'open', units: 2);
    await expectShipment(bon1, returned: 6, status: 'open', units: 7);
    await expectCountsInSync(rec.id, ids);
    await expectLogged(LogAction.shipmentCreate, by: agent, tickets: [t(2), t(3)], receptions: [rec.id], bons: [bon2]);
    final shipped = await readProvider(shipmentTicketsProvider(bon2), (l) => l.length == 2);
    expect([for (final x in shipped) x.id], [t(2), t(3)]);
    await expectStatusCounts();
  });

  testWidgets('return 2: the NO LIVRE device arrives, cycle-2 devices come back', (_) async {
    final r = await FirestoreReturnService(db).create(
      by: agent,
      docNumber: 'RT$run-2',
      date: DateTime.now(),
      agent: soficlefKnown(),
      bonNumbers: [bon1, bon2],
      units: [
        ReturnUnit(ticketId: t(7), bonNumber: bon1, ref: 'PCM9-35/3', verdict: Verdict.repar, intervention: 'AUTRE'),
        ReturnUnit(ticketId: t(2), bonNumber: bon2, ref: 'DCD-771', verdict: Verdict.repar),
        ReturnUnit(ticketId: t(3), bonNumber: bon2, ref: 'DCD-771', verdict: Verdict.echange),
      ],
    );
    await expectTickets({
      t(1): (status: TicketStatus.ready, missing: false, cycles: 1),
      t(2): (status: TicketStatus.ready, missing: false, cycles: 2),
      t(3): (status: TicketStatus.exchange, missing: false, cycles: 2),
      t(4): (status: TicketStatus.hg, missing: false, cycles: 1),
      t(5): (status: TicketStatus.avoir, missing: false, cycles: 1),
      t(6): (status: TicketStatus.exchange, missing: false, cycles: 1),
      t(7): (status: TicketStatus.ready, missing: false, cycles: 1),
    });
    final c7 = (await ticket(t(7))).lastCycle!;
    expect(c7.verdict, Verdict.repar);
    expect(c7.returnId, r.id);
    expect(c7.returnedAt, isNotNull);
    final tk2 = await ticket(t(2));
    expect(tk2.cycles.first.returnId, return1Id, reason: 'cycle 1 kept');
    expect(tk2.lastCycle!.returnId, r.id);
    await expectShipment(bon1, returned: 7, status: 'closed', units: 7);
    await expectShipment(bon2, returned: 2, status: 'closed', units: 2);
    await expectCountsInSync(rec.id, ids);
    await expectLogged(LogAction.returnCreate,
        by: agent, tickets: [t(7), t(2), t(3)], receptions: [rec.id], bons: [bon1, bon2], returnId: r.id);

    await readProvider(ticketListProvider(filter(status: DisplayStatus.missing)), (l) => !idsOf(l).contains(t(7)),
        what: 'ticketListProvider(missing) is empty of t7');
    await expectStatusCounts();
    expect(await logActions(t(7), 4),
        [LogAction.returnCreate, LogAction.returnCreate, LogAction.shipmentCreate, LogAction.receptionCreate]);
    expect(await logActions(t(2), 6), [
      LogAction.returnCreate,
      LogAction.shipmentCreate,
      LogAction.ticketCheck,
      LogAction.returnCreate,
      LogAction.shipmentCreate,
      LogAction.receptionCreate,
    ]);
    expect(await logActions(t(5), 4),
        [LogAction.returnCreate, LogAction.ticketUpdate, LogAction.shipmentCreate, LogAction.receptionCreate]);
  });

  testWidgets('a disabled account cannot read tickets', (_) async {
    await signIn(adminUsername, adminPassword);
    await FirestoreUserAdmin(db).setActive(by: admin, uid: agentUid, active: false);
    expect((await serverDoc(Col.users, agentUid))['active'], false);

    await signIn(agentUsername, agentPassword);
    // Own users doc stays readable.
    expect((await db.collection(Col.users).doc(agentUid).get(const GetOptions(source: Source.server)))['active'], false);
    await expectDenied(() => db.collection(Col.tickets).get(const GetOptions(source: Source.server)), 'list tickets');
    await expectDenied(
        () => db.collection(Col.tickets).doc(t(1)).get(const GetOptions(source: Source.server)), 'get a ticket');
    await expectProviderDenied(ticketListProvider(filter()), 'ticketListProvider while disabled');
    await expectProviderDenied(statusCountsProvider, 'statusCountsProvider while disabled');
    await auth.signOut();
  });
}
