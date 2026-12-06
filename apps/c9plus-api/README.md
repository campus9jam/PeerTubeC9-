# C9+ API foundation

This directory establishes the business-data migration and API contract for the C9+ product. It is deliberately separate from PeerTube's application server.

## Ownership boundaries

- C9+ owns users' product-facing catalogue, rights, availability, approvals, plans, payments, entitlements, watchlists and playback grants.
- PeerTube owns ingest/transcoding and media-engine records. Its video ID is an external asset reference, never the C9+ title ID.
- PeerTube keeps its own PostgreSQL and Redis. This migration targets the existing C9 Supabase PostgreSQL project only after its identity and current schema have been verified.
- Never expose Supabase service-role credentials, PeerTube admin tokens, storage secrets or payment webhook secrets to either browser app.

## Run the read-only API locally

```bash
cd apps/c9plus-api
cp .env.example .env
# Set SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY and allowed browser origins.
npm start
```

- `GET /health` is a liveness check.
- `GET /ready` verifies server credentials and database connectivity.
- `GET /v1/catalogue?territory=NG&platform=web&limit=20` returns only published titles with a matching active availability window and verified active rights.
- `GET /v1/titles/{uuid}?territory=NG&platform=web` returns one viewer-safe title if currently available.

The first API slice is intentionally read-only. It does not return PeerTube asset IDs, playback URLs, license evidence, service credentials or entitlement claims. The server uses native Node fetch against the Supabase Data API with the service-role key only on the server, and filters catalogue results by territory, platform, verification and time windows. Configure the `public` schema in Data API settings and keep exact CORS origins; do not use a wildcard in production.

## Migration

Review `schema/c9plus_core_proposal.sql` with the database owner and validate it against the intended project before creating a real migration. This is deliberately stored outside `supabase/migrations`: it is a schema proposal, not a CLI-generated migration. When ready, use `supabase migration new --help` to confirm the installed CLI syntax, create a timestamped migration with `supabase migration new`, and copy the reviewed SQL into that generated file. Test on a disposable/development project first; do not apply directly to production. Confirm that the existing C9 Auth project and database are the intended shared identity/data environment first.

The schema proposal includes workspaces, memberships, profiles, titles, seasons, episodes, providers, media asset references, rights, availability, editorial reviews, viewer watchlists/history, playback session records and audit logs. Row-level security is enabled on all tables. The role-check helper and trigger functions live in the non-exposed `private` schema; the editorial decision RPC is invoker-secured and restricted to authenticated reviewers. Explicit least-privilege table grants are included because current Supabase projects may not auto-expose new tables. Playback session records intentionally have no browser-role policy.

## Production integration gates

Before extending this read-only service into authenticated Studio and Viewer workflows:
1. Verify the actual Supabase project URL, project ref, auth issuer and current schema with the project owner.
2. Use a server-side Supabase client only for privileged operations; validate the caller JWT on every request.
3. Derive workspace roles from database memberships, never from client-supplied role claims.
4. Implement explicit transition commands for `draft → ingesting → processing → metadata_review → rights_review → editorial_review → approved → scheduled → published`. A reviewer cannot grant rights, and a partner cannot publish.
5. Require a rights-manager check for territory, platform and time window before editorial approval can advance to publication.
6. Write every approval, rejection, schedule, publication, takedown and rights change to the audit log in the same transaction as the state change.
7. Keep playback grant and PeerTube adapter server-side. Protect master manifests, child playlists and segments; signed manifest URLs alone are not sufficient.
8. Add integration tests against an isolated Supabase project, including cross-workspace access denial, partner isolation, reviewer/editor role separation and revoked/expired playback.

## Current status

The read-only catalogue service is implemented but has not been deployed or connected to a verified Supabase project. The migration remains a proposal: project metadata has been checked, but no project schema or data has been inspected or modified and no migration has been applied. The project named C9 Media is currently inactive. Viewer sign-in, Studio write workflows, subscriptions, entitlements and protected playback endpoints are not implemented.
