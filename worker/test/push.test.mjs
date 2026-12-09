// node --test test/   (no network: Google, Firestore and FCM are faked)
import assert from 'node:assert/strict';
import { generateKeyPairSync } from 'node:crypto';
import { test } from 'node:test';

import { BATCH, decodeFields, run } from '../src/index.js';
import { messagesFor, sentences } from '../src/messages.js';

// ------------------------------------------------------------------ wording

test('reception, bon and return are worded like the journal', () => {
  const rec = sentences({
    action: 'reception.create',
    entity: { type: 'reception', id: 'r1', label: 'R26-0052' },
    ticketIds: ['a', 'b', 'c'],
    data: { number: 'R26-0052', customer: 'Lyes Kaci', units: 3 },
  });
  assert.equal(rec.fr, 'a reçu 3 appareils de Lyes Kaci · R26-0052');
  assert.equal(rec.ar, 'استلم 3 أجهزة من Lyes Kaci · R26-0052');

  const ship = sentences({
    action: 'shipment.create',
    entity: { label: 'B-1187' },
    data: { bonNumber: 'B-1187', units: 1, agent: 'Ahmed B' },
  });
  assert.equal(ship.fr, 'a remis le bon B-1187 (1 appareil) à Ahmed B');
  assert.equal(ship.ar, 'سلّم الوصل B-1187 (جهاز واحد) لـ Ahmed B');

  const ret = sentences({
    action: 'return.create',
    entity: { label: 'BR-77' },
    ticketIds: ['a', 'b', 'c'],
    data: { docNumber: 'BR-77', received: 2, missing: 1 },
  });
  assert.equal(ret.fr, 'a saisi le retour BR-77 : 2 reçus, 1 non livrés');
});

test('admin corrections that move a device are announced, the others are not', () => {
  const edit = (data, label = 'T26-0007') =>
    sentences({ action: 'admin.edit', entity: { type: 'ticket', id: 't1', label }, ticketIds: ['t1'], data });

  const status = edit({ kind: 'device.status', from: 'atSoficlef', to: 'ready', reason: 'x' });
  assert.equal(status.fr, 'a changé le statut de T26-0007 : Chez SOFICLEF → Prêt');
  assert.equal(status.ar, 'غيّر حالة T26-0007: عند SOFICLEF ← جاهز');

  assert.equal(edit({ kind: 'bon.add', bonNumber: '200', units: 2 }, '200').fr, 'a ajouté des appareils (2) au bon 200');
  assert.equal(edit({ kind: 'bon.remove', bonNumber: '200', units: 1 }, '200').fr, 'a retiré des appareils (1) du bon 200');

  const verdict = edit({ kind: 'return.verdict', from: 'repar', to: 'hg' });
  assert.equal(verdict.fr, 'a corrigé le verdict de T26-0007 : REPAR → H.G');
  assert.equal(edit({ kind: 'return.verdict', from: 'repar', to: 'repar' }), null);

  for (const kind of ['device.info', 'bon.header', 'return.header']) assert.equal(edit({ kind }), null);
});

test('Arabic counts', () => {
  const ar = (n) => sentences({ action: 'reception.create', data: { units: n, customer: 'X', number: 'N' } }).ar;
  assert.match(ar(1), /جهاز واحد/);
  assert.match(ar(2), /جهازين/);
  assert.match(ar(10), /10 أجهزة/);
  assert.match(ar(11), /11 جهازًا/);
  assert.match(ar(100), /100 جهاز /);
});

test('device actions', () => {
  const t = (action, data = {}) => sentences({ action, entity: { label: 'R26-0052-3' }, data });
  assert.equal(t('ticket.check', { ok: true }).fr, 'a testé R26-0052-3 : OK');
  assert.equal(t('ticket.check', { ok: false }).fr, 'a testé R26-0052-3 : en panne');
  assert.equal(t('ticket.resend').fr, 'a mis R26-0052-3 en renvoi');
  assert.equal(t('ticket.cancel').fr, 'a annulé R26-0052-3');
  assert.equal(t('ticket.reopen').fr, 'a rouvert R26-0052-3');
  assert.equal(t('ticket.notify', { via: 'phone' }).fr, 'a prévenu le client de R26-0052-3 (téléphone)');
  assert.equal(t('ticket.deliver', { to: 'Lyes Kaci' }).fr, 'a remis R26-0052-3 à Lyes Kaci');
});

test('logins, accounts, customers and corrections are not announced', () => {
  for (const action of ['auth.login', 'user.create', 'customer.create', 'customer.update', 'ticket.update', 'admin.delete']) {
    assert.equal(sentences({ action, entity: { label: 'x' } }), null, action);
    assert.deepEqual(messagesFor({ action }), []);
  }
});

test('one message per language, never to the person who did it', () => {
  const [ar, fr] = messagesFor({
    id: 'log1',
    action: 'ticket.resend',
    by: { uid: 'uid123', name: 'Karim' },
    entity: { type: 'ticket', id: 't9', label: 'R26-0052-3' },
    ticketIds: ['t9'],
  });
  assert.equal(ar.condition, "'islah_ar' in topics && !('islah_u_uid123' in topics)");
  assert.equal(fr.condition, "'islah_fr' in topics && !('islah_u_uid123' in topics)");
  assert.equal(fr.notification.title, 'Karim');
  assert.equal(fr.android.notification.channel_id, 'status_changes');
  assert.deepEqual(fr.data, {
    logId: 'log1',
    by: 'uid123',
    action: 'ticket.resend',
    entityType: 'ticket',
    entityId: 't9',
    ticketIds: 't9',
  });
});

test('Firestore values are decoded', () => {
  assert.deepEqual(
    decodeFields({
      action: { stringValue: 'x' },
      ticketIds: { arrayValue: { values: [{ stringValue: 'a' }] } },
      data: { mapValue: { fields: { units: { integerValue: '3' }, ok: { booleanValue: false }, note: { nullValue: null } } } },
      empty: { arrayValue: {} },
    }),
    { action: 'x', ticketIds: ['a'], data: { units: 3, ok: false, note: null }, empty: [] },
  );
});

// ------------------------------------------------------------------ one run

const { privateKey } = generateKeyPairSync('rsa', {
  modulusLength: 2048,
  privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
  publicKeyEncoding: { type: 'spki', format: 'pem' },
});
const env = {
  FIREBASE_SERVICE_ACCOUNT: JSON.stringify({
    project_id: 'demo',
    client_email: 'sa@demo.iam.gserviceaccount.com',
    private_key: privateKey,
    token_uri: 'https://oauth2.googleapis.com/token',
  }),
};
const NOW = new Date('2026-12-09T12:00:00Z');

const logDoc = (id, at, action, extra = {}) => ({
  document: {
    name: `projects/demo/databases/(default)/documents/logs/${id}`,
    fields: {
      at: { timestampValue: at },
      action: { stringValue: action },
      by: { mapValue: { fields: { uid: { stringValue: 'u1' }, name: { stringValue: 'Karim' } } } },
      entity: { mapValue: { fields: { type: { stringValue: 'ticket' }, id: { stringValue: id }, label: { stringValue: 'R26-0001-1' } } } },
      ticketIds: { arrayValue: { values: [{ stringValue: id }] } },
      data: { mapValue: { fields: extra } },
    },
  },
});

/** Fakes Google. `cursor` undefined = system/push does not exist. */
function fakeGoogle({ cursor, rows = [], fcmStatus = () => 200 }) {
  const calls = { fcm: [], saved: [], query: null };
  globalThis.fetch = async (url, init = {}) => {
    const u = String(url);
    const json = (body, status = 200) => new Response(JSON.stringify(body), { status });
    if (u.includes('oauth2.googleapis.com')) return json({ access_token: 'tok', expires_in: 3600 });
    if (u.endsWith('/system/push') && (init.method ?? 'GET') === 'GET') {
      return cursor === undefined ? json({}, 404) : json({ fields: { at: { timestampValue: cursor } } });
    }
    if (u.endsWith('/system/push') && init.method === 'PATCH') {
      calls.saved.push(JSON.parse(init.body).fields.at.timestampValue);
      return json({});
    }
    if (u.endsWith(':runQuery')) {
      calls.query = JSON.parse(init.body).structuredQuery;
      return json(rows.length ? rows : [{ readTime: 'x' }]);
    }
    if (u.includes('fcm.googleapis.com')) {
      const message = JSON.parse(init.body).message;
      calls.fcm.push(message);
      return json({}, fcmStatus(message, calls.fcm.length));
    }
    throw new Error(`unexpected request ${u}`);
  };
  return calls;
}

test('first run: starts from now and sends nothing', async () => {
  const calls = fakeGoogle({ cursor: undefined });
  const out = await run(env, NOW);
  assert.equal(out.first, true);
  assert.deepEqual(calls.saved, [NOW.toISOString()]);
  assert.equal(calls.fcm.length, 0);
});

test('nothing new: no write', async () => {
  const calls = fakeGoogle({ cursor: '2026-12-09T11:59:00Z' });
  const out = await run(env, NOW);
  assert.deepEqual(out, { sent: 0, skipped: 0 });
  assert.deepEqual(calls.saved, []);
  assert.equal(calls.query.limit, BATCH);
  assert.equal(calls.query.where.fieldFilter.value.timestampValue, '2026-12-09T11:59:00Z');
});

test('announces the status changes, skips the rest, moves the cursor', async () => {
  const calls = fakeGoogle({
    cursor: '2026-12-09T11:59:00Z',
    rows: [
      logDoc('t1', '2026-12-09T11:59:10Z', 'ticket.resend'),
      logDoc('l2', '2026-12-09T11:59:20Z', 'auth.login'),
      logDoc('t3', '2026-12-09T11:59:30Z', 'ticket.check', { ok: { booleanValue: false } }),
    ],
  });
  const out = await run(env, NOW);
  assert.deepEqual(out, { sent: 4, skipped: 1, handled: 3, found: 3 });
  assert.deepEqual(calls.fcm.map((m) => m.notification.body), [
    'حدّد R26-0001-1 لإعادة الإرسال',
    'a mis R26-0001-1 en renvoi',
    'جرّب R26-0001-1: ما زال معطلًا',
    'a testé R26-0001-1 : en panne',
  ]);
  assert.deepEqual(calls.saved, ['2026-12-09T11:59:30Z']);
});

test('old lines are not announced', async () => {
  const calls = fakeGoogle({
    cursor: '2026-12-09T10:00:00Z',
    rows: [logDoc('t1', '2026-12-09T10:30:00Z', 'ticket.resend'), logDoc('t2', '2026-12-09T11:58:00Z', 'ticket.resend')],
  });
  const out = await run(env, NOW);
  assert.equal(out.sent, 2);
  assert.equal(out.skipped, 1);
  assert.deepEqual(calls.saved, ['2026-12-09T11:58:00Z']);
});

test('FCM busy: stops there and tries that line again next time', async () => {
  const calls = fakeGoogle({
    cursor: '2026-12-09T11:59:00Z',
    rows: [logDoc('t1', '2026-12-09T11:59:10Z', 'ticket.resend'), logDoc('t2', '2026-12-09T11:59:20Z', 'ticket.resend')],
    fcmStatus: (_m, n) => (n >= 3 ? 503 : 200),
  });
  const out = await run(env, NOW);
  assert.equal(out.handled, 1);
  assert.deepEqual(calls.saved, ['2026-12-09T11:59:10Z']);
});

test('FCM busy between two lines of one transaction: both are tried again', async () => {
  const calls = fakeGoogle({
    cursor: '2026-12-09T11:59:00Z',
    rows: [logDoc('t1', '2026-12-09T11:59:10Z', 'ticket.resend'), logDoc('t2', '2026-12-09T11:59:10Z', 'ticket.resend')],
    fcmStatus: (_m, n) => (n >= 3 ? 503 : 200),
  });
  await run(env, NOW);
  assert.deepEqual(calls.saved, []);
});

test('a message FCM refuses does not block the queue', async () => {
  const calls = fakeGoogle({
    cursor: '2026-12-09T11:59:00Z',
    rows: [logDoc('t1', '2026-12-09T11:59:10Z', 'ticket.resend'), logDoc('t2', '2026-12-09T11:59:20Z', 'ticket.resend')],
    fcmStatus: (_m, n) => (n <= 2 ? 400 : 200),
  });
  const out = await run(env, NOW);
  assert.equal(out.sent, 2);
  assert.deepEqual(calls.saved, ['2026-12-09T11:59:20Z']);
});
