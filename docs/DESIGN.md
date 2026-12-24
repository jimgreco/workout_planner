# Design principles: Rep, Mix, Burn

Draft from `src/index.css` and `AGENTS.md`. Correct anything that is wrong.

## Visual system

- Vanilla CSS in `src/index.css`, tokens on `:root`. Accent is mint: `--accent #45d6b5`, `--accent-light #8be9d2`, `--accent-dark #2ebd9e`. Dark background `--bg #070b12` with `--border #283447`; the light scheme uses `--bg #f3f6fa` and `--border #d5deea`.
- The logo colors derive from the accent (`--logo-ember*`). Change the accent, not the logo.
- Icons are `lucide-react` on web; the iPhone app uses `ios/WorkoutPlanner/Support/Theme.swift`.

## Patterns

- The live workout is the main screen. Set rows are large, numeric and editable in place.
- Planned effort (`targetRIR`) is shown apart from what was done (`rir`). Targets apply to rep-based working sets and are hidden for warm-ups and timed exercises.
- Unknown values are shown blank, never as 0.
- Support-facing errors include the request id.

## Rules

- Keep web and iPhone in visual and behavioral parity for anything a user sees.
- Use the tokens; no raw colors.
- Controls used during a set must be reachable with a thumb and readable at arm's length.
