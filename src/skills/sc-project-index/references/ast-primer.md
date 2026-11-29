# AST index primer

Each file under `ast/` starts with a `# path/to/file` header, then Tree-sitter query output: capture names, node types, and source ranges. Ranges point into the real file on disk.

Built-in extensions today: bash/sh, JavaScript (js/mjs/cjs/jsx), TypeScript (ts/tsx), Python, Go, Rust. Others are skipped until mapped in the Software Craft checkout (`src/shared/languages.sh` + `src/shared/queries/`) with a grammar under the parsers directory.

If `ast/` is empty or stale, run `sc-index-code` on the host after install has provided `tree-sitter` and grammars; run `sc-index-layout` when `layout/` must refresh too.

To add a language, follow **Missing language support** in `SKILL.md`: edit the Software Craft checkout (`LANGUAGES` table + `.scm`), prove with `tree-sitter query`, re-run `sc-index-code`, and if you changed the skill itself re-run `software-craft init <backend>` only in the current project so the deployed copy here updates.

Grammar authoring (only when no existing grammar exists):

- https://github.com/tree-sitter/tree-sitter/blob/master/crates/cli/README.md
- https://tree-sitter.github.io/tree-sitter/creating-parsers/