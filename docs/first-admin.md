# Creating the first admin

The security rules let only an admin create accounts, so the very first admin
has to be created by hand, outside the app. After that, the admin creates every
other account from the Accounts screen.

You need two things with the **same uid**:

1. A Firebase Auth user with the email `<username>@islah.local` and a password.
2. A Firestore document `users/{uid}`.

The `users/{uid}` document must contain exactly these fields (the rules check
them on every later update):

| field         | type      | value                                   |
|---------------|-----------|-----------------------------------------|
| `displayName` | string    | e.g. `Hamouda`                          |
| `username`    | string    | e.g. `hamouda` (`^[a-z0-9._-]{3,20}$`), same as the part before `@islah.local` |
| `phone`       | string    | e.g. `0558471266`                       |
| `role`        | string    | `admin`                                 |
| `active`      | boolean   | `true`                                  |
| `deleted`     | boolean   | `false`                                 |
| `lang`        | string    | `ar` or `fr`                            |
| `createdAt`   | timestamp | now                                     |
| `createdBy`   | string    | the same uid (self-created)             |

## In the Firebase console (real project)

1. **Authentication → Sign-in method**: enable **Email/Password**. Do steps
   2–3 **immediately** afterwards: until the first `users/{uid}` admin
   document exists nobody can use the app, but the sign-in method is open.
2. **Authentication → Users → Add user**: email `hamouda@islah.local`, a
   password of at least 10 characters (the app refuses shorter ones for the
   accounts it creates). Copy the **User UID** shown in the list.
3. **Firestore Database → Data → Start collection** `users` (or open it),
   **Add document**, Document ID = the uid you copied, then add the fields of
   the table above.
4. Deploy the rules and indexes: `firebase deploy --only firestore`.
5. Sign in to the app with username `hamouda` and the password.

The console writes with admin rights, so the rules do not block it.

## Hardening the real project (do once, before the first real data)

The app has no server: on the free plan the Firestore security rules are the
only thing that stands between a signed-in phone and the data. These console
settings close the doors the rules cannot close.

1. **Email enumeration protection** — Authentication → Settings → User
   actions: check that **Email enumeration protection** is **on** (it is the
   default for projects created since September 2023). Without it anyone with
   the API key can test which usernames exist.
2. **Leave "Enable create (sign-up)" ON** — Authentication → Settings → User
   actions. The admin creates agent accounts from the app with the ordinary
   client sign-up call (there is no server on the free plan), so turning
   sign-up off would break the Accounts screen. It is safe to leave on: an
   Auth account without a `users/{uid}` document is refused everything by the
   rules.
3. **App Check (Play Integrity)** — App Check → Apps → the Android app →
   **Play Integrity**, register the SHA-256 of the release signing key (Play
   Console → App integrity). Then App Check → APIs: **enforce** for **Cloud
   Firestore** and **Authentication**. Only enforce after a release build with
   App Check has been installed on every phone of the shop; watch the
   "verified requests" metric first. App Check needs the
   `firebase_app_check` package activated in `lib/main.dart` (not done yet).
4. **Restrict the Android API key** — Google Cloud console → APIs &
   Services → Credentials → the key named "Android key (auto created by
   Firebase)": **Application restrictions → Android apps**, add package
   `com.islah.app` with the SHA-1 of the release (and debug, if used) signing
   key. **API restrictions**: keep only the APIs Firebase lists for the key
   (Identity Toolkit, Token Service, Cloud Firestore, Firebase Installations,
   Firebase App Check). The key is in the APK; the restriction is what makes
   it useless elsewhere.
5. **Budget alert** — even on the free (Spark) plan, Firestore stops serving
   for the day when the daily quota is used up. Check Usage regularly.

## A phone is lost or stolen

The Firestore offline cache on the phone holds customers, phones and photos,
and the Auth session stays signed in. Do both steps, in this order:

1. **In the app** (another admin's phone): Accounts → the user → **Disable**.
   The rules then refuse every read and write of that account at once, even
   with a valid token.
2. **In the console**: Authentication → Users → that user → **Disable
   account**. This revokes its refresh token, so the lost phone cannot get a
   new ID token (the current one expires within an hour) and cannot sign in
   again.

Then create a new account for the employee (a new username); the old one
stays disabled and keeps its name in the logs. The data already cached on
the lost phone cannot be wiped remotely: the phone's own screen lock is the
last protection. `android:allowBackup="false"` keeps that cache out of
Android backups.

## What the rules can and cannot guarantee

- Every change of a ticket, reception, shipment or return points at a **new**
  log line written in the same transaction, signed with the real caller (uid,
  name and role from the caller's `users` document) and the **server** time.
  Nobody can write a log line in someone else's name, backdate it, or edit
  or delete it later.
- The rules **cannot** force the log line to describe the change exactly: a
  modified app could write a harmless-looking `data` / `changes` next to a
  real change. They do limit what can change: a ticket's customer, number,
  reference, reception date… are immutable; its status follows the
  transition table; its history (`cycles`) only grows by one cycle when it is
  sent, and otherwise only the last cycle can be completed.
- A signed-in, active employee can read everything and can make many
  requests: a malicious or buggy phone could **exhaust the free daily quota**
  and stop the shop for the rest of the day. App Check and disabling the
  account are the answers; the rules cannot rate-limit.

## In the emulator

1. Start the emulators from the repository root:
   `firebase emulators:start` (Auth on 9099, Firestore on 8080, UI on the port
   printed in the terminal, usually http://127.0.0.1:4000). The project id is
   `demo-islah` (`.firebaserc`), so no real project or login is needed.
2. **Emulator UI → Authentication → Add user**: email `hamouda@islah.local`,
   a password. Copy the generated **User UID**.
3. **Emulator UI → Firestore → Start collection** `users`, Document ID = that
   uid, add the fields of the table above. The Emulator UI also bypasses the
   rules.
4. Run the app against the emulators with
   `flutter run --dart-define=USE_EMULATOR=true` (demo options, host
   `10.0.2.2` from an Android emulator, see `lib/core/data/emulator_config.dart`)
   and sign in with username `hamouda`. Accounts the admin then creates in the
   app also go to the Auth emulator.

Emulator data is lost when the emulators stop. To keep it, start them with
`firebase emulators:start --import=./emulator-data --export-on-exit`.

## Passwords

On the free plan there are no Cloud Functions, so an admin cannot reset
another user's password. A user changes their own password while signed in.
If someone forgets theirs, the admin disables that account and creates a new
one (the old username stays reserved, because the Auth account still exists).
If the last admin forgets their password, the console's "Reset password" does
not help (it emails `@islah.local`, which does not exist): create a new admin
with the steps above, then disable the old one from the app.
