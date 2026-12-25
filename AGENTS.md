# Workout Planner — Codex Guide

## Efficient Start

- Use this guide and supplied session context before exploring. Check
  `git status --short --branch`, `git diff --stat`, and `git diff --cached --stat`,
  then inspect relevant hunks. Keep unrelated edits and artifacts out of scope.
- Start with the paths below and narrow `rg` searches; expand only when the
  current evidence leaves a concrete question unanswered.

| Work | Start here |
|---|---|
| Web behavior and API calls | `src/`, `src/api.js`, `src/index.css` |
| iPhone UI and shared models | `ios/WorkoutPlanner/Views/`, `ios/WorkoutPlanner/Support/Models.swift` |
| API and request validation | `backend/src/handler.mjs`, `backend/src/validation.mjs` |
| Training evidence | `src/setEvidence.js`, native `isRecordedWorkingSet`, Training evidence below |
| Release or operations | `docs/OPERATIONS.md`, `.github/workflows/release.yml`, `.github/workflows/verify.yml`, `.github/workflows/testflight.yml` |

- Pick validation for the affected surface: web tests/lint/build for web work,
  backend tests for API work, and a relevant native build plus screen inspection
  for iOS UI changes. Contract changes require coverage across clients and API.
  Documentation-only edits need diff, path/link, and whitespace review.
- Run checks once after related edits settle. Do not reinstall dependencies,
  repeat passing builds, or run release/backup workflows without a concrete need.
- For requested releases, follow `docs/OPERATIONS.md` and inspect CI for the
  final pushed SHA. Verify live `/api/healthz`, `/api/version`, and applicable
  TestFlight results separately; distinguish upload from tester availability.

## What This Project Is

Rep, Mix, Burn is a React web app plus native SwiftUI iPhone app for tracking workouts.
Both clients sync through the same Node API and DynamoDB table.

## Current Deployment Shape

The active production path is EC2 + Docker Compose.

```text
Browser / iOS app
      ↓
Nginx frontend container
      ↓ /api
Node API container
      ↓
DynamoDB
```

## Key Tech

| Layer | Choice |
|---|---|
| Web UI | React 19 + Vite |
| Native UI | SwiftUI iOS 17 |
| Styling | Vanilla CSS in `src/index.css` |
| API | Node 22 ESM, `backend/src/handler.mjs` |
| Auth | Google/Apple provider token exchange → signed app session |
| Database | DynamoDB single-table |
| Deploy | GitHub Actions → shared `jimgreco/release-tools` server workflow → GHCR images → `release.py` on EC2 |
| Tests | Vitest + Testing Library, Node built-in backend tests |

## Auth Contract

- Provider ID tokens are sent only to `POST /auth/google` or `POST /auth/apple`.
- The backend verifies provider tokens with real expiry/audience checks.
- The backend returns a 30-day app session: `{ token, expiresAt, user }`.
- Data routes require `Authorization: Bearer <app session>`.
- Web stores the app session in localStorage with expiry enforcement.
- iOS stores the app session in Keychain.
- Dev bypass is local-only: `VITE_DEV_BYPASS_AUTH=true` plus `LOCAL_AUTH_BYPASS=true`.

## Data Model

```js
// Exercise
{ id, name, muscleGroup, notes, equipmentAlternatives?: [{ equipmentId }], personalBest: { weight, reps?, date? } }

// Equipment library entry (preloaded and user-created share one collection)
{ id, name, category, details }

// Gym
{ id, name, notes, equipment: [{ id, equipmentId, name, category, details }] }

// Template
{ id, name, description, gymId?, exerciseItems }

// WorkoutLog
{ id, name, date, notes, exerciseItems, startTime, endTime, status, hasPB, pbExerciseIds }

// ExerciseItem
{ exerciseId, weightType, sets }
```

DynamoDB keys:

```text
PK = USER#<providerSub>
SK = EQUIPMENT#<id> | GYM#<id> | EXERCISE#<id> | TEMPLATE#<id> | PROGRAM#<id> | LOG#<id> | SETTINGS | FEEDBACK#...
```

## Common Commands

```bash
npm ci
npm test
npm run lint
npm run build

cd backend
npm ci
npm test
npm audit --omit=dev
# requires DynamoDB Local or USE_AWS=true AWS credentials
npm run recovery:check
```

Local API:

```bash
# requires DynamoDB Local on localhost:8000
node backend/init-table.mjs
node backend/local-server.mjs
```

## Development Guidelines

- All web API calls go through `src/api.js`.
- Keep web and iOS behavior in parity when touching visible product behavior.
- Backend request shape changes must update `backend/src/validation.mjs`, web,
  iOS, and tests together.
- Keep `backend/local-server.mjs` safe for both local dev and production Docker:
  local defaults only apply when not production.
- Use `docs/OPERATIONS.md` for release, backup, restore, rollback, and support
  checks.
- `GET /healthz` and `GET /version` are public production smoke endpoints.
- Server errors include `requestId` and `X-Request-Id`; preserve those in
  support-facing client messages.

## Training evidence

Workout sets support optional `completion` (`recorded`, `skipped`, `unrecorded`). Legacy sets count only when actual positive reps are present; placeholders, skipped sets and warm-ups do not count as working-set progress. Keep web `src/setEvidence.js` and native `isRecordedWorkingSet` aligned. RIR is available in normal logging; unknown stays blank in the UI and serializes as `rir: null`; an explicit `"0"` must remain zero. Accept missing/blank RIR from older clients as unknown and never infer that historical zeros were entered deliberately. Native model regression check: `swiftc ios/WorkoutPlanner/Support/Models.swift ios/Tests/WorkoutSetRIRCheck.swift -o /tmp/repmixburn-rir-check && /tmp/repmixburn-rir-check`. Planned effort lives in optional exercise-item `targetRIR` (integer 0–10 or null), separate from actual set `rir` and phase `targetRir` guidance. Missing targets stay unspecified. Targets apply to rep-based working sets; suppress them for warmups and timed exercises. The API preserves saved targets when older clients omit the field; new clients send null to clear. Never backfill historical sessions or overwrite phase guidance. Exercise items carry optional `baselineId` and `techniqueNote`; carry these into subsequent workouts and compare only within the current baseline. Preserve prior workouts and avoid comparing new-baseline sets against old global personal bests. Export these fields unchanged.

Native Live Activity imports must merge set changes against the published base while preserving the app's exercise/set structure, RIR, equipment setup and baseline metadata. Never rebuild the workout from the limited shared representation; stale layouts must not restore removed exercises. Publish builder removals immediately. All native writes for the same workout (including pending retries, conflict saves and deletion) go through `WorkoutLogWriteQueue`; retain the exact pending-entry guards. Regression check: `swiftc ios/WorkoutPlanner/Support/Models.swift ios/Tests/WorkoutLogPersistenceCheck.swift -o /tmp/repmixburn-persistence-check && /tmp/repmixburn-persistence-check`.

Add Set may retain the previous row's inputs for convenience, but new live rows
must start with `completion: unrecorded` and no rest/RIR/RPE evidence. Explicit rep
entry or Complete records the row; untouched added sets must not inflate progress.
Persist each latest log intent in its account-owned pending queue before waiting for older writes. Capture the API/session and store generation at enqueue time; reject work after an account reset before sending or applying its result. `AccountOfflineSyncCheck.swift` covers queued edits/deletions and account switches with the real store/API.

Repeat last set (`src/repeatSet.js` and `ExerciseItem.repeatingLastSet`) is an
active-workout convenience only. Prefill the first eligible unfinished row from
the nearest earlier recorded row of the same set type. Never infer evidence from
placeholders, skipped/unrecorded sets, or another workout. Copy actual reps,
side mode and raw load; preserve targets and item/setup identity. The destination
stays unrecorded, with no copied RIR/RPE/rest evidence. Repeated taps do not advance
or complete it. Pause blocks this action; history and routine editing omit it.
Native regression: compile `Models.swift` with `ios/Tests/RepeatLastSetCheck.swift`.
`ios/Tests/run.sh` runs all of these native checks, as CI does on pull
requests that can affect the iPhone app (`ios-tests` in `verify.yml`, which also
builds the app); releases from `main` do not wait for it. A new `*Check.swift` file is included by itself.

Finishing an active workout reviews unrecorded working sets before saving. The
web `unfinishedWorkoutSets` and native equivalent preserve original set numbers,
exclude skipped sets/warmups, and keep repeated prefills unrecorded. Returning or
dismissing the review never finishes the workout; explicit confirmation preserves
the missing evidence. Keep duplicate finish guards, pending/error retry state,
and account/session fencing around confirmation and every awaited write. History
editing bypasses this active-workout review. Web dialogs isolate the background,
trap keyboard focus, and restore the trigger on dismissal. Native regression:
compile `Models.swift` with `ios/Tests/WorkoutFinishReviewCheck.swift`.
Native log writes acknowledge only the exact sent intent on known 400/422
validation rejection, so a rejected finish cannot replay after returning to the
active draft. Preserve newer queued edits, conflict review, and uncertain results
(offline, 401, 408, 429, 5xx). `AccountOfflineSyncCheck` covers these boundaries.


## Workout pause timing

An active log may carry `pausedAt` (epoch milliseconds) and `pausedDurationMs`
(accumulated milliseconds). Keep `status: active` and the original start/end
timestamps; subtract paused duration when displaying elapsed/history time.
Resume shifts only running `restStartTime` values by the paused interval. Finish
settles running rests and includes the final pause in accumulated duration.
The app and Live Activity freeze timers and block set/rest actions while paused.
Ship the API validator support before testers use Pause in a new native build.
Native timing regression: `swiftc ios/WorkoutPlanner/Support/Models.swift ios/Tests/WorkoutPauseCheck.swift -o /tmp/repmixburn-pause-check && /tmp/repmixburn-pause-check`.

## Weight guidance

Weight advice lives in `src/workoutHistory.js` and the matching helpers in `Models.swift`. A recorded, weighted working set below its prescribed range produces a Lower weight cue, ahead of the existing Add weight cue. Align working-set positions while excluding warmups, skip missing/skipped/unrecorded evidence, check side reps separately, and retain setup/baseline/weight-mode/Smith context matching. Use the latest finished occurrence; bodyweight and timed exercises have no weight cue. Advice never edits loads or treats blank RIR as failure. Live Activity decrease reasons travel per exercise so widget navigation cannot carry them to another movement. Native autosaves must not downgrade a finished workout to active/planning after delayed field callbacks.

Add weight checks the last prescribed working-set position, excluding warmups in
both the routine and history. A shared rep range applies to each recorded side;
side-specific ranges override it. Explicitly blank sides remain missing evidence,
and malformed or reversed ranges cannot produce an increase cue.

## Smith load recording

`smith_double` means plates on one side x 2 plus `setupProfile.smithBarWeight` (machine-specific unloaded resistance in pounds, optional 0–500). Missing/null means unknown; explicit zero is valid. Preserve setup snapshots in logs/prescriptions. Unknown Smith totals must not generate volume/estimated-max/PR values; working sets still count and raw plates remain visible. Use `src/weight.js` and native `effectiveRecordedWeight` consistently. Different Smith resistance snapshots are separate comparison contexts. Never default Smith resistance to the standard barbell 45 lb. Native regression check: `swiftc ios/WorkoutPlanner/Support/Models.swift ios/Tests/SmithWeightCheck.swift -o /tmp/repmixburn-smith-check && /tmp/repmixburn-smith-check`.


## Personal bests by setup

Contextual PBs come from finished workout history, keyed by exercise, technique baseline, equipment setup ID, weight mode and Smith resistance snapshot. Web helpers live in `src/progress.js`; matching native helpers live in `Models.swift`. The first eligible working set establishes the setup PB; higher total weight wins, with reps (including side-specific reps) as the tiebreaker. Unknown Smith totals and unweighted sets are ineligible. Keep numeric PB payload strings free of display formatting.

`logsWithPersonalBests` reconstructs contextual badges from full history before date filtering, recovering previously skipped PBs and reflecting corrected/deleted workouts without changing recorded sets. Finish/Save persists the current workout's derived flags; on edit, compare with earlier workouts, never the PB cache produced by that same or a later workout. The existing exercise-level, manually editable PB remains separate for unscoped workouts. Contextual PBs are displayed as Setup PB in workout and exercise views; starting a new technique baseline starts a new record context. Native regression: `swiftc ios/WorkoutPlanner/Support/Models.swift ios/Tests/PersonalBestContextCheck.swift -o /tmp/repmixburn-pb-check && /tmp/repmixburn-pb-check`.

## Release isolation

`release.yml` (the standard release-tools template) runs `verify.yml` on pull
requests, pushes to main and manual runs. Main pushes deploy production web/API
once `verify` passes and automatically upload TestFlight through `testflight.yml`;
pushing main is therefore a release. Do not dispatch a second native upload for
that commit. A manual `Release` dispatch on main releases only what its `server`
and `ios` checkboxes select.

The server release is the shared, commit-pinned
`jimgreco/release-tools/.github/workflows/server-release.yml`, driven by
`.github/release/server.json`: it builds the `backend` (`-api`) and `frontend`
(`-web`) stages as exact-commit ARM64 images in GHCR, then `release.py` on the
host verifies live Compose labels/config hashes, swaps only `workout_api` and
`workout` (image plus `GIT_COMMIT`/`BUILD_TIME`/`APP_VERSION`), health-checks the
exact build and rolls back on failure. Nothing is built or rsynced on EC2, and
shared `.env`/overrides are never rewritten. When bumping the version, update
`package.json` and the three `1.5.0`-style values in `server.json` together (CI
checks they match). The iOS upload uses `release-tools/ios/{prepare,upload,cleanup}`
with `.github/scripts/release-policy.json`.

Docker contexts must exclude root/nested `.env*`, PEM/key files, `.ssh`, and `.aws`,
including backend and public-asset subdirectories. CI runs the synthetic fixture
check against the frontend source stage, backend image, and production
`frontend` image, using only a disposable clean Git archive.

## Legacy offline recovery

`docs/offline-account-boundaries.md` describes the explicit review flow. Keep retained v1 bytes immutable. Recovery attribution and staged comparisons live together in `forge.legacyRecoveryReview.v1`; they never enter automatic pending queues. Recovered writes require the reviewed revision, exact account/session fencing and no newer pending change. Do not erase decision receipts to retry a historical record. Set aside is reversible and retains the original; deletion/unknown ownership require separate review.

Recovery requires an existing cloud copy with a positive revision. Logs, exercises, routines and programs can be hard-deleted, so absence cannot distinguish never-saved work from a deliberate deletion. Missing/deleted/unversioned copies are export-only; never issue a recovery write with expectedRevision zero. A lost successful response followed by another client’s deletion must remain a conflict on retry.

## Remembered workout equipment

`newWorkoutEquipment` in `src/equipmentSetups.js` and `Models.swift` derives the
last setup from account-owned finished logs, keyed by exercise ID. An occurrence
qualifies only with recorded reps (including warmups) or `setupSelectionMade:
true`, which the workout picker sets for an explicit choice, including
Unspecified. Untouched/skipped defaults, plans and active/discarded sessions do
not teach a preference. Session time orders usage; editing an old log does not
promote its `updatedAt`. An unchanged routine may restore the latest eligible
finished equipment override from that same routine: that session's saved
prescription for the exercise must match the routine's current setup and
baseline. Compare per exercise against that snapshot, never the routine's
`updatedAt`: bulk edits to other exercises, sets or note wording must not drop the
machine chosen last time (that blanked last-time prefills in Nov 2026). When only
the note was reworded, show the routine's current note. Missing provenance or a
changed setup/baseline keeps the routine's explicit constraint. A technique-only
change on the same equipment does not override an explicit routine baseline. Explicit Unspecified and deleted
overrides must not fall back to the old routine machine. Resolve only on new-item
creation, never resume/render. Deletion tombstones block defaults
without rewriting historical snapshots. Current library details win, and changed
Smith resistance excludes stale load history. Setup choices save immediately;
resume reads the account's pending intent while requests are in flight. Keep the
API validator and optional native field aligned. Run
`ios/Tests/RememberEquipmentSetupCheck.swift` with `Models.swift` and the real
store `AccountOfflineSyncCheck.swift` for offline and account boundaries.

## Routine copies

Duplicate routine opens an unsaved independent prescription in the existing editor.
Web `duplicateRoutine` and native `WorkoutTemplate.duplicated` preserve exercise
order, sets, equipment/setup/baseline/effort metadata and gym, but never reuse the
source ID, revision or update timestamp. Copy names are case-insensitively unique
within the current library and fit the API's 120 UTF-16-unit limit. Cancel writes
nothing; save retries keep the same draft ID. Keep session checks and synchronous
save guards around editor writes. The shared synthetic fixture is
`test-fixtures/duplicate-routine.json`; compile `Models.swift` with
`ios/Tests/DuplicateRoutineCheck.swift` and pass that fixture path. The real-store
`AccountOfflineSyncCheck` covers offline copy retries and account switching.

## Remembered reps in reserve

`src/rememberRir.js` and matching native helpers derive a per-exercise RIR prefill
from the latest recorded non-warmup set in account-owned finished logs. Session
time orders history; editing an old workout does not promote it. Latest unknown
clears the default; legacy zero without explicit recorded completion is ambiguous
and must not be learned. Plans, active/discarded sessions, skipped/untouched sets,
warmups and timed exercises do not teach a default.

Resolve only when creating an exercise entry. `placeholderRir` is an editable
snapshot, separate from actual `rir` and prescribed `targetRIR`; persist it through
the API and offline drafts. Explicit rep entry/Recorded/Complete accepts the hint;
editing RIR or choosing Not sure clears the hint. Added sets may carry a hint but
remain unrecorded with no actual effort. History/routine editing never applies
new defaults. Live Activity has no RIR input; its completion clears the unaccepted
hint without creating actual RIR. Run `RememberRIRCheck.swift` with `Models.swift`
and `AccountOfflineSyncCheck.swift` for serialization/account durability. Deploy
the optional API field before clients that send it.
