import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/queries.dart';
import 'package:islah/core/models/people.dart';
import 'package:islah/core/models/ticket.dart';
import 'package:islah/core/models/ticket_status.dart';

const _customer = CustomerSnap(
  id: 'c1',
  name: 'Kamel Touati',
  phone: '0558471266',
  hasWhatsapp: true,
  wilaya: 16,
  commune: 'El Harrach',
);

Ticket _t(String id, TicketStatus status, {bool missing = false, DateTime? sentAt, DateTime? returnedAt}) => Ticket(
      id: id,
      number: 'R26-0001-$id',
      receptionId: 'r1',
      receptionNumber: 'R26-0001',
      index: 1,
      status: status,
      missing: missing,
      customer: _customer,
      productRef: 'DCD-771',
      receivedAt: DateTime(2026, 9, 1),
      cycles: sentAt == null ? const [] : [Cycle(n: 1, bonNumber: 'B-1', sentAt: sentAt, returnedAt: returnedAt)],
    );

void main() {
  final now = DateTime(2026, 10, 20, 9);

  test('daysBetween counts calendar days and never goes negative', () {
    expect(daysBetween(DateTime(2026, 10, 19, 23, 50), DateTime(2026, 10, 20, 0, 5)), 1);
    expect(daysBetween(DateTime(2026, 10, 20, 8), DateTime(2026, 10, 20, 22)), 0);
    expect(daysBetween(DateTime(2026, 10, 21), DateTime(2026, 10, 20)), 0);
  });

  test('each device lands in the group that says what to do about it', () {
    final a = computeAlerts([
      _t('received', TicketStatus.received),
      _t('missing', TicketStatus.atSoficlef, missing: true, sentAt: DateTime(2026, 9, 1)),
      _t('hg', TicketStatus.hg, sentAt: DateTime(2026, 9, 1), returnedAt: DateTime(2026, 9, 10)),
      _t('resend', TicketStatus.toResend, sentAt: DateTime(2026, 9, 1), returnedAt: DateTime(2026, 9, 10)),
      _t('late', TicketStatus.atSoficlef, sentAt: DateTime(2026, 10, 5)), // 15 days
      _t('onTime', TicketStatus.atSoficlef, sentAt: DateTime(2026, 10, 6)), // 14 days: not late yet
      _t('unc', TicketStatus.ready, sentAt: DateTime(2026, 9, 1), returnedAt: DateTime(2026, 10, 12)), // 8 days
      _t('fresh', TicketStatus.exchange, sentAt: DateTime(2026, 9, 1), returnedAt: DateTime(2026, 10, 13)), // 7 days
      _t('delivered', TicketStatus.delivered, sentAt: DateTime(2026, 8, 1), returnedAt: DateTime(2026, 8, 10)),
    ], now: now);

    List<String> ids(List<Ticket> l) => [for (final t in l) t.id];
    expect(ids(a.missing), ['missing']);
    expect(ids(a.hg), ['hg']); // H.G has its own group, never "uncollected"
    expect(ids(a.resend), ['resend']);
    expect(ids(a.late), ['late']);
    expect(ids(a.uncollected), ['unc']);
    expect(a.total, 5);
  });

  test('thresholds come from the shop settings; the longest wait is listed first', () {
    final a = computeAlerts([
      _t('a', TicketStatus.atSoficlef, sentAt: DateTime(2026, 10, 14)),
      _t('b', TicketStatus.atSoficlef, sentAt: DateTime(2026, 10, 10)),
      _t('c', TicketStatus.avoir, sentAt: DateTime(2026, 9, 1), returnedAt: DateTime(2026, 10, 17)),
    ], now: now, thresholds: (lateAfterDays: 5, uncollectedAfterDays: 2));
    expect([for (final t in a.late) t.id], ['b', 'a']);
    expect([for (final t in a.uncollected) t.id], ['c']);
  });

  test('nothing to follow up', () {
    expect(computeAlerts([_t('x', TicketStatus.received)], now: now).total, 0);
  });
}
