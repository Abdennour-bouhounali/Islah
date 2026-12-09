// Firestore security rules tests.
//
// Needs the Firestore emulator. From the repository root:
//   firebase emulators:exec --only firestore --project demo-islah "npm test --prefix rules-test"
// emulators:exec sets FIRESTORE_EMULATOR_HOST, which initializeTestEnvironment reads.
//
// The payloads below mirror what the services in lib/core/data/*_impl.dart
// write; a "legit" case that fails here means a service write would be refused.

import assert from 'node:assert/strict';
import { after, before, beforeEach, describe, it } from 'node:test';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';

import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  Bytes,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  increment,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';

const here = dirname(fileURLToPath(import.meta.url));
const rules = readFileSync(resolve(here, '../../firestore.rules'), 'utf8');

let env;

const USERS = {
  admin1: { role: 'admin', active: true, deleted: false },
  admin2: { role: 'admin', active: true, deleted: false },
  agent1: { role: 'agent', active: true, deleted: false },
  agent2: { role: 'agent', active: true, deleted: false },
  disabled1: { role: 'agent', active: false, deleted: false },
  deleted1: { role: 'agent', active: false, deleted: true },
};

const userDoc = (uid, u) => ({
  displayName: uid,
  username: uid,
  phone: '0550000000',
  role: u.role,
  active: u.active,
  deleted: u.deleted,
  lang: 'ar',
  createdAt: Timestamp.now(),
  createdBy: 'admin1',
});

const SENT = Timestamp.fromDate(new Date('2026-11-01T09:00:00Z'));
const cycle = (n, bonNumber, extra = {}) => ({
  n,
  bonNumber,
  sentAt: SENT,
  returnId: null,
  returnDocNumber: null,
  returnedAt: null,
  verdict: null,
  intervention: null,
  repairDate: null,
  shopCheck: null,
  shopCheckNote: null,
  ...extra,
});

const CUSTOMER = { id: 'c1', name: 'Kamel', phone: '0558471266', hasWhatsapp: true, wilaya: 16, commune: 'El Harrach' };

/** A ticket as reception_service_impl.dart creates it. */
const ticketDoc = (id, status, extra = {}) => ({
  number: 'R26-0001-1',
  receptionId: 'rec1',
  receptionNumber: 'R26-0001',
  index: 1,
  status,
  missing: false,
  customer: CUSTOMER,
  productRef: 'DCD-771',
  fault: null,
  photoIds: [],
  receivedAt: serverTimestamp(),
  cycles: [],
  cycleCount: 0,
  currentBon: null,
  shopCheck: null,
  search: ['r26-0001-1', 'r26-0001', '0001', '1', 'ka', 'kam'],
  createdBy: 'agent1',
  lastLogId: 'seedlog',
  updatedBy: 'admin1',
  updatedAt: Timestamp.now(),
  ...extra,
});

const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

/** log_writer.dart writeLog(): by = Actor.of(users doc).toMap(). */
const logLine = (uid, action, ticketIds = [], role = USERS[uid]?.role ?? 'agent') => ({
  at: serverTimestamp(),
  by: { uid, name: uid, role },
  action,
  entity: { type: 'ticket', id: ticketIds[0] ?? 'x', label: 'x' },
  ticketIds,
  data: {},
  changes: {},
});

const stamp = (uid, logId) => ({ lastLogId: logId, updatedBy: uid, updatedAt: serverTimestamp() });

/** One batch: a fresh log line + an update (or set) of each ticket. */
function ticketBatch(fs, uid, changesById, { action = 'ticket.update', set = false, logTickets } = {}) {
  const ids = Object.keys(changesById);
  const logRef = doc(collection(fs, 'logs'));
  const b = writeBatch(fs);
  b.set(logRef, logLine(uid, action, logTickets ?? ids));
  for (const id of ids) {
    const ref = doc(fs, 'tickets', id);
    const data = { ...changesById[id], ...stamp(uid, logRef.id) };
    if (set) b.set(ref, data);
    else b.update(ref, data);
  }
  return b.commit();
}

// Entering at_soficlef always comes with a new cycle on a bon listing the
// ticket (shipment_service_impl.dart); seeded bon B-0 lists the tickets that
// can be sent.
const SEND_FIELDS = {
  tReceived: { cycles: [cycle(1, 'B-0')], cycleCount: 1, currentBon: 'B-0', shopCheck: null, notifiedAt: null, notifiedVia: null },
  tToResend: {
    cycles: [cycle(1, 'B-1', { verdict: 'REPAR' }), cycle(2, 'B-0')],
    cycleCount: 2,
    currentBon: 'B-0',
    shopCheck: null,
    notifiedAt: null,
    notifiedVia: null,
  },
};

const move = (uid, id, status) =>
  ticketBatch(db(uid), uid, { [id]: { status, ...(status === 'at_soficlef' ? SEND_FIELDS[id] ?? {} : {}) } });

/** A legitimate change of tReceived, used to test the log-line checks alone. */
const CANCEL = { status: 'cancelled', cancelReason: 'client took it back' };

/**
 * A whole reception as reception_service_impl.dart writes it for a new
 * customer: log, counter, customer, phone index, reception, tickets.
 * `over` tweaks parts of it to build attacks.
 */
function receptionBatch(uid, count, over = {}) {
  const fs = db(uid);
  const logRef = doc(collection(fs, 'logs'));
  const customerLogRef = doc(collection(fs, 'logs'));
  const recRef = over.recRef ?? doc(collection(fs, 'receptions'));
  const number = over.number ?? 'R26-0005';
  const ids = over.ids ?? Array.from({ length: count }, (_, i) => `new-${i + 1}`);
  const b = writeBatch(fs);
  b.set(logRef, logLine(uid, 'reception.create', ids));
  if (over.counter !== false) b.update(doc(fs, 'counters/receptions-2026'), over.counter ?? { next: 6 });
  b.set(customerLogRef, { ...logLine(uid, 'customer.create', []), entity: { type: 'customer', id: 'c2', label: 'Nadia' } });
  b.set(doc(fs, 'customers/c2'), {
    name: 'Nadia', phone: '0770000000', hasWhatsapp: false, wilaya: 16, commune: 'Kouba', search: ['na'],
    receptionCount: 1, lastVisitAt: serverTimestamp(), createdAt: serverTimestamp(), createdBy: uid,
    updatedAt: serverTimestamp(), updatedBy: uid, lastLogId: customerLogRef.id,
  });
  b.set(doc(fs, 'customerPhones/0770000000'), { customerId: 'c2' });
  b.set(recRef, {
    number,
    customer: { ...CUSTOMER, id: 'c2', name: 'Nadia', phone: '0770000000' },
    lines: [{ ref: 'DCD-771', qty: count, fault: null, photoIds: [] }],
    ticketIds: over.recTicketIds ?? ids,
    counts: { received: count },
    createdAt: serverTimestamp(),
    createdBy: uid,
    ...stamp(uid, logRef.id),
    ...(over.reception ?? {}),
  });
  ids.forEach((id, i) =>
    b.set(doc(fs, 'tickets', id), {
      ...ticketDoc(id, 'received', {
        number: `${number}-${i + 1}`,
        receptionId: recRef.id,
        receptionNumber: number,
        index: i + 1,
        createdBy: uid,
      }),
      ...stamp(uid, logRef.id),
      ...(over.ticket ?? {}),
    }),
  );
  return b.commit();
}

before(async () => {
  env = await initializeTestEnvironment({ projectId: 'demo-islah', firestore: { rules } });
});

after(async () => {
  await env?.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const fs = ctx.firestore();
    for (const [uid, u] of Object.entries(USERS)) await setDoc(doc(fs, 'users', uid), userDoc(uid, u));
    const statuses = {
      tReceived: ['received', {}],
      tToResend: ['to_resend', { cycles: [cycle(1, 'B-1', { verdict: 'REPAR' })], cycleCount: 1 }],
      tAtSoficlef: ['at_soficlef', { cycles: [cycle(1, 'B-1')], cycleCount: 1, currentBon: 'B-1' }],
      tAtSoficlef2: [
        'at_soficlef',
        { cycles: [cycle(1, 'B-1', { verdict: 'HG' }), cycle(2, 'B-1')], cycleCount: 2, currentBon: 'B-1' },
      ],
      tReady: ['ready', { cycles: [cycle(1, 'B-1', { verdict: 'REPAR' })], cycleCount: 1, currentBon: 'B-1' }],
      tDelivered: ['delivered', { cycles: [cycle(1, 'B-1', { verdict: 'REPAR' })], cycleCount: 1 }],
      tCancelled: ['cancelled', {}],
      tHg: ['hg', { cycles: [cycle(1, 'B-1', { verdict: 'HG' })], cycleCount: 1 }],
      tExchange: ['exchange', { cycles: [cycle(1, 'B-1', { verdict: 'ECHANGE' })], cycleCount: 1 }],
    };
    for (const [id, [s, extra]] of Object.entries(statuses)) await setDoc(doc(fs, 'tickets', id), ticketDoc(id, s, extra));
    await setDoc(doc(fs, 'logs', 'seedlog'), {
      at: Timestamp.now(),
      by: { uid: 'agent2', name: 'agent2', role: 'agent' },
      action: 'ticket.update',
      ticketIds: ['tReceived'],
    });
    await setDoc(doc(fs, 'logs', 'ownOldLog'), {
      at: Timestamp.now(),
      by: { uid: 'agent1', name: 'agent1', role: 'agent' },
      action: 'ticket.update',
      ticketIds: ['tReceived'],
    });
    await setDoc(doc(fs, 'receptions', 'rec1'), {
      number: 'R26-0001',
      customer: CUSTOMER,
      lines: [{ ref: 'DCD-771', qty: 1, fault: null, photoIds: [] }],
      ticketIds: ['tReceived'],
      counts: { received: 1 },
      createdAt: Timestamp.now(),
      createdBy: 'admin1',
      lastLogId: 'seedlog',
      updatedBy: 'admin1',
      updatedAt: Timestamp.now(),
    });
    const bon = (bonNumber, ticketIds, extra = {}) => ({
      bonNumber,
      date: Timestamp.now(),
      agent: { id: 'a1', firstName: 'Said', lastName: 'K', phone: '0661000000' },
      lines: [{ ref: 'DCD-771', qty: ticketIds.length, ticketIds }],
      ticketIds,
      unitCount: ticketIds.length,
      returnedCount: 0,
      status: 'open',
      scanPhotoId: null,
      createdAt: Timestamp.now(),
      createdBy: 'admin1',
      lastLogId: 'seedlog',
      updatedBy: 'admin1',
      updatedAt: Timestamp.now(),
      ...extra,
    });
    await setDoc(doc(fs, 'shipments', 'B-1'), bon('B-1', ['tAtSoficlef']));
    await setDoc(doc(fs, 'shipments', 'B-0'), bon('B-0', ['tReceived', 'tToResend']));
    await setDoc(doc(fs, 'shipments', 'B-2X'), bon('B-2X', ['tAtSoficlef2', 'tX'], { returnedCount: 1 }));
    await setDoc(doc(fs, 'returns', 'r0'), {
      docNumber: 'RT-0', date: Timestamp.now(), agent: { id: 'a1', firstName: 'Said', lastName: 'K', phone: '' },
      bonNumbers: ['B-1'], units: [], unmatched: [], receivedCount: 0, missingCount: 0, scanPhotoId: null,
      createdAt: Timestamp.now(), createdBy: 'admin1', lastLogId: 'seedlog', updatedBy: 'admin1', updatedAt: Timestamp.now(),
    });
    await setDoc(doc(fs, 'customers', 'c1'), { name: 'Kamel', phone: '0558471266', createdAt: Timestamp.now(), createdBy: 'admin1' });
    await setDoc(doc(fs, 'customers', 'c5'), { name: 'Amel', phone: '0660000000' });
    await setDoc(doc(fs, 'customerPhones', '0558471266'), { customerId: 'c1' });
    await setDoc(doc(fs, 'counters', 'receptions-2026'), { next: 5 });
    await setDoc(doc(fs, 'settings', 'shop'), { name: 'Shop', lateAfterDays: 14 });
    await setDoc(doc(fs, 'photos', 'p1'), { bytes: Bytes.fromUint8Array(new Uint8Array(10)) });
  });
});

describe('unauthenticated', () => {
  it('cannot read or write anything', async () => {
    const fs = db(null);
    for (const path of [
      'users/admin1', 'tickets/tReceived', 'receptions/rec1', 'shipments/B-1', 'logs/seedlog',
      'customers/c1', 'customerPhones/0558471266', 'counters/receptions-2026', 'settings/shop', 'photos/p1',
    ]) {
      await assertFails(getDoc(doc(fs, path)));
    }
    await assertFails(setDoc(doc(fs, 'customers/c2'), { name: 'x' }));
    await assertFails(setDoc(doc(fs, 'logs/l1'), logLine('agent1', 'auth.login')));
    await assertFails(setDoc(doc(fs, 'users/x'), userDoc('x', USERS.agent1)));
  });

  it('an authenticated user without a users doc is denied', async () => {
    await assertFails(getDoc(doc(db('ghost'), 'tickets/tReceived')));
  });
});

describe('disabled / deleted users', () => {
  for (const uid of ['disabled1', 'deleted1']) {
    it(`${uid} can read only its own users doc`, async () => {
      const fs = db(uid);
      await assertSucceeds(getDoc(doc(fs, 'users', uid)));
      await assertFails(getDoc(doc(fs, 'users/admin1')));
      await assertFails(getDoc(doc(fs, 'tickets/tReceived')));
      await assertFails(getDocs(collection(fs, 'logs')));
      await assertFails(setDoc(doc(fs, 'customers/c9'), { name: 'x' }));
      await assertFails(move(uid, 'tReceived', 'cancelled'));
    });
  }
});

describe('users', () => {
  it('agent cannot create or modify accounts', async () => {
    const fs = db('agent1');
    await assertFails(setDoc(doc(fs, 'users/new1'), { ...userDoc('new1', USERS.agent1), createdBy: 'agent1' }));
    await assertFails(updateDoc(doc(fs, 'users/agent2'), { active: false }));
    await assertFails(updateDoc(doc(fs, 'users/agent1'), { role: 'admin' }));
    await assertFails(updateDoc(doc(fs, 'users/agent1'), { displayName: 'Me' }));
  });

  it('any user can change only their own lang', async () => {
    await assertSucceeds(updateDoc(doc(db('agent1'), 'users/agent1'), { lang: 'fr' }));
    await assertFails(updateDoc(doc(db('agent1'), 'users/agent1'), { lang: 'en' }));
    await assertFails(updateDoc(doc(db('agent1'), 'users/agent2'), { lang: 'fr' }));
  });

  it('admin can create, edit, disable and soft-delete other accounts', async () => {
    const fs = db('admin1');
    await assertSucceeds(
      setDoc(doc(fs, 'users/new1'), { ...userDoc('new1', USERS.agent1), username: 'karim.b', createdBy: 'admin1', createdAt: serverTimestamp() }),
    );
    await assertSucceeds(updateDoc(doc(fs, 'users/agent1'), { displayName: 'Yacine', role: 'admin' }));
    await assertSucceeds(updateDoc(doc(fs, 'users/agent2'), { active: false }));
    await assertSucceeds(updateDoc(doc(fs, 'users/admin2'), { deleted: true, active: false }));
  });

  it('admin create validation', async () => {
    const fs = db('admin1');
    await assertFails(setDoc(doc(fs, 'users/n2'), { ...userDoc('n2', USERS.agent1), username: 'Bad Name' }));
    await assertFails(setDoc(doc(fs, 'users/n3'), { ...userDoc('n3', USERS.agent1), role: 'root' }));
    await assertFails(setDoc(doc(fs, 'users/n4'), { ...userDoc('n4', USERS.agent1), createdBy: 'agent1' }));
    await assertFails(setDoc(doc(fs, 'users/n5'), { ...userDoc('n5', USERS.agent1), deleted: true, active: false }));
  });

  it('admin cannot change a username', async () => {
    await assertFails(updateDoc(doc(db('admin1'), 'users/agent1'), { username: 'other' }));
  });

  it('admin cannot disable, soft-delete or demote self', async () => {
    const fs = db('admin1');
    await assertFails(updateDoc(doc(fs, 'users/admin1'), { active: false }));
    await assertFails(updateDoc(doc(fs, 'users/admin1'), { deleted: true, active: false }));
    await assertFails(updateDoc(doc(fs, 'users/admin1'), { role: 'agent' }));
    await assertSucceeds(updateDoc(doc(fs, 'users/admin1'), { displayName: 'Chef', phone: '0551111111' }));
  });

  it('admin renames self with the log line signed with the old name (user_admin_impl.dart)', async () => {
    const fs = db('admin1');
    const b = writeBatch(fs);
    b.update(doc(fs, 'users/admin1'), { displayName: 'Chef' });
    b.set(doc(collection(fs, 'logs')), { ...logLine('admin1', 'user.update'), entity: { type: 'user', id: 'admin1', label: 'admin1' } });
    await assertSucceeds(b.commit());
  });

  it('a deleted account cannot be active', async () => {
    await assertFails(updateDoc(doc(db('admin1'), 'users/agent1'), { deleted: true }));
  });

  it('signed-in users can list users (username uniqueness check)', async () => {
    await assertSucceeds(getDocs(collection(db('agent1'), 'users')));
  });
});

describe('ticket writes need a log line', () => {
  it('update without any log line is denied', async () => {
    const fs = db('agent1');
    await assertFails(updateDoc(doc(fs, 'tickets/tReceived'), { ...CANCEL, ...stamp('agent1', 'nolog') }));
  });

  it('pointing at an existing log line (even own) is denied', async () => {
    const fs = db('agent1');
    await assertFails(updateDoc(doc(fs, 'tickets/tReceived'), { ...CANCEL, ...stamp('agent1', 'ownOldLog') }));
    await assertFails(updateDoc(doc(fs, 'tickets/tReceived'), { ...CANCEL, ...stamp('agent1', 'seedlog') }));
  });

  it("log line whose by.uid is someone else is denied", async () => {
    const fs = db('agent1');
    const logRef = doc(collection(fs, 'logs'));
    const b = writeBatch(fs);
    b.set(logRef, logLine('agent2', 'ticket.cancel', ['tReceived'], 'agent'));
    b.update(doc(fs, 'tickets/tReceived'), { ...CANCEL, ...stamp('agent1', logRef.id) });
    await assertFails(b.commit());
  });

  it('updatedBy must be the caller', async () => {
    const fs = db('agent1');
    const logRef = doc(collection(fs, 'logs'));
    const b = writeBatch(fs);
    b.set(logRef, logLine('agent1', 'ticket.cancel', ['tReceived']));
    b.update(doc(fs, 'tickets/tReceived'), { ...CANCEL, lastLogId: logRef.id, updatedBy: 'agent2', updatedAt: serverTimestamp() });
    await assertFails(b.commit());
  });

  it('log line must list the ticket', async () => {
    await assertFails(ticketBatch(db('agent1'), 'agent1', { tReceived: CANCEL }, { logTickets: ['other'] }));
  });

  it('proper log line succeeds (cancel, ticket_workflow_impl.dart)', async () => {
    await assertSucceeds(ticketBatch(db('agent1'), 'agent1', { tReceived: CANCEL }, { action: 'ticket.cancel' }));
  });
});

describe('ticket fields: only the workflow fields change', () => {
  const attacks = {
    number: 'R26-9999-1',
    index: 2,
    receptionId: 'rec2',
    receptionNumber: 'R26-9999',
    customer: { ...CUSTOMER, id: 'c9', name: 'Someone else', phone: '0770999999' },
    'customer.name': 'Someone else',
    productRef: 'DCD-791',
    fault: 'screen',
    photoIds: ['pX'],
    receivedAt: Timestamp.fromDate(new Date('2020-01-01')),
    createdBy: 'agent2',
    search: ['someone'],
    foo: 'bar',
  };
  for (const [field, value] of Object.entries(attacks)) {
    it(`${field} is immutable`, async () => {
      await assertFails(ticketBatch(db('agent1'), 'agent1', { tReady: { [field]: value } }));
      // The same change with a legitimate one next to it is still denied.
      await assertFails(ticketBatch(db('agent1'), 'agent1', { tAtSoficlef: { missing: true, [field]: value } }));
    });
  }

  it('missing only on at_soficlef, and must be a bool', async () => {
    await assertFails(ticketBatch(db('agent1'), 'agent1', { tReady: { missing: true } }));
    await assertFails(ticketBatch(db('agent1'), 'agent1', { tAtSoficlef: { missing: 'yes' } }));
    await assertSucceeds(ticketBatch(db('agent1'), 'agent1', { tAtSoficlef: { missing: true } }));
  });

  it('cancelReason only together with the cancel', async () => {
    await assertFails(ticketBatch(db('agent1'), 'agent1', { tReady: { cancelReason: 'x' } }));
    await assertFails(ticketBatch(db('agent1'), 'agent1', { tReceived: { status: 'cancelled', cancelReason: 3 } }));
  });

  it('currentBon only changes when the ticket is sent', async () => {
    await assertFails(ticketBatch(db('agent1'), 'agent1', { tAtSoficlef: { currentBon: 'B-0' } }));
  });

  it('phase-2 fields (notify / deliver) are allowed', async () => {
    await assertSucceeds(
      ticketBatch(db('agent1'), 'agent1', { tReady: { notifiedAt: serverTimestamp(), notifiedVia: 'whatsapp' } }, { action: 'ticket.notify' }),
    );
    await assertSucceeds(
      ticketBatch(
        db('agent1'),
        'agent1',
        { tReady: { status: 'delivered', outcome: 'ready', delivery: { at: serverTimestamp(), to: 'Kamel' } } },
        { action: 'ticket.deliver' },
      ),
    );
  });
});

describe('ticket cycles: append-or-edit-last', () => {
  it('send: received -> at_soficlef with exactly one new cycle on a bon listing the ticket', async () => {
    await assertSucceeds(move('agent1', 'tReceived', 'at_soficlef'));
  });

  it('send: to_resend -> at_soficlef appends cycle 2, cycle 1 untouched', async () => {
    await assertSucceeds(move('agent1', 'tToResend', 'at_soficlef'));
  });

  it('entering at_soficlef without a new cycle is denied', async () => {
    await assertFails(ticketBatch(db('agent1'), 'agent1', { tReceived: { status: 'at_soficlef', currentBon: 'B-0' } }));
  });

  it('two new cycles at once are denied', async () => {
    await assertFails(
      ticketBatch(db('agent1'), 'agent1', {
        tReceived: { ...SEND_FIELDS.tReceived, status: 'at_soficlef', cycles: [cycle(1, 'B-0'), cycle(2, 'B-0')], cycleCount: 2 },
      }),
    );
  });

  it('a new cycle on a bon that does not list the ticket is denied', async () => {
    await assertFails(
      ticketBatch(db('agent1'), 'agent1', {
        tReceived: { ...SEND_FIELDS.tReceived, status: 'at_soficlef', cycles: [cycle(1, 'B-1')], currentBon: 'B-1' },
      }),
    );
  });

  it('a new cycle with the wrong n or another bon than currentBon is denied', async () => {
    await assertFails(
      ticketBatch(db('agent1'), 'agent1', { tReceived: { ...SEND_FIELDS.tReceived, status: 'at_soficlef', cycles: [cycle(3, 'B-0')] } }),
    );
    await assertFails(
      ticketBatch(db('agent1'), 'agent1', { tReceived: { ...SEND_FIELDS.tReceived, status: 'at_soficlef', currentBon: 'B-1' } }),
    );
  });

  it('cycleCount must match cycles', async () => {
    await assertFails(
      ticketBatch(db('agent1'), 'agent1', { tReceived: { ...SEND_FIELDS.tReceived, status: 'at_soficlef', cycleCount: 5 } }),
    );
  });

  it('adding a cycle without being sent is denied', async () => {
    await assertFails(
      ticketBatch(db('agent1'), 'agent1', { tReady: { cycles: [cycle(1, 'B-1', { verdict: 'REPAR' }), cycle(2, 'B-1')] } }),
    );
  });

  it('cycles never shrink', async () => {
    await assertFails(ticketBatch(db('agent1'), 'agent1', { tAtSoficlef: { cycles: [] } }));
    await assertFails(ticketBatch(db('agent1'), 'agent1', { tAtSoficlef2: { cycles: [cycle(2, 'B-1')] } }));
  });

  it('an older cycle cannot be rewritten', async () => {
    await assertFails(
      ticketBatch(db('agent1'), 'agent1', { tAtSoficlef2: { cycles: [cycle(1, 'B-1', { verdict: 'REPAR' }), cycle(2, 'B-1')] } }),
    );
  });

  it("the last cycle's identity (n, bon, sentAt) cannot change", async () => {
    await assertFails(ticketBatch(db('agent1'), 'agent1', { tAtSoficlef: { cycles: [cycle(1, 'B-9')] } }));
    await assertFails(
      ticketBatch(db('agent1'), 'agent1', { tAtSoficlef: { cycles: [{ ...cycle(1, 'B-1'), sentAt: Timestamp.now() }] } }),
    );
  });

  it('return: verdict on the last cycle + status change (return_service_impl.dart)', async () => {
    await assertSucceeds(
      ticketBatch(
        db('agent1'),
        'agent1',
        {
          tAtSoficlef2: {
            status: 'ready',
            cycles: [
              cycle(1, 'B-1', { verdict: 'HG' }),
              cycle(2, 'B-1', { verdict: 'REPAR', intervention: 'moteur', returnId: 'r9', returnDocNumber: 'RT-9', returnedAt: SENT }),
            ],
          },
        },
        { action: 'return.create' },
      ),
    );
  });

  it('return NO LIVRE: verdict on the last cycle + missing (return_service_impl.dart)', async () => {
    await assertSucceeds(
      ticketBatch(
        db('agent1'),
        'agent1',
        { tAtSoficlef: { missing: true, cycles: [cycle(1, 'B-1', { verdict: 'NO_LIVRE', returnId: 'r9', returnDocNumber: 'RT-9' })] } },
        { action: 'return.create' },
      ),
    );
  });

  it('shop check ok / ko (ticket_workflow_impl.dart)', async () => {
    await assertSucceeds(
      ticketBatch(
        db('agent1'),
        'agent1',
        { tReady: { shopCheck: 'ok', cycles: [cycle(1, 'B-1', { verdict: 'REPAR', shopCheck: 'ok' })] } },
        { action: 'ticket.check' },
      ),
    );
  });
});

describe('ticket status transitions', () => {
  const legal = [
    ['tReceived', 'at_soficlef'],
    ['tReceived', 'cancelled'],
    ['tToResend', 'at_soficlef'],
    ['tAtSoficlef', 'ready'],
    ['tAtSoficlef', 'hg'],
    ['tReady', 'delivered'],
    ['tReady', 'to_resend'],
    ['tHg', 'to_resend'],
    ['tExchange', 'delivered'],
    ['tDelivered', 'to_resend'],
  ];
  const illegal = [
    ['tAtSoficlef', 'delivered'],
    ['tDelivered', 'at_soficlef'],
    ['tReceived', 'ready'],
    ['tCancelled', 'received'],
    ['tExchange', 'to_resend'],
    ['tReady', 'bogus'],
  ];
  for (const [id, to] of legal) {
    it(`${id} -> ${to} allowed`, async () => assertSucceeds(move('agent1', id, to)));
  }
  for (const [id, to] of illegal) {
    it(`${id} -> ${to} denied`, async () => assertFails(move('agent1', id, to)));
  }

  it('unchanged status allowed (NO LIVRE: at_soficlef + missing)', async () => {
    await assertSucceeds(ticketBatch(db('agent1'), 'agent1', { tAtSoficlef: { missing: true } }));
  });
});

describe('ticket create', () => {
  it('a 50-ticket reception in one batch succeeds (access-call limits)', async () => {
    await assertSucceeds(receptionBatch('agent1', 50));
  });

  it('new tickets must start as received, not missing, without cycles', async () => {
    await assertFails(receptionBatch('agent1', 2, { ticket: { status: 'ready' } }));
    await assertFails(receptionBatch('agent1', 2, { ticket: { missing: true } }));
    await assertFails(receptionBatch('agent1', 2, { ticket: { cycles: [cycle(1, 'B-1')], cycleCount: 1 } }));
    await assertFails(receptionBatch('agent1', 2, { ticket: { currentBon: 'B-1' } }));
  });

  it('createdBy, receivedAt and the key types are checked', async () => {
    await assertFails(receptionBatch('agent1', 2, { ticket: { createdBy: 'agent2' } }));
    await assertFails(receptionBatch('agent1', 2, { ticket: { receivedAt: Timestamp.fromDate(new Date('2020-01-01')) } }));
    await assertFails(receptionBatch('agent1', 2, { ticket: { customer: 'Kamel' } }));
    await assertFails(receptionBatch('agent1', 2, { ticket: { foo: 1 } }));
  });

  it('the number is <receptionNumber>-<index>', async () => {
    await assertFails(receptionBatch('agent1', 2, { ticket: { number: 'R26-0005-99' } }));
  });

  it('a ticket of a reception that does not exist / does not list it is denied', async () => {
    // Ticket alone, pointing at the existing reception rec1 (which does not list it).
    await assertFails(
      ticketBatch(db('agent1'), 'agent1', { tNew: ticketDoc('tNew', 'received', { receivedAt: serverTimestamp() }) }, { set: true, action: 'reception.create' }),
    );
    // Ticket pointing at a reception that does not exist.
    await assertFails(
      ticketBatch(
        db('agent1'),
        'agent1',
        { tNew: ticketDoc('tNew', 'received', { receptionId: 'nope' }) },
        { set: true, action: 'reception.create' },
      ),
    );
    // Reception that lists fewer tickets than are written.
    await assertFails(receptionBatch('agent1', 3, { recTicketIds: ['new-1', 'new-2'] }));
  });
});

describe('logs', () => {
  it('create needs by.uid = caller, role = caller role, at = server time', async () => {
    const fs = db('agent1');
    await assertSucceeds(setDoc(doc(fs, 'logs/a'), logLine('agent1', 'auth.login')));
    await assertFails(setDoc(doc(fs, 'logs/b'), logLine('agent2', 'auth.login')));
    await assertFails(setDoc(doc(fs, 'logs/c'), logLine('agent1', 'auth.login', [], 'admin')));
    await assertFails(setDoc(doc(fs, 'logs/d'), { ...logLine('agent1', 'auth.login'), at: Timestamp.now() }));
  });

  it('the login line of session_controller.dart (no changes field) is accepted', async () => {
    const { changes, ...line } = logLine('agent1', 'auth.login');
    await assertSucceeds(setDoc(doc(db('agent1'), 'logs/login'), line));
  });

  it("by.name must be the caller's displayName, by has exactly uid/name/role", async () => {
    const fs = db('agent1');
    await assertFails(setDoc(doc(fs, 'logs/n1'), { ...logLine('agent1', 'auth.login'), by: { uid: 'agent1', name: 'Hamouda', role: 'agent' } }));
    await assertFails(
      setDoc(doc(fs, 'logs/n2'), { ...logLine('agent1', 'auth.login'), by: { uid: 'agent1', name: 'agent1', role: 'agent', x: 1 } }),
    );
    await assertFails(setDoc(doc(fs, 'logs/n3'), { ...logLine('agent1', 'auth.login'), by: { uid: 'agent1', role: 'agent' } }));
    await assertFails(setDoc(doc(fs, 'logs/n4'), { ...logLine('agent1', 'auth.login'), extra: 'padding' }));
  });

  it('action must be a LogAction value', async () => {
    const fs = db('agent1');
    await assertFails(setDoc(doc(fs, 'logs/x1'), logLine('agent1', 'ticket.hack')));
    await assertFails(setDoc(doc(fs, 'logs/x2'), logLine('agent1', 'auth.login ')));
    await assertFails(setDoc(doc(fs, 'logs/x3'), { ...logLine('agent1', 'auth.login'), action: 3 }));
  });

  it('only admins write user.* lines', async () => {
    await assertFails(setDoc(doc(db('agent1'), 'logs/e'), logLine('agent1', 'user.create')));
    await assertFails(setDoc(doc(db('agent1'), 'logs/e2'), logLine('agent1', 'user.disable')));
    await assertSucceeds(setDoc(doc(db('admin1'), 'logs/f'), logLine('admin1', 'user.create')));
    await assertSucceeds(setDoc(doc(db('admin1'), 'logs/f2'), logLine('admin1', 'user.disable')));
  });

  it('"user.disable\\n" (pattern bypass) is denied for an agent', async () => {
    await assertFails(setDoc(doc(db('agent1'), 'logs/g'), logLine('agent1', 'user.disable\n')));
    await assertFails(setDoc(doc(db('agent1'), 'logs/g2'), logLine('agent1', 'User.disable')));
  });

  it('update and delete denied, even for admin and the author', async () => {
    for (const uid of ['agent2', 'admin1']) {
      const fs = db(uid);
      await assertFails(updateDoc(doc(fs, 'logs/seedlog'), { action: 'x' }));
      await assertFails(deleteDoc(doc(fs, 'logs/seedlog')));
    }
  });

  it('signed-in users read logs', async () => {
    await assertSucceeds(getDocs(collection(db('agent1'), 'logs')));
  });
});

describe('deletes: admin only, never the journal', () => {
  const deletable = [
    'users/agent1', 'tickets/tReceived', 'receptions/rec1', 'shipments/B-1', 'customers/c1',
    'customerPhones/0558471266', 'photos/p1', 'returns/r0', 'soficlefAgents/a1', 'productRefs/DCD-771',
  ];

  it('an agent cannot delete anything', async () => {
    const fs = db('agent1');
    for (const path of [...deletable, 'logs/seedlog', 'counters/receptions-2026', 'settings/shop']) {
      await assertFails(deleteDoc(doc(fs, path)));
    }
  });

  it('the admin can delete data, but not the journal, the counters, the settings or their own account', async () => {
    const fs = db('admin1');
    for (const path of ['logs/seedlog', 'counters/receptions-2026', 'settings/shop', 'users/admin1']) {
      await assertFails(deleteDoc(doc(fs, path)));
    }
    for (const path of deletable) {
      await assertSucceeds(deleteDoc(doc(fs, path)));
    }
  });

  it('only the admin may write an admin.delete log line', async () => {
    await assertFails(setDoc(doc(db('agent1'), 'logs/del1'), { ...logLine('agent1', 'admin.delete'), at: serverTimestamp() }));
    await assertSucceeds(setDoc(doc(db('admin1'), 'logs/del2'), { ...logLine('admin1', 'admin.delete'), at: serverTimestamp() }));
  });

  it('a deletion may take a device out of its order and bon, logged as admin.delete', async () => {
    const fs = db('admin1');
    const logRef = doc(collection(fs, 'logs'));
    const b = writeBatch(fs);
    b.set(logRef, logLine('admin1', 'admin.delete', ['tReady']));
    b.update(doc(fs, 'shipments/B-1'), {
      ticketIds: ['tAt'], lines: [], unitCount: 1, returnedCount: 0, status: 'open', ...stamp('admin1', logRef.id),
    });
    b.delete(doc(fs, 'tickets/tReady'));
    await assertSucceeds(b.commit());

    // The same change by an agent, or logged as something else, is refused.
    const fa = db('agent1');
    const agentLog = doc(collection(fa, 'logs'));
    const b2 = writeBatch(fa);
    b2.set(agentLog, logLine('agent1', 'ticket.update', []));
    b2.update(doc(fa, 'shipments/B-1'), { ticketIds: [], unitCount: 0, ...stamp('agent1', agentLog.id) });
    await assertFails(b2.commit());
  });
});

describe('admin corrections (admin_edit.dart)', () => {
  /** One batch by `uid`: a log line with `action`, then `write(batch, fs, stamp)`. */
  const corrected = (uid, action, write, ticketIds = []) => {
    const fs = db(uid);
    const logRef = doc(collection(fs, 'logs'));
    const b = writeBatch(fs);
    b.set(logRef, logLine(uid, action, ticketIds));
    write(b, fs, stamp(uid, logRef.id));
    return b.commit();
  };

  it('only the admin may write an admin.edit log line', async () => {
    await assertFails(setDoc(doc(db('agent1'), 'logs/e1'), logLine('agent1', 'admin.edit')));
    await assertSucceeds(setDoc(doc(db('admin1'), 'logs/e2'), logLine('admin1', 'admin.edit')));
  });

  const INFO = { productRef: 'DCD-800', fault: 'moteur', photoIds: ['p1'], search: ['dcd-800'] };

  it('the admin corrects a device: reference, fault, photos', async () => {
    const write = (b, fs, st) => b.update(doc(fs, 'tickets/tReceived'), { ...INFO, ...st });
    await assertFails(corrected('agent1', 'ticket.update', write, ['tReceived']));
    await assertFails(corrected('admin1', 'ticket.update', write, ['tReceived']));
    await assertSucceeds(corrected('admin1', 'admin.edit', write, ['tReceived']));
  });

  it('the admin puts a device in any status, outside the table', async () => {
    // received -> ready, and cancelled -> received, are not in the table.
    const ready = (b, fs, st) => b.update(doc(fs, 'tickets/tReceived'), { status: 'ready', ...st });
    await assertFails(corrected('admin1', 'ticket.update', ready, ['tReceived']));
    await assertSucceeds(corrected('admin1', 'admin.edit', ready, ['tReceived']));
    await assertSucceeds(
      corrected('admin1', 'admin.edit', (b, fs, st) =>
        b.update(doc(fs, 'tickets/tCancelled'), { status: 'received', cancelReason: null, ...st })),
    );
    // Taking a device out of a bon removes its last cycle.
    await assertSucceeds(
      corrected('admin1', 'admin.edit', (b, fs, st) =>
        b.update(doc(fs, 'tickets/tAtSoficlef'), { status: 'received', cycles: [], cycleCount: 0, currentBon: null, ...st })),
    );
  });

  it('a correction keeps the device well-formed and its identity', async () => {
    const bad = (fields) =>
      assertFails(corrected('admin1', 'admin.edit', (b, fs, st) => b.update(doc(fs, 'tickets/tReceived'), { ...fields, ...st })));
    await bad({ number: 'R26-0001-9' });
    await bad({ receptionId: 'rec2' });
    await bad({ customer: { ...CUSTOMER, name: 'X' } });
    await bad({ status: 'lost' });
    await bad({ status: 'ready', missing: true });
    await bad({ productRef: '' });
    await bad({ cycles: [cycle(1, 'B-1')], cycleCount: 0 });
  });

  it('an agent cannot correct, even with an admin.edit log line of their own', async () => {
    const fs = db('agent1');
    const logRef = doc(collection(fs, 'logs'));
    const b = writeBatch(fs);
    b.set(logRef, logLine('agent1', 'admin.edit', ['tReceived']));
    b.update(doc(fs, 'tickets/tReceived'), { ...INFO, ...stamp('agent1', logRef.id) });
    await assertFails(b.commit());
  });

  it('the order follows: lines and counters only', async () => {
    const lines = [{ ref: 'DCD-800', qty: 1, fault: 'moteur', photoIds: [] }];
    await assertSucceeds(
      corrected('admin1', 'admin.edit', (b, fs, st) => b.update(doc(fs, 'receptions/rec1'), { lines, ...st })),
    );
    // (Other lines than the admin just wrote: the same value would change nothing.)
    await assertFails(
      corrected('agent1', 'ticket.update', (b, fs, st) => b.update(doc(fs, 'receptions/rec1'), { lines: [], ...st })),
    );
    await assertFails(
      corrected('admin1', 'admin.edit', (b, fs, st) => b.update(doc(fs, 'receptions/rec1'), { number: 'R26-0009', ...st })),
    );
  });

  it('the admin corrects a bon: date, agent, devices', async () => {
    const grown = {
      date: Timestamp.fromDate(new Date('2026-11-05T09:00:00Z')),
      agent: { id: 'a2', firstName: 'Samir', lastName: 'H', phone: '' },
      ticketIds: ['tAtSoficlef', 'tReceived'],
      lines: [{ ref: 'DCD-771', qty: 2, ticketIds: ['tAtSoficlef', 'tReceived'] }],
      unitCount: 2,
      returnedCount: 0,
      status: 'open',
    };
    const write = (fields) => (b, fs, st) => b.update(doc(fs, 'shipments/B-1'), { ...fields, ...st });
    await assertFails(corrected('agent1', 'ticket.update', write(grown)));
    await assertFails(corrected('admin1', 'shipment.create', write(grown)));
    // Counters must stay true to the list.
    await assertFails(corrected('admin1', 'admin.edit', write({ ...grown, unitCount: 5 })));
    await assertFails(corrected('admin1', 'admin.edit', write({ ...grown, returnedCount: 2, status: 'open' })));
    await assertFails(corrected('admin1', 'admin.edit', write({ ...grown, ticketIds: [], lines: [], unitCount: 0, status: 'closed' })));
    await assertFails(corrected('admin1', 'admin.edit', write({ ...grown, createdBy: 'admin2' })));
    await assertSucceeds(corrected('admin1', 'admin.edit', write(grown)));
  });

  it('the admin renumbers a bon: written under the new number, the old one deleted', async () => {
    let old;
    await env.withSecurityRulesDisabled(async (ctx) => {
      old = (await getDoc(doc(ctx.firestore(), 'shipments/B-2X'))).data();
    });
    const moved = (number) => (b, fs, st) => {
      b.set(doc(fs, 'shipments', number), { ...old, bonNumber: number, ...st });
      b.delete(doc(fs, 'shipments/B-2X'));
      b.update(doc(fs, 'tickets/tAtSoficlef2'), {
        cycles: [cycle(1, 'B-1', { verdict: 'HG' }), cycle(2, number)], currentBon: number, ...st,
      });
    };
    await assertFails(corrected('agent1', 'ticket.update', moved('B-9')));
    await assertSucceeds(corrected('admin1', 'admin.edit', moved('B-9')));
    // The document must carry its own number.
    await assertFails(
      corrected('admin1', 'admin.edit', (b, fs, st) => b.set(doc(fs, 'shipments/B-10'), { ...old, bonNumber: 'B-11', ...st })),
    );
  });

  it('the admin corrects a return document', async () => {
    const fixed = {
      docNumber: 'RT-9',
      date: Timestamp.fromDate(new Date('2026-11-22T09:00:00Z')),
      units: [{ ticketId: 'tReady', bonNumber: 'B-1', ref: 'DCD-771', verdict: 'norepar', intervention: null }],
      receivedCount: 1,
      missingCount: 0,
    };
    const write = (fields) => (b, fs, st) => b.update(doc(fs, 'returns/r0'), { ...fields, ...st });
    await assertFails(corrected('agent1', 'ticket.update', write(fixed)));
    await assertFails(corrected('admin1', 'return.create', write(fixed)));
    await assertFails(corrected('admin1', 'admin.edit', write({ ...fixed, missingCount: 3 })));
    await assertFails(corrected('admin1', 'admin.edit', write({ ...fixed, docNumber: '' })));
    await assertFails(corrected('admin1', 'admin.edit', write({ ...fixed, createdBy: 'admin2' })));
    await assertSucceeds(corrected('admin1', 'admin.edit', write(fixed)));
  });
});

describe('receptions', () => {
  it('reception without log line is denied', async () => {
    await assertFails(
      setDoc(doc(db('agent1'), 'receptions/rec9'), { number: 'R26-0009', createdBy: 'agent1', ...stamp('agent1', 'nolog') }),
    );
  });

  it('the number must be taken from the counter in the same write', async () => {
    // Counter not advanced: the number would be issued twice.
    await assertFails(receptionBatch('agent1', 1, { counter: false, number: 'R26-0004' }));
    // Counter advanced, but the number is not the one it handed out.
    await assertFails(receptionBatch('agent1', 1, { number: 'R26-0001' }));
    await assertFails(receptionBatch('agent1', 1, { number: 'R26-0006' }));
    await assertFails(receptionBatch('agent1', 1, { number: 'X26-0005' }));
  });

  it('first reception of a year creates the counter with next = 2', async () => {
    const fs = db('agent1');
    const logRef = doc(collection(fs, 'logs'));
    const recRef = doc(collection(fs, 'receptions'));
    const b = writeBatch(fs);
    b.set(logRef, logLine('agent1', 'reception.create', ['y1']));
    b.set(doc(fs, 'counters/receptions-2027'), { next: 2 });
    b.set(recRef, {
      number: 'R27-0001', customer: CUSTOMER, lines: [], ticketIds: ['y1'], counts: { received: 1 },
      createdAt: serverTimestamp(), createdBy: 'agent1', ...stamp('agent1', logRef.id),
    });
    b.set(doc(fs, 'tickets/y1'), {
      ...ticketDoc('y1', 'received', { number: 'R27-0001-1', receptionId: recRef.id, receptionNumber: 'R27-0001' }),
      ...stamp('agent1', logRef.id),
    });
    b.update(doc(fs, 'customers/c1'), { receptionCount: increment(1), lastVisitAt: serverTimestamp(), ...stamp('agent1', logRef.id) });
    await assertSucceeds(b.commit());
  });

  it('counts must match the tickets, createdBy/createdAt are checked, no extra fields', async () => {
    await assertFails(receptionBatch('agent1', 2, { reception: { counts: { received: 1 } } }));
    await assertFails(receptionBatch('agent1', 2, { reception: { counts: { received: 2, ready: 1 } } }));
    await assertFails(receptionBatch('agent1', 2, { reception: { createdBy: 'agent2' } }));
    await assertFails(receptionBatch('agent1', 2, { reception: { createdAt: Timestamp.now() } }));
    await assertFails(receptionBatch('agent1', 2, { reception: { foo: 1 } }));
  });

  it('after create only counts (+ stamps) change', async () => {
    const fs = db('agent1');
    const upd = (changes) => {
      const logRef = doc(collection(fs, 'logs'));
      const b = writeBatch(fs);
      b.set(logRef, logLine('agent1', 'ticket.cancel', ['tReceived']));
      b.update(doc(fs, 'receptions/rec1'), { ...changes, ...stamp('agent1', logRef.id) });
      return b.commit();
    };
    await assertSucceeds(upd({ 'counts.received': increment(-1), 'counts.cancelled': increment(1) }));
    for (const attack of [
      { number: 'R26-0099' },
      { customer: { ...CUSTOMER, name: 'Other' } },
      { ticketIds: ['tReceived', 'tX'] },
      { lines: [] },
      { createdBy: 'agent1' },
      { createdAt: serverTimestamp() },
      { foo: 1 },
    ]) {
      await assertFails(upd(attack));
    }
  });
});

describe('shipments', () => {
  const shipment = (uid, bon, logId, ticketIds = ['tReceived']) => ({
    bonNumber: bon,
    date: Timestamp.now(),
    agent: { id: 'a1', firstName: 'Said', lastName: 'K', phone: '0661000000' },
    lines: [{ ref: 'DCD-771', qty: ticketIds.length, ticketIds }],
    ticketIds,
    unitCount: ticketIds.length,
    returnedCount: 0,
    status: 'open',
    scanPhotoId: null,
    createdAt: serverTimestamp(),
    createdBy: uid,
    ...stamp(uid, logId),
  });

  /** shipment_service_impl.dart create(): log + shipment + tickets + agent (+ scan). */
  function registerBon(uid, bon, { over = {}, withScan = false } = {}) {
    const fs = db(uid);
    const logRef = doc(collection(fs, 'logs'));
    const b = writeBatch(fs);
    b.set(logRef, { ...logLine(uid, 'shipment.create', ['tReceived']), entity: { type: 'shipment', id: bon, label: bon } });
    let scanPhotoId = null;
    if (withScan) {
      const photoRef = doc(collection(fs, 'photos'));
      scanPhotoId = photoRef.id;
      b.set(photoRef, {
        bytes: Bytes.fromUint8Array(new Uint8Array(1000)), kind: 'bon', bonNumber: bon,
        createdAt: serverTimestamp(), createdBy: uid,
      });
    }
    b.set(doc(fs, 'shipments', bon), { ...shipment(uid, bon, logRef.id), scanPhotoId, ...over });
    b.update(doc(fs, 'tickets/tReceived'), {
      status: 'at_soficlef',
      cycles: [cycle(1, bon)],
      cycleCount: 1,
      currentBon: bon,
      shopCheck: null,
      notifiedAt: null,
      notifiedVia: null,
      ...stamp(uid, logRef.id),
    });
    b.update(doc(fs, 'receptions/rec1'), {
      'counts.received': increment(-1), 'counts.at_soficlef': increment(1), ...stamp(uid, logRef.id),
    });
    b.set(doc(fs, 'soficlefAgents/a9'), {
      firstName: 'Said', lastName: 'K', phone: '', lastSeenAt: serverTimestamp(), createdAt: serverTimestamp(), createdBy: uid,
    });
    return b.commit();
  }

  it('new bon with its log line succeeds', async () => assertSucceeds(registerBon('agent1', 'B-2')));

  it('new bon with a scan photo succeeds', async () => assertSucceeds(registerBon('agent1', 'B-3', { withScan: true })));

  it('duplicate bon number is denied', async () => assertFails(registerBon('agent1', 'B-1')));

  it('bonNumber must equal the document id', async () => {
    const fs = db('agent1');
    const logRef = doc(collection(fs, 'logs'));
    const b = writeBatch(fs);
    b.set(logRef, logLine('agent1', 'shipment.create', []));
    b.set(doc(fs, 'shipments/B-3'), shipment('agent1', 'B-4', logRef.id));
    await assertFails(b.commit());
  });

  it('create validation: counts, status, types, no extra fields', async () => {
    for (const over of [
      { returnedCount: 1 },
      { status: 'closed' },
      { unitCount: 5 },
      { ticketIds: [] , lines: [], unitCount: 0 },
      { date: 'yesterday' },
      { agent: 'Said' },
      { createdBy: 'agent2' },
      { createdAt: Timestamp.now() },
      { foo: 1 },
    ]) {
      await assertFails(registerBon('agent1', 'B-7', { over }));
    }
  });

  it('shipment without log line is denied', async () => {
    await assertFails(setDoc(doc(db('agent1'), 'shipments/B-5'), shipment('agent1', 'B-5', 'nolog')));
  });

  /** return_service_impl.dart create(): log + tickets + shipments + return (+ scan). */
  function registerReturn(uid, { shipmentPatch = { returnedCount: 1, status: 'closed' }, ret = {} } = {}) {
    const fs = db(uid);
    const logRef = doc(collection(fs, 'logs'));
    const returnRef = doc(collection(fs, 'returns'));
    const photoRef = doc(collection(fs, 'photos'));
    const b = writeBatch(fs);
    b.set(logRef, logLine(uid, 'return.create', ['tAtSoficlef']));
    b.update(doc(fs, 'tickets/tAtSoficlef'), {
      status: 'ready',
      cycles: [cycle(1, 'B-1', { verdict: 'REPAR', intervention: null, returnId: returnRef.id, returnDocNumber: 'RT-1', returnedAt: SENT })],
      ...stamp(uid, logRef.id),
    });
    b.update(doc(fs, 'receptions/rec1'), {
      'counts.at_soficlef': increment(-1), 'counts.ready': increment(1), ...stamp(uid, logRef.id),
    });
    b.update(doc(fs, 'shipments/B-1'), { ...shipmentPatch, ...stamp(uid, logRef.id) });
    b.set(photoRef, {
      bytes: Bytes.fromUint8Array(new Uint8Array(1000)), kind: 'return', returnId: returnRef.id, docNumber: 'RT-1',
      createdAt: serverTimestamp(), createdBy: uid,
    });
    b.set(returnRef, {
      docNumber: 'RT-1',
      date: Timestamp.now(),
      agent: { id: 'a1', firstName: 'Said', lastName: 'K', phone: '0661000000' },
      bonNumbers: ['B-1'],
      units: [{ ticketId: 'tAtSoficlef', bonNumber: 'B-1', ref: 'DCD-771', verdict: 'REPAR', intervention: null }],
      unmatched: [],
      receivedCount: 1,
      missingCount: 0,
      scanPhotoId: photoRef.id,
      createdAt: serverTimestamp(),
      createdBy: uid,
      ...stamp(uid, logRef.id),
      ...ret,
    });
    return b.commit();
  }

  it('return bumps returnedCount and closes the bon (return_service_impl.dart)', async () => {
    await assertSucceeds(registerReturn('agent1'));
  });

  it('returnedCount never decreases', async () => {
    const fs = db('agent1');
    const logRef = doc(collection(fs, 'logs'));
    const b = writeBatch(fs);
    b.set(logRef, logLine('agent1', 'return.create', []));
    b.update(doc(fs, 'shipments/B-2X'), { returnedCount: 0, ...stamp('agent1', logRef.id) });
    await assertFails(b.commit());
  });

  it('returnedCount <= unitCount, status open/closed and consistent', async () => {
    await assertFails(registerReturn('agent1', { shipmentPatch: { returnedCount: 2, status: 'closed' } }));
    await assertFails(registerReturn('agent1', { shipmentPatch: { returnedCount: 1, status: 'open' } }));
    await assertFails(registerReturn('agent1', { shipmentPatch: { returnedCount: 1, status: 'bogus' } }));
    await assertFails(registerReturn('agent1', { shipmentPatch: { returnedCount: '1', status: 'closed' } }));
  });

  it('agent, date, unitCount, scanPhotoId, lines, ticketIds, bonNumber, createdBy are immutable', async () => {
    for (const attack of [
      { agent: { id: 'a2', firstName: 'X', lastName: 'Y', phone: '' } },
      { date: Timestamp.fromDate(new Date('2020-01-01')) },
      { unitCount: 9 },
      { scanPhotoId: 'pX' },
      { lines: [] },
      { ticketIds: ['tAtSoficlef', 'tX'] },
      { bonNumber: 'B-9' },
      { createdBy: 'agent1' },
      { foo: 1 },
    ]) {
      await assertFails(registerReturn('agent1', { shipmentPatch: { returnedCount: 1, status: 'closed', ...attack } }));
    }
  });

  it('return create validation', async () => {
    for (const ret of [
      { docNumber: '' },
      { units: 'x' },
      { receivedCount: 5 },
      { missingCount: '0' },
      { date: 'today' },
      { createdBy: 'agent2' },
      { createdAt: Timestamp.now() },
      { foo: 1 },
    ]) {
      await assertFails(registerReturn('agent1', { ret }));
    }
  });

  it('returns are immutable after create', async () => {
    const fs = db('agent1');
    for (const attack of [{ units: [{ ticketId: 'tX' }] }, { docNumber: 'RT-X' }, { receivedCount: 3 }, { agent: {} }, { foo: 1 }]) {
      const logRef = doc(collection(fs, 'logs'));
      const b = writeBatch(fs);
      b.set(logRef, logLine('agent1', 'return.create', []));
      b.update(doc(fs, 'returns/r0'), { ...attack, ...stamp('agent1', logRef.id) });
      await assertFails(b.commit());
    }
  });

  it('returns need a log line', async () => {
    await assertFails(
      setDoc(doc(db('agent1'), 'returns/r2'), { docNumber: 'RT-2', units: [], createdBy: 'agent1', ...stamp('agent1', 'nolog') }),
    );
  });
});

describe('customers, phones, photos, counters', () => {
  it('customerPhones cannot be overwritten', async () => {
    const fs = db('agent1');
    await assertFails(setDoc(doc(fs, 'customerPhones/0558471266'), { customerId: 'c2' }));
    await assertFails(updateDoc(doc(fs, 'customerPhones/0558471266'), { customerId: 'c2' }));
  });

  it("customerPhones must point at a customer whose phone is the id", async () => {
    const fs = db('agent1');
    await assertFails(setDoc(doc(fs, 'customerPhones/0660000001'), { customerId: 'nobody' }));
    // c1's phone is 0558471266, not 0660000001.
    await assertFails(setDoc(doc(fs, 'customerPhones/0660000001'), { customerId: 'c1' }));
    await assertFails(setDoc(doc(fs, 'customerPhones/0660000000'), { customerId: 'c5', extra: 1 }));
    await assertSucceeds(setDoc(doc(fs, 'customerPhones/0660000000'), { customerId: 'c5' }));
  });

  it('customerPhones id must be 9-10 digits', async () => {
    const fs = db('agent1');
    for (const id of ['+213660000000', '213660000000', '06600', '06 60 00 00 00', 'abc']) {
      await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), 'customers/cx'), { name: 'X', phone: id }));
      await assertFails(setDoc(doc(fs, 'customerPhones', id), { customerId: 'cx' }));
    }
    await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), 'customers/cy'), { name: 'Y', phone: '021234567' }));
    await assertSucceeds(setDoc(doc(fs, 'customerPhones/021234567'), { customerId: 'cy' }));
  });

  it('customers create / update by agent, creation stamp fixed', async () => {
    const fs = db('agent1');
    await assertSucceeds(setDoc(doc(fs, 'customers/c3'), { name: 'Ali' }));
    await assertSucceeds(updateDoc(doc(fs, 'customers/c1'), { receptionCount: increment(1), lastVisitAt: serverTimestamp() }));
    // The identity changes only as a logged correction (see 'customer correction').
    await assertFails(updateDoc(doc(fs, 'customers/c1'), { name: 'Kamel T', commune: 'Kouba' }));
    await assertFails(updateDoc(doc(fs, 'customers/c1'), { createdBy: 'agent1' }));
    await assertFails(updateDoc(doc(fs, 'customers/c1'), { createdAt: serverTimestamp() }));
  });

  it('photos: service payloads allowed, oversize / update denied', async () => {
    const fs = db('agent1');
    const ok = (extra) => ({
      bytes: Bytes.fromUint8Array(new Uint8Array(200 * 1024)), kind: 'device', receptionId: 'rec1',
      createdBy: 'agent1', createdAt: serverTimestamp(), ...extra,
    });
    await assertSucceeds(setDoc(doc(fs, 'photos/p2'), ok({})));
    await assertFails(setDoc(doc(fs, 'photos/p3'), { bytes: Bytes.fromUint8Array(new Uint8Array(301 * 1024)) }));
    await assertFails(setDoc(doc(fs, 'photos/p3b'), ok({ bytes: Bytes.fromUint8Array(new Uint8Array(301 * 1024)) })));
    await assertFails(setDoc(doc(fs, 'photos/p4'), ok({ bytes: 'not a blob' })));
    await assertFails(updateDoc(doc(fs, 'photos/p1'), { kind: 'x' }));
    await assertSucceeds(getDoc(doc(fs, 'photos/p1')));
  });

  it('photos: createdBy = caller, createdAt = server time, kind in device/bon/return, fixed fields', async () => {
    const fs = db('agent1');
    const base = { bytes: Bytes.fromUint8Array(new Uint8Array(10)), kind: 'bon', bonNumber: 'B-1', createdBy: 'agent1', createdAt: serverTimestamp() };
    await assertSucceeds(setDoc(doc(fs, 'photos/q0'), base));
    await assertFails(setDoc(doc(fs, 'photos/q1'), { ...base, createdBy: 'agent2' }));
    await assertFails(setDoc(doc(fs, 'photos/q2'), { ...base, createdAt: Timestamp.now() }));
    await assertFails(setDoc(doc(fs, 'photos/q3'), { ...base, kind: 'selfie' }));
    await assertFails(setDoc(doc(fs, 'photos/q4'), { ...base, note: 'x' }));
    const { createdBy, ...noAuthor } = base;
    await assertFails(setDoc(doc(fs, 'photos/q5'), noAuthor));
  });

  it('counters: +1 per write, created at 2, only receptions-20YY', async () => {
    const fs = db('agent1');
    await assertSucceeds(updateDoc(doc(fs, 'counters/receptions-2026'), { next: 6 }));
    await assertFails(updateDoc(doc(fs, 'counters/receptions-2026'), { next: 6 }));
    await assertFails(updateDoc(doc(fs, 'counters/receptions-2026'), { next: 8 }));
    await assertFails(updateDoc(doc(fs, 'counters/receptions-2026'), { next: 2 }));
    await assertFails(updateDoc(doc(fs, 'counters/receptions-2026'), { next: 7, x: 1 }));
    await assertFails(setDoc(doc(fs, 'counters/receptions-2027'), { next: 1 }));
    await assertFails(setDoc(doc(fs, 'counters/receptions-2027'), { next: 50 }));
    await assertFails(setDoc(doc(fs, 'counters/other'), { next: 2 }));
    await assertFails(setDoc(doc(fs, 'counters/receptions-1999'), { next: 2 }));
    await assertSucceeds(setDoc(doc(fs, 'counters/receptions-2027'), { next: 2 }));
  });

  it('soficlefAgents and productRefs writable by agent', async () => {
    const fs = db('agent1');
    await assertSucceeds(setDoc(doc(fs, 'soficlefAgents/a2'), { firstName: 'Said', lastName: 'K', phone: '0661' }));
    await assertSucceeds(setDoc(doc(fs, 'productRefs/DCD-771'), { ref: 'DCD-771', count: 3 }));
  });
});

/**
 * A correction as customer_edit.dart writes it: log line, customers/c1, the
 * phone index when the phone changes, and the copy inside one device and one
 * order. `over` tweaks parts of it to build attacks.
 */
function correctionBatch(uid, over = {}) {
  const fs = db(uid);
  const logRef = doc(collection(fs, 'logs'));
  const next = { name: 'Kamel T', phone: '0558471266', hasWhatsapp: true, wilaya: 16, commune: 'Kouba', ...(over.customer ?? {}) };
  const b = writeBatch(fs);
  if (over.log !== false) {
    b.set(logRef, { ...logLine(uid, over.action ?? 'customer.update', []), entity: { type: 'customer', id: 'c1', label: next.name } });
  }
  if (over.customerDoc !== false) {
    b.update(doc(fs, 'customers/c1'), { ...next, search: ['ka'], ...stamp(uid, logRef.id) });
  }
  if (next.phone !== '0558471266') {
    if (over.dropOld !== false) b.delete(doc(fs, 'customerPhones/0558471266'));
    if (over.link !== false) b.set(doc(fs, 'customerPhones', next.phone), { customerId: 'c1' });
  }
  const copy = { id: 'c1', ...next, ...(over.copy ?? {}) };
  b.update(doc(fs, 'tickets/tReceived'), { customer: copy, search: ['ka', 'kam'], ...(over.ticket ?? {}) });
  b.update(doc(fs, 'receptions/rec1'), { customer: copy, ...(over.reception ?? {}) });
  return b.commit();
}

describe('customer correction', () => {
  it('an agent corrects the name and commune; orders and devices follow', async () => {
    await assertSucceeds(correctionBatch('agent1'));
    await env.withSecurityRulesDisabled(async (ctx) => {
      const t = (await getDoc(doc(ctx.firestore(), 'tickets/tReceived'))).data();
      assert.equal(t.customer.name, 'Kamel T');
      // The device keeps its own stamp: it does not move in the lists.
      assert.equal(t.lastLogId, 'seedlog');
    });
  });

  it('a new phone moves the phone index', async () => {
    await assertSucceeds(correctionBatch('agent1', { customer: { phone: '0770123456' } }));
    await env.withSecurityRulesDisabled(async (ctx) => {
      assert.equal((await getDoc(doc(ctx.firestore(), 'customerPhones/0558471266'))).exists(), false);
      assert.equal((await getDoc(doc(ctx.firestore(), 'customerPhones/0770123456'))).data().customerId, 'c1');
    });
  });

  it('a new phone needs its index entry, and cannot take another customer\'s', async () => {
    await assertFails(correctionBatch('agent1', { customer: { phone: '0770123456' }, link: false }));
    await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), 'customerPhones/0660000000'), { customerId: 'c5' }));
    await assertFails(correctionBatch('agent1', { customer: { phone: '0660000000' } }));
    await assertFails(correctionBatch('agent1', { customer: { phone: '0660000000' }, link: false }));
  });

  it('the phone index entry of a customer who keeps the phone cannot be removed', async () => {
    await assertFails(deleteDoc(doc(db('agent1'), 'customerPhones/0558471266')));
  });

  it('needs its own log line', async () => {
    await assertFails(correctionBatch('agent1', { log: false }));
    await assertFails(correctionBatch('agent1', { action: 'ticket.update' }));
    await assertFails(updateDoc(doc(db('agent1'), 'customers/c1'), { name: 'Kamel T', ...stamp('agent1', 'seedlog') }));
  });

  it('refuses bad values', async () => {
    await assertFails(correctionBatch('agent1', { customer: { name: '' } }));
    await assertFails(correctionBatch('agent1', { customer: { wilaya: 31 } }));
    await assertFails(correctionBatch('agent1', { customer: { hasWhatsapp: 'yes' } }));
  });

  it('the copies must equal the corrected customer and change nothing else', async () => {
    await assertFails(correctionBatch('agent1', { copy: { name: 'Someone else' } }));
    await assertFails(correctionBatch('agent1', { copy: { id: 'c5' } }));
    await assertFails(correctionBatch('agent1', { copy: { extra: 1 } }));
    await assertFails(correctionBatch('agent1', { ticket: { status: 'delivered' } }));
    await assertFails(correctionBatch('agent1', { ticket: { productRef: 'OTHER' } }));
    await assertFails(correctionBatch('agent1', { reception: { ticketIds: ['tReceived', 'tX'] } }));
  });

  it('a copy cannot change without the customer being corrected', async () => {
    const copy = { ...CUSTOMER, name: 'Kamel T' };
    await assertFails(updateDoc(doc(db('agent1'), 'tickets/tReceived'), { customer: copy }));
    await assertFails(updateDoc(doc(db('agent1'), 'receptions/rec1'), { customer: copy }));
    await assertFails(correctionBatch('agent1', { customerDoc: false }));
  });

  it('a disabled user cannot correct', async () => {
    await assertFails(correctionBatch('disabled1'));
  });
});

describe('settings and unknown collections', () => {
  it('settings: read by all, write by admin only', async () => {
    await assertSucceeds(getDoc(doc(db('agent1'), 'settings/shop')));
    await assertFails(updateDoc(doc(db('agent1'), 'settings/shop'), { lateAfterDays: 3 }));
    await assertSucceeds(updateDoc(doc(db('admin1'), 'settings/shop'), { lateAfterDays: 10 }));
  });

  it('unknown collections and subcollections are denied', async () => {
    await assertFails(setDoc(doc(db('admin1'), 'misc/x'), { a: 1 }));
    await assertFails(getDoc(doc(db('admin1'), 'misc/x')));
    await assertFails(setDoc(doc(db('admin1'), 'tickets/tReceived/notes/n1'), { a: 1 }));
  });
});

// ---------- logins: self-service username change (account_service.dart) ----------

describe('logins and self rename', () => {
  const me = (uid) => env.authenticatedContext(uid, { email: `${uid}@islah.local` }).firestore();
  const selfLog = (uid, changes = {}) => ({
    ...logLine(uid, 'user.update'),
    entity: { type: 'user', id: uid, label: uid },
    changes,
  });
  const rename = (fs, uid, next, { oldDoc = 'set', nextDoc = 'set', email = `${uid}@islah.local` } = {}) => {
    const b = writeBatch(fs);
    if (nextDoc === 'set') b.set(doc(fs, 'logins', next), { uid, email, active: true });
    else if (nextDoc === 'update') b.update(doc(fs, 'logins', next), { active: true });
    if (oldDoc === 'set') b.set(doc(fs, 'logins', uid), { uid, email, active: false });
    else if (oldDoc === 'update') b.update(doc(fs, 'logins', uid), { active: false });
    b.update(doc(fs, 'users', uid), { username: next });
    b.set(doc(collection(fs, 'logs')), selfLog(uid, { username: [uid, next] }));
    return b.commit();
  };

  it('anyone can read one login doc before sign-in, nobody can list them', async () => {
    await assertSucceeds(getDoc(doc(db(null), 'logins/someone')));
    await assertFails(getDocs(collection(db(null), 'logins')));
    await assertFails(getDocs(collection(me('agent1'), 'logins')));
  });

  it('first sign-in backfill: own current name, own email', async () => {
    await assertSucceeds(setDoc(doc(me('agent1'), 'logins/agent1'), { uid: 'agent1', email: 'agent1@islah.local', active: true }));
    await assertFails(setDoc(doc(me('agent2'), 'logins/agent1x'), { uid: 'agent2', email: 'agent2@islah.local', active: true }));
    await assertFails(setDoc(doc(me('agent2'), 'logins/agent2'), { uid: 'agent2', email: 'agent1@islah.local', active: true }));
    await assertFails(setDoc(doc(me('agent2'), 'logins/agent2'), { uid: 'agent1', email: 'agent2@islah.local', active: true }));
  });

  it('an agent renames self', async () => {
    await assertSucceeds(rename(me('agent1'), 'agent1', 'yacine.m'));
  });

  it('an admin renames self', async () => {
    await assertSucceeds(rename(me('admin1'), 'admin1', 'chef'));
  });

  it('the rename needs every piece of the batch', async () => {
    const fs = me('agent1');
    // users doc alone
    await assertFails(updateDoc(doc(fs, 'users/agent1'), { username: 'yacine.m' }));
    // old name not retired
    await assertFails(rename(fs, 'agent1', 'yacine.m', { oldDoc: 'none' }));
    // with a foreign email
    await assertFails(rename(fs, 'agent1', 'yacine.m', { email: 'agent2@islah.local' }));
    // invalid name
    await assertFails(rename(fs, 'agent1', 'Bad Name'));
  });

  it('a name held by someone else cannot be taken', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore(), 'logins/taken'), { uid: 'agent2', email: 'agent2@islah.local', active: false }),
    );
    await assertFails(rename(me('agent1'), 'agent1', 'taken', { nextDoc: 'update' }));
    await assertFails(rename(me('agent1'), 'agent1', 'taken'));
  });

  it('nobody renames another account', async () => {
    const fs = me('admin1');
    const b = writeBatch(fs);
    b.set(doc(fs, 'logins', 'x.y'), { uid: 'agent1', email: 'agent1@islah.local', active: true });
    b.update(doc(fs, 'users', 'agent1'), { username: 'x.y' });
    await assertFails(b.commit());
  });

  it('own old name can be taken back', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const fs = ctx.firestore();
      await setDoc(doc(fs, 'logins/agent1'), { uid: 'agent1', email: 'agent1@islah.local', active: true });
      await setDoc(doc(fs, 'logins/old1'), { uid: 'agent1', email: 'agent1@islah.local', active: false });
    });
    await assertSucceeds(rename(me('agent1'), 'agent1', 'old1', { oldDoc: 'update', nextDoc: 'update' }));
  });

  it('admin creates the login doc of a new account in the same batch', async () => {
    const fs = db('admin1');
    const b = writeBatch(fs);
    b.set(doc(fs, 'users/new1'), { ...userDoc('new1', USERS.agent1), username: 'karim.b', createdBy: 'admin1', createdAt: serverTimestamp() });
    b.set(doc(fs, 'logins/karim.b'), { uid: 'new1', email: 'karim.b@islah.local', active: true });
    await assertSucceeds(b.commit());
    await assertFails(setDoc(doc(fs, 'logins/agent2'), { uid: 'agent2', email: 'admin1@islah.local', active: true }));
  });

  it('a user logs their own password / username change, not someone else\'s', async () => {
    await assertSucceeds(setDoc(doc(collection(db('agent1'), 'logs')), { ...selfLog('agent1'), data: { password: 'changed' } }));
    await assertFails(setDoc(doc(collection(db('agent1'), 'logs')), selfLog('agent2')));
    await assertFails(setDoc(doc(collection(db('agent1'), 'logs')), { ...selfLog('agent1'), action: 'user.disable' }));
  });

  it('login docs are never deleted', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore(), 'logins/agent1'), { uid: 'agent1', email: 'agent1@islah.local', active: true }),
    );
    await assertFails(deleteDoc(doc(me('agent1'), 'logins/agent1')));
    await assertFails(deleteDoc(doc(db('admin1'), 'logins/agent1')));
  });
});
