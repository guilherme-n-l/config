# shellcheck shell=bash
# Env, PATH, functions and aliases shared with bash.
# shellcheck disable=SC1091
source "$SHELL_COMMON"

# History
HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
mkdir -p "${HISTFILE:h}"
HISTSIZE=100000
SAVEHIST=100000
setopt appendhistory
setopt sharehistory
setopt hist_ignore_space
setopt hist_ignore_all_dups
setopt hist_ignore_dups
setopt hist_save_no_dups
setopt hist_find_no_dups

# Prompt
setopt prompt_subst

# Functions
# ZLE widget wrapper for fcd (bound to ^F).
fcd_widget() {
	zle -I
	fcd
}

# Rebuilds PS1 with current path, git branch, and last exit code color.
_update_prompt() {
	PS1="%F{yellow}%m:%f%F{blue}%~ %f${GIT_BRANCH}%(?.%F{green}.%F{red})%#%f "
}

# Hooks
autoload -Uz add-zsh-hook
add-zsh-hook chpwd _update_git_branch
add-zsh-hook precmd _update_git_branch
add-zsh-hook precmd _update_prompt

# Completion
autoload -Uz compinit
zcompdump="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/.zcompdump"
mkdir -p "${zcompdump:h}"
compinit -d "$zcompdump"
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' menu no
# shellcheck disable=SC2016
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color $realpath'
# shellcheck disable=SC2016
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls --color $realpath'

# ZLE Widgets
zle -N fcd_widget

# Bindkeys
bindkey "^[[1;3C" forward-word
bindkey "^[[1;3D" backward-word
bindkey "^[[1;5C" forward-word
bindkey "^[[1;5D" backward-word
bindkey "^[^?" backward-kill-word
bindkey "^H" backward-kill-word
bindkey "^F" fcd_widget
bindkey "^P" history-search-backward
bindkey "^N" history-search-forward

# Sources
# shellcheck disable=SC1091
source "$(sed 's/\(.*\)\/bin.*/\1/' <(readlink -f "$(which fzf | head -n 1)"))/share/fzf/completion.zsh"
# shellcheck disable=SC1091
[[ -n "$FZF_KEY_BINDINGS" ]] && source "$FZF_KEY_BINDINGS"
# shellcheck disable=SC1091
[[ -n "$ZSH_FZF_TAB_PLUGIN" ]] && source "$ZSH_FZF_TAB_PLUGIN"

# Evals
eval "$(zoxide init zsh)"

[[ "$OSTYPE" == darwin* && ! -f ~/.hushlogin ]] && touch ~/.hushlogin

# shellcheck disable=SC1091
[[ -n "$ZSH_SYNTAX_HIGHLIGHTING_PLUGIN" ]] && source "$ZSH_SYNTAX_HIGHLIGHTING_PLUGIN"
