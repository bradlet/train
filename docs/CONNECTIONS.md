# Connections

How the app talks to services outside the device: Google Sheets sync, CSV export and import, and Apple Health import, all on one connections layer (see [Architecture](#architecture-21)). Design decisions are in [planning/CONNECTIONS.md](planning/CONNECTIONS.md).

## Google Sheets Sync

Sheets Sync is opt-in. Once it's enabled in **Settings → Google Sheets**, the app overwrites a Google Sheet's Cardio and Strength tabs with the whole history on every change, debounced to 10 seconds. The sheet is a read-only mirror: edits made in it are lost on the next sync. The app creates the sheet in the user's Google Drive the first time sync is enabled, and stores its ID in `AppConfiguration`.

To sign in, the app needs an **iOS OAuth 2.0 client** registered for its bundle ID. The `GoogleSignIn-iOS` SDK keeps the tokens in the iOS Keychain. iOS OAuth clients are public clients that use PKCE, so there is no client secret.

The app requests only the **`auth/drive.file`** scope. It gives access to just the files the app creates, it's **non-sensitive**, and it needs no Google verification. Never add `auth/spreadsheets`: that scope is sensitive and would trigger verification.

### Current client

| | |
|---|---|
| GCP project | `train-ha-prod`, created by [`scripts/gcp/bootstrap.sh`](../scripts/gcp/bootstrap.sh) |
| Publishing status | In production |
| Bundle ID | `com.bradlet.train` |
| Team ID | `CB9HS9S84R` |
| App Store ID | `6839394174` (Train: Built to Endure) |
| Client ID (`GIDClientID`) | `81188376099-3srh0cv25oblvnoukf7n6tvfqemosggn.apps.googleusercontent.com` |
| Reversed scheme (`CFBundleURLSchemes`) | `com.googleusercontent.apps.81188376099-3srh0cv25oblvnoukf7n6tvfqemosggn` |

> `Train/Info.plist` holds this client's `GIDClientID` and reversed scheme. It replaced an earlier Testing-mode client in another GCP project, which was deleted when the old app was retired (#11).

### Setup

```mermaid
flowchart LR
    S["scripts/gcp/bootstrap.sh<br/>project + Sheets/Drive APIs"] --> C["Console checklist<br/>branding · audience · scope · iOS client"]
    C --> P["Info.plist<br/>GIDClientID + reversed URL scheme"]
    P --> V["Verify sign-in<br/>History → Google Sheets Sync"]
```

#### 1. GoogleSignIn-iOS package

The `GoogleSignIn` product of `https://github.com/google/GoogleSignIn-iOS` (9.x) is linked to the app target. The sync code is gated behind `#if canImport(GoogleSignIn)`, mirroring the MLX pattern, so the project still builds without it; sync then throws `notImplemented`.

#### 2. Run the bootstrap script

```bash
scripts/gcp/bootstrap.sh                      # project train-ha-prod
PROJECT_ID=some-other-id scripts/gcp/bootstrap.sh
```

The script is idempotent. It creates the project if it's missing and enables the **Google Sheets API** and **Google Drive API** if they aren't already on. Re-running it changes nothing. It passes `--project` on every call, so your active gcloud configuration is never changed. No billing account is needed.

#### 3. Console checklist (gcloud can't do these)

The script prints this checklist with deep links into **Google Auth Platform** for the project:

1. **Branding**: app name *Train*, plus the user support and developer contact emails. Publishing an External app requires all of these; Publish stays disabled until they're set, even if no field shows an error:
   - **App home page:** `https://bradlet.com/train/`
   - **Privacy policy:** `https://bradlet.com/train/privacy/`
   - **Terms of service:** `https://bradlet.com/train/terms/` (a real terms page, not a reused one: Google checks each link is what it claims to be)
   - **Authorized domain:** `bradlet.com`

   All three pages are static HTML in the `bradlet.github.io` repo (`public/train/`), deliberately unlinked from the rest of the site. Keep the privacy policy in step with what the app actually sends off the device.

   The **authorized domain must be verified** in [Google Search Console](https://search.google.com/search-console) first, as a **Domain** property, by an owner of the GCP project. `bradlet.com`'s DNS is on Cloudflare, so the verification TXT record lives there; leave the existing TXT records (SPF for mail, older verifications) in place. The **logo** is the app icon (`scripts/generate_app_icon.py`). With the domain verified, Google's branding verification ran automatically and passed quickly, logo included.
2. **Audience**: user type **External**, then **Publish app** so the status reads **In production**. With only the non-sensitive `drive.file` scope, there's no scope review, and it ends Testing mode's 7-day refresh-token expiry. No test users are needed.
3. **Data access**: add `https://www.googleapis.com/auth/drive.file`, and nothing else.
4. **Clients**: **Create client → iOS**, with the app's bundle ID. Team ID `CB9HS9S84R`. The App Store ID only exists once the App Store Connect record does; add it then. Copy the **Client ID** into [Current client](#current-client).

#### 4. Wire the client into the app

In `Train/Info.plist`:

```xml
<key>GIDClientID</key>
<string>1234567890-abcdef.apps.googleusercontent.com</string>
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleURLSchemes</key>
        <array>
            <string>com.googleusercontent.apps.1234567890-abcdef</string>
        </array>
    </dict>
</array>
```

The URL scheme is the client ID **reversed**: drop `.apps.googleusercontent.com` and prepend `com.googleusercontent.apps.`. The client's detail page in the console shows the exact value, so copy it from there.

#### 5. Verify

Build and run, then open **Settings (the gear on any tab) → Connections → Mirror to Google Sheets**. Sign in with any Google account and grant the scope. The app creates a spreadsheet in your Drive with a Cardio and a Strength tab and writes the history to both.

### What the user sees in-app

- **Disabled** (the default): Settings shows **Mirror to Google Sheets**. Tapping it opens a confirmation saying plainly that sync is one-way and overwrites the sheet, so edits made in it are wiped on the next sync. Confirming runs OAuth, creates the spreadsheet (Cardio + Strength tabs) and does the first sync.
- **Enabled, healthy**: Settings shows **Synced** and **Turn Off Google Sheets Sync**. Any save to cardio or strength (picked up from `ModelContext.didSave`) waits 10 s, then uploads both tabs silently. A spreadsheet from before the tabs existed is migrated on its first sync: `Sheet1` becomes Cardio and a Strength tab is added.
- **Enabled, last sync failed** (a transient network or API error): a red dot appears on the Settings gear, and Settings shows **Retry Sync** with the reason.
- **Enabled, but the token is missing or expired**: Settings shows **Sign in to Resume Sync** (and the gear gets a red dot). This happens on a fresh device or with the Testing-mode 7-day expiry. Signing in again (even over a stale cached session) re-syncs to the **same** spreadsheet; it never creates a new one.

## Architecture (#21)

Every import and export goes through one layer in `Train/Services/Connections/`.

```mermaid
flowchart LR
    subgraph Store["SwiftData"]
        Ex[Exercise + Workout]
        St[StrengthLift + StrengthRecord]
        IB[ImportBatch]
    end
    Store -- TrainingSnapshot.load --> Snap[TrainingSnapshot]
    Snap --> CC[WorkoutCSV rows] & SC[StrengthCSV rows]
    CC & SC --> Sheets[GoogleSheetsTarget<br/>Cardio + Strength tabs]
    CC & SC --> Files[TrainingCSVBundle<br/>two files in a folder]
    Engine[SyncEngine<br/>didSave → debounce → export] --> Sheets
    Files2[Picked CSV files] -- header → kind --> Rec[TrainingRecord]
    Health[AppleHealthTarget] --> Rec
    Rec --> Imp[TrainingImporter<br/>dedupe by externalID · batch · undo]
    Imp --> Store
```

| Piece | Role |
|---|---|
| `TrainingRecord` | The interchange model: `.cardio(Cardio)` or `.strength(Strength)`, in internal units, with an `externalID`. |
| `TrainingSnapshot` | Everything an export writes, read once: recorded cardio, every strength record with its lift, the unit preference. |
| `CSVTable` | RFC 4180 tokenizing and escaping, and a header that finds columns by name. |
| `WorkoutCSV` / `StrengthCSV` | Pure codecs, record ↔ rows. Sheets tabs and CSV files use the same rows. |
| `TrainingCSVBundle` | Manual export (two files in one folder) and multi-file import (kind detected per file). |
| `TrainingImporter` | The only import write path: dedupe, `ImportBatch` stamping, Undo. |
| `ConnectionTarget` | Identity and capabilities. `AutoExportTarget` (Sheets; CSV auto-export in #23) and `ImportSourceTarget` (Apple Health) refine it. |
| `CSVAutoExportTarget` | Keeps `train-cardio.csv` and `train-strength.csv` current in a folder the athlete picks. The bookmark is device-local (`UserDefaults`). |
| `ConnectionAlert` | Picks the one dismissible Home banner for a paused target. |
| `SyncEngine` | Debounces training saves and exports to every connected auto-export target, owning their `ConnectionStatus`. |

**Rules**

- **`externalID` dedupes imports, nothing else.** It is the source's ID (HealthKit UUID), or the app's own UUID for records made here. An import skips any record whose anchor is already present (`Exercise.id`, `Workout.externalID`, `StrengthRecord.id` or `StrengthRecord.externalID`), and the Health picker shows those records as imported. Exports never merge by it: Sheets is overwrite-only.
- **Every import goes through `TrainingImporter`** so it is logged and can be undone. The rows it creates carry `importBatchID`. Undo deletes exactly those rows, plus any lift the import created that is left with no records and no board card.
- **Sync is driven by saves, not call sites.** `SyncEngine` listens for `ModelContext.didSave` touching `Exercise`, `StrengthRecord` or `StrengthLift`. Batch flows (imports, Undo, retry, connect) call `syncNow()` so the mirror updates at once. Keep the `syncNow()` / `performSync()` split: the debounce task calls `performSync()` directly, because routing it through `syncNow()` would cancel the in-flight upload.
- **Apple Health import is always confirmed.** Train notifies about new workouts (below), but only the athlete's tap on Import brings them in.
- **An import can fill a planned session (#55).** In the Health sheet, a ticked workout on a day with an unrecorded planned session in the same family (any run can fill a run) is suggested for that session by `PlannedSessionMatcher`: exact type first, then the closest planned distance, then duration, and one session per import. The row's menu picks another candidate or "Add as a New Workout". `TrainingImporter.importRecords(…, filling:)` records the actuals onto the session the way `RecordWorkoutSheet` does: the session keeps its name, type, targets and plan link, takes the import's time of day, and its `Workout` carries the external ID and `importBatchID`. A session that was recorded meanwhile falls back to a new workout, so nothing recorded is overwritten. Undo clears just the recording and keeps the session. CSV imports never fill.
- **Unticked Health workouts are hidden.** Tapping Import (or **Hide N** with nothing ticked) hides every listed workout left unticked; Cancel hides nothing. Hidden workouts are `HiddenImport` rows (external ID, source, date), a small synced list written only through `HiddenImports`. They aren't listed and never notify. **Show Hidden** in the sheet lists them again, and importing one, from any source, removes its row.
- **What fills or hides is reviewed first.** When a commit would fill a session or hide a workout, `HealthImportReview` lists the fills (plan → actuals), the new workouts and the hidden ones in a `ChangeReview`, with a footer saying where to find hidden workouts later. A plain import applies straight away. The review must describe exactly what the commit writes.
- **Status is one model.** `ConnectionStatus` is `disconnected`, `connected(lastSync)`, `syncing` or `needsAttention(reason, action)`, where the action is `signIn` or `retry`. The Settings gear's dot reads every auto-export target through `SettingsBadge.forConnections`.

## CSV column reference

Export writes `train-cardio-<date>.csv` and `train-strength-<date>.csv` into a `train-export-<date>` folder. The Sheets tabs carry the same columns. Import reads columns **by header name**, in any order, after trimming, lowercasing, and turning spaces into underscores. A missing column takes its default and an unknown one is ignored. A file whose header has a `lift` column is strength; anything else is cardio.

### Cardio (`train-cardio-*.csv`, Cardio tab)

| Column | Values | Default when missing |
|---|---|---|
| `date` | `M/D/YYYY`, `YYYY-MM-DD` or ISO 8601 (**required**) | none |
| `name` | text | the type's name |
| `type` | short key (`easy`, `long`, …) or display name | `other` |
| `duration` | `1h 30m`, `40m`, `90s`, or plain seconds | 0 |
| `distance` | number, in the unit chosen at import (see note below) | 0 |
| `notes` | text | blank |
| `feeling` (alias `felt_rating`) | 1–5; blank or 0 = unrated | unrated |
| `perceived_exertion` (alias `rpe`) | 1–10; blank or 0 = unrated | unrated |
| `counts_toward_training` (alias `counts_toward_mileage`) | `true`/`false` | `true` |
| `key_workout` | `true`/`false` | `false` |
| `source` | `Manual`, `CSV`, `Apple Exercise App`, … | `CSV` |
| `id` | dedupe anchor | none (no dedupe) |

> **Gotcha: the cardio `distance` column has no unit.** Exports (CSV, auto-export, Sheets) write it in the units setting at export time; the import sheet reads it in the unit it shows, which starts on the current units setting. A file exported in km and imported with miles set is read 1.6× too long unless the athlete switches **Cardio Distance Unit**. Strength rows name their own `unit`, so they are safe.

A cardio header **without** a `date` column is read positionally in the order above (legacy files).

### Strength (`train-strength-*.csv`, Strength tab)

| Column | Values | Default when missing |
|---|---|---|
| `date` | as cardio (**required**) | none |
| `lift` | lift name (**required** unless `lift_id` is present) | name from `lift_id` |
| `muscle_group` | `Chest`, `Quads`, `Full Body`, … | `Other` |
| `metric` | `weight`, `reps`, `time`, `distance` | from `unit`, else `weight` |
| `value` | number, or `m:ss` for time; blank = done with no number | done |
| `unit` | `lb`, `kg`, `reps`, `s`, `yd`, `m` | the metric's imperial unit |
| `measurement` | `max`, `average`, `firstSet`, `lastSet`, `min` (weight/reps only) | none |
| `light` | `true`/`false`, a light-week session | `false` |
| `notes` | text | blank |
| `counts_toward_training` | `true`/`false`, the lift's opt-out (applied only to a lift the import creates) | `true` |
| `lift_id` | the lift key: a library ID or `name:<name>` | from `lift` |
| `id` | dedupe anchor | none (no dedupe) |
| `sets` | sets performed, for a reps lift ("3 × 12": `value` is the 12) | none |

## Connections dashboard (#23)

**Settings → Connections** has a card per connection:

- **Google Sheets:** status, Open Sheet, turn on/off, sign in or retry.
- **CSV:** export the pair, import any mix of files, and auto-export to a folder.
- **Apple Health:** last import, Import now, the new-workout notification switch, and a "Using a Garmin watch?" tip. Garmin has no card of its own.

Below the cards, **Import History** lists recent imports, each with Undo. A target in `needsAttention` puts one banner on Home. Dismissing it holds until the same target fails for a different reason. The Settings gear and the Connections row carry the status dot. Cardio → Progress and Strength → Progress each have a toolbar export for their own file.

## Garmin

Garmin activities reach Train **only through Apple Health**: Garmin Connect writes each activity to Health, and Train notifies the athlete to import it (below). The Apple Health card's "Using a Garmin watch?" tip says how to turn that on. Train has no Garmin card, no FIT import and no Garmin sign-in.

```mermaid
flowchart LR
    Watch["Garmin watch"] --> GC["Garmin Connect"] --> H["Apple Health"] --> T["Train (notify → confirm → TrainingImporter)"]
```

- **Garmin is recognised, best effort.** A Health workout whose source bundle ID contains "garmin" (`HealthKitWorkout.isFromGarmin`) is titled "New run from Garmin" in its notification and imported with `WorkoutSource.garmin`. Nothing else depends on it.
- **Cardio only (#36).** Garmin strength sessions aren't imported; lifts are logged in Strength.
- **FIT import (#22) was removed on 2026-11-28:** too many steps. Records it imported keep their `fit:` anchors, `WorkoutSource.garmin` and `ConnectionID.garmin` import-log rows.
- **No direct Garmin connection (#35).** Being a Connected App in Garmin Connect (as INTVL is) means the Garmin Connect Developer Program. Its free Starter tier reopened on 2026-10-21 but is push-only to an HTTPS webhook, and the OAuth 2.0 PKCE token exchange and refresh both require a client secret, so it needs a backend. Train has none, and the athlete's data stays on device, so this was declined on 2026-11-28.

## New-workout notifications (#37)

When any app saves a cardio workout to Apple Health (an Apple Watch, or Garmin Connect syncing a Garmin activity), Train posts a notification. Tapping it opens the Apple Health import sheet with that workout ticked. Nothing imports until the athlete confirms.

```mermaid
sequenceDiagram
    participant G as Garmin Connect / Apple Watch
    participant H as Apple Health
    participant W as HealthWorkoutWatcher
    participant N as Notification
    participant S as ImportHealthKitSheet
    G->>H: saves a workout
    H->>W: HKObserverQuery (background delivery)
    W->>H: anchored fetch since the last anchor
    W->>W: cardio, recent (48 h), not in Train, not hidden
    W->>N: one notification for what's left
    N->>S: tap (HealthImportRouter), workouts ticked
    S->>S: review fills and hides → TrainingImporter + HiddenImports
```

- **On by default, once Apple Health is connected.** The watcher starts from `TrainApp.init` (so a background relaunch has its observer), but only after Health access was requested. It never prompts for Health itself. The first run with Health connected asks for notification permission, and the first fetch only records the anchor, so history never notifies.
- **One switch, on by default** ("Notify me about new workouts" on the Apple Health card), covering every source. Turning it off stops the observer. The switch and the anchor live in this device's `UserDefaults`, never in the synced `AppConfiguration`.
- **Garmin is named, not detected as a connection.** A Garmin Connect workout's notification says "from Garmin"; see [Garmin](#garmin).
- **Cardio only.** Strength and mobility sessions (`HealthKitWorkoutMapper.nonCardioTypes`) never notify.
- The pieces: `HealthWorkoutObserving` (live on `LiveHealthKitImportService`, `StubHealthWorkoutObserver` for tests), `NewWorkoutNotifying` (`LiveNewWorkoutNotifier` over `UNUserNotificationCenter`), `NewWorkoutNotification` (pure content), `HealthWorkoutWatcher` (`@Environment(\.healthWatcher)`), and `AppDelegate`, which routes taps to `HealthImportRouter`. The entitlement is `com.apple.developer.healthkit.background-delivery`.
