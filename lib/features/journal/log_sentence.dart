import 'package:flutter/material.dart';

import '../../core/data/admin_delete.dart' show adminDeleteAction;
import '../../core/data/admin_edit.dart' show EditKind, adminEditAction;
import '../../core/data/customer_edit.dart' show customerUpdateAction;
import '../../core/models/soficlef_docs.dart';
import '../../core/models/ticket.dart';
import '../../core/models/ticket_status.dart' show DisplayStatus, Verdict;
import '../../core/widgets/status_pill.dart' show statusLabel;
import '../../l10n/app_localizations.dart';
import '../tickets/widgets/cycle_card.dart' show ltr;

String _s(Object? v) => v == null ? '' : '$v';

/// A count the services wrote as text or number, or [fallback] when absent.
int _count(String raw, int fallback) => int.tryParse(raw) ?? fallback;

/// `data.verdicts[ticketId]` is a wire string (or a map holding `verdict`).
Verdict? _verdictOf(Map<String, dynamic> data, String ticketId) {
  final raw = (data['verdicts'] as Map?)?[ticketId] ?? data['verdict'];
  final wire = raw is Map ? raw['verdict'] : raw;
  if (wire is! String) return null;
  try {
    return Verdict.fromWire(wire);
  } on ArgumentError {
    return null;
  }
}

/// One localized sentence per log action, built from `action` + `data` (the keys the
/// services write), falling back to the entity label when a field is missing.
///
/// Without [ticket] the sentence is for the activity journal: it follows the actor's
/// name ("a reçu 3 app. de …"). With [ticket] it is for that ticket's own timeline
/// and describes what happened to the device ("Envoyé à SOFICLEF · bon …").
/// An action nobody writes yet gets a neutral sentence, never the raw action string.
String logSentence(BuildContext context, LogEntry e, {Ticket? ticket}) {
  final l = AppLocalizations.of(context);
  final d = e.data;
  final inTicket = ticket != null;
  String pick(String key, [String fallback = '']) => _s(d[key]).isEmpty ? fallback : _s(d[key]);
  final label = e.entityLabel;
  final neutral = l.lNeutral(label).trim();

  switch (e.action) {
    case LogAction.receptionCreate:
      if (inTicket) return l.eRecv(ltr(pick('number', ticket.receptionNumber)));
      return l.lCreate(_count(pick('units'), e.ticketIds.length), pick('customer'), pick('number', label));
    case LogAction.customerCreate:
      return l.lCcreate(pick('name', label));
    case customerUpdateAction:
      return l.lCupdate(pick('name', label));
    case LogAction.shipmentCreate:
      final bon = pick('bonNumber', label);
      if (inTicket) {
        final cycle = ticket.cycles.where((c) => c.bonNumber == bon).map((c) => '${c.n}').firstOrNull ?? '?';
        return l.eSent(ltr(bon), cycle);
      }
      return l.lShip(bon, _count(pick('units'), e.ticketIds.length), pick('agent'));
    case LogAction.returnCreate:
      final doc = pick('docNumber', label);
      if (inTicket) {
        final v = _verdictOf(d, ticket.id);
        if (v == Verdict.noLivre) return l.eMissing(ltr(doc));
        return l.eRet(v?.code ?? '', ltr(doc));
      }
      final missing = pick('missing', '0');
      final received = pick(
        'received',
        '${(e.ticketIds.length - (int.tryParse(missing) ?? 0)).clamp(0, 1 << 30)}',
      );
      return l.lRet(doc, received, missing);
    case LogAction.ticketCheck:
      if (inTicket) return d['ok'] == true ? l.eCheckOk : l.eCheckKo;
      return d['ok'] == false ? l.lKo(label) : l.lOk(label);
    case LogAction.ticketResend:
      return inTicket ? l.eResend : l.lResend(label);
    case LogAction.ticketCancel:
      return inTicket ? l.eCancel : l.lCancel(label);
    case LogAction.ticketReopen:
      return inTicket ? l.eReopen : l.lReopen(label);
    case LogAction.ticketNotify:
      // No writer yet: only worded when the data says how.
      if (d['via'] == null) return neutral;
      final via = d['via'] == 'phone' ? l.viaPhone : l.viaWa;
      return inTicket ? l.eNotify(via) : l.lNotify(pick('customer', label), via);
    case LogAction.ticketDeliver:
      // No writer yet: only worded when the data says to whom.
      if (pick('to').isEmpty) return neutral;
      if (inTicket) {
        final mode = d['mode'] == 'shipped' ? l.modeShipped : l.modePickup;
        return l.eDeliver(pick('to'), mode);
      }
      return l.lDeliver(label, pick('to'));
    case LogAction.ticketUpdate:
      return l.lUpdate(label).trim();
    case LogAction.userCreate:
      return l.lUcreate(pick('displayName', label));
    case LogAction.userUpdate:
      return l.lUupdate(label);
    case LogAction.userDisable:
      return l.lUdisable(label);
    case LogAction.userEnable:
      return l.lUenable(label);
    case LogAction.userDelete:
      return l.lUdelete(label);
    case LogAction.authLogin:
      return l.lLogin;
    case adminDeleteAction:
      return l.hdLog(ltr(label));
    case adminEditAction:
      final ref = ltr(label);
      String status(String key) =>
          DisplayStatus.values.where((s) => s.name == d[key]).map((s) => statusLabel(l, s)).firstOrNull ?? pick(key, '?');
      String verdict(String key) =>
          Verdict.values.where((v) => v.wire == d[key]).map((v) => v.code).firstOrNull ?? pick(key, '?');
      return switch (d['kind']) {
        EditKind.deviceInfo => l.lEditDevice(ref),
        EditKind.deviceStatus => l.lEditStatus(ref, status('from'), status('to')),
        EditKind.bonHeader => l.lEditBon(ref),
        EditKind.bonAdd => l.lEditBonAdd(pick('units', '${e.ticketIds.length}'), ref),
        EditKind.bonRemove => l.lEditBonRemove(pick('units', '${e.ticketIds.length}'), ref),
        EditKind.returnHeader => l.lEditReturn(ref),
        EditKind.returnVerdict => l.lEditVerdict(ref, ltr(verdict('from')), ltr(verdict('to'))),
        _ => neutral,
      };
    default:
      return neutral;
  }
}
