---
name: verify
description: How to check a change to Rep, Mix, Burn end to end. Use after any code change and before reporting work as done.
---

# Verify Rep, Mix, Burn

A React web app (`src/`), a SwiftUI iPhone app (`ios/`) and a Node API (`backend/`) on DynamoDB. Both clients sync through the same API, so a contract change must be checked on all three.

## 1. Fast checks

```bash
npm ci && npm run lint && npm test && npm run build
cd backend && npm ci && npm test
```
After touching set or RIR models on iOS, also run the native model check:
```bash
swiftc ios/WorkoutPlanner/Support/Models.swift ios/Tests/WorkoutSetRIRCheck.swift -o /tmp/repmixburn-rir-check && /tmp/repmixburn-rir-check
```
On a Mac, `ios/Tests/run.sh` runs every native check in `ios/Tests` except the Live Activity one, which needs a simulator UDID as its argument.


## 2. Run it

```bash
# requires DynamoDB Local on localhost:8000
node backend/init-table.mjs
node backend/local-server.mjs      # API on http://localhost:3001
npm run dev                        # Vite dev server
```
For local sign-in set `VITE_DEV_BYPASS_AUTH=true` for the web and `LOCAL_AUTH_BYPASS=true` for the API. Never set these in production; `VITE_` values are baked in at build time.

Native: the iPhone app target in `ios/WorkoutPlanner.xcodeproj`, in the iOS simulator.


## 3. Exercise the change

- Start a workout from a template, log sets with weight, reps and RIR, pause and resume, finish it.
- A skipped set and a warm-up do not count as working sets; a set with RIR left blank stays unknown and a set entered as `0` stays zero after reload.
- Beat a previous best and see the PB recorded.
- Pick a gym and confirm equipment alternatives follow it.
- Do the same on the iPhone when the change is visible there, and confirm both clients show the same data after sync.


## 4. Before you report done

- Lint, web tests, build and backend tests pass.
- You used the changed screen in the browser; native UI changes were inspected in the simulator.
- A request shape change updated `backend/src/validation.mjs`, the web, iOS and tests together.
- Older clients still work: the API keeps saved fields that an older client omits.

If the session has no Xcode or simulator (a Linux cloud session), run every check above that does not need one and say plainly in your report that the native check was not run.
