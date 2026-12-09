# islah-push

Sends the phone notifications of Islah: "somebody changed a device's status".

The free Firebase plan has no Cloud Functions, so this small Cloudflare Worker
(free plan) does the sending. Every minute it reads the `logs` lines added
since its last run and sends one notification per status change, in Arabic and
in French, to every phone except those of the person who made the change.

- `src/messages.js`: which actions are announced, and their wording.
- `src/index.js`: the run (Google sign-in, Firestore read, FCM send).
- The app side is `lib/features/push/push_notifications.dart`.

## Deploy

Needs Node 20+, a Cloudflare account (free) and the Firebase project's service
account key.

```bash
cd worker
npm install
npx wrangler login          # opens the browser

# Firebase console > Project settings > Service accounts > Generate new private key.
# Keep the downloaded JSON file outside the repository, and delete it afterwards.
npx wrangler secret put FIREBASE_SERVICE_ACCOUNT < /path/to/key.json

npx wrangler deploy
```

The first run only records "start from now"; changes made after it are announced.

## Check

```bash
npm test                    # no network needed
npx wrangler tail           # live logs of the deployed Worker
```

## Limits

- Up to one minute of delay (the Worker runs on a schedule).
- 20 log lines per run; the rest waits for the next minute.
- Lines older than 30 minutes are not announced.
- The key gives full access to the Firebase project: it lives only in the
  Worker's secrets, never in the app and never in git.
