/// Read side. Every screen reads through these providers; widgets never
/// build Firestore queries themselves. Add a provider here rather than in a feature folder.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/people.dart';
import '../models/soficlef_docs.dart';
import '../models/ticket.dart';
import '../models/ticket_status.dart';
import 'contracts.dart';
import 'providers.dart';
import 'search_index.dart';

typedef _Q = Query<Map<String, dynamic>>;
typedef _Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

/// Maps every document of [s] with [parse], skipping (and printing) a document
/// that does not parse — e.g. an unknown status written by a newer app — so
/// one bad document does not kill the whole list stream.
List<T> _parseAll<T>(QuerySnapshot<Map<String, dynamic>> s, T Function(_Doc d) parse) {
  final out = <T>[];
  for (final d in s.docs) {
    try {
      out.add(parse(d));
    } catch (e) {
      debugPrint('islah: skipped ${d.reference.path}: $e');
    }
  }
  return out;
}

List<Ticket> _tickets(QuerySnapshot<Map<String, dynamic>> s) => _parseAll(s, (d) => Ticket.fromMap(d.id, d.data()));

/// Label order: by reception (year, then sequence as a number), then by the
/// ticket's index, so "R26-0052-2" comes before "R26-0052-10".
int compareTicketLabels(Ticket a, Ticket b) {
  final r = _compareReceptionNumbers(a.receptionNumber, b.receptionNumber);
  return r != 0 ? r : a.index.compareTo(b.index);
}

int _compareReceptionNumbers(String a, String b) {
  (int, int)? parse(String n) {
    final m = RegExp(r'^R(\d+)-(\d+)$').firstMatch(n);
    return m == null ? null : (int.parse(m.group(1)!), int.parse(m.group(2)!));
  }

  final pa = parse(a);
  final pb = parse(b);
  if (pa == null || pb == null) return a.compareTo(b);
  final y = pa.$1.compareTo(pb.$1);
  return y != 0 ? y : pa.$2.compareTo(pb.$2);
}

// ---------------------------------------------------------------- tickets

final ticketProvider = StreamProvider.autoDispose.family<Ticket?, String>((ref, id) {
  return ref.watch(firestoreProvider).collection(Col.tickets).doc(id).snapshots().map(
        (d) => d.exists ? Ticket.fromMap(d.id, d.data()!) : null,
      );
});

/// Filter of the device list. [status] null = all. [search] is the raw text typed by the user.
typedef TicketFilter = ({DisplayStatus? status, String search, int limit});

/// Newest first. `missing` and `atSoficlef` share the stored status `at_soficlef`
/// and are separated in the query on the `missing` flag (every ticket has a
/// boolean `missing`: the reception writes false, the rules require a bool),
/// so the limit applies to the filtered list.
final ticketListProvider = StreamProvider.autoDispose.family<List<Ticket>, TicketFilter>((ref, f) {
  _Q q = ref.watch(firestoreProvider).collection(Col.tickets);
  final st = f.status;
  if (st != null) {
    final wire = st == DisplayStatus.missing ? TicketStatus.atSoficlef.wire : TicketStatus.values.byName(st.name).wire;
    q = q.where('status', isEqualTo: wire);
    if (st == DisplayStatus.missing) q = q.where('missing', isEqualTo: true);
    if (st == DisplayStatus.atSoficlef) q = q.where('missing', isEqualTo: false);
  }
  final token = queryToken(f.search);
  if (token != null) q = q.where('search', arrayContains: token);
  q = q.orderBy('updatedAt', descending: true).limit(f.limit);
  return q.snapshots().map(_tickets);
});

/// Upper bound of [ticketsInStatusesProvider]: far above the devices a shop
/// has in flight, but a runaway list cannot read the whole collection.
const int ticketsInStatusesLimit = 500;

/// All tickets currently in one of [statuses] (max 10 statuses), in label order
/// (reception, then index). At most [ticketsInStatusesLimit].
/// Used by the send wizard (received + to_resend) and the return wizard (at_soficlef).
final ticketsInStatusesProvider =
    StreamProvider.autoDispose.family<List<Ticket>, String>((ref, statusesCsv) {
  final wires = statusesCsv.split(',');
  return ref
      .watch(firestoreProvider)
      .collection(Col.tickets)
      .where('status', whereIn: wires)
      .limit(ticketsInStatusesLimit)
      .snapshots()
      .map((s) => _tickets(s)..sort(compareTicketLabels));
});

/// Key for [ticketsInStatusesProvider].
String statusesKey(Iterable<TicketStatus> s) => s.map((e) => e.wire).join(',');

/// Number of tickets per display status, for the home screen. Uses count()
/// aggregations (cheap). Call `ref.invalidate(statusCountsProvider)` after a write
/// or on pull-to-refresh.
///
/// count() needs the server. Offline it falls back to the devices in flight
/// held in the local cache ([activeTicketsProvider]); the delivered total is
/// then the last one the server gave (absent if it never did since the start).
final statusCountsProvider = FutureProvider.autoDispose<Map<DisplayStatus, int>>((ref) async {
  final col = ref.watch(firestoreProvider).collection(Col.tickets);
  Future<int> count(_Q q) async => (await q.count().get()).count ?? 0;
  final statuses = TicketStatus.values.where((s) => s != TicketStatus.cancelled).toList();
  final memo = ref.watch(_lastDeliveredCountProvider);
  try {
    final results = await Future.wait([
      for (final s in statuses) count(col.where('status', isEqualTo: s.wire)),
      count(col.where('status', isEqualTo: TicketStatus.atSoficlef.wire).where('missing', isEqualTo: true)),
    ]);
    final missing = results.last;
    final out = {
      for (var i = 0; i < statuses.length; i++)
        DisplayStatus.values.byName(statuses[i].name):
            statuses[i] == TicketStatus.atSoficlef ? results[i] - missing : results[i],
      DisplayStatus.missing: missing,
    };
    memo.value = out[DisplayStatus.delivered];
    return out;
  } on FirebaseException catch (e) {
    if (e.code != 'unavailable') rethrow;
    final active = await ref.watch(activeTicketsProvider.future);
    final out = <DisplayStatus, int>{
      for (final s in DisplayStatus.values)
        if (s != DisplayStatus.delivered && s != DisplayStatus.cancelled) s: 0,
    };
    for (final t in active) {
      out[t.display] = (out[t.display] ?? 0) + 1;
    }
    final delivered = memo.value;
    if (delivered != null) out[DisplayStatus.delivered] = delivered;
    return out;
  }
});

class _Memo<T> {
  T? value;
}

final _lastDeliveredCountProvider = Provider<_Memo<int>>((ref) => _Memo<int>());

/// Upper bound of [activeTicketsProvider].
const int activeTicketsLimit = 1000;

/// Every device still in flight (neither delivered nor cancelled), live, in
/// label order. A listener, so it also works offline and shows local changes
/// at once. Feeds the handover list, the alerts and the offline counts.
final activeTicketsProvider = StreamProvider.autoDispose<List<Ticket>>((ref) {
  final wires = [
    for (final s in TicketStatus.values)
      if (s != TicketStatus.delivered && s != TicketStatus.cancelled) s.wire,
  ];
  return ref
      .watch(firestoreProvider)
      .collection(Col.tickets)
      .where('status', whereIn: wires)
      .limit(activeTicketsLimit)
      .snapshots()
      .map((s) => _tickets(s)..sort(compareTicketLabels));
});

/// Devices waiting for their customer, in label order.
final handoverTicketsProvider = Provider.autoDispose<AsyncValue<List<Ticket>>>((ref) {
  return ref.watch(activeTicketsProvider).whenData((all) => [
        for (final t in all)
          if (t.status.isHandover) t,
      ]);
});

// ----------------------------------------------------------------- alerts

/// `settings/shop` thresholds, with the blueprint's defaults.
typedef AlertThresholds = ({int lateAfterDays, int uncollectedAfterDays});

const AlertThresholds defaultAlertThresholds = (lateAfterDays: 14, uncollectedAfterDays: 7);

final alertThresholdsProvider = StreamProvider.autoDispose<AlertThresholds>((ref) {
  int pick(Map<String, dynamic>? m, String key, int fallback) {
    final v = m?[key];
    return v is num && v > 0 ? v.toInt() : fallback;
  }

  return ref.watch(firestoreProvider).collection(Col.settings).doc('shop').snapshots().map((d) => (
        lateAfterDays: pick(d.data(), 'lateAfterDays', defaultAlertThresholds.lateAfterDays),
        uncollectedAfterDays: pick(d.data(), 'uncollectedAfterDays', defaultAlertThresholds.uncollectedAfterDays),
      ));
});

/// What needs somebody's attention (`alerts` in the prototype).
class Alerts {
  const Alerts({
    this.missing = const [],
    this.hg = const [],
    this.resend = const [],
    this.late = const [],
    this.uncollected = const [],
  });

  /// NO LIVRE: to claim from SOFICLEF.
  final List<Ticket> missing;

  /// Out of warranty: waiting for the customer's decision.
  final List<Ticket> hg;

  /// Goes back with the next visit.
  final List<Ticket> resend;

  /// At SOFICLEF for longer than `lateAfterDays`.
  final List<Ticket> late;

  /// Back in the shop for longer than `uncollectedAfterDays` (H.G excluded: it has its own group).
  final List<Ticket> uncollected;

  int get total => missing.length + hg.length + resend.length + late.length + uncollected.length;
}

/// Whole days between two dates, by calendar day (never negative).
int daysBetween(DateTime from, DateTime to) {
  final n = DateTime(to.year, to.month, to.day).difference(DateTime(from.year, from.month, from.day)).inDays;
  return n < 0 ? 0 : n;
}

/// Pure: sorts [tickets] into the alert groups as of [now].
Alerts computeAlerts(List<Ticket> tickets, {required DateTime now, AlertThresholds thresholds = defaultAlertThresholds}) {
  final missing = <Ticket>[], hg = <Ticket>[], resend = <Ticket>[], late = <Ticket>[], unc = <Ticket>[];
  for (final t in tickets) {
    final c = t.lastCycle;
    switch (t.display) {
      case DisplayStatus.missing:
        missing.add(t);
      case DisplayStatus.hg:
        hg.add(t);
      case DisplayStatus.toResend:
        resend.add(t);
      case DisplayStatus.atSoficlef:
        if (c != null && daysBetween(c.sentAt, now) > thresholds.lateAfterDays) late.add(t);
      case DisplayStatus.ready || DisplayStatus.exchange || DisplayStatus.notRepaired || DisplayStatus.avoir:
        final back = c?.returnedAt;
        if (back != null && daysBetween(back, now) > thresholds.uncollectedAfterDays) unc.add(t);
      case DisplayStatus.received || DisplayStatus.delivered || DisplayStatus.cancelled:
        break;
    }
  }
  int bySent(Ticket a, Ticket b) => (a.lastCycle?.sentAt ?? a.receivedAt).compareTo(b.lastCycle?.sentAt ?? b.receivedAt);
  int byBack(Ticket a, Ticket b) =>
      (a.lastCycle?.returnedAt ?? a.receivedAt).compareTo(b.lastCycle?.returnedAt ?? b.receivedAt);
  return Alerts(
    missing: missing,
    hg: hg,
    resend: resend,
    late: late..sort(bySent), // longest wait first
    uncollected: unc..sort(byBack),
  );
}

/// Clock of the alerts; overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final alertsProvider = Provider.autoDispose<AsyncValue<Alerts>>((ref) {
  final thresholds = ref.watch(alertThresholdsProvider).value ?? defaultAlertThresholds;
  final now = ref.watch(clockProvider)();
  return ref.watch(activeTicketsProvider).whenData((all) => computeAlerts(all, now: now, thresholds: thresholds));
});

// ------------------------------------------------------------- receptions

final receptionProvider = StreamProvider.autoDispose.family<Reception?, String>((ref, id) {
  return ref.watch(firestoreProvider).collection(Col.receptions).doc(id).snapshots().map(
        (d) => d.exists ? Reception.fromMap(d.id, d.data()!) : null,
      );
});

/// Tickets of one reception, in label order (-1, -2, …).
final receptionTicketsProvider = StreamProvider.autoDispose.family<List<Ticket>, String>((ref, receptionId) {
  return ref
      .watch(firestoreProvider)
      .collection(Col.tickets)
      .where('receptionId', isEqualTo: receptionId)
      .orderBy('index')
      .snapshots()
      .map(_tickets);
});

/// Latest receptions, newest first (the "by reception" view without a search).
final receptionListProvider = StreamProvider.autoDispose.family<List<Reception>, int>((ref, limit) {
  return ref
      .watch(firestoreProvider)
      .collection(Col.receptions)
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => _parseAll(s, (d) => Reception.fromMap(d.id, d.data())));
});

// -------------------------------------------------------------- customers

/// Up to 10 customers matching what the user typed (name or phone). Empty when too short.
final customerSearchProvider = FutureProvider.autoDispose.family<List<Customer>, String>((ref, input) async {
  final token = queryToken(input);
  if (token == null) return const [];
  final s = await ref
      .watch(firestoreProvider)
      .collection(Col.customers)
      .where('search', arrayContains: token)
      .limit(10)
      .get();
  return _parseAll(s, (d) => Customer.fromMap(d.id, d.data()));
});

/// Customers list for the customers page, by name (first 100). [wilaya] null = both.
/// Wilaya and search are both filtered in the query, so the 100 are the first
/// 100 by name of the filtered set.
final customerListProvider =
    StreamProvider.autoDispose.family<List<Customer>, ({int? wilaya, String search})>((ref, f) {
  _Q q = ref.watch(firestoreProvider).collection(Col.customers);
  if (f.wilaya != null) q = q.where('wilaya', isEqualTo: f.wilaya);
  final token = queryToken(f.search);
  if (token != null) q = q.where('search', arrayContains: token);
  return q.orderBy('name').limit(100).snapshots().map((s) => _parseAll(s, (d) => Customer.fromMap(d.id, d.data())));
});

/// The customer already registered with this phone, or null. For the "phone exists, pick them" hint.
final customerByPhoneProvider = FutureProvider.autoDispose.family<Customer?, String>((ref, phone) async {
  final p = normalizePhone(phone);
  if (p.length < 9) return null;
  final db = ref.watch(firestoreProvider);
  final link = await db.collection(Col.customerPhones).doc(p).get();
  final id = link.data()?['customerId'] as String?;
  if (id == null) return null;
  final c = await db.collection(Col.customers).doc(id).get();
  return c.exists ? Customer.fromMap(c.id, c.data()!) : null;
});

/// Autocomplete for product references (stored upper-case), most used first.
final productRefSuggestProvider = FutureProvider.autoDispose.family<List<String>, String>((ref, input) async {
  final p = input.trim().toUpperCase();
  if (p.isEmpty) return const [];
  final s = await ref
      .watch(firestoreProvider)
      .collection(Col.productRefs)
      .where('ref', isGreaterThanOrEqualTo: p)
      .where('ref', isLessThan: '$p\uf8ff')
      .limit(8)
      .get();
  final docs = s.docs.toList()
    ..sort((a, b) => ((b.data()['count'] as num?) ?? 0).compareTo((a.data()['count'] as num?) ?? 0));
  return [for (final d in docs) d.data()['ref'] as String];
});

// --------------------------------------------------------------- SOFICLEF

final shipmentProvider = StreamProvider.autoDispose.family<Shipment?, String>((ref, bon) {
  return ref.watch(firestoreProvider).collection(Col.shipments).doc(bon).snapshots().map(
        (d) => d.exists ? Shipment.fromMap(d.id, d.data()!) : null,
      );
});

/// Bons archive, newest first (100). [openOnly] keeps the bons that still have
/// devices at SOFICLEF, filtered in the query (index shipments: status + date desc).
final shipmentListProvider = StreamProvider.autoDispose.family<List<Shipment>, bool>((ref, openOnly) {
  _Q q = ref.watch(firestoreProvider).collection(Col.shipments);
  if (openOnly) q = q.where('status', isEqualTo: 'open');
  return q
      .orderBy('date', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => _parseAll(s, (d) => Shipment.fromMap(d.id, d.data())));
});

/// The tickets that left with one bon (their current state), in label order.
final shipmentTicketsProvider = FutureProvider.autoDispose.family<List<Ticket>, String>((ref, bon) async {
  final db = ref.watch(firestoreProvider);
  final sh = await db.collection(Col.shipments).doc(bon).get();
  final ids = List<String>.from(sh.data()?['ticketIds'] as List? ?? const []);
  final out = <Ticket>[];
  for (var i = 0; i < ids.length; i += 30) {
    final chunk = ids.sublist(i, i + 30 > ids.length ? ids.length : i + 30);
    final s = await db.collection(Col.tickets).where(FieldPath.documentId, whereIn: chunk).get();
    out.addAll(_tickets(s));
  }
  return out..sort(compareTicketLabels);
});

/// Every SOFICLEF agent, by name (admin list). At most 300.
final allAgentsProvider = StreamProvider.autoDispose<List<SoficlefAgent>>((ref) {
  return ref.watch(firestoreProvider).collection(Col.soficlefAgents).limit(300).snapshots().map((s) {
    final list = _parseAll(s, (d) => SoficlefAgent.fromMap(d.data(), id: d.id));
    return list..sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));
  });
});

/// One saved product reference: its document id, the reference and how often it was used.
typedef ProductRefEntry = ({String docId, String ref, int count});

/// Every saved product reference, most used first (admin list). At most 1000.
final productRefListProvider = StreamProvider.autoDispose<List<ProductRefEntry>>((ref) {
  return ref.watch(firestoreProvider).collection(Col.productRefs).limit(1000).snapshots().map((s) {
    final list = _parseAll<ProductRefEntry>(
      s,
      (d) => (docId: d.id, ref: d.data()['ref'] as String? ?? d.id, count: (d.data()['count'] as num?)?.toInt() ?? 0),
    );
    return list..sort((a, b) => b.count != a.count ? b.count.compareTo(a.count) : a.ref.compareTo(b.ref));
  });
});

/// Return documents that answer one bon, newest first.
final returnsOfBonProvider = StreamProvider.autoDispose.family<List<ReturnDoc>, String>((ref, bon) {
  return ref
      .watch(firestoreProvider)
      .collection(Col.returns)
      .where('bonNumbers', arrayContains: bon)
      .snapshots()
      .map((s) => _parseAll(s, (d) => ReturnDoc.fromMap(d.id, d.data()))..sort((a, b) => b.date.compareTo(a.date)));
});

/// SOFICLEF agents seen before, most recent first.
final soficlefAgentsProvider = StreamProvider.autoDispose<List<SoficlefAgent>>((ref) {
  return ref
      .watch(firestoreProvider)
      .collection(Col.soficlefAgents)
      .orderBy('lastSeenAt', descending: true)
      .limit(30)
      .snapshots()
      .map((s) => _parseAll(s, (d) => SoficlefAgent.fromMap(d.data(), id: d.id)));
});

// ------------------------------------------------------------------- logs

/// History of one device, newest first.
final ticketLogsProvider = StreamProvider.autoDispose.family<List<LogEntry>, String>((ref, ticketId) {
  return ref
      .watch(firestoreProvider)
      .collection(Col.logs)
      .where('ticketIds', arrayContains: ticketId)
      .orderBy('at', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => _parseAll(s, (d) => LogEntry.fromMap(d.id, d.data())));
});

final recentLogsProvider = StreamProvider.autoDispose.family<List<LogEntry>, int>((ref, limit) {
  return ref
      .watch(firestoreProvider)
      .collection(Col.logs)
      .orderBy('at', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => _parseAll(s, (d) => LogEntry.fromMap(d.id, d.data())));
});

/// Filter of the activity journal. [uid] null = everybody; [actions] is a
/// comma-separated list of `LogAction` values, empty = every action (at most
/// 30, a Firestore `whereIn` limit; a string so the record stays a stable
/// family key); [from] / [to] are local days, both inclusive, null = open.
typedef JournalFilter = ({String? uid, String actions, DateTime? from, DateTime? to, int limit});

/// The journal, newest first, filtered in the query so [JournalFilter.limit]
/// applies to the filtered list (indexes: logs by.uid/action + at desc).
final journalProvider = StreamProvider.autoDispose.family<List<LogEntry>, JournalFilter>((ref, f) {
  _Q q = ref.watch(firestoreProvider).collection(Col.logs);
  if (f.uid != null) q = q.where('by.uid', isEqualTo: f.uid);
  final actions = f.actions.isEmpty ? const <String>[] : f.actions.split(',');
  if (actions.length == 1) q = q.where('action', isEqualTo: actions.single);
  if (actions.length > 1) q = q.where('action', whereIn: actions);
  final from = f.from, to = f.to;
  if (from != null) {
    q = q.where('at', isGreaterThanOrEqualTo: Timestamp.fromDate(DateTime(from.year, from.month, from.day)));
  }
  if (to != null) {
    q = q.where('at', isLessThan: Timestamp.fromDate(DateTime(to.year, to.month, to.day + 1)));
  }
  return q
      .orderBy('at', descending: true)
      .limit(f.limit)
      .snapshots()
      .map((s) => _parseAll(s, (d) => LogEntry.fromMap(d.id, d.data())));
});

/// Everyone who can appear in the journal, soft-deleted accounts included
/// (their lines stay), by name. Readable by every signed-in user.
final journalUsersProvider = StreamProvider.autoDispose<List<AppUser>>((ref) {
  return ref.watch(firestoreProvider).collection(Col.users).limit(200).snapshots().map((s) {
    final list = _parseAll(s, (d) => AppUser.fromMap(d.id, d.data()));
    return list..sort((a, b) => a.displayName.compareTo(b.displayName));
  });
});

// ------------------------------------------------------------------ users

/// Accounts for the admin page (soft-deleted ones hidden), by name. At most 200.
final userListProvider = StreamProvider.autoDispose<List<AppUser>>((ref) {
  return ref.watch(firestoreProvider).collection(Col.users).limit(200).snapshots().map((s) {
    final list = _parseAll(s, (d) => AppUser.fromMap(d.id, d.data())).where((u) => !u.deleted).toList();
    return list..sort((a, b) => a.displayName.compareTo(b.displayName));
  });
});
