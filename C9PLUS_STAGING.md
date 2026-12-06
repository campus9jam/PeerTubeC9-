# C9+ staging environment plan

This document defines a safe first staging environment for the C9+ PeerTube fork. It is intentionally separate from production and does not create cloud resources or commit secrets.

## Current state

- Application repository: `campus9jam/PeerTubeC9-`
- Working branch: `c9plus/product-foundation`
- Current UI work: C9+ homepage and catalogue browse experience
- Runtime: PeerTube 9 fork (Angular client + Node.js server)
- Required runtime services: PeerTube, PostgreSQL, Redis, FFmpeg, persistent media storage, and a public HTTPS origin
- Vercel is not the PeerTube runtime host. It can host a separate static frontend, but the PeerTube API, transcoding and media services must run on persistent infrastructure.
- No staging hostname, server, storage bucket, or cloud runtime has been supplied yet.

## Staging architecture

Use one isolated staging instance with:

1. A persistent Linux VM or container host running the PeerTube server and FFmpeg workers.
2. PostgreSQL with durable disk and automated backups.
3. Redis with persistence appropriate to the staging workload.
4. Durable media storage. For a small first test, a mounted persistent volume is acceptable; use S3-compatible object storage before scaling uploads or traffic.
5. HTTPS reverse proxy and a stable hostname, for example `staging.c9plus.<owned-domain>`.
6. A Vercel preview deployment for the client only if it can be configured to use this staging API origin. Do not point it at production.

The repository already includes the upstream Docker Compose deployment template at `support/docker/production/docker-compose.yml`, environment template at `support/docker/production/.env`, and setup notes at `support/doc/docker.md`. These are the starting point; review and adapt them for the fork and staging hostname before launch.

## Important first-start constraint

PeerTube's public hostname is part of its configuration and should be treated as immutable after the first start. Choose and verify the staging hostname, DNS, TLS and provider before starting the instance. Do not use a temporary hostname and then rename it later.

## Safe setup sequence

1. Select a hosting provider and region. Prefer a location with reliable connectivity to Nigeria and sufficient disk/network capacity.
2. Confirm the monthly budget and storage/egress pricing. Video delivery can cost more than the application server itself.
3. Reserve the staging hostname and configure DNS.
4. Provision a dedicated staging VM/container host and persistent volume. Keep it separate from any production services.
5. Generate unique database credentials and a PeerTube secret on the host. Store them in the provider's secret manager or a private server-side `.env`; never commit them.
6. Configure the repository's Docker Compose stack for staging, with persistent PostgreSQL, Redis and media volumes.
7. Build the PeerTube image from this repository's branch so the running server/client corresponds to the C9+ code under review.
8. Enable HTTPS, restrict admin access, configure outbound email or a safe staging mail sink, and disable public signups until moderation and abuse controls are configured.
9. Deploy the Angular client against the staging API origin. Validate homepage, browse, search, login, upload, transcode, playback and mobile layout.
10. Add monitoring, disk alerts, database backups and a tested restore procedure before inviting external testers.

## Staging security and data rules

- Use synthetic/demo content only; do not upload private, copyrighted or personal content without authorization.
- Use separate staging credentials and secrets. Never reuse production credentials.
- Restrict administrative access and public signups.
- Keep media, database and Redis data on persistent storage; container filesystems are not backups.
- Set upload size, transcoding concurrency and storage limits appropriate to the chosen server.
- Document the retention and deletion process for test accounts and uploaded videos.

## Cost and approval gate

No cloud server, storage bucket, domain, paid add-on or production deployment should be created until the owner has reviewed the provider, region, expected monthly cost, storage/egress assumptions and hostname. This avoids surprise recurring charges and prevents an accidental production change.

## Acceptance checklist

- [ ] Staging hostname and DNS confirmed
- [ ] Hosting provider, region and monthly budget approved
- [ ] Persistent server and volumes provisioned
- [ ] PostgreSQL and Redis healthy
- [ ] PeerTube starts and API health endpoint responds over HTTPS
- [ ] C9+ branch built into the deployed PeerTube image
- [ ] Vercel preview (if used) points only to staging API
- [ ] Upload, FFmpeg transcode and playback verified end-to-end
- [ ] Mobile and low-bandwidth playback checked
- [ ] Backups and restore tested
- [ ] No production data or secrets shared with staging

## What is not done yet

This plan is not a live server, deployment, or successful test. A hosted preview URL can only be provided after the staging runtime and API are provisioned and verified.
