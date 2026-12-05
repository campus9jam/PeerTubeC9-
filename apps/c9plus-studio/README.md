# C9+ Studio

A standalone staff-facing operations prototype for C9+. It is intentionally separate from PeerTube's Angular administration interface.

## Run locally

```bash
cd apps/c9plus-studio
python3 -m http.server 4174
```

Open http://localhost:4174.

## Vercel

Create a separate Vercel project linked to this repository. Set **Root Directory** to `apps/c9plus-studio`, use the Other framework preset, leave the build command empty and set the output directory to `.`.

## Current scope

- Responsive editorial operations dashboard with catalogue, ingest, rights, review, scheduling, partners, analytics and audit navigation.
- Review queue and a demo review dialog with feedback and review actions.
- Workspace overview, activity stream, production pipeline and attention metrics.
- Explicit demo labels and no fake persisted approvals or publishing.

## Production gates

- Connect the C9+ API and server-verified shared C9 identity.
- Enforce role-based access and partner ownership on every server request.
- Implement rights evidence, territory/platform/date windows and mandatory human approval.
- Connect PeerTube ingest/transcode jobs through a server-side adapter; never expose engine admin tokens to the browser.
- Persist review decisions and audit events transactionally.
- Add tests for unauthorized access, partner isolation, workflow transitions, keyboard accessibility and responsive layouts.

This prototype is not production-ready. The dashboard metrics and sample submissions are illustrative only.