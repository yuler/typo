# typo

<p align="center">
  <img src="https://img.shields.io/badge/alpha-内测中-orange" alt="Alpha: 内测中" />
</p>

> An AI-powered tool that refines your selected text with smart suggestions and corrections across desktop, CLI, and web.

[Download](https://github.com/yuler/typo/releases)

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

Polyglot monorepo with top-level directories per product/platform, [mise](https://mise.jdx.dev) as the top-level task runner, and a slim `pnpm` workspace strictly for JS/TS projects.

```text
.
├── core/                # Rails 8 API
├── cli/                 # Standalone Rust CLI
├── desktop/             # Tauri + Vue 3 desktop app (Windows)
├── linux/               # typo-gui: Qt 6 Linux window over the typo CLI
├── macos/               # SwiftUI macOS menu bar app
├── web/                 # React + Base UI + Tailwind CSS web app (Vite)
├── plugins/             # Platform/environment plugins (e.g. omarchy)
├── tools/               # Standalone creative/build tools (e.g. intro-video)
├── packages/            # Shared JS/TS packages (languages, logo, releases, ui)
├── scripts/             # Repo-wide automation scripts
├── .mise.toml           # Polyglot toolchains and top-level tasks
├── pnpm-workspace.yaml  # JS/TS workspace definition
└── README.md
```

Further native clients will live at the root as they are introduced (`windows/` .NET, `ios/` Swift).

## Setup

Requires [mise](https://mise.jdx.dev). Install toolchains (Node from `.nvmrc`, pnpm from `package.json`, Ruby from `core/.ruby-version`) and project dependencies:

```bash
mise install
mise run setup
```

For `desktop/` and `cli/`, also install [Rust](https://rustup.rs) (1.88+ MSRV for `cli/`) and the [Tauri platform prerequisites](https://tauri.app/start/prerequisites/).

## Development

Run `mise tasks` to see all available tasks. Common entry points:

```bash
mise run desktop:dev   # Tauri desktop app
mise run linux:dev     # typo-gui, the Qt Linux window
mise run web:dev       # React + Base UI web app
mise run core:dev      # Rails API backend
mise run cli:run -- --help
mise run test          # Run @typo/languages, core, and cli tests
```

## Release Flow

- `mise run bump` — bump version and tag a release.
- `mise run releases:gen -- <version>` — generate release notes in `packages/releases/data/`.
- `mise run web:deploy` — build and deploy the `web/` app.
