# C9+ Viewer

A standalone, dependency-free front-end prototype for the C9+ viewer experience. It lives in the PeerTube monorepo workspace but is intentionally not coupled to PeerTube's Angular client or admin screens.

## Run locally

Serve this directory with any static HTTP server, for example:

```bash
cd apps/c9plus-viewer
python3 -m http.server 4173
```

Then open http://localhost:4173.

## Vercel

Create a Vercel project linked to this repository and set the project **Root Directory** to `apps/c9plus-viewer`. Use the Other framework preset, with no build command and `.` as the output directory. The project is static and does not require a Node build step.

## Connect a C9+ API environment

The viewer reads its public runtime settings from `config.js`. To use a deployed C9+ API, set `apiBaseUrl` to that environment's HTTPS API origin and confirm the API CORS allowlist includes the Viewer origin. Set the ISO-3166-1 alpha-2 `territory` and supported `platform` for the deployment. These values are public configuration only; never add Supabase service-role keys or PeerTube credentials here.

When `apiBaseUrl` is blank, the sample catalogue remains visible. When it is configured, the viewer replaces the sample cards with titles returned by the rights-aware catalogue endpoint and shows a clear unavailable state if the API cannot be reached.

## Current scope

- Responsive cinematic home screen, editorial hero, catalogue cards and mobile navigation.
- Client-side category filters, search (including Ctrl/Cmd+K), and local list toggles.
- Accessible labels, keyboard escape handling and reduced-motion support.
- The catalogue client can read the C9+ API when configured. Account, payment, entitlement and playback APIs are not wired in. The sample titles and artwork are prototype content and are used only when no API URL is configured.

## Next integration gates

1. Configure the deployed C9+ API origin in `config.js`, allow the exact Viewer origin in API CORS, and verify territory/platform catalogue responses.
2. Connect shared C9 Supabase Auth through a server-verified session flow.
3. Replace sample titles and art with licensed catalogue assets.
4. Connect entitlement-checked playback sessions; never expose PeerTube admin credentials in this client.
5. Add real watch history, library sync, captions, localization and TV remote navigation.
6. Add automated browser, accessibility and responsive regression tests.

This prototype is not production-ready and does not provide authenticated or protected playback.