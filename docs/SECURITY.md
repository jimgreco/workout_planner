# Threat model: Rep, Mix, Burn

Draft from the Auth Contract in `AGENTS.md`. Jim owns the "accepted" list; correct it. See also `docs/offline-account-boundaries.md` and `docs/OPERATIONS.md`.

## What is worth protecting

1. Each user's training history, gyms and settings.
2. App session tokens (30 days) and the secret that signs them.
3. AWS credentials for DynamoDB and the backup and recovery path.

## Auth contract

- Provider ID tokens go only to `POST /auth/google` or `POST /auth/apple`, and are verified with real expiry and audience checks.
- The backend returns its own session `{ token, expiresAt, user }`. Data routes require `Authorization: Bearer <app session>`.
- Web keeps the session in localStorage with expiry enforcement; iOS keeps it in the Keychain.

## Threats we defend against

- Reading or writing another user's items: every key is `PK = USER#<providerSub>` taken from the verified session, never from the request.
- Forged or replayed provider tokens (audience and expiry checks).
- Malformed or oversized requests: all shapes pass `backend/src/validation.mjs`.
- Dev bypass in production: it needs both `VITE_DEV_BYPASS_AUTH=true` and `LOCAL_AUTH_BYPASS=true`, and local defaults in `backend/local-server.mjs` apply only when not production.
- Data mixing between accounts on one device (`docs/offline-account-boundaries.md`).
- Vulnerable dependencies: `npm audit --omit=dev` runs in verification for web and backend.

## Accepted, by decision

- The web session lives in localStorage, so a script injection on the page could read it. The mitigation is no third-party scripts and a small dependency set.
- `GET /healthz` and `GET /version` are public.
- Workout data is not sensitive enough to encrypt per field.
- The repository is public.

## Rules for changes

- A new route validates its input and derives the user from the session.
- Do not send provider tokens to any other route, and do not store them.
- Keep `requestId` in server errors; never put user data in them.
