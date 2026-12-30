# AGENTS.md

Guidelines for coding agents for this repo

## Project

`typo` is an AI-powered tool that refines selected text across desktop, CLI, and web. Polyglot monorepo: `mise` for top-level tasks, slim Bun workspace for JS/TS only. User-facing docs: [`README.md`](README.md). UI consistency: [`DESIGN.md`](DESIGN.md).

### Layout

```
.
├── .agents/skills/      # Reusable skills (read before non-trivial work)
├── .github/workflows/   # CI pipelines
├── core/                # Rails 8 JSON API (no HTML pages)
├── cli/                 # Standalone Rust CLI
├── macos/               # Native SwiftUI macOS menu bar app
├── linux/               # typo-gui: Qt 6 window over the typo CLI
├── desktop/tauri/       # Legacy Tauri + Vue 3 app (transitional Windows only)
├── website/             # All UI: marketing + account pages (React, Vite)
├── plugins/omarchy/     # Omarchy topbar plugin (QML)
├── tools/intro-video/   # Remotion intro (renders into website/public)
├── packages/            # Shared JS/TS (languages, logo, releases, ui)
├── scripts/             # Repo-wide automation
├── mise.toml            # Toolchains + top-level tasks
└── bunfig.toml          # Bun runtime config (workspaces in package.json)
```

New native clients live at the repo root (`windows/`, `ios/`) when implementation begins — not as empty placeholders.

Desktop clients are UI shells over the `cli/` engine (**CLI-forward**): selection capture, rewriting, paste, auth, config, prompts and history go through `typo … --json` (NDJSON events for long-running commands). Clients must not call `core/` HTTP directly or keep a parallel auth/data store. Add missing capabilities to the CLI instead of reimplementing them in a client. GUIs show an install entry for the CLI (primary: GitHub Releases) when it is missing from `PATH`.

Local GUI builds run side by side with prod (Canary style): `macos:dev` / `macos:install` build **Typo Dev** (`cc.yuler.typo.macos.dev`, DEV icon, `-dev` logs) from [`macos/Dev.xcconfig`](macos/Dev.xcconfig); `macos:install:prod` installs the released `Typo.app`. Prod identity stays in `macos/project.yml`.

### Setup & tasks

- Bootstrap via [`.agents/skills/setup/SKILL.md`](.agents/skills/setup/SKILL.md) (`mise install` + `mise run setup`).
- All top-level tasks live in [`mise.toml`](mise.toml); run from repo root as `mise run <task>` (root `package.json` has no `scripts`).
- JS/TS lint/format: ESLint via [`@antfu/eslint-config`](eslint.config.js) only — no Prettier. `core/` uses RuboCop (rails-omakase) via `mise run core:lint`.

## Rules

### Git & PR Workflow

- **PR-first development**: All development must go through Pull Requests (PRs). Work on dedicated feature/bugfix branches; do not push directly to `main`.
- **Worktree workflow**: When writing code or experimenting with features, always run `git fetch origin main` first and create a new branch in a `git worktree` from `origin/main` (e.g. `git worktree add -b <branch> .worktree/<name> origin/main`; never branch from a potentially stale local `main`). Keep worktrees under `.worktree/` (gitignored) at the repo root, and remove the worktree immediately once the work is done and the PR is opened.
- **Commit & PR title format**: `emoji [scope]: The main change` — example: `✨ [core]: Adopt shared account slug tenancy for personal and team`. PR title follows the exact same format.
- **No agent trailers**: Do not add agent trailers to commits (`Made-with:`, `Co-Authored-By: Claude`, Cursor, etc.). Message body only when it adds real context.
- **Auto-PR on completion**: Once a feature or bugfix is implemented and verified (checks/tests pass), commit, push the branch, create a PR, and remove the worktree automatically unless the user explicitly says not to.
- **Automated trunk release**: Merge to `main` can auto-tag a release when `cli/`, `macos/`, `linux/` or `desktop/tauri/` (and related) paths change — see [`.github/workflows/release.yml`](.github/workflows/release.yml). Put `[skip release]` in the commit subject when a merge must not cut a release. Git tags (`vX.Y.Z`) are the single version source of truth; repo files stay at `0.0.0`. macOS installers come from native `macos/`, Linux packages from Qt `linux/`; transitional Tauri (`desktop/tauri/`) ships Windows only.

### Code & Architecture

- **Simplicity first**: Keep everything from design to code as simple as possible. Avoid speculative over-engineering.
- **File size limit**: Keep each agent-authored file under 5,000 tokens (bytes ÷ 4). Lockfiles and generated code sit outside this limit. Split a file that would cross it by responsibility: one module per concern, helpers and types in a sibling file, and a one-line pointer in the original naming the new path.
- **Prefer editing existing files** over creating new ones; avoid new top-level docs unless asked.
- **Core (Rails)**: Follow [basecamp](https://github.com/basecamp) Rails style. Put logic in rich `models`; never create `services`.
- **Core is API-only**: `website/` owns all UI. Core serves `/api/v1/*` (JSON), mailer templates, `/up`, Mission Control Jobs (`/admin/jobs`, staff session cookie auth) and dev LetterOpener; old page URLs 301 to the website. Don't add HTML controllers or views to core.

### Agent Behavior & Formatting

- **Clarify before assuming**: If something is unclear, ask questions.
- **Skills first**: Before non-trivial tasks, check `.agents/skills/` for a matching skill and follow it.
- **Restricted skills**: Do not use superpower or other speculative-driven skills unless explicitly declared.
- **Leave lint/format to CI**: Do not run lint/format commands locally; CI autofixes on PRs.
- **Table alignment**: Markdown tables must be auto-aligned (pad columns so pipes line up).
- **CLI ops**: Prefer `rtk` (Rust Token Killer) for transparent, token-optimized shell operations.
