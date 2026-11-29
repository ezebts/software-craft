---
name: sc-index-practices
description: Best practices for writing Tree-sitter definition queries, indexing a repository with Software Craft, and deciding when to regenerate the index. Use when adding or changing queries, after structural code changes, or when the index may be stale.
---

# Index practices

Technology-agnostic rules for our harness index (`ast/` + `layout/`). For where files live and how to run indexing commands, use the **sc-project-index** skill.

## Query design

Write queries that list **definitions**, not usages.

- **Include:** functions, methods, classes, types, interfaces, enums, modules/namespaces, and module-level constants that act as public surface.
- **Exclude:** calls, references, imports, parameters, locals inside function bodies, and property access.

**Captures:** always `@name` on the defining identifier and `@def` on the declaration node. Match what `src/shared/queries/*.scm` already do so `ast/` stays uniform.

**Patterns:**

- Anchor on the declaration node type with a `name:` field (or the grammar’s equivalent). Do not match bare identifiers.
- Derive node type names from the grammar (`node-types.json`, or parse a sample). Types that do not exist in that grammar break the whole query.
- Prefer a few precise patterns over one broad pattern. If one source file floods `ast/` with captures that are not declarations, tighten the query.
- For variables, index **top-level** (or export-level) bindings only. Do not capture `const x` inside a function.

When adding a language, load **sc-index-practices** before editing `.scm` files; use **sc-project-index** for the file paths and installer steps.

## Indexing correctly

- In git repos, `sc-index-code` walks **`git ls-files`**; outside git it walks the tree (excluding `harness-index/`). Untracked files are skipped until added to git.
- Each `sc-index-code` run **`rm -rf`s `ast/`** and rebuilds it. Stale paths from deleted files disappear after a full code index.
- Tree-sitter errors are printed to stderr; indexing continues. An `ast/` file that is only `# path/to/file` means no match or a failed query—verify with `tree-sitter query` (see **sc-project-index**).
- Before calling a language “supported”, spot-check one real file: every capture should be a declaration you would expect in an outline.
- On conflict, trust the source file on disk and regenerate the index; do not “fix” the map by hand in `ast/`.

`sc-index-layout` is separate: it drives Repomix with compression.

## When to regenerate

**Staleness:** treat the index as stale when any of these hold:

- `harness-index/` (or `.harness-index/`) is missing.
- `layout/` (especially `layout/tree.md`) or key `ast/` files are older than the last commit timestamp you care about (`git log -1 --format=%ct`), or than large edits you know happened since indexing.
- `git status` shows added, deleted, renamed, or moved paths that matter to the task.

**Run `sc-index-code` then `sc-index-layout`** (host) or **`/sc-project-index-code` then `/sc-project-index-layout`** (Pi) when:

- The index is missing or stale and you need both definition map and layout.
- At session start when orientation matters.
- After adding, removing, renaming, or moving files or modules.
- After pull, merge, rebase, or branch switch when the map must match the tree.
- Before giving another agent a plan that assumes an up-to-date map.

**Run `sc-index-code` alone** after changing queries or `src/shared/languages.sh` in the Software Craft checkout, or when definitions changed but layout compression is still current.

**Run `sc-index-layout` alone** when folder structure or signatures changed and `ast/` is already up to date.

**Skip reindex** for edits that only change implementation bodies, comments, or formatting inside existing declarations.

After changing **sc-project-index**, **sc-index-practices**, or their references, run `software-craft init <backend>` in the **current project only** so the deployed skill copy matches.