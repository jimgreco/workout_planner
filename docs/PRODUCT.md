# Product principles: Rep, Mix, Burn

Draft written from `AGENTS.md` and `docs/`. Jim owns this file; correct anything that is not how he thinks about the product.

## What it is

A workout tracker for web and iPhone: exercises, templates, gyms and their equipment, live logging of sets, and progress built from what was actually done.

## Principles

1. **Progress is built from evidence.** Only recorded working sets count. Placeholders, skipped sets and warm-ups do not.
2. **Unknown is not zero.** A blank RIR stays blank and is saved as null. An entered zero stays zero. Never infer that an old zero was deliberate.
3. **History is not rewritten.** No backfilling past sessions, no overwriting phase guidance.
4. **Web and iPhone are the same product.** Visible behavior stays in parity.
5. **Old clients keep working.** The API preserves fields an older client omits; new clients send null to clear.
6. **The gym shapes the workout.** Equipment setups are remembered per gym and exercises carry alternatives.
7. **Logging mid-set is the hard case.** Design for one hand, a glance, and a phone that locks.

## Not goals

- Coaching plans written by AI.
- Social features or leaderboards.
