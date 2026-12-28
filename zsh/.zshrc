# Oh My Zsh
eval "$(/opt/homebrew/bin/brew shellenv)"
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="af-magic"
source $ZSH/oh-my-zsh.sh

# Zoxide
eval "$(zoxide init zsh)"

# Atuin (uncomment if installed)
eval "$(atuin init zsh)"
eval "$(direnv hook zsh)"

# Mayo (uncomment if installed)
# source ~/.local/share/mayo/_mayo

alias s="fzf-sesh"
alias n="nvim"

# aliases sesh connect
ss() {
  if [ $# -eq 0 ]; then
    sesh connect "$(sesh list | fzf)"
  else
    sesh connect "$@"
  fi
}

alias sl="sesh list"

# 5. LOCAL ENVIRONMENT WRAPPERS (Always put this at the very bottom)
. "$HOME/.local/bin/env"

# Machine or work specific settings, not in git
[ -f "$HOME/.zshrc.local" ] && source "$HOME/.zshrc.local"
