// Islah push sender (Cloudflare Worker, free plan, runs every minute).
//
// The free Firebase plan has no Cloud Functions. Every user action of the app
// writes one `logs` line in the same transaction as the change, so this Worker
// reads the lines added since its last run and sends one FCM notification per
// status change (see messages.js). A change made offline is announced when the
// phone syncs: its log line gets the server time of the sync.
//
// State: `system/push` in Firestore, field `at` = time of the last log line
// handled. The security rules give nobody access to `system`; this Worker
// signs in with the service account (secret FIREBASE_SERVICE_ACCOUNT, the whole
// JSON key file), which the rules do not apply to.

import { messagesFor } from './messages.js';

/** Log lines per run: 2 FCM calls each, and a free Worker may make 50 requests per run. */
export const BATCH = 20;

/** Older lines are not announced (after an outage, or when a phone syncs old work): no flood. */
export const MAX_AGE_MS = 30 * 60 * 1000;

const SCOPES = 'https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/firebase.messaging';

export default {
  async scheduled(_event, env, ctx) {
    ctx.waitUntil(run(env));
  },
};

/** One run. Returns what it did (used by the tests and the logs). */
export async function run(env, now = new Date()) {
  const account = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT);
  const project = account.project_id;
  const token = await accessToken(account, now);
  const auth = { authorization: `Bearer ${token}`, 'content-type': 'application/json' };
  const docs = `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents`;

  // Where the last run stopped.
  const stateRes = await fetch(`${docs}/system/push`, { headers: auth });
  if (stateRes.status === 404) {
    // First run ever: start from now, announce nothing from the past.
    await saveCursor(docs, auth, now.toISOString());
    return { first: true, sent: 0, skipped: 0 };
  }
  if (!stateRes.ok) throw new Error(`read system/push: ${stateRes.status} ${await stateRes.text()}`);
  const cursor = (await stateRes.json()).fields?.at?.timestampValue;
  if (!cursor) {
    await saveCursor(docs, auth, now.toISOString());
    return { first: true, sent: 0, skipped: 0 };
  }

  const queryRes = await fetch(`${docs}:runQuery`, {
    method: 'POST',
    headers: auth,
    body: JSON.stringify({
      structuredQuery: {
        from: [{ collectionId: 'logs' }],
        where: { fieldFilter: { field: { fieldPath: 'at' }, op: 'GREATER_THAN', value: { timestampValue: cursor } } },
        orderBy: [{ field: { fieldPath: 'at' }, direction: 'ASCENDING' }],
        limit: BATCH,
      },
    }),
  });
  if (!queryRes.ok) throw new Error(`query logs: ${queryRes.status} ${await queryRes.text()}`);
  const rows = (await queryRes.json()).filter((r) => r.document);
  if (rows.length === 0) return { sent: 0, skipped: 0 };

  let sent = 0;
  let skipped = 0;
  let done = 0; // log lines fully handled
  for (const row of rows) {
    const at = row.document.fields?.at?.timestampValue;
    const log = { id: row.document.name.split('/').pop(), ...decodeFields(row.document.fields) };
    const tooOld = now.getTime() - new Date(at).getTime() > MAX_AGE_MS;
    const messages = tooOld ? [] : messagesFor(log);
    if (messages.length === 0) skipped++;
    let retryLater = false;
    for (const message of messages) {
      const res = await fetch(`https://fcm.googleapis.com/v1/projects/${project}/messages:send`, {
        method: 'POST',
        headers: auth,
        body: JSON.stringify({ message }),
      });
      if (res.ok) {
        sent++;
      } else if (res.status === 429 || res.status >= 500) {
        // FCM is busy: this line is tried again at the next run.
        console.warn(`fcm ${res.status} for log ${log.id}: retry later`);
        retryLater = true;
        break;
      } else {
        // A message FCM refuses will never pass: report it and go on.
        console.error(`fcm ${res.status} for log ${log.id}: ${await res.text()}`);
      }
    }
    if (retryLater) break;
    done++;
  }

  // Move the cursor to the last handled line. Lines written by one transaction
  // share their time: never stop between two of them, or the second is lost.
  const times = rows.map((r) => r.document.fields?.at?.timestampValue);
  if (done < rows.length) {
    while (done > 0 && times[done - 1] === times[done]) done--;
  }
  if (done > 0) await saveCursor(docs, auth, times[done - 1]);
  return { sent, skipped, handled: done, found: rows.length };
}

async function saveCursor(docs, auth, timestamp) {
  const res = await fetch(`${docs}/system/push`, {
    method: 'PATCH',
    headers: auth,
    body: JSON.stringify({ fields: { at: { timestampValue: timestamp } } }),
  });
  if (!res.ok) throw new Error(`write system/push: ${res.status} ${await res.text()}`);
}

// ------------------------------------------------------------ Firestore values

/** A Firestore REST value as a plain JS value. */
export function decodeValue(v) {
  if (v === null || v === undefined) return null;
  if ('stringValue' in v) return v.stringValue;
  if ('integerValue' in v) return Number(v.integerValue);
  if ('doubleValue' in v) return v.doubleValue;
  if ('booleanValue' in v) return v.booleanValue;
  if ('timestampValue' in v) return v.timestampValue;
  if ('nullValue' in v) return null;
  if ('mapValue' in v) return decodeFields(v.mapValue.fields);
  if ('arrayValue' in v) return (v.arrayValue.values ?? []).map(decodeValue);
  if ('referenceValue' in v) return v.referenceValue;
  return null;
}

export function decodeFields(fields) {
  const out = {};
  for (const [k, v] of Object.entries(fields ?? {})) out[k] = decodeValue(v);
  return out;
}

// ------------------------------------------------------------ Google sign-in

let cached = { token: '', until: 0, email: '' };

/** OAuth access token of the service account (kept while the Worker stays warm). */
export async function accessToken(account, now = new Date()) {
  const t = Math.floor(now.getTime() / 1000);
  if (cached.token && cached.email === account.client_email && cached.until - 300 > t) return cached.token;

  const enc = (o) => b64url(new TextEncoder().encode(JSON.stringify(o)));
  const unsigned = `${enc({ alg: 'RS256', typ: 'JWT' })}.${enc({
    iss: account.client_email,
    scope: SCOPES,
    aud: account.token_uri,
    iat: t,
    exp: t + 3600,
  })}`;
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemBytes(account.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(unsigned));
  const res = await fetch(account.token_uri, {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${unsigned}.${b64url(new Uint8Array(signature))}`,
    }),
  });
  if (!res.ok) throw new Error(`google token: ${res.status} ${await res.text()}`);
  const json = await res.json();
  cached = { token: json.access_token, until: t + (json.expires_in ?? 3600), email: account.client_email };
  return cached.token;
}

function pemBytes(pem) {
  const b64 = pem.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  return Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
}

function b64url(bytes) {
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}
