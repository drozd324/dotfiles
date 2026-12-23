---
name: progress-heartbeat
description: Load this skill whenever a task will run longer than about five minutes without producing user-visible output — large downloads, long builds, test suites, batch jobs, background processes, multi-step research, or any operation the user is waiting on. It keeps the user updated on progress in roughly five-minute increments instead of leaving them staring at silence. Also load it when the user asks for progress updates, asks "how is it going", complains that a task went quiet, or asks to be kept posted during long work.
---

# Progress heartbeat

Long-running work must not go silent. The user cannot see tool calls, background
process output, or your reasoning — only what you write. A task that takes 20
minutes and produces one message at the end reads as a hang.

## When this applies

Treat a task as long-running if any of these hold:

- You start a background process or a shell command that is expected to run
  longer than about 2 minutes.
- Downloads, uploads, clones, container pulls, package installs.
- Compiles, test suites, linters over a large tree, benchmarks, simulations.
- Multi-file refactors, migrations, or research sweeps spanning many tool calls.
- You find yourself waiting (polling, retrying a flaky network call).
- The user explicitly asked for updates.

If a task finishes in a single tool call and you can answer immediately, skip
this skill entirely.

## The 5-minute heartbeat rule

Never go more than about 5 minutes without a short user-visible progress message
while the task runs. Do not post chatty updates more often than that either.

Concretely:

1. **Announce once at the start.** One line: what you are starting, why it takes
   a while, and how you will report. Do not over-explain.
2. **Run long work detached from the shell tool** so control returns to you and
   the task keeps running while you report and poll. In OpenCode's `bash` tool:

   ```bash
   nohup sh -c '<command>; printf "EXIT=%s\n" "$?"' \
     > /tmp/task.log 2>&1 < /dev/null &
   echo $! > /tmp/task.pid
   ```

   Use a unique log and PID path per task (for example
   `/tmp/opencode-<task>.log`). For commands containing complex quoting, put
   the command in a small script and run that instead. Check the log for the
   `EXIT=` line to learn the exit status; the PID alone only tells you whether
   the wrapper is still alive.
3. **Poll in bounded waits.** Do not block in one shell call for the whole task
   or let a wait call run past the 5-minute deadline. Wait in short calls (or
   one bounded loop of at most ~4 minutes), then report and poll again:

   ```bash
   pid=$(cat /tmp/task.pid)
   for i in $(seq 1 48); do
     kill -0 "$pid" 2>/dev/null || break
     sleep 5
   done
   tail -n 20 /tmp/task.log
   ```

   OpenCode has no `cron` tool or self-scheduled reminder here, so the polling
   loop is the heartbeat mechanism. Each time a wait returns, inspect the
   output and write the user-visible update before starting the next wait.
4. **Every update carries substance**, not just "still going":
   - What finished since the last update.
   - What is running now, with a concrete indicator (bytes of total, files
     processed, tests passed/failed, percentage).
   - Anything that went wrong and what you changed (e.g. switched mirror,
     resumed with `-c`, retried with a longer timeout).
   - What you will do next.
5. **Keep updates to one or two lines.** This is a heartbeat, not a report.
6. **Do not stop working to report.** If independent work remains, do it between
   updates; otherwise poll again after writing the update.

If a command genuinely cannot be detached (for example it needs interactive
input), keep it short, split it into stages, and give a progress message before
starting any stage expected to exceed the heartbeat interval.

## Reading progress from background processes

Before writing an update, get real numbers rather than guessing.

- Check the process: `ps -p "$(cat /tmp/task.pid)" -o pid,etime,pcpu,cmd`.
- Read only recent output: `tail -n 40 /tmp/task.log`; the wrapper appends
  `EXIT=<status>` when the command finishes.
- For file transfers, `ls -la <target>` and compare bytes against the expected
  size. That is the single most reliable progress metric.
- For test suites or builds, count completed lines (e.g. `grep -c`, number of
  test files finished) instead of quoting the whole log.
- If a transfer stalls, check whether the byte count is still moving before
  declaring it hung. Report the stall in the next heartbeat and switch approach
  (resume with `-c`, alternate mirror, alternate tool).

## Resumable long work

Prefer commands that survive interruption and report progress:

- `wget -c --tries=N --timeout=60 --progress=dot:giga` for downloads; it resumes
  partial files and retries automatically.
- `curl -C -` for resume where wget is unavailable.
- Redirect long output to a log file and tail it, rather than relying on
  streamed stdout that may be truncated.
- Run the work under `nohup` in the background so it continues while you write
  updates.

## What not to do

- Do not emit empty filler ("working on it…") — every heartbeat must add a real
  fact or a changed plan.
- Do not post more often than every ~5 minutes; chatty updates are noise.
- Do not ask the user whether to continue on a routine long task you are already
  authorised to do. Just report.
- Do not keep polling a finished task: stop once the `EXIT=` line appears, and
  if you intentionally leave a background process running, say so in the final
  summary.
- If the user says stop reporting, stop the heartbeat updates and only report at
  the end or on a real blocker.

## Final message

When the task ends, post the normal completion summary. The completion summary
replaces the last heartbeat; mention anything the heartbeats flagged that
remains unresolved.
