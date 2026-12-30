# DEPLOYMENT

Both `core/` and `website/` ship as multi-arch images on GHCR and run as applications on a self-hosted [Dokploy](https://dokploy.com/) instance. Traefik (Dokploy's proxy) terminates TLS and routes by host and path.

## Topology

| Host / rule                                      | Dokploy app | Notes                                                                                                      |
| ------------------------------------------------ | ----------- | ---------------------------------------------------------------------------------------------------------- |
| `Host(typo.yuler.cc) && PathPrefix(/api)`        | core (web)  | No prefix strip, higher priority than the website rule. Cookie auth for the website.                       |
| `Host(typo.yuler.cc) && PathPrefix(/admin/jobs)` | core (web)  | No prefix strip, higher priority than the website rule. Mission Control Jobs + its `/admin/jobs/assets/*`. |
| `Host(typo.yuler.cc)`                            | website     | Caddy on :80 serving `website/dist`.                                                                       |
| `Host(app.typo.yuler.cc)`                        | core (web)  | Unchanged: CLI default API host, Mission Control (`/admin/jobs`).                                          |

The CLI keeps talking to `app.typo.yuler.cc`; nothing changes for existing installs.

## core

[`deploy-core.yml`](.github/workflows/deploy-core.yml) builds `ghcr.io/yuler/typo` (context `core/`) on pushes to `main` touching `core/**`, then triggers the Dokploy web and job applications.

Production env on the core apps:

| Variable                   | Purpose                                                                                                 |
| -------------------------- | ------------------------------------------------------------------------------------------------------- |
| `WEBSITE_URL`              | Website origin (default `https://typo.yuler.cc`): device-flow `verification_uri`, 301s of old page URLs |
| `MISSION_CONTROL_USER`     | HTTP Basic user for Mission Control Jobs (`/admin/jobs`). Without both values it answers `401`          |
| `MISSION_CONTROL_PASSWORD` | HTTP Basic password for Mission Control Jobs                                                            |

## website

[`deploy-website.yml`](.github/workflows/deploy-website.yml) builds `ghcr.io/yuler/typo-website` from [`website/Dockerfile`](website/Dockerfile) (repo-root context, filtered by `website/Dockerfile.dockerignore`) on pushes to `main` touching `website/**`, `packages/**`, `tools/intro-video/src/**`, `tools/intro-video/public/**`, `bun.lock` or `package.json`, or via `workflow_dispatch`. It then triggers the Dokploy `website` application.

[`website/Caddyfile`](website/Caddyfile) serves:

- Extension-less paths: `{path}`, then `{path}/index.html` (prerendered marketing pages), else `/app.html` (account app: `/login`, `/device`, `/:slug`, ...).
- Paths with an extension are files only and 404 when missing.
- `.sh`, `.bash`, `.zsh`, `.ps1` as `text/plain; charset=utf-8` so browsers render install scripts instead of downloading them.
- `Cache-Control: public, max-age=31536000, immutable` for hashed `/assets/*`; `no-cache` for everything else (HTML, scripts, favicons).
- zstd/gzip compression.

`/api/*` and `/admin/jobs*` never reach Caddy (see the Traefik rules above).

Run the image locally with `mise run website:docker` (http://localhost:8080).

## GitHub secrets

| Secret                            | Used by                     | Notes                                 |
| --------------------------------- | --------------------------- | ------------------------------------- |
| `DOKPLOY_URL`                     | deploy-core, deploy-website | Existing.                             |
| `DOKPLOY_API_KEY`                 | deploy-core, deploy-website | Existing.                             |
| `DOKPLOY_CORE_WEB_APPLICATION_ID` | deploy-core                 | Existing.                             |
| `DOKPLOY_CORE_JOB_APPLICATION_ID` | deploy-core                 | Existing.                             |
| `DOKPLOY_WEBSITE_APPLICATION_ID`  | deploy-website              | New: ID of the Dokploy `website` app. |

The `WWW_SERVER_*` secrets (old rsync deploy) are no longer used; delete them after the cutover.

## Cutover from ECS (one-time)

1. Merge this change (or run `deploy-website.yml` via `workflow_dispatch`) so `ghcr.io/yuler/typo-website:main` exists. If the GHCR package is private, give Dokploy registry credentials or make the package public.
2. In Dokploy, create application `website`: source Docker image `ghcr.io/yuler/typo-website:main`, container port `80`. Add domain `typo.yuler.cc` (HTTPS, Let's Encrypt), path `/`.
3. Add `DOKPLOY_WEBSITE_APPLICATION_ID` to GitHub secrets and re-run the workflow to confirm the deploy step.
4. In the core web application, add two domains on `typo.yuler.cc` with **Strip Path off** and HTTPS on: path `/api` and path `/admin/jobs`. Traefik's default router priority is the rule length, so `Host(typo.yuler.cc) && PathPrefix(/api)` and `Host(typo.yuler.cc) && PathPrefix(/admin/jobs)` already outrank the website's `Host(typo.yuler.cc)`; if you set priorities manually, keep core's higher. Keep `app.typo.yuler.cc` as is. Confirm `WEBSITE_URL=https://typo.yuler.cc` in core's env.
5. Switch the `typo.yuler.cc` DNS record from the ECS IP to the Dokploy server IP. Wait for propagation and the Let's Encrypt certificate.
6. Verify:
   - `curl -sI https://typo.yuler.cc/install.sh` → `200`, `content-type: text/plain; charset=utf-8`.
   - `curl -s https://typo.yuler.cc/` → prerendered HTML; `/docs` likewise.
   - `https://typo.yuler.cc/login` → account app loads; sign in with a magic-link code.
   - `curl -si https://typo.yuler.cc/api/v1/session` → `401` JSON from core (not the Caddy `app.html`).
   - `curl -sI https://typo.yuler.cc/admin/jobs` → `401` from core (HTTP Basic auth for Mission Control Jobs, not the Caddy `app.html`).
   - `curl -fsSL https://typo.yuler.cc/install.sh | sh` still installs the CLI.
7. After verification, decommission the ECS site: remove the OpenResty server block and web root for `typo.yuler.cc`, release the instance if nothing else runs there, and delete the `WWW_SERVER_*` GitHub secrets.
