# CLI tools put on PATH by both the zsh and bash wrappers.
# (Leading underscore keeps import-tree from loading this as a flake module.)
{ pkgs, mypkgs }:
(with pkgs; [
  # Utils
  git
  forgejo-cli # fj, the Forgejo client (like gh)
  tealdeer
  lazygit

  # Media
  curl
  wget
  ffmpeg

  # Text
  gnugrep

  # Nav
  tree
  fd
  fzf
  zoxide

  # LSP / Lint / Format
  shellcheck
  shfmt
])
++ (with mypkgs; [
  yazi
  ripgrep
  glow
])
