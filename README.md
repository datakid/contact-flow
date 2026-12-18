<p align="center">
  <img src="web/icons/Icon-192.png" width="96" alt="Contact Flow">
</p>

<h1 align="center">Contact Flow</h1>

<p align="center"><em>Your contacts, moved beautifully.</em></p>

<p align="center">
Batch import and export phone contacts in every common format, with fuzzy search that understands English, Arabic and Chinese.
</p>

---

## What's new in 4.0.0

- **One app, modular by choice** — Lite and Full are merged. **Phone contacts** and **Call log** are switches in Settings → Modules; switch one off and its tab goes away, with no permission request at launch
- **Batch editor as a real spreadsheet** — select rows from the row numbers and operate on just those, Tab / Shift+Tab / Esc move between cells, a Note column appears when your contacts have notes, changed cells are tinted, and there is a new Clear a field operation
- **Easier bulk actions** — the selection dock shows the count and select-all, and the action sheet is grouped into Edit and Share
- **Motion** — tabs slide with the direction you moved, the selection dock rises in, reduced-motion is respected

## What's new in 3.0.1

- **Steadier swipes** — a deliberate drag is needed to call or message, quick flicks no longer fire, flicking back cancels, and a small vibration tells you the action is armed. Vertical scrolling never starts a swipe, and swipes from the screen edge are left to the system back gesture
- **Tabs keep your place** — scroll position, search and selection stay as you left them, and Calls refreshes when you come back to it
- **Fixes** — the contact editor asks before discarding changes, the selection bar no longer blocks scrolling, and the Tags list and colour choices are easier to use

## What's new in 3.0.0

- **Two builds (merged in 4.0.0)** — Lite never asks for the call log. Full adds a Calls tab that groups the numbers you called but never saved, with filters (2+ calls, talked 30 s+, last 30 days, missed only, outgoing only), a live "selected · excluded" counter, and Save, Tag only and Never suggest actions
- **Search by number pattern** — `*36` ends with 36, `02*` starts with 02, `*55*` contains 55, `05?1*` uses `?` for exactly one digit, a comma means either, `#family` finds a tag or group, and a name can be combined with a pattern (`ahmed *36`). Arabic and full-width digits and symbols work too. Digits-only searches get chips for anywhere, ends with, starts with and contains
- **Tags on numbers** — put tags on any number, including numbers that are not saved contacts; manage them in Settings → Tags, filter the phone list by tag, include them in exports, and carry them to a new phone with Move my data
- **Country-aware matching** — the same national number in two countries is no longer treated as one contact; numbers saved without a country code still match by their national part
- **Safer imports** — Windows-1256 and Windows-1252 files, vCards with quoted-printable text, Excel files that use XML prefixes, files whose contacts are on a later sheet, zero-padded phone formats, and limits for very large or damaged files; unreadable stored rows go to a quarantine you can export
- **Backup decision** — contacts and tags are excluded from Google Drive backup. Use Settings → Move my data to export and import contacts, tags and ignored numbers in one file

## What's new in 2.5.0

- **Number checks** — new filters in the phone workspace find numbers saved without a country code, numbers that are too short, too long or contain letters, and numbers shared by more than one contact. Each filter shows a live count and says what to do next. It is a format check only; the app cannot know whether a number works
- **Honest imports** — the review screen says how many rows were skipped for having no phone number or email; a blank Excel or CSV template (Import → Blank template) matches exactly what the app reads; wrong files get a specific message instead of a generic one
- **Every language, fully** — Chinese, Spanish and French now cover the whole app (they previously covered about 38% and fell back to English for the phone workspace, batch editor, history and permission screens)
- **Accessibility** — buttons announce as buttons to screen readers, icon-only buttons have labels, animations stop when the system asks for reduced motion, and secondary text, links and tags meet WCAG AA contrast in both themes
- **Fixes** — Arabic exports lost the company column on re-import; imports dropped job title, starred and groups; damaged spreadsheets could hang the importer

## What's new in 2.2.0

- **Aliases** — any number of aliases per contact (nicknames, kunyas, other spellings). Search finds people by any alias and shows "aka" on the match; the detail screen shows them under the name
- Stored in the Android Nickname field, so other contacts apps and Google sync see them; read back from contacts made elsewhere
- **Files** — vCard `NICKNAME`, an `Alias` column in CSV / Excel / Numbers (headers like Nickname, AKA, اسم بديل, 别名, Apodo, Surnom are recognised) and `aliases` in JSON; can be switched off per export
- **Merge** keeps the other contacts' names as aliases; sync policies fill, overwrite or add aliases; matching falls back to aliases
- **Batch** — add alias, keep current name as alias, swap first alias with name, clear aliases; `{alias}` in rename patterns and messages
- **Polish** — editing a phone contact keeps prefixes, phonetic names, departments and per-number details intact; long labels no longer overflow at large text sizes

## What's new in 2.1.0

- **Phone workspace** — search, sort, filters (account, starred, group, no number, no name, no country code, odd numbers, shared numbers), A–Z scroller, detail, create/edit, bulk star/group/delete, share vCard
- **Safe changes** — every phone write is a reviewed ChangeSet; affected contacts are backed up as vCard first; undo from the snackbar or Settings → History (30 entries / 30 days)
- **Sync from a spreadsheet** — export with `contact_id`, edit, import → "Update contacts on this phone"; matching by contact_id → number → exact name; Fill empty / Overwrite / Add numbers; conflicts never guessed
- **Duplicates & merge** — by shared number or same name, choose who to keep
- **Reach** — Call, SMS, WhatsApp, Signal, copy numbers; personalised one-by-one message queue that survives restarts; group SMS with warnings. The app never sends anything itself.
- Permissions: `READ_CONTACTS` and `WRITE_CONTACTS` only. No internet.

## Formats

| Format | Import | Export | Best for |
|---|:-:|:-:|---|
| `.csv` | ✓ | ✓ | Spreadsheets, bulk lists |
| `.vcf` | ✓ | ✓ | Contacts apps (vCard 2.1 / 3.0 / 4.0) |
| `.xlsx` | ✓ | ✓ | Excel |
| `.txt` | ✓ | ✓ | Plain lists of numbers |
| `.json` | ✓ | ✓ | Apps and APIs |
| `.numbers` | ✓ | ✓* | iPhone and Mac |

\* Exported as a spreadsheet that Numbers opens directly. Apple's native format is undocumented.

## Features

- **Batch edit in a table**: edit names, numbers and companies inline; bulk operations (find & replace, prefix/suffix, numbered rename patterns, change case, swap first/last, clean up names, add/remove country code, change prefix, reformat, remove repeated numbers, set label, set company, add note), each with a before/after preview and undo

- **Whole address book in one tap** on Android, or many files at once, or pasted text
- **Open with Contact Flow**: share or open a `.vcf`, `.csv`, `.xlsx`, `.numbers` or `.json` file from WhatsApp, email or Files and it goes straight to review
- **Blank import template**: Import → Blank template saves an Excel or CSV file with exactly the columns the app reads (Name, Phone 1, Phone 2, Email, Company, Note, Alias) in the current language. The Excel version has text-formatted columns so `+` and leading zeros survive, plus an Instructions sheet with examples. Share it, have people fill it in, then import it
- **Wrong files are explained, not fatal**: a damaged file, an old `.xls`, a PDF or image, an empty file, a sheet with no phone or email column, or the untouched template each get a specific message (in all five languages) instead of a crash, with template buttons where they help
- **Smart column detection**: finds name, phone, email, company and note columns from headers in English, Arabic, Chinese, French, Spanish and more, or from the cell contents when there is no header
- **Review before import**: new contacts and duplicates shown separately, with duplicates merged by number
- **Export all, a search result, or a hand-picked selection**: choose the number style (as saved, international, digits only) and the fields to include, with a live preview
- **Save, share, or write back** into the phone's address book, skipping numbers already on the phone so repeat runs never create duplicates
- **Fuzzy search**
  - Tolerates typos: `jonatan` → Jonathan
  - Ignores accents: `jose` → José
  - Arabic, ignoring vowel marks and letter variants: `احمد` → أحمد
  - Chinese by pinyin or initials: `wang` → 王伟, `lxl` → 李小龙
  - Across scripts: `mohamed` → محمد
  - Partial numbers, including Arabic-Indic digits
- **Five languages**: English, العربية (right-to-left), 中文, Español, Français
- **Light and dark themes**, following the system by default
- **Private**: no internet permission at all, no network calls, no analytics, no ads

## Performance

Measured on a desktop runner with 10,000 contacts:

| | Time |
|---|---|
| Import (any format) | ~0.3–0.6 s |
| Export (any format) | ~0.02–0.4 s |
| Search index build | ~0.5 s |
| Each search | ~10–130 ms |

Import and export run in a background isolate, so the UI stays responsive.

## Build

Requires Flutter 3.35 / Dart 3.9.

```bash
flutter pub get
flutter test --exclude-tags golden        # ~960 tests
flutter test --tags golden                # screenshot comparison
flutter run                               # device or emulator
flutter build apk --release --split-per-abi
flutter build apk --release               # universal
flutter build web --release               # preview, sample data only
tool/check_permissions.sh                 # verifies the built APK asks for no internet
```

There is one app. `READ_CALL_LOG` is declared in the main manifest but the Calls tab, and the
permission request, only happen after **Settings → Modules → Call log** is switched on.

For a signed Android build, add `android/key.properties`:

```properties
storePassword=…
keyPassword=…
keyAlias=release
storeFile=../release-key.jks
```

Without it, release builds fall back to debug signing.

### Release assets

Each release ships the same four signed APKs plus the source and a checksum file:

| File | Use |
| --- | --- |
| `ContactFlow-<version>-universal.apk` | Works on any phone. Pick this if unsure. |
| `ContactFlow-<version>-arm64-v8a.apk` | Most phones from 2017 onward. Smallest download. |
| `ContactFlow-<version>-armeabi-v7a.apk` | Older 32-bit phones. |
| `ContactFlow-<version>-x86_64.apk` | Emulators and x86 tablets. |
| `SHA256SUMS.txt` | Checksums for the four APKs. |
| `Source code (zip)` / `Source code (tar.gz)` | Generated by the host from the release tag. |

All four APKs are signed with the same key, so installing one over another keeps your data.

The workflow in `.github/workflows/build-apk.yml` builds all of them. Running it manually
(`workflow_dispatch`) with **everything** also builds the web preview and runs
`tool/check_permissions.sh` against the universal APK.

## Project layout

```
lib/
  batch/     pure batch operations (rename, numbers, company, notes)
  io/        csv · vcard · xlsx · numbers · txt · json codecs, background jobs
  search/    text folding and the fuzzy index
  services/  device contacts, local store, save and share
  state/     app state
  ui/        screens and design system
test/        format round-trips, real .numbers files, search, performance,
             batch operations, batch editor and full-app smoke tests
             goldens/ holds the screenshot baselines (tag: golden)
fastlane/    store listing (en, ar) used by F-Droid / IzzyOnDroid
fdroid/      draft F-Droid build recipe
```

### Screenshot tests

`flutter test` skips the `golden` tag. After a deliberate visual change, refresh the baselines
and commit them with the change:

```bash
flutter test --tags golden --update-goldens
```

## Permissions

`READ_CONTACTS` and `WRITE_CONTACTS` (Android), requested only when you import from or save to the phone. `READ_CALL_LOG` is requested only after **Settings → Modules → Call log** is switched on. No internet permission is declared, so the app cannot reach the network at all.

### Backup

The Files library, the undo journal and their saved contacts are excluded from Android's automatic Google Drive backup. Reinstalling the app or restoring a backup onto a new phone starts with an empty library. Use Export to keep a copy. Device-to-device transfer during phone setup is not restricted.

## Install

Releases are signed APKs. Use `ContactFlow-<version>-universal.apk` if unsure, or
`ContactFlow-<version>-arm64-v8a.apk` for most phones from 2017 onward.

## License

Code: MIT, see `LICENSE`.
Fonts: Manrope and Instrument Serif, SIL Open Font License 1.1, see
`assets/fonts/OFL-*.txt`. All licenses are also listed in the app under
Settings → Open-source licenses.
