/// Status of one device file (ticket). A ticket has exactly one status.
///
/// `wire` is the value stored in Firestore. Never store `name`.
enum TicketStatus {
  received('received'),
  atSoficlef('at_soficlef'),
  ready('ready'),
  exchange('exchange'),
  notRepaired('not_repaired'),
  hg('hg'),
  avoir('avoir'),
  toResend('to_resend'),
  delivered('delivered'),
  cancelled('cancelled');

  const TicketStatus(this.wire);
  final String wire;

  static TicketStatus fromWire(String v) =>
      values.firstWhere((s) => s.wire == v, orElse: () => throw ArgumentError('Unknown status: $v'));

  /// Back in the shop and waiting to be handed to the customer.
  bool get isHandover => const {ready, exchange, notRepaired, hg, avoir}.contains(this);

  /// Selected by default in the next shipment to SOFICLEF.
  bool get isToSend => this == received || this == toResend;
}

/// What is shown on screen. `missing` is not a stored status: it is
/// `at_soficlef` with `missing == true` (NO LIVRE).
enum DisplayStatus {
  received,
  atSoficlef,
  missing,
  ready,
  exchange,
  notRepaired,
  hg,
  avoir,
  toResend,
  delivered,
  cancelled;

  static DisplayStatus of(TicketStatus status, {required bool missing}) {
    if (status == TicketStatus.atSoficlef && missing) return DisplayStatus.missing;
    return DisplayStatus.values.byName(status.name);
  }
}

/// The six verdicts printed on the SOFICLEF return document.
/// `code` is shown exactly as printed, in both languages.
enum Verdict {
  repar('repar', 'REPAR', TicketStatus.ready),
  noRepar('norepar', 'NO REPAR', TicketStatus.notRepaired),
  hg('hg', 'H.G', TicketStatus.hg),
  avoir('avoir', 'AVOIR', TicketStatus.avoir),
  echange('echange', 'ÉCHANGE', TicketStatus.exchange),

  /// The device did not come back: it stays `at_soficlef` with `missing = true`.
  noLivre('nolivre', 'NO LIVRE', null);

  const Verdict(this.wire, this.code, this.resultStatus);
  final String wire;
  final String code;
  final TicketStatus? resultStatus;

  static Verdict fromWire(String v) =>
      values.firstWhere((s) => s.wire == v, orElse: () => throw ArgumentError('Unknown verdict: $v'));
}

/// The only allowed status changes. Everything else must be refused.
const Map<TicketStatus, Set<TicketStatus>> allowedTransitions = {
  TicketStatus.received: {TicketStatus.atSoficlef, TicketStatus.cancelled},
  TicketStatus.toResend: {TicketStatus.atSoficlef},
  TicketStatus.atSoficlef: {
    TicketStatus.ready,
    TicketStatus.exchange,
    TicketStatus.notRepaired,
    TicketStatus.hg,
    TicketStatus.avoir,
  },
  TicketStatus.ready: {TicketStatus.delivered, TicketStatus.toResend},
  TicketStatus.exchange: {TicketStatus.delivered},
  TicketStatus.notRepaired: {TicketStatus.delivered, TicketStatus.toResend},
  TicketStatus.hg: {TicketStatus.delivered, TicketStatus.toResend},
  TicketStatus.avoir: {TicketStatus.delivered},
  TicketStatus.delivered: {TicketStatus.toResend},
  TicketStatus.cancelled: {},
};

bool canTransition(TicketStatus from, TicketStatus to) => allowedTransitions[from]?.contains(to) ?? false;

/// Intervention types printed on the return document (stored as-is).
const List<String> interventions = [
  'MECANISME',
  'CARTE ELECTRONIQUE',
  'BATTERIE',
  'DEBLOCAGE TURBINE',
  'SANS CLEF',
  'AUTRE',
];
