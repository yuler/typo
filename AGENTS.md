# Agent Guide

Guidance for AI coding agents working in this repository. Prefer the conventions below over general defaults.

## Project Overview

`typo` is an AI-powered tool that refines selected text across desktop, CLI, and web. This repo is a polyglot monorepo organized by top-level product/platform directories, with `mise` as the top-level task runner and a slim `pnpm` workspace strictly for JS/TS projects. See [`README.md`](README.md) for user-facing docs.

## Directory Structure

```
.
├── .agents/skills/      # Reusable skills for AI agents (read before acting)
├── .github/workflows/   # CI pipelines
├── core/                # Rails 8 monolith (backend API)
├── cli/                 # Standalone Rust CLI
├── desktop/             # Existing Tauri + Vue 3 desktop app
├── macos/               # Native SwiftUI macOS menu bar app (XcodeGen + TypoKit package)
├── web/                 # React + Base UI + Tailwind CSS web app (Vite)
├── plugins/             # Platform/environment plugins
│   └── omarchy/         # Omarchy topbar plugin (QML)
├── tools/               # Standalone creative/build tools
│   └── intro-video/     # Remotion intro video (rendered into web/public)
├── packages/            # Shared JS/TS packages and assets
│   ├── languages/       # i18n utilities and translation bundles
│   ├── logo/            # Brand assets and icon sync scripts
│   ├── releases/        # Release data and generation scripts
│   └── ui/              # Vue UI components (used by desktop/)
├── scripts/             # Repo-wide automation scripts
├── .mise.toml           # Polyglot toolchains and top-level tasks
├── pnpm-workspace.yaml  # JS/TS workspace (desktop, web, tools/intro-video, packages/*)
├── package.json         # Shared JS/TS ESLint & TypeScript devDependencies (no root scripts)
└── README.md
```

### Future Native Clients Convention

New native clients live directly at the repository root (created when implementation begins, not as empty placeholders):

- `linux/` — Linux native desktop client (Qt6)
- `windows/` — Windows native desktop client (.NET / native)
- `ios/` — iOS native app (Swift)

Desktop clients are UI shells over the `cli/` engine (**CLI-forward**): selection capture, rewriting, paste, auth, config, prompts and history go through `typo … --json` (NDJSON events for long-running commands). Clients must not call `core/` HTTP directly or keep a parallel auth/data store. Add missing capabilities to the CLI instead of reimplementing them in a client. GUIs show an install entry for the CLI (primary: GitHub Releases) when it is missing from `PATH`.

## Setup

Follow [`.agents/skills/setup/SKILL.md`](.agents/skills/setup/SKILL.md) to bootstrap via mise (`mise install` + `mise run setup`). Tool versions come from `.mise.toml` (Node from `.nvmrc`, pnpm from `package.json#packageManager`, Ruby from `core/.ruby-version`). Rust for `desktop/` and `cli/` is installed separately via rustup.

## Tasks & Scripts

All top-level tasks live in [`.mise.toml`](.mise.toml) and are run from the repo root via `mise run <task>` (root `package.json` has no `scripts`).

- `mise run core:<cmd>` — Rails API in `core/` (`dev`, `setup`, `test`, `test:controller`, `lint`, `lint:fix`, `rails`).
- `mise run cli:<cmd>` — Rust CLI in `cli/` (`build`, `build:release`, `test`, `run`).
- `mise run macos:<cmd>` — SwiftUI app in `macos/` (`gen`, `build`, `dev`, `test`). Needs Xcode and XcodeGen; `test` runs the `TypoKit` package and also works on Linux with a Swift toolchain.
- `mise run desktop:<cmd>` — Tauri app in `desktop/` (`dev`, `dev:x11`, `build`, `preview`, `tauri`, `ubuntu-shortcut`).
- `mise run web:<cmd>` — React + Base UI app in `web/` (`dev`, `build`, `preview`, `typecheck`, `deploy`).
- `mise run omarchy:<cmd>` — Omarchy plugin in `plugins/omarchy/` (`plugin:install`, `plugin:reload`, `plugin:config`, `indicator`).
- `mise run intro-video:<cmd>` — Remotion video in `tools/intro-video/` (`studio`, `render`, `poster`, `audio`, `voice`, `typecheck`). Copy lives in `src/strings.ts`; after `voice`, set `VOICE_SECONDS` in `src/scenes/Refine.tsx` to the printed length, then `render` and `poster` write to `web/public/`.
- `mise run languages:<cmd>` / `mise run logo:<cmd>` / `mise run releases:gen` — shared packages in `packages/`.
- `mise run lint` / `mise run lint:fix` / `mise run format` — ESLint across JS/TS + RuboCop in `core/`.
- `mise run test` — runs `@typo/languages`, `core/`, and `cli/` tests.
- `mise run clean` — clean JS workspace build artifacts.
- `mise run deps:up` — interactively update Node.js dependencies via `taze`.

## Code Style & Formatting

- ESLint (via [`@antfu/eslint-config`](eslint.config.js)) is the single source of truth for JS/TS linting and formatting. Do not introduce Prettier configs or other formatters.
- `editor.formatOnSave` is intentionally disabled in [`.vscode/settings.json`](.vscode/settings.json). You may run `mise run format` locally if you want, but it is not required — CI will autofix formatting on PRs.
- CI [`/.github/workflows/pr-format-fix.yml`](.github/workflows/pr-format-fix.yml) auto-commits autofixable formatting issues on PRs.
- `core/` uses RuboCop (rails-omakase); it is independent from the ESLint scope and is run via `mise run core:lint` (and included in `mise run lint`).

### Core rails app

- Always follow [basecamp](https://github.com/basecamp) rails code style.
- Use rich `models` for all logic; never create `services`.

## Release & Deploy

- `mise run web:deploy` — build and upload the static `web/` app to the server.
- `mise run bump` — bump the desktop app version and tag a release. CI [`/.github/workflows/desktop-release.yml`](.github/workflows/desktop-release.yml) builds the desktop artifacts and attaches them to the GitHub Release.
- `mise run releases:gen -- <version>` — (re)generate release notes for a release.

## Agent Conventions

- Prefer editing existing files over creating new ones; especially avoid adding new top-level docs unless asked.
- Before non-trivial tasks, check `.agents/skills/` for a matching skill and follow it.
- Don't run any lint/format commands, just leave it to the CI, it will handle it automatically.
- Use `rtk` (Rust Token Killer) for transparent, token-optimized CLI operations (meta commands like `rtk gain` or `rtk discover` can be run directly).
