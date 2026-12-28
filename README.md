# typo

<p align="center">
  <img src="https://img.shields.io/badge/alpha-内测中-orange" alt="Alpha: 内测中" />
</p>

> An AI-powered tool that refines your selected text with smart suggestions and corrections across desktop, CLI, and web.

[Download](https://typo.yuler.cc/downloads) · [GitHub Releases](https://github.com/yuler/typo/releases)

## Quick Install

```sh
# Desktop + CLI (macOS & Linux)
curl -fsSL https://typo.yuler.cc/install-desktop.sh | sh

# CLI only (macOS & Linux)
curl -fsSL https://typo.yuler.cc/install.sh | sh
```

```powershell
# Windows (PowerShell)
irm https://typo.yuler.cc/install.ps1 | iex
```

## Screenshots

<!-- TODO: need updated screenshots -->

<video src="https://github.com/user-attachments/assets/521a5285-aaaf-4f00-8012-1277904c2c27" controls playsinline width="720"></video>

## Key Features

- **Multi-Model Support**: Works with DeepSeek and local Ollama models.
- **Global Hotkeys**: Quick activation with `Ctrl/Cmd + Shift + X`.
- **Intelligent Pasting**: Uses clipboard-based replacement for maximum compatibility across applications.
- **Customizable Prompts**: Tailor AI behavior via system prompts and define custom shortcut commands.

## Documentation

For full usage instructions, authentication details, configuration guides, and FAQs, please visit the official documentation:

👉 **[typo Documentation](https://typo.yuler.cc)**

## Structure

Polyglot monorepo with top-level directories per product/platform, [mise](https://mise.jdx.dev) as the top-level task runner, and a slim Bun workspace strictly for JS/TS projects.

```text
.
├── core/                # Rails 8 JSON API
├── cli/                 # Standalone Rust CLI
├── macos/               # SwiftUI macOS menu bar app
├── linux/               # typo-gui: Qt 6 Linux window over the typo CLI
├── desktop/tauri/       # Legacy Tauri + Vue 3 app (transitional Windows only)
├── website/             # React + Base UI + Tailwind CSS website (Vite)
├── plugins/             # Platform/environment plugins (e.g. omarchy)
├── tools/               # Standalone creative/build tools (e.g. intro-video)
├── packages/            # Shared JS/TS packages (languages, logo, releases, ui)
├── scripts/             # Repo-wide automation scripts
├── mise.toml            # Polyglot toolchains and top-level tasks
├── bunfig.toml          # Bun runtime configuration
└── README.md
```

Further native clients will be added as they are introduced (`windows/`, `ios/`).

## Setup

Requires [mise](https://mise.jdx.dev). Install toolchains (Bun from `package.json`, Ruby from `core/.ruby-version`) and project dependencies:

```bash
mise install
mise run setup
```

For `desktop/tauri/` and `cli/`, also install [Rust](https://rustup.rs) (1.88+ MSRV for `cli/`) and the [Tauri platform prerequisites](https://tauri.app/start/prerequisites/).

## Development

Run `mise tasks` to see all available tasks. Common entry points:

```bash
mise run desktop:dev   # Tauri desktop app
mise run linux:dev     # typo-gui, the Qt Linux window
mise run macos:dev     # "Typo Dev" macOS app (Debug); macos:install / macos:install:prod for /Applications
mise run website:dev   # React + Base UI website
mise run core:dev      # Rails API backend
mise run cli:run -- --help
mise run test          # Run @typo/languages, @typo/ui, core, and cli tests
mise run check         # Lint + test
mise run menu          # Interactive task picker (gum)
```

## Release Flow

- `mise run bump` — bump version and tag a release.
- `mise run releases:gen -- <version>` — generate release notes in `packages/releases/data/`.
- Website deploys automatically: pushes to `main` touching `website/` build a Caddy image and roll it out on Dokploy (see [`DEPLOYMENT.md`](DEPLOYMENT.md)). `mise run website:docker` runs the same image locally.
