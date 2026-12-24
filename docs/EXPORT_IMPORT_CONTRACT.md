# Export And Import Compatibility Contract

Rep, Mix, Burn exports are portable, user-scoped JSON backups. Web and iOS both use the
same API contract, and the backend remains the source of truth for validation.

## Endpoints

- `GET /export`
  - Requires an app session bearer token.
  - Returns only the authenticated user's data.
  - Strips DynamoDB keys and returns JSON collections.
- `POST /import`
  - Requires an app session bearer token.
  - Accepts `{ "mode": "merge" | "emptyOnly", "data": <export payload> }`.
  - Defaults to `merge` in clients when no mode is supplied.
  - Returns imported/skipped/renamed counts plus a compact `audit` reference.

## Export Payload

The exported JSON object may contain:

```json
{
  "exportedAt": "2026-05-25T00:00:00.000Z",
  "exercises": [],
  "templates": [],
  "logs": [],
  "programs": [],
  "gyms": [],
  "equipment": [],
  "settings": { "defaultSets": 4, "defaultReps": 8 },
  "feedback": []
}
```

Collection names intentionally match the API data model. The product UI calls
`templates` routines, but exports keep the API field name for compatibility.

## Import Validation

Imports are validated with the same resource validators used by normal writes:

- Exercises: `id`, `name`, `muscleGroup`, optional `notes`, optional
  `personalBest` (`weight`, optional `reps`, optional `date`).
- Templates/routines: `id`, `name`, optional `description`, and
  `exerciseItems`. Exercise item `weightType` may be `weight`, `double`,
  `bar_double`, `smith_double`, or `none`.
- Workout logs: `id`, `name`, `date`, `exerciseItems`, `status`, and optional
  notes/timing/PB fields. Exercise item `weightType` may be `weight`,
  `double`, `bar_double`, `smith_double`, or `none`. Status must be `planning`, `active`,
  `finished`, or `skipped`.
- Programs: `id`, `name`, ordered repeating-cycle `schedule`, required
  `startDate`, optional `insertedRestDays`, optional `description`, `active`,
  structured `progression`, structured `deload`, and freeform
  `progressionRule`.
- Settings: `defaultSets`, `defaultReps`, `defaultRestTargetSeconds`, and
  `advancedMode`.

Unknown top-level import keys and unknown resource fields are rejected. The
`exportedAt` field is accepted for provenance but is not written as account
data. The `feedback` collection is exported for support context, but is not
imported into the destination account.

Import limits are intentionally larger than normal app use:

- Up to 1,000 exercises.
- Up to 1,000 templates/routines.
- Up to 2,000 workout logs.
- Up to 100 programs.
- Up to 80 exercises per template/log.
- Up to 50 sets per exercise item.
- Rest targets are stored as optional `restTargetSeconds` values on exercise
  items and must be between 0 and 3,600 seconds.
- Supersets are stored as optional `supersetGroup` values on exercise items and
  must be `A`, `B`, `C`, or `D`.
- Set labels and effort are stored as optional `setType`, `rpe`, and `rir`
  strings on individual sets. `setType` must be `warmup`, `working`, `drop`, or
  `failure`.
- Program progression can be stored as an optional `progression` object with
  `type`, `minReps`, `maxReps`, `repIncrement`, and `weightIncrement`.
  Supported types are `double_progression`, `linear_weight`, `linear_reps`, and
  `none`.
- Program deloads can be stored as an optional `deload` object with `type`,
  `everyWeeks`, `loadPercent`, `repPercent`, and `startDate`. Supported types
  are `every_n_weeks` and `none`.
- Up to 70 cycle days per program.
- Up to 1,000 inserted rest days per program.

## Import Modes

### Merge

`merge` is the default and is safe for non-empty accounts.

- Existing IDs are skipped and never overwritten.
- New exercises, templates/routines, logs, and programs are inserted.
- Exercise, template/routine, and program name collisions are renamed with
  `(imported)`, then `(imported 2)`, and so on.
- Workout log name collisions are checked per date and renamed the same way.
- Imported settings replace current settings when the export includes settings.

### Empty Account

`emptyOnly` is for full-account restores.

- The backend refuses the import with `409` if the destination already has any
  exercise, template/routine, workout log, or program records.
- Settings alone do not make the account non-empty.
- When allowed, imported records are written directly after validation.

## Versioning Notes

Exported `revision` and `updatedAt` fields are accepted by import files for
backward compatibility, but imported resources are written with fresh backend
revision metadata in the destination account. Do not depend on exported revision
numbers surviving a restore.

When adding a new persisted field, update this contract, backend validation,
web models, iOS models, and import tests together.

## Support Audit

Every successful import writes an `IMPORT#...` audit item in the destination
account. Audit rows are not included in exports. They store the import mode,
Request ID, source export timestamp, source counts, pre-import account counts,
imported counts, and capped skipped/renamed samples so support can investigate
restores without replaying the original file.

## Gym inventories

Exports include `gyms` and optional routine `gymId` associations. See
[Gyms and routine assignments](GYMS.md) for the schema, limits, API examples,
and merge behavior. A gym-only account is not empty for restore purposes.
