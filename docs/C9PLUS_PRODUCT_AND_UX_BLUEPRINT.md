# C9+ Product and Experience Blueprint

**Status:** Foundation specification  
**Engine baseline:** PeerTube 9.0.0  
**Repository:** campus9jam/PeerTubeC9-  
**Principle:** C9+ is the product; PeerTube is the video engine.

## 1. Product boundary

C9+ is a premium, African-first streaming service combining C9-owned productions and approved independent content partners. This repository remains the PeerTube engine fork: ingest, encode, store, stream, live video, and media operations. It is not the source of truth for C9+ catalogue rights, subscription plans, payments, customer entitlements, editorial decisions, or viewer identity.

The C9+ product surfaces are separate deployable applications:

- **C9+ Viewer** — consumer web/PWA first; Android and TV clients follow.
- **C9+ Studio** — internal editorial, operations, and approved partner workspace.
- **C9+ API** — authoritative business and playback orchestration layer.
- **PeerTube engine** — media processing and delivery service in this repository.

Do not turn the PeerTube admin UI into the consumer streaming product, and do not make a second customer identity silo inside PeerTube.

## 2. System ownership

| Domain | System of record |
| --- | --- |
| Viewer identity and shared C9 sign-in | Existing C9 Supabase Auth, subject to project validation |
| Titles, seasons, episodes, people, artwork and discovery metadata | C9+ API / C9 Supabase |
| Ownership evidence, rights, territories, windows and expiry | C9+ API / C9 Supabase |
| Editorial review, approval and publication schedule | C9+ API / C9 Supabase |
| Plans, subscriptions, rentals, transactions and entitlements | C9+ API / C9 Supabase |
| Video files, encoding jobs, renditions, live ingest and engine metadata | PeerTube |
| Original and transcoded media objects | S3-compatible object storage |
| Edge delivery | CDN with authorization-aware private delivery |

One C9+ title may reference multiple PeerTube videos/assets: feature, trailer, teaser, alternate cut, language dub, or bonus feature. Keep a stable C9+ asset ID and store the PeerTube video UUID as an external engine reference.

## 3. Viewer experience — quality bar

The Viewer should feel like a confident, modern premium streaming service, not a reskinned administration tool. Design mobile-first, then scale deliberately to desktop and 10-foot TV interfaces.

### Core screens

1. **Home:** editorial hero, Continue Watching, curated collections, new this week, C9 Originals, partner spotlights, genre rails, and live now. Every rail must have a useful empty/loading/error state.
2. **Browse:** clear genre and collection navigation, search, filters, sort, and accessible result grids.
3. **Title detail:** cinematic artwork, title, synopsis, runtime/year/maturity, language and subtitle availability, cast/crew, season/episode selector, trailer, and one unambiguous primary action (Play, Resume, Rent, or Subscribe).
4. **Player:** fast startup, adaptive quality, captions/subtitles, audio selection, playback speed, skip intro/recap where metadata exists, next episode, resume position, keyboard and remote support, and clear network/retry states.
5. **Search:** responsive suggestions, recent searches, typo-tolerant results, and meaningful no-result recommendations.
6. **Library:** Continue Watching, My List, viewing history, downloads only where rights and platform policy allow.
7. **Account and plans:** profile, devices/sessions, plan, payment history, parental controls, accessibility and language preferences.
8. **Live:** schedule, live-now state, countdown, event detail and resilient live player.

### Interaction principles

- One dominant action per screen; avoid competing CTAs and dark patterns.
- Preserve playback progress across sessions and devices.
- Never show Play when the viewer is not entitled; explain the next valid action without leaking restricted assets.
- Make loading skeletons, empty states, errors, offline states and retry actions intentional.
- Respect reduced motion, keyboard navigation, screen readers, visible focus, contrast and text scaling.
- Touch targets should be comfortable; controls must work with keyboard, touch, mouse and TV remote.
- Avoid autoplay with sound. Provide user control over previews and motion.
- Do not use fake ratings, fake viewer counts, invented availability or placeholder claims in production.

### Visual direction

- Cinematic, editorial, restrained and unmistakably C9+.
- Use a dark-first viewing canvas with warm, high-contrast accent color; retain a fully legible light/accessibility mode.
- Build a token system for color, typography, spacing, radii, elevation, motion, focus and breakpoints. Avoid one-off values.
- Use high-quality licensed stills and artwork with consistent aspect ratios, focal-point metadata and responsive image sizes.
- Keep typography highly legible and metadata compact. Poster and landscape art must not crop faces or key story details.
- Use subtle motion only when it clarifies hierarchy or state; respect prefers-reduced-motion.
- Design for lower-bandwidth and mid-range Android devices: responsive images, lazy loading, route-level code splitting, lightweight transitions, and no giant hero video by default.

## 4. Studio experience — operational clarity

Studio is a separate authenticated workspace for C9 staff and approved partners. Its design should optimize confidence, speed, traceability and safe operations rather than entertainment.

### Main workspaces

- Overview: processing queue, pending approvals, expiring rights, failed jobs, live status and operational alerts.
- Catalogue: titles, seasons, episodes, asset versions, artwork, metadata completeness and publication state.
- Ingest: resumable upload, checksum, source validation, language/audio/subtitle metadata, transcode profiles and processing progress.
- Rights & licensing: provider, ownership evidence, contract reference, territories, platforms, start/end windows, exclusivity, permitted monetization and renewal reminders.
- Editorial review: checklist, reviewer notes, content classification, accessibility checks, decision history and approval identity.
- Scheduling: embargo, release time, territory-specific availability and takedown/expiry automation.
- Partners: onboarding, verification, permitted actions, content submissions and settlement/reporting views where applicable.
- Live operations: event setup, ingest health, stream health, moderation and replay workflow.
- Analytics: watch time, completion, playback quality, audience cohorts and partner reporting with appropriate access controls.
- Audit: immutable actor/action/time records for rights, approvals, publishing, payment and access changes.

### Workflow state machine

draft -> ingesting -> processing -> metadata_review -> rights_review -> editorial_review -> approved -> scheduled -> published

Any review may return an item to changes_requested or rejected. Rights expiry, legal takedown or safety incidents can transition a published item to suspended or unpublished. Only authorized human roles may approve or publish. AI may suggest metadata, transcripts, captions or review flags, but may not approve or publish.

Partners may submit and inspect only their own assets and workflow state. They cannot publish directly or change rights decisions.

## 5. African-first performance and accessibility

- Treat bandwidth variability, data cost, device constraints and intermittent connectivity as core product conditions.
- Use adaptive bitrate, fast first-frame targets, conservative preview behavior, resumable uploads and clear quality controls.
- Provide captions and subtitles as first-class metadata; support language and locale expansion from the start.
- Avoid assuming every viewer has a large screen, high-end device, unlimited data or stable connectivity.
- Test on low/mid-range Android devices, narrow mobile widths, keyboard-only desktop, screen readers and TV remote navigation.
- Measure startup time, rebuffer ratio, fatal playback errors, rendition selection and data consumed—not just page load scores.

## 6. Design system and acceptance gates

Create reusable components before assembling screens: app shell, navigation, hero, poster card, landscape card, content rail, metadata row, badge, skeleton, empty state, alert, modal/sheet, form field, data table, timeline, status chip, player controls and confirmation pattern.

A screen is not ready until:
- mobile, desktop and TV behavior is specified where applicable;
- loading, empty, error, offline and permission states are designed;
- focus order, keyboard/remote behavior and contrast are checked;
- copy is concise, localized and free of placeholder text;
- artwork has responsive crops and fallbacks;
- analytics events are defined without collecting unnecessary personal data;
- critical flows pass usability review and automated regression tests.

## 7. Non-negotiable security and rights rules

- C9+ API makes entitlement decisions; never trust a client-supplied plan, role, price or title state.
- Validate shared Supabase JWTs server-side. Keep service-role keys, PeerTube admin credentials and object-store secrets server-only.
- Playback authorization must protect master manifests, child playlists, keys where applicable, and media segments—not just the player page.
- Short-lived signed access is not DRM. Assess Widevine/FairPlay and contract obligations for premium studio content.
- Never expose original masters or private staging buckets publicly.
- Verify payment provider webhooks server-side, authenticate signatures, enforce idempotency and reconcile transactions.
- Enforce territory, date window, platform, concurrency and rental-expiry checks at playback time.
- Record audit events for approval, publication, rights edits, takedown and privileged access.

## 8. Delivery sequence

1. **Discovery and baseline:** confirm upstream version, build/test baseline, plugin extension points, fork policy and AGPL-3.0 obligations.
2. **Engine PoC:** upload one licensed test asset, transcode, store, deliver through CDN and verify authorization across manifests and segments.
3. **C9+ design system and prototypes:** validate Viewer home/detail/player and Studio catalogue/rights/review flows before broad implementation.
4. **Business API and data model:** catalogue, rights, approval workflow, entitlements, playback sessions and audit.
5. **Viewer alpha:** sign-in, browse, detail, player, resume and watchlist with fixture content.
6. **Studio alpha:** ingest, metadata, rights evidence, human review, scheduling and takedown.
7. **Partner pilot and paid access:** partner boundaries, subscription/rental, signed payment webhooks, reporting and support.
8. **Launch hardening:** accessibility, device/browser matrix, security review, load test, restore drill, observability and incident playbooks.
9. **Android and TV clients:** reuse the same C9+ APIs, identity, entitlement and design tokens; optimize for native platform input patterns.

## 9. Definition of first end-to-end milestone

A staff member uploads a rights-cleared film in Studio; the engine processes it; a human approves it; C9+ publishes it; a viewer signs in using the shared C9 identity; the C9+ API confirms entitlement; the player receives a short-lived authorized playback session; the viewer streams through the CDN; progress is saved; and the audit trail records the workflow.

This milestone must be demonstrated with real integration tests. Documentation or a successful upload alone is not proof of protected playback.
