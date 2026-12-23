HISTFILE=~/.histfile
HISTSIZE=1000
SAVEHIST=1000

setopt extendedglob
setopt noautomenu
setopt nomenucomplete

bindkey -e

zstyle :compinstall filename '/home/patryk/.zshrc'
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'

autoload -Uz compinit
compinit

export EDITOR="nvim"
alias srcrc='source "${HOME}"/.zshrc'
alias vi=nvim
alias ls='ls -v --color="auto" --time-style=posix-long-iso --group-directories-first'
alias logoff='loginctl terminate-session "${XDG_SESSION_ID:-$(loginctl session-status 2>/dev/null | head -1 | awk "{print \$1}")}"'
open() {
  [[ "${1:-}" == "--" ]] && shift
  if (( $# == 0 )); then
    print -u2 'usage: open FILE...'
    return 2
  fi
  local f
  for f in "$@"; do
    [[ "$f" == -* ]] && f="./$f"
    xdg-open "$f" >/dev/null 2>&1 &!
  done
}

export PATH="$HOME/.cargo/bin:$HOME/.local/bin:$PATH"

# Source machine-specific config (not tracked in dotfiles)
[[ -f "$HOME/.myrc.zsh" ]] && source "$HOME/.myrc.zsh"

# Added by the Hunk installer (https://hunk.dev)
export PATH='/home/patryk/.hunk/bin':"$PATH"

# ─────────── Prompt: Starship when available, simple fallback otherwise ───────────
RPROMPT=''

if command -v starship >/dev/null 2>&1; then
  eval "$(starship init zsh)"
else
  PS1="%F{cyan}%B%n@%m%f%b "
fi

