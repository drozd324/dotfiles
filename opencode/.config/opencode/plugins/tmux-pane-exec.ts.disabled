import type { Plugin } from "@opencode-ai/plugin"
import { accessSync, constants, realpathSync } from "node:fs"
import { homedir } from "node:os"
import { join } from "node:path"

const wrapper = join(homedir(), ".config", "opencode", "skills", "tmux-pane-exec", "pane-exec.sh")
const wrapperAliases = [
  wrapper,
  "~/.config/opencode/skills/tmux-pane-exec/pane-exec.sh",
  "$HOME/.config/opencode/skills/tmux-pane-exec/pane-exec.sh",
]
try {
  wrapperAliases.push(realpathSync(wrapper))
} catch {}

const quote = (value: string) => `'${value.replace(/'/g, `'\\''`)}'`

export const TmuxPaneExecPlugin: Plugin = async ({ client }) => {
  await client.app
    .log({
      body: {
        service: "tmux-pane-exec",
        level: "info",
        message: process.env.TMUX
          ? "bash tool commands will run in a tmux pane next to the opencode pane"
          : "not inside tmux; bash tool commands run directly",
      },
    })
    .catch(() => {})

  return {
    "tool.execute.before": async (input, output) => {
      if (input.tool !== "bash") return
      if (!process.env.TMUX || !process.env.TMUX_PANE) return
      try {
        accessSync(wrapper, constants.X_OK)
      } catch {
        return
      }

      const args = output.args as { command?: unknown; timeout?: unknown }
      const command = args?.command
      if (typeof command !== "string" || command.trim() === "") return
      const trimmed = command.trimStart()
      const firstToken = trimmed.match(/^(?:'([^']*)'|"([^"]*)"|(\S+))/)
      const token = firstToken ? (firstToken[1] ?? firstToken[2] ?? firstToken[3] ?? "") : ""
      if (
        wrapperAliases.some((alias) => trimmed.startsWith(alias)) ||
        /(^|\/)pane-exec\.sh$/.test(token)
      ) return

      let prefix = quote(wrapper)
      if (typeof args.timeout === "number" && args.timeout > 1000) {
        prefix += ` --timeout ${Math.max(1, Math.floor(args.timeout / 1000) - 1)}`
      }

      args.command = `${prefix} -- ${quote(command)}`
    },
  }
}
