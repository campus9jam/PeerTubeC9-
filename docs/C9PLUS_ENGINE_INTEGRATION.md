# C9+ PeerTube Engine Integration Contract

**Repository:** campus9jam/PeerTubeC9-  
**Branch baseline:** PeerTube 9.0.0 / develop  
**Purpose:** define the minimum safe boundary between C9+ business services and the PeerTube media engine.

## 1. Scope

This fork owns video ingest, processing, renditions, live media, engine-level metadata and media delivery capabilities. C9+ services own commercial catalogue data, rights, publication decisions, identity, payments and entitlements.

Keep upstream PeerTube changes isolated and maintain an explicit upstream merge/rebase strategy. Prefer supported plugin hooks and narrow adapters over invasive edits to upstream core. Every fork-specific patch needs a rationale, tests and an upstream compatibility note.

## 2. Integration topology

- C9+ Viewer and Studio are independent frontends.
- C9+ API is the trusted orchestration boundary.
- Existing C9 Supabase Auth is the shared identity provider, after validation.
- C9+ business data lives in the existing C9 Supabase project, not PeerTube's database.
- PeerTube keeps its own PostgreSQL and Redis.
- Original media and renditions use S3-compatible storage; CDN serves public and protected delivery classes.
- PeerTube runs as a persistent service/container behind a supported reverse proxy. Do not run FFmpeg or long-lived PeerTube work in Vercel functions.

## 3. Stable identifier mapping

C9+ owns UUIDs for title, season, episode, provider, asset, rights record, publication and playback session. Store the PeerTube video UUID as an external engine identifier on the asset record. Never use a PeerTube UUID as the permanent C9+ catalogue ID.

Recommended asset fields:
- id (C9+ UUID)
- title_id, optional episode_id
- engine (initially peertube)
- engine_video_uuid
- asset_kind (feature, trailer, teaser, bonus, alternate_cut, dub, audio_description)
- language, audio_tracks, subtitle_tracks
- source_object_key, processing_state, duration_ms, checksum
- created_at, updated_at

Use idempotency keys for ingest requests and webhook/event processing.

## 4. Playback authorization contract

1. Viewer authenticates with shared C9 Supabase Auth.
2. Viewer requests playback from C9+ API using its access token.
3. API validates JWT, account state, title publication state, territory, rights window, subscription/rental entitlement, device policy and concurrent stream limit.
4. API creates a short-lived playback session with viewer, asset, device, expiry, entitlement decision and audit context.
5. Trusted playback gateway or reviewed PeerTube extension validates that session and authorizes delivery.
6. Authorization must cover every protected manifest and segment request, not only the HTML/player route.
7. Session revocation, expiry, entitlement changes and rights takedown must take effect within a documented bounded interval.
8. Progress and playback quality events are sent to C9+ API with server-side validation and rate limits.

The exact PeerTube integration point is a proof-of-concept gate. Do not assume an ordinary PeerTube plugin automatically secures HLS manifests and every segment. Do not mark this complete until tests prove that copied manifest, child-playlist and segment URLs fail for an unauthorized or expired session.

Signed URLs/tokens are access control, not DRM. Evaluate Widevine and FairPlay separately where licensing contracts require them.

## 5. Object storage and CDN classes

Separate at minimum:
- private originals / masters;
- private ingest staging;
- protected streaming renditions;
- public marketing assets (posters, public trailers, thumbnails);
- captions and subtitle files with visibility matching the parent asset.

Do not make a private bucket public to work around an integration problem. Validate PeerTube's actual S3 behavior, manifest URL generation, range requests, CORS, MIME types, CDN origin access and cache-key behavior. Protected manifests and segments must not be served from a shared public cache. Public assets may use long-lived immutable caching.

## 6. Events and reliability

C9+ should consume explicit, versioned engine events for ingest accepted, processing started, processing progress, processing succeeded, processing failed, asset deleted and live state changes. If webhooks are unavailable or insufficient, use a reconciled polling adapter with cursor/checkpoint state.

Event requirements:
- authenticated source;
- schema version;
- unique event ID;
- idempotent handler;
- retry with bounded exponential backoff;
- dead-letter/reconciliation path;
- observable latency and failure metrics.

Never infer publication approval from a successful transcode event.

## 7. Operations

- Pin PeerTube version and image digest; promote the same artifact through staging and production.
- Keep PeerTube, PostgreSQL, Redis, object storage and CDN credentials private.
- Use supported reverse proxy configuration and TLS.
- Back up PeerTube PostgreSQL, C9+ business data, object metadata and original masters; test restores.
- Monitor queue depth, transcode failures, worker saturation, disk, DB connections, Redis health, upload failures, playback startup, rebuffer ratio, CDN cache behavior and authorization denials.
- Scale transcode workers and PeerTube secondary processes only after representative load tests.
- Run vulnerability, dependency, license and secret scans in CI.
- Maintain a documented upstream sync process and patch inventory.

## 8. Compliance and license

The upstream project is AGPL-3.0. Before operating or distributing a modified network service, obtain legal review of source-offer, notices, attribution, trademark/logo and third-party asset obligations. Do not remove upstream notices or imply C9 owns upstream PeerTube contributions.

## 9. Required proof-of-concept tests

- Create C9+ asset and map it to a PeerTube video.
- Upload a large test file with resumable/retry behavior.
- Process all configured renditions and inspect metadata.
- Verify public trailer delivery separately from protected feature delivery.
- Deny protected playback without a C9+ session.
- Deny expired, revoked, wrong-territory and wrong-window sessions.
- Deny copied master/child playlist and segment URLs after session expiry.
- Verify entitlement changes and takedowns invalidate access within the agreed SLA.
- Verify duplicate events and payment callbacks do not create duplicate records.
- Restore PeerTube DB and C9+ business data in an isolated environment.
- Run playback under bandwidth throttling and on mobile browsers.

## 10. Exit criteria

The engine is integration-ready only when the authorization proof, object-storage/CDN proof, event reconciliation, backup restore and operational dashboards have passed in staging. A green PeerTube health check alone is not sufficient.
