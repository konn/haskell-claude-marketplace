---
name: haskell
description: |
  Super-skill for developing and reviewing Haskell projects with cabal nix-style builds. Orchestrates the Haskell Language Server, Haddock, Hoogle, formatters, and soundness review guidelines into one workflow instead of duplicating them. Use when: (1) writing/editing/refactoring Haskell (.hs/.lhs/.hsig/.cabal/package.yaml) code, (2) building or typechecking a cabal project, (3) fixing compiler or type errors, (4) renaming or looking up symbols, (5) adding or changing dependencies, (6) reviewing Haskell code for soundness, auditing `unsafe*` / `.Internal` / `.Unsafe` usage, checking type-safety invariants or roles, or distinguishing library soundness bugs from user contract violations. Treats cabal.project as the source of truth, prefers the LSP before full builds, and local docs over remote. Trigger: "/haskell" or any Haskell development or soundness review task.
---

# Haskell Development Super-Skill

The entry point for Haskell development and code review. It **coordinates** the companion
Haskell tools and skills (LSP, Haddock, Hoogle, formatters) rather than reimplementing
them, and enforces Haskell soundness guidelines when implementing or auditing code.

## Ground rules
- **cabal nix-style builds only.** `cabal.project` (+ `cabal.project.local`) is the source of
  truth. Do not use stack or invoke `ghc` directly.
- **Package by package.** In a multi-package project, work on and build one package at a time
  (`cabal build <pkg>`), getting it green before moving on — not `cabal build all`.
- **Format before compiling.** Format changed source files with `/haskell-format` (fourmolu /
  ormolu / stylish-haskell) and changed `.cabal` / `cabal.project` files with
  `/haskell-cabal-gild` before building. Both also run automatically via their on-save hooks.
- **`(<>)` over `(++)`** for all concatenation, including lists and strings.
- After editing any `package.yaml`, run `hpack` to regenerate the `.cabal` file.

## Workflow
1. **Edit** the code (format first).
2. **Typecheck with the LSP before any full build.** With `haskell-lsp-plugin` installed, use
   the Haskell Language Server via the LSP tools for diagnostics, hover/types,
   go-to-definition, find-references, and rename. This is far faster than `cabal build` and is
   the default for quick feedback and refactors — reach for it *before* a full-scale build.
3. **Look up APIs** when you need a signature, instance, or implementation. Prefer local
   information over remote to avoid loading Haskell's public infrastructure:
   - `/haddock <pkg> [module]` — local Haddock docs and source for project dependencies (preferred).
   - `/hoogle:search` — search by name or type signature.
   - `/hoogle:remote` — remote Hoogle, only when local search is insufficient.
4. **Build** with cabal once the LSP is clean: `cabal build <pkg>`. Fix errors, then move to the
   next package.
5. **Test**: `cabal test <pkg>` (or `cabal run <pkg>:<test-suite>`).

## Adding / changing dependencies
- Edit `package.yaml` / `*.cabal` (or `cabal.project` for `source-repository-package`s), run
  `hpack` if the project uses hpack, reformat the cabal/project files with `/haskell-cabal-gild`
  (or let its on-save hook do it), then run `cabal build all` once so the build plan and local
  docs refresh.
- After dependencies change, `/haddock` will not resolve new packages locally until
  `cabal build all` has run (and `documentation: True` is set).

## Soundness & safety
Read [`references/soundness.md`](./references/soundness.md) before performing any soundness
review, designing safe vs. `.Internal`/`.Unsafe` module boundaries, or writing/auditing
`unsafe*` primitives, `type role` annotations, or `IncoherentInstances`.

Core rules that apply to every Haskell edit and review:
- **Preserve safe-API soundness:** Combining only safe public modules under their
  documented contracts must never yield arbitrary coercion (`a -> b`), non-bottom `Void`,
  unintended non-termination, memory unsafety (SEGV), broken referential transparency, or
  violations of library-promised invariants (leak freedom, race freedom, etc.).
- **Justify every unsafe boundary:** Do not call `unsafe*` functions, import
  `.Unsafe`/`.Internal` modules or GHC internal definitions of `IO`/`ST`/`STM`/primops
  (`GHC.Exts`, `GHC.Base`, `GHC.IO`, `GHC.ST`, `GHC.Prim`, etc.), or enable
  `IncoherentInstances` unless genuinely necessary — and always attach an explicit
  `-- SAFETY: ...` rationale explaining why the usage is sound (and keep
  `IncoherentInstances` strictly out of non-library code).
- **Separate library bugs from user contract violations:** Do not blame a library for
  unsoundness triggered by caller violations (unintended infinite loops, self-referential
  `DerivingVia`, using/passing `undefined` or placeholder `error` stubs or omitting
  required class members, unjustified `unsafe*`, or unlawful instances). Classify findings
  into **Library Soundness Bug**, **User Contract Violation**, **Unjustified Unsafe
  Usage**, or **Ordinary Bug** per
  [`references/soundness.md`](./references/soundness.md).

## Companion tools
| Need | Use |
| --- | --- |
| Typecheck, types, definitions, references, rename | `haskell-lsp-plugin` (LSP tools) |
| Format `.hs`/`.lhs`/`.hsig` sources | `/haskell-format` |
| Format `.cabal` / `cabal.project` files | `/haskell-cabal-gild` |
| Docs / source of a dependency | `/haddock` |
| Find a function by name or type | `/hoogle:search`, then `/hoogle:remote` |
| Soundness review, unsafe audits, API safety contracts | [`references/soundness.md`](./references/soundness.md) |
