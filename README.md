# Haskell Agent Skills & Tools

An opinionated collection of **Haskell development** skills and plugins for AI coding agents,
packaged according to the **[Agent Plugins 1.0.0](https://agent-plugins.org)** open specification
(`plugin.json` + [Agent Skills](https://agentskills.io) `SKILL.md`) with first-class support for:

- **[Claude Code](https://claude.com/claude-code)** (`.claude-plugin/marketplace.json`)
- **[OpenAI Codex](https://openai.com/codex)** (`.agents/plugins/marketplace.json` & `.codex-plugin/plugin.json`)
- **[Cursor](https://cursor.com)** (`.cursor-plugin/marketplace.json` & `.cursor-plugin/plugin.json`)
- **[Grok Build](https://x.ai)** (`.grok-plugin/marketplace.json` & `.grok-plugin/plugin.json`)
- **[Google Antigravity](https://antigravity.google)** (root `plugin.json`, root `hooks.json`, `.agents/plugins.json`)

It bundles a Language Server plugin, a local documentation/source reader, on-save formatters for
sources and cabal files, and an orchestrating "super-skill" (including Haskell testing and
soundness review guidelines) that ties them together into one cabal-native workflow.

Marketplace name: `konn-haskell-claude-tools`.

## What's inside

| Plugin | Provides | Invoke |
| --- | --- | --- |
| `haskell-lsp-plugin` | Haskell Language Server (HLS) — diagnostics, hover/types, go-to-definition, find-references, rename | LSP tools (automatic once installed) |
| `haskell-haddock-skill` | Read **local** Haddock HTML docs and package source for your cabal dependencies; falls back to Hackage for the rest | `/haddock <package> [module]` |
| `haskell-format-skill` | Format `.hs`/`.lhs`/`.hsig` sources with the project's formatter (fourmolu/ormolu/stylish-haskell); on-save hook formats automatically | `/haskell-format` |
| `haskell-cabal-gild-skill` | Format `.cabal`/`cabal.project` files with [cabal-gild](https://github.com/tfausak/cabal-gild); on-save hook formats automatically and refreshes `discover` module lists | `/haskell-cabal-gild` |
| `haskell-skill` | Orchestrating super-skill for cabal nix-style development, testing, and soundness reviews; drives the LSP, Haddock, Hoogle, and the formatters | `/haskell` (or any Haskell dev / testing / soundness review task) |

The Hoogle search skills (`/hoogle:search`, `/hoogle:remote`) come from the external
[`claude-hoogle`](https://github.com/m4dc4p/claude-hoogle) marketplace, which `haskell-skill`
declares as a dependency in its Claude Code manifest.

## Client compatibility matrix

| Client | Skills (`SKILL.md`) | On-save formatting hooks | HLS (`.lsp.json`) | Catalog / Entrypoint |
| --- | :---: | :---: | :---: | --- |
| **Claude Code** | ✅ | ✅ (`PostToolUse`) | ✅ (`haskell-lsp-plugin`) | `.claude-plugin/marketplace.json` |
| **Grok Build** | ✅ | ✅ (`PostToolUse`) | ✅ (`haskell-lsp-plugin`) | `.grok-plugin/marketplace.json` |
| **OpenAI Codex** | ✅ | ✅ (`PostToolUse`, incl. `apply_patch`) | Via MCP bridge / IDE | `.agents/plugins/marketplace.json` |
| **Cursor** | ✅ | ✅ (`afterFileEdit`) | Via VS Code `haskell.haskell` ext | `.cursor-plugin/marketplace.json` |
| **Google Antigravity** | ✅ | ✅ (`PostToolUse` via root `hooks.json`) | Via IDE Haskell ext | `<plugin>/plugin.json` & `.agents/plugins.json` |
| **Any Agent Plugins 1.0.0 client** | ✅ | Client-dependent | Client-dependent | `<plugin>/plugin.json` (`agent-plugins.org`) |

## Requirements

- **An AI coding agent** supporting [Agent Plugins 1.0.0](https://agent-plugins.org) / [Agent Skills](https://agentskills.io) (Claude Code, Codex, Cursor, Grok Build, Antigravity, etc.).
- **`jq`** — used by the on-save hook scripts and `locate-dep.sh`.
- **[haskell-language-server](https://haskell-language-server.readthedocs.io/)** — `haskell-language-server-wrapper` must be on your `PATH` (e.g. installed via [GHCup](https://www.haskell.org/ghcup/)) for `haskell-lsp-plugin` (or your IDE's Haskell extension).
- **cabal ≥ 3.12** and GHC, used in nix-style (`cabal.project`) mode. `haskell-haddock-skill` relies on `cabal path` and `dist-newstyle/cache/plan.json`.
- For the formatting plugins (used by their on-save hooks): **[cabal-gild](https://github.com/tfausak/cabal-gild)** for `haskell-cabal-gild-skill`, and one of **[fourmolu](https://github.com/fourmolu/fourmolu)** / **[ormolu](https://github.com/tweag/ormolu)** / **[stylish-haskell](https://github.com/haskell/stylish-haskell)** for `haskell-format-skill`. If a tool isn't on your `PATH`, its hook quietly does nothing.
- Optional: the **[`claude-hoogle`](https://github.com/m4dc4p/claude-hoogle)** marketplace, for the Hoogle skills.

## Installation

### Claude Code

`haskell-skill` depends on the `hoogle` plugin from `claude-hoogle`. Add `claude-hoogle` first so
the cross-marketplace dependency resolves, then add this marketplace and install:

```text
/plugin marketplace add https://github.com/m4dc4p/claude-hoogle
/plugin marketplace add https://github.com/konn/haskell-claude-marketplace
/plugin install haskell-skill@konn-haskell-claude-tools
```

Or install individual plugins:

```text
/plugin install haskell-lsp-plugin@konn-haskell-claude-tools
/plugin install haskell-haddock-skill@konn-haskell-claude-tools
/plugin install haskell-format-skill@konn-haskell-claude-tools
/plugin install haskell-cabal-gild-skill@konn-haskell-claude-tools
```

### OpenAI Codex

This repository includes `.agents/plugins/marketplace.json` and root `plugin.json` (plus
`.codex-plugin/plugin.json`) manifests. Clone the repository and register the local marketplace or
install individual plugins:

```sh
git clone https://github.com/konn/haskell-claude-marketplace
codex plugin marketplace add ./haskell-claude-marketplace
```

Then install `haskell-skill`, `haskell-haddock-skill`, `haskell-format-skill`, and
`haskell-cabal-gild-skill` from the marketplace (or via `/plugins` in Codex).

### Cursor

This repository includes `.cursor-plugin/marketplace.json`, per-plugin `.cursor-plugin/plugin.json`
manifests, and Cursor `afterFileEdit` hook configs (`hooks/hooks-cursor.json`). Add this repository
as a Cursor plugin marketplace (or install individual plugin directories) and install the
`haskell.haskell` VS Code extension for Haskell Language Server support.

### Grok Build

This repository includes `.grok-plugin/marketplace.json` and per-plugin `.grok-plugin/plugin.json`
manifests (including `.lsp.json` support for `haskell-lsp-plugin`):

```sh
grok plugin marketplace add konn/haskell-claude-marketplace
grok plugin install haskell-skill
grok plugin install haskell-lsp-plugin
grok plugin install haskell-haddock-skill
grok plugin install haskell-format-skill
grok plugin install haskell-cabal-gild-skill
```

For local testing from a checkout, you can also load a plugin directly with
`grok --plugin-dir ./haskell-skill`.

### Google Antigravity

Each plugin directory ships an Agent Plugins 1.0.0 root `plugin.json` (and root `hooks.json` for
the two on-save formatting plugins), validated with `agy plugin validate`.

Install directly from GitHub via `agy`:

```sh
agy plugin install https://github.com/konn/haskell-claude-marketplace/tree/main/haskell-skill
agy plugin install https://github.com/konn/haskell-claude-marketplace/tree/main/haskell-haddock-skill
agy plugin install https://github.com/konn/haskell-claude-marketplace/tree/main/haskell-format-skill
agy plugin install https://github.com/konn/haskell-claude-marketplace/tree/main/haskell-cabal-gild-skill
```

Or clone the repository once and inherit `.agents/plugins.json` from your global
`~/.gemini/config/plugins.json`:

```json
{
  "inherits": [
    {
      "path": "/path/to/haskell-claude-marketplace/.agents/plugins.json"
    }
  ]
}
```

### Standalone Agent Skills (`SKILL.md`)

Every skill under `<plugin>/skills/<skill-name>/` is self-contained (including
`haskell-haddock-skill/skills/haddock/scripts/locate-dep.sh` and
`haskell-skill/skills/haskell/references/`) and can be copied or symlinked directly into
`~/.agents/skills/` or `<project>/.agents/skills/` for any Agent Skills–compatible tool.

## Using the tools

### `/haskell` — development workflow, testing & soundness review
The entry point for Haskell work. It treats `cabal.project` as the source of truth, works
package-by-package, formats before compiling (via `/haskell-format` and `/haskell-cabal-gild`),
prefers the LSP over a full `cabal build` for quick feedback, and prefers local documentation over
remote lookups. It delegates to `/haddock` and the Hoogle skills for API discovery, includes
testing guidelines (`references/testing.md`) covering tooling selection (`tasty` +
`falsify` / `QuickCheck` with user confirmation when no suite exists), property-based
testing, test organization and naming, `inspection-testing`, golden/doctest/discovery
conventions, two-module `-fdefer-type-errors` checks, and `GHCVer` branching, enforces a
pre-completion contract-violation gate during everyday coding, and includes soundness review guidelines
(`references/soundness.md`) covering safe vs. `.Internal`/`.Unsafe`/GHC-internal boundaries,
`SAFETY:` justification rules, GHC soundness pitfalls, and triaging library soundness bugs vs.
user contract violations.

### `/haddock` — local docs & source
Reads documentation and source for your project's dependencies from cabal's local store and
repo-cache, so you avoid hitting Hackage. One-time setup per project:

```sh
cabal configure --enable-documentation   # ensures `documentation: True`
cabal build all                           # materialises docs/source for dependencies
```

It then resolves each dependency with the bundled `skills/haddock/scripts/locate-dep.sh`, which uses
`cabal path` and the `UnitId` recorded in `dist-newstyle/cache/plan.json` (cabal abbreviates package
names in the store, so paths cannot be guessed from the package name) to print the store,
Haddock-HTML, and source-tarball paths. GHC boot libraries fall back to `ghc-pkg field … haddock-html`;
packages outside the dependency set fall back to [Hackage](https://hackage.haskell.org).

### `/haskell-format` — format sources
Formats `.hs`/`.lhs`/`.hsig` with the project's formatter, chosen by config (`fourmolu.yaml` /
`.fourmolu.yaml` → fourmolu, `.stylish-haskell.yaml` → stylish-haskell) or the first of
fourmolu → ormolu → stylish-haskell found on `PATH`. An on-save hook runs it automatically whenever
such a file is written (supporting Claude Code, Codex `apply_patch`, Cursor `afterFileEdit`, Grok
Build, and Antigravity `PostToolUse`), so code stays formatted without an explicit call.

### `/haskell-cabal-gild` — format cabal & project files
Formats `.cabal` and `cabal.project*` files with [cabal-gild](https://github.com/tfausak/cabal-gild)
(`cabal-gild --io`). An on-save hook reformats these files when they're written and — when a
`.hs`/`.lhs`/`.hsig` file is saved — refreshes the nearest enclosing `.cabal` if it uses a
`-- cabal-gild: discover` pragma, keeping auto-generated module lists in sync as you add or remove
modules.

### `haskell-lsp-plugin` — language server
Launches `haskell-language-server-wrapper --lsp` for `.hs`, `.lhs`, `.hsig`, and `.cabal` files.
Supported natively by Claude Code and Grok Build; in IDE-based agents (Cursor, Antigravity IDE),
install the Haskell language extension instead.

## Development

See [`AGENTS.md`](./AGENTS.md) (and [`CLAUDE.md`](./CLAUDE.md)) for the multi-client architecture,
the `agent-plugins.org` 1.0.0 closed-schema rules, hook payload contracts, and local validation
commands.

## Author

Hiromi Ishii ([@konn](https://github.com/konn))
