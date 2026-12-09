// What a log line says in a notification, in Arabic and in French.
//
// Same wording as the activity journal of the app (lib/l10n/app_*.arb, keys
// lCreate, lShip, lRet, lOk, lKo, lResend, lCancel, lReopen, lNotify,
// lDeliver): the sentence follows the name of the person, which is the title
// of the notification. Only the actions that move a device are announced;
// logins, accounts and customers are not. Of the admin's corrections
// (admin.edit, keys lEditStatus, lEditBonAdd, lEditBonRemove, lEditVerdict)
// only those that change where a device stands are announced.

// DisplayStatus names (lib/core/models/ticket_status.dart) → the words of StatusPill.
const STATUS = {
  received: ['مستلم', 'Reçu'],
  atSoficlef: ['عند SOFICLEF', 'Chez SOFICLEF'],
  missing: ['لم يصل', 'Non livré'],
  ready: ['جاهز', 'Prêt'],
  exchange: ['جهاز بديل', 'Échangé'],
  notRepaired: ['لم يُصلَّح', 'Non réparé'],
  hg: ['خارج الضمان', 'Hors garantie'],
  avoir: ['أفوار', 'Avoir'],
  toResend: ['يُعاد إرساله', 'À renvoyer'],
  delivered: ['سُلِّم', 'Remis'],
  cancelled: ['ملغى', 'Annulé'],
};
// Verdict wire values → the codes printed on SOFICLEF's documents.
const VERDICT = { repar: 'REPAR', norepar: 'NO REPAR', hg: 'H.G', avoir: 'AVOIR', echange: 'ÉCHANGE', nolivre: 'NO LIVRE' };

const arUnits = (n) => {
  const m = n % 100;
  if (n === 0) return 'لا أجهزة';
  if (n === 1) return 'جهاز واحد';
  if (n === 2) return 'جهازين';
  if (m >= 3 && m <= 10) return `${n} أجهزة`;
  if (m >= 11) return `${n} جهازًا`;
  return `${n} جهاز`;
};
const frUnits = (n) => (n === 0 ? 'aucun appareil' : `${n} appareil${n > 1 ? 's' : ''}`);

const str = (v) => (v === null || v === undefined ? '' : String(v));
const count = (v, fallback) => {
  const n = parseInt(str(v), 10);
  return Number.isFinite(n) ? n : fallback;
};

/**
 * @param {{action: string, by?: {uid?: string, name?: string}, entity?: {type?: string, id?: string, label?: string},
 *          ticketIds?: string[], data?: Record<string, any>}} log
 * @returns {{ar: string, fr: string} | null} null when this action is not announced.
 */
export function sentences(log) {
  const d = log.data ?? {};
  const label = str(log.entity?.label);
  const ids = log.ticketIds ?? [];
  const pick = (key, fallback = '') => str(d[key]) || fallback;

  switch (log.action) {
    case 'reception.create': {
      const n = count(d.units, ids.length);
      const customer = pick('customer');
      const number = pick('number', label);
      return {
        ar: `استلم ${arUnits(n)} من ${customer} · ${number}`,
        fr: n === 0
          ? `n’a reçu aucun appareil de ${customer} · ${number}`
          : `a reçu ${frUnits(n)} de ${customer} · ${number}`,
      };
    }
    case 'shipment.create': {
      const n = count(d.units, ids.length);
      const bon = pick('bonNumber', label);
      const agent = pick('agent');
      return {
        ar: `سلّم الوصل ${bon} (${n === 2 ? 'جهازان' : arUnits(n)}) لـ ${agent}`,
        fr: `a remis le bon ${bon} (${frUnits(n)}) à ${agent}`,
      };
    }
    case 'return.create': {
      const doc = pick('docNumber', label);
      const missing = count(d.missing, 0);
      const received = count(d.received, Math.max(0, ids.length - missing));
      return {
        ar: `سجّل الإرجاع ${doc}: ${received} وصل، ${missing} لم يصل`,
        fr: `a saisi le retour ${doc} : ${received} reçus, ${missing} non livrés`,
      };
    }
    case 'ticket.check':
      return d.ok === false
        ? { ar: `جرّب ${label}: ما زال معطلًا`, fr: `a testé ${label} : en panne` }
        : { ar: `جرّب ${label}: يشتغل`, fr: `a testé ${label} : OK` };
    case 'ticket.resend':
      return { ar: `حدّد ${label} لإعادة الإرسال`, fr: `a mis ${label} en renvoi` };
    case 'ticket.cancel':
      return { ar: `ألغى ${label}`, fr: `a annulé ${label}` };
    case 'ticket.reopen':
      return { ar: `أعاد فتح ${label}`, fr: `a rouvert ${label}` };
    case 'ticket.notify': {
      const phone = d.via === 'phone';
      return {
        ar: `أبلغ زبون ${label} عبر ${phone ? 'الهاتف' : 'واتساب'}`,
        fr: `a prévenu le client de ${label} (${phone ? 'téléphone' : 'WhatsApp'})`,
      };
    }
    case 'ticket.deliver': {
      const to = pick('to');
      if (!to) return null;
      return { ar: `سلّم ${label} لـ ${to}`, fr: `a remis ${label} à ${to}` };
    }
    case 'admin.edit': {
      const n = count(d.units, ids.length);
      switch (d.kind) {
        case 'device.status': {
          const from = STATUS[d.from] ?? [pick('from', '?'), pick('from', '?')];
          const to = STATUS[d.to] ?? [pick('to', '?'), pick('to', '?')];
          return {
            ar: `غيّر حالة ${label}: ${from[0]} ← ${to[0]}`,
            fr: `a changé le statut de ${label} : ${from[1]} → ${to[1]}`,
          };
        }
        case 'bon.add':
          return {
            ar: `أضاف أجهزة (${n}) إلى الوصل ${label}`,
            fr: `a ajouté des appareils (${n}) au bon ${label}`,
          };
        case 'bon.remove':
          return {
            ar: `أخرج أجهزة (${n}) من الوصل ${label}`,
            fr: `a retiré des appareils (${n}) du bon ${label}`,
          };
        case 'return.verdict': {
          const from = VERDICT[d.from] ?? pick('from', '?');
          const to = VERDICT[d.to] ?? pick('to', '?');
          if (from === to) return null; // only the intervention was corrected
          return {
            ar: `صحّح قرار ${label}: ${from} ← ${to}`,
            fr: `a corrigé le verdict de ${label} : ${from} → ${to}`,
          };
        }
        default:
          return null; // device.info, bon.header, return.header: nothing moved
      }
    }
    default:
      return null;
  }
}

/** Topics of lib/features/push/push_notifications.dart. */
export const TOPIC = { ar: 'islah_ar', fr: 'islah_fr' };
export const userTopic = (uid) => `islah_u_${uid}`;

/** Android channel created by the app. */
export const CHANNEL_ID = 'status_changes';

/**
 * The FCM messages of one log line: one per language, to every phone of that
 * language except the phones of the person who did it.
 * @returns {object[]} `message` bodies of the FCM HTTP v1 API (empty when not announced).
 */
export function messagesFor(log) {
  const s = sentences(log);
  if (!s) return [];
  const uid = str(log.by?.uid);
  const name = str(log.by?.name) || 'S.A.V';
  // FCM data values are strings; the app turns them into a route (pushRoute).
  const data = {
    logId: str(log.id),
    by: uid,
    action: str(log.action),
    entityType: str(log.entity?.type),
    entityId: str(log.entity?.id),
    // A long list is useless to the app (it opens the order or the bon) and FCM limits the payload.
    ticketIds: (log.ticketIds ?? []).slice(0, 5).join(','),
  };
  const safeUid = /^[A-Za-z0-9_.~%-]+$/.test(uid);
  return ['ar', 'fr'].map((lang) => ({
    condition: safeUid ? `'${TOPIC[lang]}' in topics && !('${userTopic(uid)}' in topics)` : `'${TOPIC[lang]}' in topics`,
    notification: { title: name, body: s[lang] },
    data,
    android: { priority: 'HIGH', notification: { channel_id: CHANNEL_ID } },
  }));
}
