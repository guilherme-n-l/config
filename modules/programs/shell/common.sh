# shellcheck shell=bash
# GIT_BRANCH is read by each shell's prompt.
# shellcheck disable=SC2034
# Shared by zsh and bash: environment, PATH, functions and aliases.
# Keep this file portable (no zsh-only or bash-only syntax); shell-specific
# bits (prompt, history, completion, key bindings) live in each shell's rc.

# Environment Variables
export CONFIG="$HOME/config"
export EDITOR="nvim"
export RIPGREP_CONFIG_PATH="$HOME/.ripgreprc"
export NIXHOST="${NIXHOST:-${HOST:-$(hostname -s)}}"

# PATH
export PATH="$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin:$HOME/.npm/bin:$HOME/.go/bin:$HOME/.bun/bin:$HOME/.cargo/bin:$HOME/.local/bin:$PATH"

# Functions
_rebuild_profile_packages() {
  REBUILD_HOST="${1:-$NIXHOST}" nix eval --raw --impure \
    --expr 'let
		  configPath = builtins.getEnv "CONFIG";
		  host = builtins.getEnv "REBUILD_HOST";
		  flake = builtins.getFlake ("git+file://" + configPath);
		in builtins.concatStringsSep "\n" (flake.lib.hostProfilePackageNames host)'
}

# Rebuild the full nix-darwin/nixos system configuration.
# Usage: rebuild [hostname] [extra flags]
# Defaults to $NIXHOST or the current hostname.
rebuild() {
  local cmd
  cmd="$([[ "$(uname)" = "Darwin" ]] && echo "darwin" || echo "nixos")-rebuild"
  local package
  local packageNames
  local packages
  local host
  host="$([[ "${1:-$NIXHOST}" = "--" ]] && echo "$NIXHOST" || echo "$1")"
  shift 2>/dev/null || true

  if packageNames=$(_rebuild_profile_packages "$host"); then
    packages=()
    while IFS= read -r package; do
      [[ -n "$package" ]] && packages+=("$package")
    done <<<"$packageNames"
    ((${#packages[@]})) && nouse "${packages[@]}" &>/dev/null || true
  fi

  sudo "$cmd" switch --flake "${CONFIG}/#${host}" "$@"
}

# Remove packages from the user profile.
# Usage: nouse <package>...  (e.g. nouse neovim mpv)
nouse() {
  (($#)) || {
    echo "Usage: nouse <package>..." >&2
    return 2
  }

  nix profile remove "$@"
}

# Build and add flake packages to the user profile.
# Useful for iterating on a package (e.g. neovim) without a full system rebuild.
# Usage: use <package>...  (e.g. use neovim mpv)
use() {
  (($#)) || {
    echo "Usage: use <package>..." >&2
    return 2
  }

  local package
  local flakes=()
  for package in "$@"; do
    flakes+=("${CONFIG}/#$package")
  done

  nouse "$@" &>/dev/null || true
  nix profile add "${flakes[@]}"
}

# Enter a nix dev shell. Looks for a .nix file in $CONFIG/nix/shells first,
# then falls back to `nix develop`. Lists available shells on failure.
# Usage: dev <shell>
dev() {
  local shellFilePath="${CONFIG}/nix/shells/$1.nix"
  if [[ -f "$shellFilePath" ]]; then
    nix-shell "$shellFilePath"
  else
    nix develop "$1" || {
      local availableShells
      availableShells=$(find "$CONFIG"/nix/shells -type f -name "*.nix" -exec basename {} .nix \; | awk '{print "\t" $0}')
      echo -e "Available shells:\n$availableShells"
    }
  fi
}

# Run a command inside a nix dev shell without entering it. With `-i <shell>`
# the shell is resolved like `dev` (a $CONFIG/nix/shells/<shell>.nix file
# first, then a flake `nix develop` target); without it, the current project's
# default flake devShell is used. The shell's shellHook is sourced silently so
# its aliases and functions are usable in the inline command without leaking
# whatever the hook prints on entry.
# Usage: dr [-i <shell> [-- <args...>]] [<command> [args...]]
#   -i <shell>          enter a devShell (local .nix file or flake installable)
#   -i <installable> -- run via `nix run` (passes args directly to the binary)
dr() {
  local shell=""
  local haveShell=0
  if [[ "$1" == "-h" || "$1" == "--help" ]]; then
    echo "Usage: dr [-i <shell> [-- <args...>]] [<command> [args...]]"
    return 0
  fi
  if [[ "$1" == "-i" ]]; then
    (($# >= 2)) || {
      echo "Usage: dr -i <shell> [-- <args...> | <command> [args...]]" >&2
      return 2
    }
    shell="$2"
    haveShell=1
    shift 2
  else
    (($# >= 1)) || {
      echo "Usage: dr [-i <shell>] <command> [args...]" >&2
      return 2
    }
  fi

  # When -i targets a flake installable and -- is the separator, use nix run
  # so the package's default binary is invoked directly (like `nix run pkg -- args`).
  if ((haveShell)) && [[ "$1" == "--" ]]; then
    local shellFilePath="${CONFIG}/nix/shells/$shell.nix"
    if [[ ! -f "$shellFilePath" ]]; then
      shift
      nix run "$shell" -- "$@"
      return $?
    fi
  fi

  # Passed through the environment so the dev shell's bash can `eval` it after
  # aliases are defined (alias expansion happens at parse time, so the command
  # must be re-parsed via eval for shell aliases to take effect). Each arg is
  # %q-quoted so the re-parse preserves the original argv; %q leaves plain
  # command words bare, so alias expansion still applies to "$1".
  DEVRUN_CMD="$(printf '%q ' "$@")"
  export DEVRUN_CMD

  # Selector for `nix print-dev-env`: a local shells/<name>.nix file, a flake
  # installable, or nothing (the current project's default devShell).
  local -a sel
  if ((haveShell)); then
    local shellFilePath="${CONFIG}/nix/shells/$shell.nix"
    if [[ -f "$shellFilePath" ]]; then
      sel=(-f "$shellFilePath")
    else
      sel=("$shell")
    fi
  fi

  # print-dev-env emits a bash script that sets up the env and runs the
  # shellHook. eval it with output muted so the hook's entry chatter is
  # swallowed while its aliases/functions survive, then run the command
  # loudly. The capture's stderr is not redirected, so build progress and
  # evaluation errors stay visible.
  bash -c '
		env="$(nix print-dev-env "$@")" || exit
		eval "$env" >/dev/null 2>&1
		shopt -s expand_aliases
		eval "$DEVRUN_CMD"
	' bash "${sel[@]}"
  local ret=$?

  if ((ret)) && ((haveShell)); then
    local availableShells
    availableShells=$(find "$CONFIG"/nix/shells -type f -name "*.nix" -exec basename {} .nix \; | awk '{print "\t" $0}')
    echo -e "Available shells:\n$availableShells"
  fi

  unset DEVRUN_CMD
  return $ret
}

# Enter (or run a command in) a shell with one or more flake packages layered
# onto PATH via `nix shell`. Unlike `dr` (which enters a single project
# devShell), `ds` combines arbitrary packages. With no `--`, it drops into an
# interactive shell, just like `nix shell nixpkgs#...`. Otherwise, everything
# after `--` is the command and its args, run then exited.
# Usage: ds <pkg>... [-- <command> [args...]]
ds() {
  if [[ "$1" == "-h" || "$1" == "--help" ]]; then
    echo "Usage: ds <pkg>... [-- <command> [args...]]"
    return 0
  fi

  local -a pkgs cmd
  local sawSep=0
  for arg in "$@"; do
    if ((sawSep)); then
      cmd+=("$arg")
    elif [[ "$arg" == "--" ]]; then
      sawSep=1
    else
      pkgs+=("$arg")
    fi
  done

  if ((${#pkgs[@]} == 0)); then
    echo "Usage: ds <pkg>... [-- <command> [args...]]" >&2
    return 2
  fi

  if ((${#cmd[@]})); then
    nix shell "${pkgs[@]}" -c "${cmd[@]}"
  else
    nix shell "${pkgs[@]}"
  fi
}

# Open yazi and cd into the directory yazi exits to.
# Usage: yz [yazi args]
yz() {
  local tmp
  tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
  yazi "$@" --cwd-file="$tmp"
  if cwd="$(cat -- "$tmp")" && [[ -n "$cwd" ]] && [[ "$cwd" != "$PWD" ]]; then
    cd -- "$cwd" || return
  fi
  rm -f -- "$tmp"
}

# Fuzzy cd using fd + fzf, ignoring common noisy directories.
# Usage: fcd
fcd() {
  local ignored=(.cache .colima .docker .git Library)
  local args=""
  for d in "${ignored[@]}"; do
    args+=" -E \"$d\""
  done
  eval "cd \$(fd --hidden $args --type d | fzf || pwd)"
}

# Updates $GIT_BRANCH for use in the prompt. Runs on chpwd and precmd.
_update_git_branch() {
  local branch
  branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)
  [[ -n "$branch" && "$branch" != "HEAD" ]] &&
    GIT_BRANCH="($branch) " ||
    GIT_BRANCH=""
}

# Run a command detached from the terminal (nohup, silent).
# Usage: nh <command> [args]
nh() {
  nohup "$@" &>/dev/null &
}

# Open a PDF with zathura detached from the terminal.
# Usage: zread <file>
zread() {
  nh zathura "$@"
}

# Aliases
alias ngc="sudo nix-collect-garbage -d"
alias sd="sudo shutdown -h now"
alias rb="sudo shutdown -r now"
alias fzfd="fd --hidden --type d | fzf"
alias lg="lazygit"
alias drlg="dr lazygit"
alias gs="git status"
alias gc="git commit"
alias gcl="git clone"
alias gcfg="git config"
alias gco="git checkout"
alias gf="git fetch origin"
alias gp="git pull"
alias gP="git push"
alias gl="git log --graph --abbrev-commit --decorate"
alias gwa="git worktree add"
alias gwr="git worktree remove"
alias gwl="git worktree list"
alias nv="nvim"
alias drnv="dr nvim"
alias oc="opencode"
