# C9+ API deployment

Deploy this service as a persistent Node 22 container (not as a media worker and not as a serverless FFmpeg process).

## Required environment

- `PORT` (default 8080)
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY` (server-only secret)
- `C9PLUS_ALLOWED_ORIGINS` (comma-separated exact origins)

Use a dedicated development Supabase project first. Do not put the service-role key in Vercel client variables, frontend build arguments, logs, source control or a public container layer. Inject it through the hosting provider's secret manager.

## Build and run

```bash
docker build -t c9plus-api:dev apps/c9plus-api
docker run --rm -p 8080:8080 --env-file apps/c9plus-api/.env c9plus-api:dev
```

The image runs as the unprivileged `node` user and exposes port 8080. The container health check calls `/health`; the orchestrator should also monitor `/ready` to detect missing credentials or database connectivity.

## Before staging

- Apply and validate the reviewed migration in a disposable Supabase project.
- Use a separate server secret per environment and rotate it through the secret manager.
- Configure TLS at the ingress/reverse proxy and restrict ingress to the proxy.
- Set exact Viewer and Studio CORS origins; no wildcard.
- Configure request rate limits and upstream timeouts at the gateway.
- Add structured request IDs, metrics, error tracking and alerts without logging bearer tokens or secrets.
- Load-test catalogue queries and verify rights expiry/takedown propagation.
- Confirm backup and restore procedures.

This deployment recipe does not mean the API has been deployed or connected to production.