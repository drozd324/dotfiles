---
name: skill-gap-review
description: Load this at the start of every user prompt, alongside whatever other skills apply. It runs a short evaluation of whether the current request implies a skill that should be created or updated, and prints a one-line verdict in the chat log at the end of the turn. Also load when the user asks why a skill was or was not made, or wants an audit of which skills are missing.
---

# Skill Gap Review

A cheap, per-prompt evaluation of one question:

> Does this request reveal a procedure worth a skill — one that does not exist,
> or one that exists and is now out of date?

The verdict is **always** printed in the chat log, even when it is "no change".
Keep it to a single line.

## Loading

- **OpenCode:** the shared `AGENTS.md` tells the agent to load this skill at the
  start of every user prompt.
- **Vibe:** the `skill-gap-review` `pre_agent` hook in `~/.vibe/hooks.toml`
  injects the same instruction on every real prompt.

## Procedure

1. Read the user's prompt and what the turn is about to do.
2. Ask the two questions:
   - **Repeatable?** Is this a procedure the user is likely to ask for again,
     with stable steps, commands, or conventions? A one-off answer is not a skill.
   - **Covered?** Does an existing skill already cover it? Check the skill
     catalog in the system prompt; read `SKILL.md` of a plausible match before
     proposing an edit to it.
3. Decide one of four verdicts:

   | Verdict | When |
   |---|---|
   | `NONE` | No repeatable procedure in this request. Most turns land here. |
   | `COVERED` | An existing skill already handles it and did its job. |
   | `UPDATE <skill>` | An existing skill was loaded but was incomplete, wrong, or missing a gotcha this turn exposed. |
   | `NEW <slug>` | A repeatable procedure with no skill covering it. |

4. Act according to the verdict:
   - `NONE` / `COVERED`: print the line, write nothing.
   - `UPDATE`: print the line with a clause naming the specific gap, and offer
     to make the edit. **Do not edit without being asked** — unless the user has
     said in this session that skill upkeep may be applied directly.
   - `NEW`: print the line with a one-clause rationale, and offer to author it.
     Do not write `SKILL.md` unprompted.

## Output format

One line, at the very end of the reply, after the actual answer:

```
[skills] NONE · no repeatable procedure
[skills] COVERED · literature
[skills] UPDATE literature · save-path convention unclear for multi-topic papers
[skills] NEW pdf-ocr · repeated scanned-PDF extraction with tesseract
```

Rules:
- Exactly one line, always, last line of the reply.
- Lowercase verdict keyword. No emoji, no bullets, no blank line before it.
- Never let this line become the answer — the real answer comes first and stands
  on its own.
- If the turn is a trivial acknowledgment or a question with no procedure in it,
  the line is `[skills] NONE · …`.

## Creating a new skill

Follow the host CLI's skill-authoring rules (`customize-opencode` in OpenCode):
slug `^[a-z0-9]+(-[a-z0-9]+)*$`, a `description` that says *when* to load it,
scope `~/dotfiles/agents/.agents/skills/<slug>/` for a skill shared by all CLIs,
and ask before creating a project-specific exception. Do not invent frontmatter
keys, and never reuse a built-in name.

Keep the body durable: steps and gotchas, not a narrative of today's task.
A skill that reads like a task report will be stale within a week.

## Updating an existing skill

Preserve what already works. Make the minimal diff that fixes the gap you found,
use `edit` rather than rewriting the file, and state in the chat what changed and
why. If the gap was a wrong instruction rather than a missing one, say so — a
silently corrected skill teaches nobody.

## Anti-patterns

- Proposing a skill for something already in `AGENTS.md`; that is where stable
  preferences belong.
- Proposing a skill wrapping a single command with no decisions in it.
- `UPDATE` on a skill that was never loaded this turn — that is a guess, not an
  observation.
- Letting the verdict line grow into a paragraph. One line, or it stops being
  read.
