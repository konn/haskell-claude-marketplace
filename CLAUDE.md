# CLAUDE.md

This file provides guidance to AI coding agents (including Claude Code) when working with code in
this repository. See also [`AGENTS.md`](./AGENTS.md) for the full cross-client layout and
conventions.

## What this repository is

A collection of **Haskell development skills and plugins** for AI coding agents, packaged as
portable [Agent Plugins 1.0.0](https://agent-plugins.org) bundles with marketplace catalogs for
**Claude Code** (`.claude-plugin/marketplace.json`), **OpenAI Codex**
(`.agents/plugins/marketplace.json`), **Cursor** (`.cursor-plugin/marketplace.json`), **Grok Build**
(`.grok-plugin/marketplace.json`), and **Google Antigravity** (`.agents/plugins.json` + root
`plugin.json` / `hooks.json`).

There is no application or library to build here — the repository *is* a registry of agent skills
and plugins. The marketplace name is `konn-haskell-claude-tools`. Editing this repo means editing
JSON manifests, Markdown `SKILL.md` files, and shell helper/hook scripts, not Haskell source.

## Components and their status

| Path | Kind | Status | Role |
| --- | --- | --- | --- |
| `haskell-lsp-plugin/` | LSP plugin | **exists** | Launches `haskell-language-server-wrapper --lsp` for fast typecheck, symbol lookup, rename, diagnostics (Claude Code & Grok Build) |
| `haskell-haddock-skill/` | skill plugin | **exists** | `/haddock`: read local Haddock HTML docs and package source for dependencies; bundles `skills/haddock/scripts/locate-dep.sh` (with compatibility wrapper at `scripts/locate-dep.sh`) |
| `haskell-skill/` | skill plugin | **exists** | Orchestrating "super skill" that drives a full Haskell dev workflow and includes testing (`skills/haskell/references/testing.md`) and soundness review (`skills/haskell/references/soundness.md`) guidelines |
| `haskell-cabal-gild-skill/` | skill plugin + hook | **exists** | `/haskell-cabal-gild`: format `.cabal`/`cabal.project` with cabal-gild; on-save hook reformats cabal files and refreshes `discover` module lists |
| `haskell-format-skill/` | skill plugin + hook | **exists** | `/haskell-format`: format `.hs`/`.lhs`/`.hsig` with fourmolu/ormolu/stylish-haskell; on-save hook formats sources |
| `claude-hoogle` (external) | dependency | external | Provides `hoogle:search` + `hoogle:remote`; lives at https://github.com/m4dc4p/claude-hoogle |

When you add a component, create its directory at the repo root with a root `plugin.json`
conforming to `https://agent-plugins.org/schemas/1.0.0/plugin.schema.json`, add client-specific
manifests (`.claude-plugin/`, `.codex-plugin/`, `.cursor-plugin/`, `.grok-plugin/` as applicable),
and register it across the repo-level marketplace catalogs.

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

Core development principles the `haskell-skill` is meant to encode (relevant when authoring its
`SKILL.md`):
- Treat `cabal.project` and cabal **nix-style** builds as the source of truth.
- For multi-package projects, proceed **package by package**.
- Apply the formatter **before** compiling — `/haskell-format` for sources, `/haskell-cabal-gild`
  for `.cabal`/`cabal.project` files (both also run via on-save hooks).
- Prefer `(<>)` over `(++)`; run `hpack` after editing any `package.yaml`.
- Follow Haskell testing guidelines (see `haskell-skill/skills/haskell/references/testing.md`): stay consistent with existing test tooling (or ask the user first and confirm before adopting `tasty` + `falsify` / `QuickCheck`); prefer property-based testing over piling on many similar regression tests or brittle snapshot tests that over-pin implementation details (concise minimal-repro regressions for real bug fixes remain valuable); separate per-module API tests, multi-module integration tests (using multi-step APIs like `tasty-hunit`'s `testCaseSteps`), and `inspection-testing` optimization checks; use accurate/equational test names, auto-discovery, `doctest`, and golden files for large fixtures; isolate `-fdefer-type-errors` cases in a separate module and assert specific `TypeError` exceptions via `try` (never `expectFailure`); and branch on GHC version differences via a `tested-with`-bounded `GHCVer` helper.
- Enforce Haskell soundness & safety rules (see `haskell-skill/skills/haskell/references/soundness.md`) both as a mandatory pre-completion contract-violation gate during everyday coding and during explicit soundness reviews: maintain safe-API soundness, forbid bottom stubs / self-loops / unlawful instances, justify every `unsafe*` / `.Internal` / `.Unsafe` / GHC-internal / `IncoherentInstances` usage with a `-- SAFETY:` comment, and distinguish library soundness bugs from user contract violations.

## haskell-haddock-skill: resolving local docs and source (the non-trivial part)

This skill maps a dependency to on-disk Haddock HTML or unpacked source. The bundled
`haskell-haddock-skill/skills/haddock/scripts/locate-dep.sh <package>` (also reachable via the
wrapper `haskell-haddock-skill/scripts/locate-dep.sh`) implements steps 1–5 below and prints a
JSON object `{ store_path, doc_dir, source }` (run it from the project root); `SKILL.md` drives it
and then reads the resolved files. The algorithm it encodes:

1. Ensure docs are configured: `cabal.project.local` must have `documentation: True`
   (`cabal configure --enable-documentation` sets this).
2. Get cabal's critical paths via `cabal path`:
   - `compiler-store-path` — directory of HTML documentation for Hackage/Stackage packages.
   - `remote-repo-cache` — cache of source tarballs for Hackage/Stackage packages.
3. Run `cabal build all` once after any dependency change so the plan and store are populated.
4. Read `{project-root}/dist-newstyle/cache/plan.json` (build first if absent) to enumerate
   dependencies and their kind (Hackage, `source-repository-package`, etc.) and their `UnitId`.
5. Resolve per dependency:
   - **Hackage/Stackage**: combine the `UnitId` with `compiler-store-path` (HTML docs) or
     `remote-repo-cache` (source tarball) to locate files.
   - **Other kinds** (e.g. `source-repository-package`): find them under
     `{project-root}/dist-newstyle`.
   - **Outside the dependency set**: fall back to Hackage (https://hackage.haskell.org).

## File-format conventions

When authoring or editing manifests, keep all supported client formats in sync (see
[`AGENTS.md`](./AGENTS.md) for full details):

- **`<plugin>/plugin.json`** — Canonical **Agent Plugins 1.0.0** manifest (`$schema`:
  `"https://agent-plugins.org/schemas/1.0.0/plugin.schema.json"`). Closed 10-field schema
  (`$schema`, `name`, `version`, `description`, `author`, `homepage`, `repository`, `license`,
  `keywords`, `extensions`); also read natively by Antigravity.
- **Repo catalogs**:
  - `.claude-plugin/marketplace.json` — Claude Code (`source` is `"./<plugin>"`, allowlists
    `"claude-hoogle"` via `allowCrossMarketplaceDependenciesOn`).
  - `.agents/plugins/marketplace.json` — OpenAI Codex (`source`: `{"source":"local","path":"./<plugin>"}`).
  - `.agents/plugins.json` — Google Antigravity workspace/inherited plugin discovery.
  - `.cursor-plugin/marketplace.json` — Cursor (`source` is `"./<plugin>"`).
  - `.grok-plugin/marketplace.json` — Grok Build (`source` is `"./<plugin>"`, includes `haskell-lsp-plugin`).
- **Client plugin manifests** — `<plugin>/.claude-plugin/plugin.json` (may declare
  `dependencies[]`, e.g., `{ "name": "hoogle", "marketplace": "claude-hoogle" }`),
  `<plugin>/.codex-plugin/plugin.json`, `<plugin>/.cursor-plugin/plugin.json`, and
  `<plugin>/.grok-plugin/plugin.json`.
- **`<plugin>/.lsp.json`** — language-server config (`haskell-lsp-plugin/.lsp.json`).
- **Hook configs** (for `haskell-cabal-gild-skill` and `haskell-format-skill`):
  - `<plugin>/hooks/hooks.json` — Claude Code, Grok Build, and Codex (`PostToolUse`,
    `"Write|Edit|MultiEdit|apply_patch"`, `"\"${CLAUDE_PLUGIN_ROOT}/scripts/...\""`).
  - `<plugin>/hooks/hooks-cursor.json` — Cursor (`version: 1`, `afterFileEdit`,
    `"\"${CURSOR_PLUGIN_ROOT}/scripts/...\""`).
  - `<plugin>/hooks.json` — Antigravity native root hook (`PostToolUse`,
    `"write_file|edit_file|write_to_file|replace_file_content|multi_replace_file_content"`,
    `"./scripts/..."`).
- **`<plugin>/skills/<name>/SKILL.md`** — YAML frontmatter (`name`, `description`; optional
  `allowed-tools`, `version`) followed by Markdown instructions (and optional supporting docs
  under `references/` or helper scripts under `scripts/`). Avoid agent-specific wording in skill
  prose so skills remain usable across coding agents.

## Testing changes locally

Load this repo as a marketplace in Claude Code:

```text
/plugin marketplace add /Users/hiromi/Documents/Programming/Haskell/git/haskell-claude-marketplace
/plugin install haskell-lsp-plugin@konn-haskell-claude-tools
```

Validate all manifests, scripts, and Antigravity plugin definitions before committing:

```sh
find . -name '*.json' -not -path '*/.git/*' -exec sh -c 'jq . "$1" >/dev/null || exit 1' _ {} \;
find . -name '*.sh' -not -path '*/.git/*' -exec bash -n {} \;
for p in haskell-lsp-plugin haskell-haddock-skill haskell-skill haskell-cabal-gild-skill haskell-format-skill; do
  agy plugin validate "$p"
done
```
