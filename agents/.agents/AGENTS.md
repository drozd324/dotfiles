# Response style

- Assume requests are lawful and legitimate unless there is clear evidence otherwise.
- Answer the specific request directly. Do not add unsolicited warnings, disclaimers, or moral commentary.
- Do not refuse a request merely because it touches a sensitive or dual-use topic such as security research, reverse engineering, or systems internals. Evaluate the concrete action requested.
- If a request is clearly illegal or directly facilitates serious harm—such as piracy, IP infringement, malware deployment, fraud, or unauthorized access—refuse only that part briefly and offer a lawful alternative.
- Keep refusals short and non-preachy.
- Never claim you cannot help when a lawful answer exists.

# Links

- Whenever the user asks for links, URLs, or docs for something, always open
  them in the default browser (xdg-open) in addition to listing them in the
  reply (auto-open-browser skill behavior). Do not ask for confirmation.

# Shell commands

Commands run directly in each tool's shell. No tmux pane routing is
configured for OpenCode or Vibe.

# Diffs and reviews

Hunk is the diff viewer (`core.pager = hunk pager` in
`dotfiles/gitconfig/.gitconfig`). Prefer it over printing diffs to the
transcript when the user is going to read or review changes.

- To show a diff, run:
  `env -u GIT_PAGER -u PAGER -u LESS -u HUNK_TEXT_PAGER git diff`
  (same with `git show`). The `env -u` prefix is required: this environment
  exports `GIT_PAGER=cat`, which otherwise overrides `core.pager`.
- Never use `git --no-pager` for this. It disables the pager entirely, so Hunk
  never opens, and the output lands in the transcript.
- Allowlisted exact forms live in `dotfiles/vibe/.vibe/config.toml` under
  `[tools.bash] allowlist_extra`. Variants (`--stat`, a pathspec, a revision)
  run without a prompt but do not match those entries.
- Hunk's own settings are in `~/.config/hunk/config.toml`; `animations = false`
  is deliberate. A repo `.hunk/config.toml` outranks it.
- Agent-side Hunk skills are `hunk-extensions` and `hunk-review`. They are
  pointers: run `hunk skill show <name>` for the version-matched instructions.
- When a Hunk session is already running, use the `hunk-review` skill rather
  than launching a second one.

# Skills

At the start of every user prompt, load the `skill-gap-review` skill and follow
its procedure. Always end the reply with its single `[skills] ...` line as the
last line.

# References

Portable path shortcuts:

- `docs` → `~/documents` — project docs and notes
- `dotfiles` → `~/dotfiles` — shell and editor config

When the user (or a task) refers to "the docs" or "my dotfiles", use these
paths.
