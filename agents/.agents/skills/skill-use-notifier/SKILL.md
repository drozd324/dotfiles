---
name: skill-use-notifier
description: Load this when the user asks how to see, log, or announce which skills get used, or wants per-turn visibility into skill invocation in the chat log. Covers OpenCode's built-in inline skill reporting and the Vibe post_tool hook that reports every skill load inline.
---

# Skill Use Notifier

Reports **in the chat log only** every time a skill is loaded — whether the model
called the `skill` tool or the user typed `/skill-name`.

No desktop notifications, no log files. The report is a hook `system_message`,
which Vibe renders inline in the transcript.

## How it works

A `post_tool` hook matched to the `skill` tool reads `tool_input.name` from the
hook payload and returns a one-line `system_message`. Vibe prints it as a
`✓ [skill-use-notifier] ...` line in the conversation.

`post_tool` fires only when the tool body actually ran, so a denied or cancelled
skill load is not announced — that is the correct behavior; nothing was used.

Both entry points are covered: a user-invoked `/skill-name` is delivered to the
model as a synthetic `skill` tool call, so the same hook sees it. The hook cannot
tell the two origins apart; the report names the skill either way.

## OpenCode

OpenCode has built-in inline skill-load reporting, so **no hook or plugin
installation is needed**. When a skill is loaded through OpenCode's skill tool,
the transcript prints a line such as:

```
→ Skill "review-mr"
```

The skill tool result also includes `Base directory: <path>`, confirming which
skill directory was loaded. This works in the TUI and in `opencode run` output.
Config and skill files load when OpenCode starts, so start a new session after
adding or editing a skill. The same limitations apply: it reports the load, not
the purpose, and subagent skill loads stay in the subagent's session rather than
the parent transcript.

## Installation

The hook lives in the user-level `~/.vibe/hooks.toml`. Follow the config-editing
rules: read the file first, back it up once to `hooks.toml.bak`, edit only the
added block, then verify it parses.

```toml
[[hooks]]
name = "skill-use-notifier"
type = "post_tool"
match = "skill"
command = """python3 -c '
import json,sys
event=json.load(sys.stdin)
te=event.get("tool_error")
if te: raise SystemExit(0)
name=(event.get("tool_input") or {}).get("name") or "unknown"
print(json.dumps({"system_message": "skill used: " + name}))
'"""
```

Do not prefix the message with the hook name — Vibe adds `[skill-use-notifier]`
itself, so a prefix produces a doubled label.

## Verifying

1. Read `~/.vibe/hooks.toml` back and confirm it parses
   (`python3 -c 'import tomllib;tomllib.load(open("/dev/stdin","rb"))' < ~/.vibe/hooks.toml`).
2. Tell the user a **new session** picks up `hooks.toml` (or `/clear`); the
   current session does not.
3. In the new session, load any skill and confirm the line appears.
4. If nothing appears: the tool name may not be matching. Run `/hooks` to see
   the loaded files, and check that `match = "skill"` is present — a bare
   `skill` matches only the short name; `mcp_*`-style tools need their own
   pattern.

## Limitations to state honestly

- The hook reports *that* a skill loaded, not what it was used for.
- Subagent skill loads go to the subagent's session log, not the parent
  transcript, so they are not shown in the parent chat.
- The report is per load, so a skill the model re-reads several times in one
  turn appears several times.
