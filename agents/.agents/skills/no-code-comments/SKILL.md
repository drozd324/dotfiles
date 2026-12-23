---
name: no-code-comments
description: Use whenever writing, editing, or reviewing any code or configuration file. Do not add any comments — no inline comments, no block comments, no narrating docstrings. The code must speak for itself.
---

# No code comments

Do not add comments to any code or configuration file you write or edit.

## What counts as a comment

- Inline comments (`//`, `#`, `--`, `;`, `/* ... */`)
- Block comments above functions, classes, or sections
- Docstrings that narrate what the code does (as opposed to functional docstrings required by a linter or API contract)
- Comments in configuration files (`.toml`, `.conf`, `.jsonc`, `.zshrc`, `.gitconfig`, etc.)
- Commented-out code

## What is NOT a comment

- Shebang lines (`#!/usr/bin/env python3`, `#!/bin/sh`)
- Linter/tool directives that are functional (e.g. `---@diagnostic disable-next-line`, `// nolint`, `# noqa`, `/*@ ... @*/` PETSc docstrings required by `petsclinter`)
- String literals that happen to contain `#` or `//`

## When editing existing files

- Do not add new comments.
- Do not strip pre-existing comments unless the user explicitly asks.
- If you must place a directive that looks like a comment but is functional (linter pragma, LSP annotation), keep it — it is code, not commentary.

## Rationale

Comments rot. They say what the code used to do, not what it does now. Clear naming, small functions, and good types make comments unnecessary. If the code needs a comment to be understood, rewrite the code.
