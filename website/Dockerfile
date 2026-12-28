# syntax=docker/dockerfile:1
# check=error=true

# Static website image: Bun builds `website/dist`, Caddy serves it on :80 (Traefik terminates TLS).
# Build from the repo root (the website depends on workspace packages):
#   docker build -f website/Dockerfile -t typo-website .
#   docker run --rm -p 8080:80 typo-website
# Build context is filtered by website/Dockerfile.dockerignore.

ARG BUN_VERSION=1.4.5

FROM docker.io/oven/bun:${BUN_VERSION} AS build
WORKDIR /app

# Install dependencies first (cached until a manifest or the lockfile changes).
# Every workspace manifest must be present for `--frozen-lockfile` to accept bun.lock.
COPY package.json bun.lock bunfig.toml ./
COPY desktop/tauri/package.json desktop/tauri/
COPY tools/intro-video/package.json tools/intro-video/
COPY website/package.json website/
COPY packages packages
# Root (`typo`: @types/bun for typecheck) + website + intro-video (IntroPlayer imports its src/public).
RUN bun install --frozen-lockfile --filter typo --filter @typo/website --filter @typo/intro-video

COPY tools/intro-video tools/intro-video
COPY website website

# No .git in the build context: pass the release version explicitly (falls back to 0.0.0).
ARG TYPO_VERSION=
ENV TYPO_VERSION=${TYPO_VERSION}
RUN bun --filter @typo/website build

FROM docker.io/library/caddy:2-alpine

ARG OCI_SOURCE=
ARG OCI_DESCRIPTION=
ARG GIT_REVISION=
LABEL org.opencontainers.image.source="${OCI_SOURCE}" \
      org.opencontainers.image.description="${OCI_DESCRIPTION}" \
      org.opencontainers.image.revision="${GIT_REVISION}"

COPY website/Caddyfile /etc/caddy/Caddyfile
COPY --from=build /app/website/dist /srv

EXPOSE 80
