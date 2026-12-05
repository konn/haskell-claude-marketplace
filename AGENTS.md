# AGENTS.md

This file provides guidance to AI coding agents (Claude Code, OpenAI Codex, Cursor, Grok Build,
Google Antigravity, and other [Agent Plugins](https://agent-plugins.org)-compatible agents) when
working in this repository.

## What this repository is

A collection of **Haskell development skills and plugins** for AI coding agents, packaged as
portable [Agent Plugins 1.0.0](https://agent-plugins.org) bundles with multi-client marketplace
catalogs for **Claude Code**, **OpenAI Codex**, **Cursor**, **Grok Build**, and **Google
Antigravity**.

There is no application or library to build here — the repository *is* a registry of agent skills
and plugins. Editing this repo means editing JSON manifests, Markdown `SKILL.md` files, and shell
helper/hook scripts, not Haskell source.

Marketplace name: `konn-haskell-claude-tools`.

## Components and their status

| Path | Kind | Status | Role |
| --- | --- | --- | --- |
| `haskell-lsp-plugin/` | LSP plugin | **exists** | Launches `haskell-language-server-wrapper --lsp` for fast typecheck, symbol lookup, rename, diagnostics (Claude Code & Grok Build) |
| `haskell-haddock-skill/` | skill plugin | **exists** | `/haddock`: read local Haddock HTML docs and package source for dependencies; bundles `skills/haddock/scripts/locate-dep.sh` (with compatibility wrapper at `scripts/locate-dep.sh`) |
| `haskell-skill/` | skill plugin | **exists** | Orchestrating "super skill" that drives a full Haskell dev workflow and includes testing (`skills/haskell/references/testing.md`) and soundness review (`skills/haskell/references/soundness.md`) guidelines |
| `haskell-cabal-gild-skill/` | skill plugin + hook | **exists** | `/haskell-cabal-gild`: format `.cabal`/`cabal.project` with cabal-gild; on-save hook reformats cabal files and refreshes `discover` module lists |
| `haskell-format-skill/` | skill plugin + hook | **exists** | `/haskell-format`: format `.hs`/`.lhs`/`.hsig` with fourmolu/ormolu/stylish-haskell; on-save hook formats sources |
| `claude-hoogle` (external) | dependency | external | Provides `hoogle:search` + `hoogle:remote`; lives at https://github.com/m4dc4p/claude-hoogle |

When adding a new plugin, create its directory at the repo root with a root `plugin.json`
conforming to `https://agent-plugins.org/schemas/1.0.0/plugin.schema.json`, add client-specific
manifests as applicable, and register it across the repo-level catalogs.

## How the components fit together

`haskell-skill` is the intended entry point. Its design delegates to the other tools rather than
reimplementing them, in this order of preference:

1. **LSP before a full build** — use the Haskell Language Server (via `haskell-lsp-plugin` in
   Claude Code / Grok Build, or the editor's Haskell extension in Cursor / Antigravity IDE) for
   typecheck, go-to-definition, symbol search, and rename. Only fall back to `cabal build` when
   the LSP cannot answer.
2. **`haskell-haddock-skill` + `/hoogle:search` for API discovery** — look up signatures, docs,
   and source.
3. **Local information over remote** — read on-disk Haddock/source and use the local LSP before
   hitting Hackage or remote Hoogle, to avoid hammering Haskell's public infrastructure.

Core development principles encoded in `haskell-skill`:
- Treat `cabal.project` and cabal **nix-style** builds as the source of truth.
- For multi-package projects, proceed **package by package**.
- Apply the formatter **before** compiling — `/haskell-format` for sources, `/haskell-cabal-gild`
  for `.cabal`/`cabal.project` files (both also run via on-save hooks).
- Prefer `(<>)` over `(++)`; run `hpack` after editing any `package.yaml`.
- Follow Haskell testing guidelines (`haskell-skill/skills/haskell/references/testing.md`).
- Enforce Haskell soundness & safety rules (`haskell-skill/skills/haskell/references/soundness.md`)
  both as a mandatory pre-completion contract-violation gate during everyday coding and during
  explicit soundness reviews.

## Multi-client manifest and catalog layout

### Repo-level catalogs & discovery
- **`.claude-plugin/marketplace.json`** — Claude Code marketplace catalog (`source` is a relative
  path string `"./<plugin>"`; allowlists `"claude-hoogle"` via
  `allowCrossMarketplaceDependenciesOn`).
- **`.agents/plugins/marketplace.json`** — OpenAI Codex marketplace catalog (`source` is
  `{ "source": "local", "path": "./<plugin>" }`, with `policy` and `category`). Lists the four
  skill/hook plugins.
- **`.agents/plugins.json`** — Google Antigravity plugin discovery config (`entries` pointing at
  `.` with `include_only` for the four skill/hook plugins), usable directly or via `inherits` in
  `~/.gemini/config/plugins.json`.
- **`.cursor-plugin/marketplace.json`** — Cursor marketplace catalog (`owner`, `metadata`,
  `plugins[]` with `name`, `source`, `description`). Lists the four skill/hook plugins.
- **`.grok-plugin/marketplace.json`** — Grok Build marketplace catalog (`plugins[]` listing all
  five plugins, including `haskell-lsp-plugin`).

### Per-plugin manifests
- **`<plugin>/plugin.json`** — Canonical **[Agent Plugins 1.0.0](https://agent-plugins.org)**
  manifest (also Antigravity's native manifest). **Closed schema**: ONLY the 10 standard top-level
  fields are permitted (`$schema`, `name`, `version`, `description`, `author`, `homepage`,
  `repository`, `license`, `keywords`, `extensions`). Always keep `$schema` set to
  `"https://agent-plugins.org/schemas/1.0.0/plugin.schema.json"` and `author` restricted to
  `{ name, email?, url? }`.
- **`<plugin>/.claude-plugin/plugin.json`** — Claude Code plugin manifest (`name`, `description`,
  `version`, `author`, optional `dependencies[]`).
- **`<plugin>/.codex-plugin/plugin.json`** — Codex manifest (`skills`, optional `hooks`,
  `interface` UI metadata).
- **`<plugin>/.cursor-plugin/plugin.json`** — Cursor manifest (`displayName`, `category`,
  `keywords`, `skills`, optional `hooks: "./hooks/hooks-cursor.json"`).
- **`<plugin>/.grok-plugin/plugin.json`** — Grok Build manifest (`skills`, optional `hooks`,
  optional `lspServers`).
- **`<plugin>/.lsp.json`** — Language-server config (`haskell-lsp-plugin/.lsp.json`), supported
  natively by Claude Code and Grok Build.

### Hooks across clients
Each hook-bearing plugin (`haskell-format-skill`, `haskell-cabal-gild-skill`) ships three hook
manifests pointing at the **same** multi-agent shell script under `scripts/`:
- **`<plugin>/hooks/hooks.json`** — Claude Code, Grok Build, and Codex (`PostToolUse`, matcher
  `"Write|Edit|MultiEdit|apply_patch"`, command `"\"${CLAUDE_PLUGIN_ROOT}/scripts/<script>.sh\""`;
  Grok Build and Codex export `CLAUDE_PLUGIN_ROOT` alongside their own root variables).
- **`<plugin>/hooks/hooks-cursor.json`** — Cursor (`version: 1`, `afterFileEdit`, command
  `"\"${CURSOR_PLUGIN_ROOT}/scripts/<script>.sh\""`, referenced from `.cursor-plugin/plugin.json`).
- **`<plugin>/hooks.json`** — Antigravity native plugin hook at plugin root (named hook,
  `PostToolUse`, matcher covering `write_file|edit_file|write_to_file|replace_file_content|multi_replace_file_content`,
  relative command `"./scripts/<script>.sh"`).

The hook scripts read stdin JSON from all five clients:
- Claude Code / Grok Build: `.tool_input.file_path` (or `.tool_input.path`)
- Codex `apply_patch`: `*** Update File:` / `*** Add File:` / `*** Move to:` paths in `.tool_input.patch` (resolved against `.cwd`)
- Cursor `afterFileEdit`: `.file_path`
- Antigravity `PostToolUse`: `.toolCall.args.Path` / `.toolCall.args.TargetFile`

And emit `{}` for Antigravity/Cursor or `hookSpecificOutput.additionalContext` for Claude Code /
Grok Build / Codex, always exiting `0`.

### Skills (`<plugin>/skills/<name>/SKILL.md`)
- Follow the [Agent Skills](https://agentskills.io) format (`name`, `description` frontmatter +
  Markdown instructions). Keep prose agent-agnostic; place skill-bundled helper scripts under
  `skills/<name>/scripts/` (e.g., `haskell-haddock-skill/skills/haddock/scripts/locate-dep.sh`) so
  the skill remains self-contained even when installed standalone.

## Validation

Before committing changes:

```sh
# 1. Validate all JSON manifests are well-formed
find . -name '*.json' -not -path '*/.git/*' -exec sh -c 'jq . "$1" >/dev/null || exit 1' _ {} \;

# 2. Validate shell script syntax
find . -name '*.sh' -not -path '*/.git/*' -exec bash -n {} \;

# 3. Validate every plugin with Antigravity CLI (if installed)
#    Note: the two formatter plugins intentionally keep hooks/hooks.json for
#    Claude Code / Codex / Grok Build alongside Antigravity's root hooks.json,
#    so agy reports a single expected warning for hooks/hooks.json.
for p in haskell-lsp-plugin haskell-haddock-skill haskell-skill haskell-cabal-gild-skill haskell-format-skill; do
  agy plugin validate "$p"
done
```
