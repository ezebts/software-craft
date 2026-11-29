---
name: sc-project-index
description: Read and refresh the Software Craft harness index (AST definitions and compressed layout). Use when orienting in a repo, locating symbols, or before asking the user where code lives.
---

# Project index

The harness index summarizes a repository without dumping full implementations. When to regenerate and how to design queries: use the **sc-index-practices** skill.

## Where the index lives

Resolve the index directory in this order:

1. `$(git rev-parse --absolute-git-dir)/harness-index/` when git is available and that path exists or will be created by indexing.
2. Otherwise `<tool>/software-craft/harness-index/` when a backend state dir exists (e.g. `.pi/software-craft/harness-index/`).
3. Otherwise `.harness-index/` at the repository root (non-git trees with no tool dir).

Artifacts:

| Path | Role |
| --- | --- |
| `ast/<repo-relative-path>` | Tree-sitter query captures for definitions in that file (paths and structure, not bodies). |
| `layout/tree.md` | Directory tree for the whole repo (no file bodies). |
| `layout/<zone>.md` | Compressed layout for one top-level zone (`src`, `tests`, `root`, etc.). |
| `layout/<zone>.N.md` | Same zone split when it exceeds the layout size limit (read only the parts you need). |

Read `layout/tree.md` first to pick a zone. Open only `layout/<zone>.md` (or numbered parts) for folders tied to your task—not every zone file. Drill into `ast/` when you need definition-level detail for one file.

## How to run indexing

Run from the repository root. Use host commands (`sc-index-code`, `sc-index-layout`) or harness slash commands after `software-craft init` (for Pi: `/sc-project-index-code`, `/sc-project-index-layout`).

| Command | Effect |
| --- | --- |
| `sc-index-code` / `/sc-project-index-code` | Rebuild `ast/` via Tree-sitter queries. |
| `sc-index-layout` / `/sc-project-index-layout` | Rebuild `layout/` (tree + one compressed file per top-level zone). |

When both `ast/` and `layout/` need a refresh, run **code first, then layout**. See **sc-index-practices** for when each is enough on its own.

## AST mental model

Tree-sitter builds a concrete syntax tree (CST): nodes have types, byte ranges, and parent/child links. The index stores query matches (functions, types, classes, modules), not the full parse tree and not implementation text. Use live file reads for behavior; use the index to choose where to read.

## Missing language support

If files you need are missing from `ast/` because their extension is unknown, add support instead of asking the user to skip indexing. Do not invent a one-off parse outside this pipeline.

### Where to edit

Edit the **Software Craft checkout** (the repo that owns `sc-index-code` via symlink under `~/.local/bin`), not the project being indexed.

- `sc-index-code` reads `src/shared/languages.sh` and `src/shared/queries/*.scm` next to that checkout. Those take effect on the next `sc-index-code` run without copying into the target project.
- This skill file is a **copy** deployed by `software-craft init <backend>` (for Pi: into `.pi/skills/`). After changing `SKILL.md` or `references/`, re-run `software-craft init <backend>` only in the project where you are working now, or this session keeps the old skill text. Do not update other repos.

### Steps

1. Prefer an existing `tree-sitter-<lang>` grammar. Clone it into `~/.local/share/software-craft/parsers/tree-sitter-<lang>` (same place installers use via `sc_grammar_repos`). Ensure that directory is listed in Tree-sitter `parser-directories`.
2. Discover node types by parsing a small sample file of that language, or by reading `node-types.json` in the grammar.
3. Add `src/shared/queries/<stem>.scm` in the Software Craft checkout, following **sc-index-practices** for what to capture. Keep `@name` / `@def` and the style of `src/shared/queries/python.scm`:

```scheme
(function_definition name: (identifier) @name) @def
(class_definition name: (identifier) @name) @def
```

4. Prove the query before a full index (paths relative to the Software Craft checkout where needed):

```bash
tree-sitter query --scope <scope> -p ~/.local/share/software-craft/parsers/tree-sitter-<lang> -q src/shared/queries/<stem>.scm path/to/sample.ext
```

5. Add a row to the `LANGUAGES` table in `src/shared/languages.sh` (`extension`, `query`, `grammar`, `scope`). For TypeScript grammars, `grammar` includes the subfolder (e.g. `tree-sitter-typescript/typescript`). The installer clones unique top-level grammar folders from that table.
6. Run `sc-index-code` from the project being indexed. Confirm `ast/` has entries for those files. If a file is still missing, the table, the `.scm`, or the grammar/config is wrong.
7. If you changed this skill or its references, run `software-craft init <backend>` again in the current project only so the deployed copy here matches.

Write a grammar from scratch only when no maintained `tree-sitter-<lang>` exists. Then follow:

- CLI: https://github.com/tree-sitter/tree-sitter/blob/master/crates/cli/README.md
- Creating parsers: https://tree-sitter.github.io/tree-sitter/creating-parsers/

## References

See `references/ast-primer.md` for query output shape and the current language set.