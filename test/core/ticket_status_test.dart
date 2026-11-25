import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/models/ticket_status.dart';

const _legal = <(TicketStatus, TicketStatus)>{
  (TicketStatus.received, TicketStatus.atSoficlef),
  (TicketStatus.received, TicketStatus.cancelled),
  (TicketStatus.toResend, TicketStatus.atSoficlef),
  (TicketStatus.atSoficlef, TicketStatus.ready),
  (TicketStatus.atSoficlef, TicketStatus.exchange),
  (TicketStatus.atSoficlef, TicketStatus.notRepaired),
  (TicketStatus.atSoficlef, TicketStatus.hg),
  (TicketStatus.atSoficlef, TicketStatus.avoir),
  (TicketStatus.ready, TicketStatus.delivered),
  (TicketStatus.ready, TicketStatus.toResend),
  (TicketStatus.exchange, TicketStatus.delivered),
  (TicketStatus.notRepaired, TicketStatus.delivered),
  (TicketStatus.notRepaired, TicketStatus.toResend),
  (TicketStatus.hg, TicketStatus.delivered),
  (TicketStatus.hg, TicketStatus.toResend),
  (TicketStatus.avoir, TicketStatus.delivered),
  (TicketStatus.delivered, TicketStatus.toResend),
};

void main() {
  test('every legal transition is allowed and every other pair refused', () {
    for (final from in TicketStatus.values) {
      for (final to in TicketStatus.values) {
        expect(canTransition(from, to), _legal.contains((from, to)), reason: '${from.wire} -> ${to.wire}');
      }
    }
  });

  test('the table has an entry for every status', () {
    expect(allowedTransitions.keys.toSet(), TicketStatus.values.toSet());
  });

  test('cancelled is terminal, nothing goes back to received', () {
    expect(allowedTransitions[TicketStatus.cancelled], isEmpty);
    for (final from in TicketStatus.values) {
      expect(canTransition(from, TicketStatus.received), isFalse);
    }
  });

  test('wire round trip', () {
    for (final s in TicketStatus.values) {
      expect(TicketStatus.fromWire(s.wire), s);
    }
    expect(() => TicketStatus.fromWire('nope'), throwsArgumentError);
  });

  test('verdicts map to statuses reachable from at_soficlef', () {
    for (final v in Verdict.values) {
      final st = v.resultStatus;
      if (v == Verdict.noLivre) {
        expect(st, isNull);
      } else {
        expect(canTransition(TicketStatus.atSoficlef, st!), isTrue, reason: v.code);
      }
    }
  });

  test('display status: missing only for at_soficlef', () {
    expect(DisplayStatus.of(TicketStatus.atSoficlef, missing: true), DisplayStatus.missing);
    expect(DisplayStatus.of(TicketStatus.atSoficlef, missing: false), DisplayStatus.atSoficlef);
    expect(DisplayStatus.of(TicketStatus.ready, missing: true), DisplayStatus.ready);
  });
}
