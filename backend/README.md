# Timber Orbit game-link & A/B redirect backend

This backend manages the demo app's **A/B mode (`/b` redirect)** and optional **"More Games" link**.

## Run locally

### Option A: Zero-dependency Python local dev server (macOS ready)
1. Ensure `backend/.env` exists (with `JWT_SECRET`, `APP_BUNDLE_ID=App.Timber-Orbit-Pro`, `ADMIN_EMAIL`, and `ADMIN_PASSWORD`).
2. Run `python3 local_dev_server.py` and open `http://localhost:3000/admin/`.

### Option B: Node.js + MongoDB Atlas
1. Install Node.js 20+ and npm.
2. From this directory, run `npm install`.
3. Copy `.env.example` to `.env`; set `MONGO_URI`, a random `JWT_SECRET` of at least 32 bytes, the exact app bundle ID, and admin credentials.
4. Create an Atlas database and allow this backend host to connect.
5. Run `npm run create-admin` once from a trusted machine, then remove `ADMIN_PASSWORD` from the environment.
6. Run `npm start` and open `http://localhost:3000/admin/`.

The admin page and API share one origin. The dashboard keeps its short-lived bearer token in memory. There is no public admin-registration route. Admin login and API requests are rate-limited; config changes are audited. The public endpoint returns only the bundle ID and game link.

## API

- `GET /api/health`
- `GET /orbit-portal` and `GET /api/orbit-portal` — when `orbitMode` is `"portal"` and a valid HTTPS `portalURL` is configured, responds with `302` to `portalURL`; otherwise returns `404`
- `POST /api/auth/login` with `{ "email": "…", "password": "…" }`
- `GET /api/config?bundleId=<exact bundle id>` (public app config returning `orbitMode`, `portalPath`, `portalURL`, `ad_json`, and `relatedGame`)
- `GET /api/admin/config` (Bearer token)
- `PUT /api/admin/config` (Bearer token) with `{ "orbitMode": "standard" | "portal", "portalURL": "https://…", "ad_json": { … }, "title": "…", "appStoreURL": "https://apps.apple.com/app/…" }`

Only HTTPS destinations are accepted for `portalURL` (and HTTPS `apps.apple.com/app/…` for `appStoreURL`).

## Deployment

Deploy this directory as a Node service with `npm install` / `npm start`. Set secrets in the hosting provider's environment settings; never commit `.env`. Set `TRUST_PROXY=1` only when running behind the provider's trusted reverse proxy. Use HTTPS and restrict MongoDB network access. Before connecting an App Store build, set `APP_BUNDLE_ID` and the Xcode build setting `GAME_LINK_API_BASE_URL` to the exact deployed API host.

The mobile app's request sends its bundle identifier to fetch this link. Hosting providers may process routine connection metadata (such as IP address) in their infrastructure logs. Review the selected provider's retention and privacy terms and update the app's disclosures before any release. This project does not deploy services or create cloud accounts.
