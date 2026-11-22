#!/usr/bin/env bash
# Run a command in a tmux pane next to the calling pane.
# Falls back to running the command directly when not inside tmux.
set -u

self=$(readlink -f -- "$0" 2>/dev/null || printf '%s' "$0")
orig_args=("$@")

usage() {
  cat >&2 <<'EOF'
usage: pane-exec.sh [--detach] [--direct] [--new-pane] [--timeout SECONDS] [--] COMMAND

Run COMMAND in a tmux pane split to the right of $TMUX_PANE. The same pane is
reused for later calls from the same opencode pane and commands run serially.
Output is shown live in the pane and also captured back to stdout.

  --detach           return immediately; leave COMMAND running in the pane
  --direct           run COMMAND directly, without using a tmux pane
  --new-pane         run in an extra split pane (only for explicit parallel work)
  --timeout SECONDS  stop waiting after SECONDS (the command keeps running)
  -h, --help         show this help
EOF
}

detach=0
direct=0
new_pane=0
timeout=""
while [ $# -gt 0 ]; do
  case "$1" in
    --detach) detach=1; shift ;;
    --direct) direct=1; shift ;;
    --new-pane) new_pane=1; shift ;;
    --timeout)
      [ $# -ge 2 ] || { usage; exit 2; }
      timeout=$2
      shift 2
      ;;
    -h|--help) usage; exit 0 ;;
    --) shift; break ;;
    -*) usage; exit 2 ;;
    *) break ;;
  esac
done

if [ -n "$timeout" ]; then
  case "$timeout" in
    ''|*[!0-9]*) usage; exit 2 ;;
  esac
  [ "$timeout" = 0 ] && timeout=""
fi

[ $# -gt 0 ] || { usage; exit 2; }
cmd=$*

run_direct() {
  exec "${SHELL:-bash}" -c "$cmd"
}

if [ "$direct" = 1 ]; then
  run_direct
fi

# A command launched by pane-exec may itself invoke pane-exec. Run it directly
# in the same pane instead of recursively splitting more panes.
if [ "${PANE_EXEC_ACTIVE:-0}" = 1 ]; then
  run_direct
fi

if [ -z "${TMUX:-}" ] || [ -z "${TMUX_PANE:-}" ] || ! command -v tmux >/dev/null 2>&1; then
  run_direct
fi

if [ "$(tmux display-message -p -t "$TMUX_PANE" '#{pane_id}' 2>/dev/null || true)" != "$TMUX_PANE" ]; then
  run_direct
fi

state_root="${XDG_RUNTIME_DIR:-/tmp}/opencode-pane-exec"
if ! mkdir -p -m 700 "$state_root" 2>/dev/null; then
  state_root="/tmp/opencode-pane-exec-$(id -u)"
  mkdir -p -m 700 "$state_root" 2>/dev/null || run_direct
fi

win=$(tmux display-message -p -t "$TMUX_PANE" '#{window_id}' 2>/dev/null || true)
[ -n "$win" ] || run_direct
if command -v md5sum >/dev/null 2>&1; then
  key=$(printf '%s' "${TMUX}|${TMUX_PANE}|${win}" | md5sum | cut -d' ' -f1)
else
  key=$(printf '%s' "${TMUX}|${TMUX_PANE}|${win}" | tr -c 'A-Za-z0-9' '_')
fi
state="$state_root/$key.pane"

if [ "${PANE_EXEC_LOCKED:-0}" != 1 ] && command -v flock >/dev/null 2>&1; then
  export PANE_EXEC_LOCKED=1
  exec flock "$state_root/$key.lock" "$self" "${orig_args[@]}"
fi

is_shell() {
  case "${1:-}" in
    bash|zsh|sh|dash|ksh|mksh|fish|tcsh|csh|nu|elvish|xonsh) return 0 ;;
    *) return 1 ;;
  esac
}

busy_for() {
  printf '%s/%s.%s.busy' "$state_root" "$key" "$(printf '%s' "$1" | tr -cd 'A-Za-z0-9')"
}

primary=""
if [ -f "$state" ]; then
  candidate=$(cat "$state" 2>/dev/null || true)
  if [ -n "$candidate" ]; then
    cwin=$(tmux display-message -p -t "$candidate" '#{window_id}' 2>/dev/null || true)
    [ "$cwin" = "$win" ] && primary=$candidate
  fi
fi

pane_busy() {
  busy=$(busy_for "$1")
  if [ -f "$busy" ]; then
    pid=$(cat "$busy" 2>/dev/null || true)
    if [ -n "$pid" ]; then
      kill -0 "$pid" 2>/dev/null || rm -f "$busy"
    elif [ -n "$(find "$busy" -mmin +1 -print -quit 2>/dev/null)" ]; then
      rm -f "$busy"
    fi
  fi
  [ -f "$busy" ]
}

# Returns 0 when the pane is idle, 2 when the pane has disappeared. A pane that
# is merely busy is waited for indefinitely; we never open a second pane just
# because the dedicated one is still working.
wait_for_idle() {
  waited=0
  while :; do
    current=$(tmux display-message -p -t "$1" '#{pane_id}' 2>/dev/null || true)
    [ "$current" = "$1" ] || return 2
    ccmd=$(tmux display-message -p -t "$1" '#{pane_current_command}' 2>/dev/null || true)
    if is_shell "$ccmd" && ! pane_busy "$1"; then
      return 0
    fi
    if [ "$waited" -eq 0 ]; then
      echo "pane-exec: waiting for tmux pane $1 to become idle" >&2
    fi
    sleep 0.2
    waited=$((waited + 1))
  done
}

split_pane() {
  tmux split-window -h -d -t "$1" -P -F '#{pane_id}' 2>/dev/null || true
}

pane=""
update_state=0

if [ "$new_pane" = 1 ]; then
  split_target=$TMUX_PANE
  [ -n "$primary" ] && split_target=$primary
  pane=$(split_pane "$split_target")
  [ -n "$pane" ] || pane=$(split_pane "$TMUX_PANE")
  [ -n "$pane" ] || run_direct
  [ -z "$primary" ] && update_state=1
elif [ -n "$primary" ]; then
  pane=$primary
  wait_for_idle "$pane"
  wr=$?
  if [ "$wr" = 2 ]; then
    echo "pane-exec: pane $primary disappeared; creating a replacement pane" >&2
    pane=$(split_pane "$primary")
    [ -n "$pane" ] || pane=$(split_pane "$TMUX_PANE")
    [ -n "$pane" ] || run_direct
    update_state=1
  fi
else
  pane=$(split_pane "$TMUX_PANE")
  [ -n "$pane" ] || run_direct
  update_state=1
fi

if [ "$update_state" = 1 ]; then
  printf '%s\n' "$pane" > "$state"
fi

i=0
while [ "$i" -lt 20 ]; do
  ccmd=$(tmux display-message -p -t "$pane" '#{pane_current_command}' 2>/dev/null || true)
  is_shell "$ccmd" && break
  sleep 0.05
  i=$((i + 1))
done

busy=$(busy_for "$pane")

tmp=$(mktemp -d /tmp/opencode-pane-exec.XXXXXX 2>/dev/null) || run_direct
printf '%s' "$PWD" > "$tmp/cwd"
printf '%s' "$cmd" > "$tmp/cmd"
printf '%s' "$busy" > "$tmp/busyfile"
{
  printf 'export PATH=%q\n' "${PATH-}"
  printf 'export SHELL=%q\n' "${SHELL-}"
  printf 'export PANE_EXEC_ACTIVE=1\n'
  cat <<'ENV'
show_command() {
  rows=${PANE_EXEC_CLEAR_ROWS:-1}
  col=${PANE_EXEC_PROMPT_COL:-0}
  i=0
  while [ "$i" -lt "$rows" ]; do
    printf '\033[1A' > /dev/tty 2>/dev/null || true
    i=$((i + 1))
  done
  printf '\033[%dG\033[J' "$((col + 1))" > /dev/tty 2>/dev/null || true
  printf '%s\n' "$1" > /dev/tty 2>/dev/null || true
}
ENV
} > "$tmp/env"

# Type the wrapper invocation into the pane's shell and measure how many
# physical rows it occupies with tmux's own cursor position (wrapped lines,
# long prompts and horizontal-scroll mode are all accounted for). inner.sh uses
# that count to erase the invocation and show only the real command.
send_line() {
  local line x0 y0 y1 y stable i rows
  line=$1
  tmux copy-mode -q -t "$pane" 2>/dev/null || true
  tmux send-keys -t "$pane" C-u
  sleep 0.02
  x0=$(tmux display-message -p -t "$pane" '#{cursor_x}' 2>/dev/null || printf '0')
  y0=$(tmux display-message -p -t "$pane" '#{cursor_y}' 2>/dev/null || printf '0')
  tmux send-keys -t "$pane" -l -- "$line" 2>/dev/null || return 1
  y1=$y0
  stable=0
  i=0
  while [ "$i" -lt 40 ]; do
    sleep 0.02
    y=$(tmux display-message -p -t "$pane" '#{cursor_y}' 2>/dev/null || printf '%s' "$y1")
    if [ "$y" = "$y1" ]; then
      stable=$((stable + 1))
      [ "$stable" -ge 4 ] && break
    else
      y1=$y
      stable=0
    fi
    i=$((i + 1))
  done
  rows=$((y1 - y0 + 1))
  [ "$rows" -lt 1 ] && rows=1
  printf 'export PANE_EXEC_PROMPT_COL=%q\n' "$x0" >> "$tmp/env"
  printf 'export PANE_EXEC_CLEAR_ROWS=%q\n' "$rows" >> "$tmp/env"
  tmux send-keys -t "$pane" Enter
  return 0
}

if [ "$detach" = 1 ]; then
  cat > "$tmp/inner.sh" <<'INNER'
#!/usr/bin/env bash
set -u
d=$(cd -- "$(dirname -- "$0")" && pwd)
busy=$(cat "$d/busyfile" 2>/dev/null || true)
cleanup() {
  [ -n "${busy:-}" ] && rm -f "$busy"
  rm -rf "$d"
}
trap cleanup EXIT
[ -n "$busy" ] && printf '%s\n' "$$" > "$busy"
[ -f "$d/env" ] && . "$d/env"
cd -- "$(cat "$d/cwd")" || exit 1
cmd=$(cat "$d/cmd")
show_command "$cmd"
"${SHELL:-bash}" -c "$cmd"
exit $?
INNER
  chmod +x "$tmp/inner.sh"
  : > "$busy"
  if ! send_line "bash $tmp/inner.sh"; then
    rm -f "$busy"
    rm -rf "$tmp"
    run_direct
  fi
  echo "pane-exec: running detached in tmux pane $pane"
  exit 0
fi

cat > "$tmp/inner.sh" <<'INNER'
#!/usr/bin/env bash
set -u
d=$(cd -- "$(dirname -- "$0")" && pwd)
[ -f "$d/env" ] && . "$d/env"
cd -- "$(cat "$d/cwd")" || exit 1
cmd=$(cat "$d/cmd")
rm -f "$d/cmd"
show_command "$cmd"
if command -v stdbuf >/dev/null 2>&1; then
  exec stdbuf -oL -eL "${SHELL:-bash}" -c "$cmd"
fi
exec "${SHELL:-bash}" -c "$cmd"
INNER

cat > "$tmp/run.sh" <<'RUN'
#!/usr/bin/env bash
set -u
d=$(cd -- "$(dirname -- "$0")" && pwd)
busy=$(cat "$d/busyfile" 2>/dev/null || true)
cleanup() {
  [ -n "${busy:-}" ] && rm -f "$busy"
  [ -f "$d/abandoned" ] && rm -rf "$d"
}
trap cleanup EXIT
[ -n "$busy" ] && printf '%s\n' "$$" > "$busy"
"$d/inner.sh" 2>&1 | tee "$d/out"
rc=${PIPESTATUS[0]}
printf '%s\n' "$rc" > "$d/rc.tmp"
mv "$d/rc.tmp" "$d/rc"
RUN

chmod +x "$tmp/inner.sh" "$tmp/run.sh"

: > "$busy"
if ! send_line "bash $tmp/run.sh"; then
  rm -f "$busy"
  rm -rf "$tmp"
  run_direct
fi

SECONDS=0
ticks=0
while [ ! -f "$tmp/rc" ]; do
  ticks=$((ticks + 1))
  if [ $((ticks % 20)) -eq 0 ]; then
    current=$(tmux display-message -p -t "$pane" '#{pane_id}' 2>/dev/null || true)
    if [ "$current" != "$pane" ]; then
      echo "pane-exec: tmux pane $pane disappeared; output so far:" >&2
      [ -f "$tmp/out" ] && cat "$tmp/out"
      rm -rf "$tmp"
      exit 1
    fi
  fi
  if [ -n "$timeout" ] && [ "$SECONDS" -ge "$timeout" ]; then
    : > "$tmp/abandoned"
    echo "pane-exec: command still running in tmux pane $pane after ${timeout}s; output so far:" >&2
    [ -f "$tmp/out" ] && cat "$tmp/out"
    echo "pane-exec: output will keep updating in pane $pane" >&2
    exit 124
  fi
  sleep 0.05
done

[ -f "$tmp/out" ] && cat "$tmp/out"
rc=$(cat "$tmp/rc" 2>/dev/null || echo 1)
rm -rf "$tmp"
exit "$rc"
