#!/usr/bin/env python3
"""pre_tool hook logic for the tmux-pane-exec Vibe plugin.

Reads a Vibe pre_tool payload on argv[1], and when running inside tmux,
rewrites the bash/process_start command through the original pane-exec.sh
(reused in place from the OpenCode skills folder). Prints a Vibe structured
response on stdout; on stdout prints nothing on failure so the caller can
fall open.
"""
import json
import os
import re
import shlex
import sys
from pathlib import Path


def passthrough() -> None:
    print("{}")
    sys.exit(0)


def main() -> None:
    env = os.environ
    if not env.get("TMUX") or not env.get("TMUX_PANE"):
        passthrough()

    wrapper = str(Path.home() / ".config/opencode/skills/tmux-pane-exec/pane-exec.sh")
    wp = Path(wrapper)
    if not (wp.is_file() and os.access(wrapper, os.X_OK)):
        passthrough()

    try:
        payload = json.loads(sys.argv[1])
    except Exception:
        passthrough()

    ti = payload.get("tool_input")
    if not isinstance(ti, dict):
        passthrough()
    cmd = ti.get("command")
    if not isinstance(cmd, str) or not cmd.strip():
        passthrough()

    trimmed = cmd.lstrip()
    m = re.match(r"^(?:'([^']*)'|\"([^\"]*)\"|(\S+))", trimmed)
    token = ""
    if m:
        token = m.group(1) or m.group(2) or m.group(3) or ""
    aliases = [
        wrapper,
        "~/.config/opencode/skills/tmux-pane-exec/pane-exec.sh",
        "$HOME/.config/opencode/skills/tmux-pane-exec/pane-exec.sh",
    ]
    try:
        aliases.append(str(wp.resolve()))
    except OSError:
        pass
    if any(trimmed.startswith(a) for a in aliases) or re.search(
        r"(^|/)pane-exec\.sh$", token
    ):
        # Already routed through the wrapper; leave untouched.
        passthrough()

    # Map the bash tool's timeout onto pane-exec's own --timeout,
    # leaving 1s of headroom like the original plugin did.
    prefix = shlex.quote(wrapper)
    ts = ti.get("timeout_seconds")
    if isinstance(ts, (int, float)) and ts > 1000:
        prefix += " --timeout %d" % max(1, int(ts // 1000 - 1))
    elif isinstance(ts, int) and ts > 1:
        prefix += " --timeout %d" % (ts - 1)

    new = dict(ti)
    new["command"] = "%s -- %s" % (prefix, shlex.quote(cmd))
    print(
        json.dumps(
            {
                "decision": "allow",
                "hook_specific_output": {"tool_input": new},
            }
        )
    )


if __name__ == "__main__":
    try:
        main()
    except Exception:
        passthrough()
