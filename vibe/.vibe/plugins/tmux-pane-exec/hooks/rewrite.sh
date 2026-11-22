#!/usr/bin/env bash
# pre_tool hook: rewrite bash commands through pane-exec.sh when inside tmux.
# Falls open (empty output = no rewrite) on any problem.
# Vibe sends the payload on stdin; we also accept it as argv[1] for testing.
set -u
payload="${1:-}"
if [ -z "$payload" ]; then
  payload=$(cat 2>/dev/null)
fi

python3 "$(dirname "$0")/rewrite.py" "$payload"
