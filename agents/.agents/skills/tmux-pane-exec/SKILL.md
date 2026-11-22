---
name: tmux-pane-exec
description: Use when opencode is running inside tmux and shell commands should be executed in a visible tmux pane next to the opencode pane, or when the user asks for commands to run in a tmux pane/split. Documents the pane-exec wrapper used automatically by the tmux-pane-exec plugin.
---

# tmux-pane-exec

Commands are routed automatically: when opencode's server has `TMUX` and
`TMUX_PANE` in its environment, the `tmux-pane-exec` plugin rewrites every
`bash` tool call to run through `pane-exec.sh`. Outside tmux it runs the
command normally, so there is nothing to remember.

## One pane, serial by default

Use exactly one dedicated tmux pane per opencode pane/window. Run bash
commands one at a time and let the wrapper reuse that pane. Do not split
extra panes for ordinary work, do not issue parallel `bash` calls for small
independent commands, and do not call the wrapper manually.

- The pane is split to the right of the opencode pane once, then reused for
  every later command from that opencode pane.
- Concurrent calls are serialized with `flock`; a later command waits for
  the pane to become idle instead of opening another pane.
- If the dedicated pane is merely busy, the wrapper waits for it rather than
  splitting a new pane. A replacement is only created when the dedicated pane
  is closed or disappears. Use `--new-pane` to explicitly run in an extra pane
  for parallel work.
- A command launched from inside the pane that invokes `pane-exec.sh` runs
  directly in that same pane, so nested calls never split again.

## Command style

Write commands the way you would type them at a prompt: short, single-purpose,
one action per call. Avoid gluing several steps together with `;`, `&&`, or
`||`, and avoid giant one-liners such as long `for` loops or a single chain of
downloads and checks. When a task has several steps, issue several sequential
`bash` calls and read each result before starting the next. This keeps the pane
transcript readable and stops one slow or hung step from blocking the shared
pane (which is the main way an unexpected extra pane could otherwise appear).

## When parallel panes are acceptable

Only use `--new-pane` for genuinely independent, resource-heavy tasks that
benefit from running at the same time (for example two long builds, or a
large download next to a CPU-bound job). Everything else stays serial in the
one pane. If a detached command is keeping the pane busy, either wait for it
or use `--new-pane` for the follow-up work.

## Manual use

The wrapper lives next to this file:

```bash
~/.config/opencode/skills/tmux-pane-exec/pane-exec.sh 'COMMAND'
~/.config/opencode/skills/tmux-pane-exec/pane-exec.sh --detach 'COMMAND'
~/.config/opencode/skills/tmux-pane-exec/pane-exec.sh --new-pane 'COMMAND'
~/.config/opencode/skills/tmux-pane-exec/pane-exec.sh --direct 'COMMAND'
~/.config/opencode/skills/tmux-pane-exec/pane-exec.sh --timeout 30 'COMMAND'
```

Normally do **not** call it manually: the plugin already wraps `bash` tool
commands. Call it directly only for testing the wrapper or when the plugin is
not loaded. Use `--direct` for tmux control commands that must not wait on the
pane (for example closing or resizing panes).

## What the pane shows

The shell's real prompt (as drawn by the user's rc), followed by the command.
The intermediate invocation (`bash /tmp/opencode-pane-exec.*/run.sh`) is
erased before the command runs, so the pane reads like a normal shell
transcript:

```text
patryk@copernicus asusctl fan-curve --get-enabled
CPU: enabled: true, ...
```

How it works, using tmux's own state rather than guessing:

- Before typing, the wrapper saves `#{cursor_x}` (where the prompt ends) and
  `#{cursor_y}`; after typing it polls `#{cursor_y}` until stable, and the
  difference plus one is the number of physical rows the invocation occupies.
  This handles wrapped lines, long or multi-line prompts, and readline's
  `horizontal-scroll-mode`.
- It runs `copy-mode -q` first so `send-keys` always reaches the shell, not a
  copy-mode buffer.
- `inner.sh` receives that row count as `PANE_EXEC_CLEAR_ROWS` and the prompt
  column as `PANE_EXEC_PROMPT_COL`. It moves up that many rows, jumps back to
  the saved prompt column with `ESC[<n>G`, erases to the end of the screen with
  `ESC[J`, and prints the command. The prompt itself is left untouched; the
  command goes to `/dev/tty` outside the `tee` capture, so the agent does not
  see it twice.

## Notes

- Output is streamed live in the pane and also captured back to the agent.
- The working directory and `PATH` of the opencode process are preserved.
- The pane is a normal interactive shell. Typing there while opencode is using
  it can interfere; the wrapper sends `C-u` before typing its line.
- Commands still inherit the pane's TTY on stdin, so interactive programs can
  be used, but the agent waits for them unless `--detach` is used.
- The wrapper falls back to direct execution when `TMUX` is unset, tmux is
  missing, or a split cannot be created.
- tmux formats used: `#{pane_id}`, `#{window_id}`, `#{pane_current_command}`,
  `#{cursor_y}`, and `#{pane_tty}` for diagnostics. Pane reuse is tracked per
  `TMUX`/`TMUX_PANE`/window and serialized with `flock`.
- opencode permission rules see the wrapper command, not the inner command.
  This does not matter with the current `"permission": "allow"` config; if
  per-command deny rules are added later, account for the wrapper.
