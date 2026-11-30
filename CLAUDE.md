# Islah (إصلاح)

Flutter + Firebase app that tracks devices a shop sends to SOFICLEF for repair. Android first. Arabic (default, RTL) and French.

## Sources of truth
- `docs/islah-blueprint.html` is the specification. Its `<script>` (lines 1238–1872) is a working prototype of every screen: `STR` (line 1251) holds all UI strings in `[ar, fr]`, `V` (line 1476 on) holds one render function per screen, `SHEETS` (line 1670) the bottom sheets. Port the screen you are given from there; do not invent layout or wording.
- `lib/core/models/` and `lib/core/data/contracts.dart` are frozen contracts. Do not change them; if one is wrong, stop and report it.

## Architecture
`UI (features/*) → Riverpod controllers → services/repos (core/data) → Firebase`

- State: `flutter_riverpod` 3, plain `Provider` / `StreamProvider` / `Notifier`. No code generation (no freezed, no build_runner).
- Navigation: `go_router`, routes declared in `lib/app/router.dart`.
- Services are reached only through the providers in `lib/core/data/providers.dart`.
- Widgets never call Firestore directly.

## Rules for writes
- One user action = one transaction that writes the change and its `logs` line together.
- Ticket status changes only through the transition table in `ticket_status.dart`.
- Nothing is ever deleted: accounts are disabled, tickets are cancelled with a reason. The one exception is the admin's permanent delete (`lib/core/data/admin_delete.dart`), always after a warning and always with an `admin.delete` log line. Logs are never deleted.
- Free Firebase plan: no Cloud Storage, no Cloud Functions. Photos are JPEG blobs in `photos/{id}`.
- Search uses `search[]` tokens from `lib/core/data/search_index.dart` on both the write and the query side.

## UI rules
- Every user-visible string comes from `AppLocalizations` (`lib/l10n/app_ar.arb`, `app_fr.arb`); keys are the prototype's `STR` keys in camelCase (`qa_new` → `qaNew`).
- Use `EdgeInsetsDirectional` / `AlignmentDirectional`, never left/right.
- References, ticket numbers, bon numbers and phones are always LTR and monospace: use the `RefText` widget.
- Digits are always 0–9, in both languages.
- The main action sits at the bottom of the screen, at least 48 px high.
- Colours and text styles come from `lib/app/theme.dart` only; a status is always shown with `StatusPill` (colour and word together).

## Working in parallel
Several agents work at once. Edit only the files your brief assigns to you. Do not run `flutter pub add`, do not reformat files you do not own, do not commit.

## Checks
```bash
flutter analyze        # must report no issues in your files
flutter test           # must pass
```
