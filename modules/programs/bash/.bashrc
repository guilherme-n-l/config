# shellcheck shell=bash
# _bashrc_* are set by the generated rcfile in bash.nix.
# shellcheck disable=SC2154
# Interactive bash, kept in step with zsh/.zshrc. Sourced by the wrapper's
# generated rcfile after shell/common.sh (env, PATH, functions, aliases).
# _bashrc_* variables (store paths) are set by that rcfile.

# ble.sh needs a UTF-8 locale; fall back to one if the terminal set none.
[[ -z "${LANG-}${LC_ALL-}${LC_CTYPE-}" ]] && export LANG=en_US.UTF-8

# ble.sh: line editor with syntax highlighting (zsh-syntax-highlighting
# stand-in). Loaded first, attached at the very end.
# shellcheck disable=SC1090
[[ -f "$_bashrc_blesh" && "$TERM" != dumb ]] && source "$_bashrc_blesh" --noattach

# History
HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/bash/history"
mkdir -p "${HISTFILE%/*}"
HISTSIZE=100000
HISTFILESIZE=100000
HISTCONTROL=ignoreboth:erasedups
shopt -s histappend

# Prompt: host: ~/path (branch) $  (like zsh, but $ instead of % to tell them
# apart; green/red by last exit code, # as root)
_update_prompt() {
  local ret=$1 color=32 symbol='$'
  ((ret)) && color=31
  ((EUID)) || symbol='#'
  # ${GIT_BRANCH} stays literal so it is expanded, not escape-decoded.
  PS1='\[\e[33m\]\h:\[\e[0m\]\[\e[34m\]\w \[\e[0m\]${GIT_BRANCH}\['"\e[${color}m\]${symbol}"'\[\e[0m\] '
}

_bash_precmd() {
  local ret=$?
  _update_git_branch
  _update_prompt "$ret"
}
PROMPT_COMMAND=(_bash_precmd)

# Completion
# shellcheck disable=SC1090
[[ -f "$_bashrc_completion" ]] && source "$_bashrc_completion"
bind 'set completion-ignore-case on' 2>/dev/null

# Evals
eval "$(zoxide init bash)"

[[ "$OSTYPE" == darwin* && ! -f ~/.hushlogin ]] && touch ~/.hushlogin

if [[ -n "${BLE_VERSION-}" ]]; then
  # Behave like the zsh setup: no inline suggestions, no ble status marks
  # (the prompt colour already shows the exit code), shared history.
  bleopt complete_auto_complete=
  bleopt exec_errexit_mark=
  bleopt exec_elapsed_mark=
  bleopt exec_exit_mark=
  bleopt history_share=1
  bleopt prompt_eol_mark=$'\e[7m%\e[m'

  # zsh-syntax-highlighting's default palette
  ble-face -s command_builtin fg=green
  ble-face -s command_builtin_dot fg=green
  ble-face -s command_alias fg=green
  ble-face -s command_function fg=green
  ble-face -s command_file fg=green
  ble-face -s command_jobs fg=green
  ble-face -s command_keyword fg=yellow
  ble-face -s command_directory underline
  ble-face -s syntax_error fg=red,bold
  ble-face -s syntax_quoted fg=yellow
  ble-face -s syntax_quotation fg=yellow
  ble-face -s syntax_param_expansion fg=cyan
  ble-face -s syntax_comment fg=8
  ble-face -s syntax_glob fg=blue
  ble-face -s syntax_tilde none
  ble-face -s syntax_brace none
  ble-face -s syntax_varname none
  ble-face -s argument_option none
  ble-face -s filename_directory underline
  ble-face -s filename_executable underline
  ble-face -s filename_link underline
  ble-face -s filename_other underline

  # fzf: Ctrl-T / Ctrl-R / Alt-C and **<Tab>
  # shellcheck disable=SC2034
  _ble_contrib_fzf_base="$_bashrc_fzf"
  ble-import -d integration/fzf-completion
  ble-import -d integration/fzf-key-bindings
  ble-import -d integration/zoxide

  # Key bindings (same as zsh bindkeys)
  ble-bind -f M-right forward-uword
  ble-bind -f M-left backward-uword
  ble-bind -f C-right forward-uword
  ble-bind -f C-left backward-uword
  ble-bind -f M-DEL kill-backward-uword
  ble-bind -f C-h kill-backward-uword
  ble-bind -c C-f fcd
  ble-bind -f C-p history-nsearch-backward
  ble-bind -f C-n history-nsearch-forward

  ble-attach
else
  # Plain readline fallback (dumb terminal / ble.sh unavailable)
  # shellcheck disable=SC1091
  source "$_bashrc_fzf/completion.bash"
  # shellcheck disable=SC1091
  source "$_bashrc_fzf/key-bindings.bash"
  bind '"\e[1;3C": forward-word'
  bind '"\e[1;3D": backward-word'
  bind '"\e[1;5C": forward-word'
  bind '"\e[1;5D": backward-word'
  bind '"\e\C-?": backward-kill-word'
  bind '"\C-h": backward-kill-word'
  bind -x '"\C-f": fcd'
  bind '"\C-p": history-search-backward'
  bind '"\C-n": history-search-forward'
fi
