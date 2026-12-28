# Core

Rails 8 JSON API for the Typo ecosystem. Core serves no HTML pages: the website (`website/`) owns all UI.

What core serves besides `/api/v1/*`:

- Mailer templates (magic-link sign-in code).
- `/up` health check.
- Mission Control Jobs at `/admin/jobs`, behind its built-in HTTP Basic auth (`MISSION_CONTROL_USER` / `MISSION_CONTROL_PASSWORD`; closed with `401` when unset). It is the only reason for `propshaft`, `importmap-rails`, `turbo-rails` and `stimulus-rails` in the Gemfile.
- Dev only: LetterOpener at `/letter_opener`.

The app is not `config.api_only` (Mission Control needs the full middleware stack). There is no `ApplicationController`; API controllers inherit `Api::V1::BaseController < ActionController::API`.

## Old page redirects

Former Rails page URLs (bookmarks, old emails, older CLIs) answer `GET` with `301` to `WEBSITE_URL`. Other methods `404`.

| Old path                                       | Website target                              |
| ---------------------------------------------- | ------------------------------------------- |
| `/`                                            | `/`                                         |
| `/session`, `/session/new`                     | `/login`                                    |
| `/session/magic_link`, `/session/menu`         | `/login`                                    |
| `/dashboard`, `/my/sessions`                   | `/login`                                    |
| `/onboarding/new`                              | `/onboarding`                               |
| `/admin`, `/admin/stats`                       | `/admin` (`/admin/jobs` stays on core)      |
| `/device/authorization(/:user_code)`           | `/device?code=:user_code` (or `/device`)    |
| `/:slug`, `/:slug/*`                           | `/:slug`                                    |
| `/:slug/my/sessions`                           | `/:slug/sessions`                           |

## Infrastructure

- **Database**: SQLite with binary storage optimizations.
- **Job Queue**: Solid Queue.
- **Cache**: Solid Cache.
- **Cable**: Solid Cable.

## UUID Primary Keys

All tables use UUIDs (UUIDv7 format, base36-encoded as 25-char strings):

- Custom fixture UUID generation maintains deterministic ordering for tests
- Fixtures are always "older" than runtime records
- .first/.last work correctly in tests

## Website API

The website (`website/`) is same-origin with core in production: Traefik routes `typo.yuler.cc/api/*` to core, so every endpoint the website uses lives under `/api/v1`.

- **Auth**: website requests use the signed, httpOnly `session_token` cookie (SameSite=Lax, Secure in production). The CLI and desktop clients keep using `Authorization: Bearer <token>`.
- **CSRF**: API controllers have no authenticity tokens. Cookie-authenticated non-GET requests, and the two sign-in requests, must send `Content-Type: application/json` and `X-Requested-With: XMLHttpRequest` ("website headers"), otherwise `403 {"error": "Forbidden"}`.
- **Errors**: unauthenticated requests get `401 {"error": "Unauthorized"}`, never a redirect. Account-scoped paths `/api/v1/accounts/:slug/…` return `403` for non-members and `404` for unknown slugs.
- **Dev**: `POST /api/v1/session` returns the code in the `X-Magic-Link-Code` header (development only).

| Method | Path                                      | Auth                             | Purpose                                                                                                              |
| ------ | ----------------------------------------- | -------------------------------- | -------------------------------------------------------------------------------------------------------------------- |
| POST   | `/api/v1/session`                         | None (website headers)           | Email a sign-in code for `{email}` (signs up unknown emails), set pending cookie. `201 {email}`                      |
| POST   | `/api/v1/session/magic_link`              | Pending cookie (website headers) | Redeem `{code}`, set `session_token` cookie. `201` identity (as `GET /identity`)                                     |
| GET    | `/api/v1/session`                         | Cookie or bearer                 | Current identity, CLI shape `{name, email, avatar_url}`                                                              |
| DELETE | `/api/v1/session`                         | Cookie or bearer                 | Sign out the current session and clear the cookie. `204`                                                             |
| GET    | `/api/v1/identity`                        | Cookie or bearer                 | Identity `{id, email, staff, name, accounts[]}`; each account has `slug` and `user {name, role, avatar_url}`         |
| POST   | `/api/v1/onboarding`                      | Cookie or bearer                 | Create the personal account from `{signup: {username, nickname}}`. `201` account, `422 {errors}`, `409` if onboarded |
| GET    | `/api/v1/my/sessions`                     | Cookie or bearer                 | All sessions of the identity, newest first, with `current` flag                                                      |
| DELETE | `/api/v1/my/sessions/:id`                 | Cookie or bearer                 | Revoke a session (the current one also clears the cookie). `204`                                                     |
| POST   | `/api/v1/device/authorization`            | None                             | CLI device flow start; `verification_uri` is `<WEBSITE_URL>/device?code=…`                                           |
| GET    | `/api/v1/device/authorization/:user_code` | Cookie or bearer                 | Look up a code: `{user_code, status, expires_at}` (`status` may be `expired`)                                        |
| PATCH  | `/api/v1/device/authorization/:user_code` | Cookie or bearer                 | `{decision: "approve" \| "deny"}`; `422` unless pending                                                              |
| GET    | `/api/v1/accounts/:slug/stats`            | Cookie or bearer, member         | Dashboard stats for the account (any endpoint works under `/accounts/:slug/`)                                        |
| GET    | `/api/v1/admin/stats`                     | Cookie or bearer, staff          | Platform usage, providers, personal accounts. `403` for non-staff                                                    |
