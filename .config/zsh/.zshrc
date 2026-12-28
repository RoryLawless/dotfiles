# ~/.config/zsh/.zshrc

# A non-login shell normally inherits the login environment; build it if not
[[ -n $HOMEBREW_PREFIX ]] || source "$ZDOTDIR/.zprofile"

# History
HISTFILE="$XDG_STATE_HOME/zsh/history"
[[ -d ${HISTFILE:h} ]] || mkdir -p "${HISTFILE:h}"
HISTSIZE=100000
SAVEHIST=100000
setopt HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS
setopt SHARE_HISTORY EXTENDED_HISTORY

# Directories: cd into a ~/repos project from anywhere, with or without cd
cdpath=("$HOME/repos")
setopt AUTO_CD

# Offer to fix a mistyped command name
setopt CORRECT

# Line editor: emacs keymap, up/down search history by typed prefix
bindkey -e
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
[[ -n $terminfo[kcuu1] ]] && bindkey "$terminfo[kcuu1]" up-line-or-beginning-search
[[ -n $terminfo[kcud1] ]] && bindkey "$terminfo[kcud1]" down-line-or-beginning-search

# Completions
if [[ -n $HOMEBREW_PREFIX ]]; then
  fpath=(
    "$HOMEBREW_PREFIX/share/zsh-completions"
    "$HOMEBREW_PREFIX/share/zsh/site-functions"
    $fpath
  )
fi

fpath+=("$PIXI_HOME/completions/zsh")

# File colors for completion lists, fzf-tab and eza
export LS_COLORS='di=1;34:ln=1;36:so=1;35:pi=33:ex=1;32:bd=1;33:cd=1;33:or=31:mi=31'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no                 # fzf-tab draws the menu instead
zstyle ':completion:*:descriptions' format '[%d]'   # group headings in fzf-tab
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*'
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "$XDG_CACHE_HOME/zsh/compcache"

autoload -Uz compinit
zcompdump="$XDG_CACHE_HOME/zsh/zcompdump"
[[ -d ${zcompdump:h} ]] || mkdir -p "${zcompdump:h}"
zcompdump_fresh=( ${zcompdump}(Nmh-24) )
if (( $#zcompdump_fresh )); then
  compinit -C -d "$zcompdump"    # checked within a day: trust the cached dump
else
  compinit -d "$zcompdump"       # missing or older: full check
  touch "$zcompdump"             # compinit leaves an unchanged dump's time alone
fi
unset zcompdump zcompdump_fresh
_comp_options+=(globdots)

# Prompt
setopt PROMPT_SUBST
PS1='%2~ %(?.%F{green}❯.%F{red}❯)%f '

git_prompt="$HOMEBREW_PREFIX/opt/git/etc/bash_completion.d/git-prompt.sh"
if [[ -r $git_prompt ]]; then
  source "$git_prompt"
  GIT_PS1_SHOWDIRTYSTATE=true
  GIT_PS1_SHOWUNTRACKEDFILES=true
  GIT_PS1_SHOWUPSTREAM=(verbose git)
  RPS1='$(__git_ps1 "%s") %F{8}%T%f'
fi
unset git_prompt

# Defaults
if (( $+commands[emacs] )); then
  export EDITOR="emacs -nw"
  export VISUAL="$EDITOR"
fi
export GPG_TTY=$(tty)
if (( $+commands[col] && $+commands[bat] )); then
  export MANPAGER="sh -c 'col -bx | bat -l man -p'"
fi

# Alt-H (the built-in run-help widget) shows the tldr page for the command on the line
if (( $+commands[tldr] )); then
  unalias run-help 2>/dev/null
  function run-help { tldr "$@" }
fi

# Aliases
alias config='git --git-dir=$HOME/.cfg/ --work-tree=$HOME/'
(( $+commands[eza] )) && alias ls='eza --long --header --icons=never --octal-permissions'
alias python='python3'
alias update='brew update && brew upgrade --yes && brew cleanup'
(( $+commands[bat] )) && alias cat='bat'

# Typing a data file's name prints its first rows
peek() {
  local filename=${1//\'/\'\'}
  duckdb -c "SELECT * FROM '$filename' LIMIT 20"
}
alias -s {csv,parquet,json}=peek

# API keys live in the login Keychain, one item per variable name. Load them
# for one command only: with-keys NAME_API_KEY [...] command [args]
with-keys() (
  while [[ $1 == *_API_KEY ]]; do
    value=$(security find-generic-password -s "$1" -w) || exit
    export "$1=$value"
    shift
  done
  "$@"
)

# zoxide: z jumps to a directory you have visited, zi picks one with fzf
(( $+commands[zoxide] )) && eval "$(zoxide init zsh)"

# fzf: Ctrl-R history, Ctrl-T files, Alt-C cd
export FZF_DEFAULT_OPTS='--height 40% --layout reverse --border'
if (( $+commands[bat] )); then
  export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:200 {}'"
fi
(( $+commands[fzf] )) && source <(fzf --zsh)

# fzf-tab: Tab completion through fzf. Loads after compinit and before the
# plugins that wrap widgets (autosuggestions, syntax highlighting).
if [[ -r "$HOMEBREW_PREFIX/share/fzf-tab/fzf-tab.zsh" ]]; then
  source "$HOMEBREW_PREFIX/share/fzf-tab/fzf-tab.zsh"
  zstyle ':fzf-tab:*' use-fzf-default-opts yes
  if (( $+commands[eza] )); then
    zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always $realpath'
  fi
  zstyle ':completion:*:git-checkout:*' sort false
fi

# Autosuggestions
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
[[ -r "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]] && \
  source "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"

# Mole completion, cached and regenerated when the binary changes
if (( $+commands[mole] )); then
  mole_comp="$XDG_CACHE_HOME/zsh/mole-completion.zsh"
  if [[ ! -s $mole_comp || ${commands[mole]:A} -nt $mole_comp ]]; then
    mole completion zsh > "$mole_comp" 2>/dev/null
  fi
  source "$mole_comp"
  unset mole_comp
fi

# Machine-specific, untracked
[[ -r $ZDOTDIR/local.zsh ]] && source "$ZDOTDIR/local.zsh"

# Syntax highlighting: must be sourced last
ZSH_HIGHLIGHT_HIGHLIGHTERS=(main brackets cursor)
[[ -r "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]] && \
  source "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
