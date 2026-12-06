# C9+ Product Foundation

**Product:** C9+  
**Positioning:** African-first movies, series, documentaries and live entertainment, built on the PeerTube streaming and federation engine.  
**Parent ecosystem:** C9 Taal — *Your universe, offline first.*

## Product promise

C9+ makes African stories easy to discover and watch, including on inconsistent mobile networks. It combines a curated streaming experience with creator-owned distribution and browser-based peer-assisted delivery.

## Product principles

1. **African-first discovery:** Nigerian and wider African cinema, series, documentaries, animation and culture-led programming are first-class catalog categories, not a separate afterthought.
2. **Fast playback:** prioritize quick start, adaptive bitrate playback, resilient retries and low-data options.
3. **Offline-aware:** make the catalogue and saved-list experience usable on weak networks. True offline playback must use an explicitly supported download workflow and respect each title's rights and download policy; browser cache alone is not an offline-download feature.
4. **Creator and rights respect:** preserve attribution, licensing, age ratings, territory restrictions and takedown/moderation controls.
5. **Open distribution:** retain PeerTube's ActivityPub federation and P2P capabilities where they fit the rights and privacy requirements of each title.
6. **One C9 ecosystem:** use consistent identity, navigation and account linking with C9 Media and C9 Taal when those services are available; do not assume shared authentication exists until an integration contract is implemented.

## Audience and roles

- **Viewer:** browse, search, watch, manage a watchlist, resume playback and control data use.
- **Publisher / studio:** manage a channel, upload titles, provide metadata, captions, artwork and rights information.
- **Curator:** assemble featured collections and editorial shelves.
- **Moderator:** review reports, age suitability and policy violations.
- **Instance operator:** manage infrastructure, federation, storage, transcoding, security and service health.

## Viewer experience

- Home: Continue Watching, Featured African Stories, New Releases, Popular in Nigeria, Documentaries, Series and Family.
- Discovery: search by title, cast/creator, language, genre, country/region and year.
- Title page: synopsis, artwork, runtime, release year, language, subtitles, age rating, rights/availability notice, trailer and related titles.
- Player: adaptive quality, captions, playback speed, keyboard controls, resume position and data-saver quality.
- Library: watchlist, viewing history and continue watching.
- Account: profile, parental controls and privacy settings.

Editorial shelves must be driven by real catalogue metadata and curator configuration, not hard-coded sample titles.

## Technical direction

This repository is a fork of PeerTube 9.0.0, with an Angular client and Node.js/Express server. Preserve upstream APIs and federation behavior unless a documented C9+ requirement justifies a deliberate change.

- **Client:** Angular SPA in `client/`; use existing shared video components and routing patterns.
- **API and core:** PeerTube REST API and server modules in `server/`.
- **Database:** PostgreSQL through Sequelize.
- **Jobs and cache:** Redis/BullMQ.
- **Media:** FFmpeg transcoding and HLS; use object storage for durable media at scale.
- **P2P:** retain PeerTube's WebRTC/P2P delivery as an optimization, never as the only playback path.
- **Search and discovery:** start with PeerTube's catalogue/search API; add C9+ editorial metadata in a backward-compatible extension.
- **Mobile:** responsive web first. Evaluate installable PWA and a Tauri/mobile wrapper as separate deliverables after playback, auth and downloads are validated.

## Deployment constraint

The PeerTube server is a long-running Node.js service with PostgreSQL, Redis, FFmpeg, persistent media storage and background workers. It is **not a Vercel serverless application**. Vercel may host a separate marketing or discovery frontend, but the streaming origin and worker infrastructure need a suitable persistent host/container platform, durable storage, and correctly configured reverse proxy. Do not point production media traffic at an ephemeral serverless filesystem.

## Security, trust and rights

- Enforce HTTPS, secure cookies, CSRF protections, rate limits and strict upload validation.
- Keep secrets out of source control and client bundles.
- Apply least privilege to administrator, moderator, publisher and viewer capabilities.
- Define content licensing, ownership attestations, territorial availability and download permissions before enabling paid or offline distribution.
- Provide report, moderation, appeal and takedown workflows.
- Avoid claiming a title is licensed or available offline unless the rights metadata explicitly confirms it.
- Treat viewing history and watchlists as private user data; provide account-level controls.

## Delivery sequence

### Phase 0 — Repository and runtime baseline
- Confirm the fork's upstream base, default branch, build instructions and current CI state.
- Identify any existing C9-specific changes before replacing or renaming upstream assets.
- Establish a reproducible local build and a persistent staging deployment.

### Phase 1 — C9+ visual identity and navigation
- Add a C9+ theme and brand assets using the existing PeerTube theme/client extension points where possible.
- Introduce C9+ home shelves and navigation without breaking core browse, watch, upload or administration routes.
- Add accessible responsive layouts and reduced-motion support.

### Phase 2 — Catalogue and editorial workflows
- Define and validate title metadata (country/region, language, genre, year, runtime, captions, age rating and rights).
- Build curator-managed shelves and robust filters.
- Add empty, loading, error and unavailable states.

### Phase 3 — Playback and low-data experience
- Verify adaptive bitrate playback, caption selection, resume position and retry behavior on mobile networks.
- Add clear data-saver quality choices and network-aware guidance.
- Measure startup time, rebuffering and playback failures.

### Phase 4 — Accounts, offline and monetization
- Specify cross-C9 identity only after the identity provider contract is available.
- Implement rights-aware downloads and device/session limits before advertising offline availability.
- Add subscriptions, rentals or creator payments only with payment, tax, refund and entitlement workflows designed and tested.

### Phase 5 — Production readiness
- Load-test streaming and transcoding separately.
- Validate backups and restore, object-storage lifecycle, monitoring, alerting and incident response.
- Complete security review, accessibility checks, privacy review and operational runbooks.

## Acceptance gates

A phase is not complete because code was committed. It is complete only when its automated checks pass, a staging environment demonstrates the workflow, and operational limitations are documented. Do not represent mock catalogue entries, simulated downloads or placeholder payment flows as production features.
