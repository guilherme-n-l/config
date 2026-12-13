{ self, ... }:
{
  perSystem =
    {
      pkgs,
      self',
      wrapperPkgs,
      ...
    }:
    let
      mypkgs = self'.packages;
    in
    {
      # Interactive bash set up to look and behave like the zsh wrapper:
      # same env/functions/aliases (shell/common.sh), prompt, history and key
      # bindings, with ble.sh standing in for zsh-syntax-highlighting.
      packages.bash = self.inputs.wrappers.lib.wrapPackage [
        {
          pkgs = wrapperPkgs;
          package = pkgs.bashInteractive;
          runtimePkgs = import ../shell/_runtime-pkgs.nix { inherit pkgs mypkgs; };
          # fj takes the host from a repo's git remote; this is the one it uses elsewhere (no -H).
          env.FJ_FALLBACK_HOST = "https://git.pururin.internal";
        }
        (
          { lib, config, ... }:
          {
            options.homebrew = lib.mkEnableOption "homebrew shell env";
            # --rcfile only applies to interactive non-login shells, so scripts
            # and `bash -c` are unaffected.
            config.flags."--rcfile" = pkgs.writeText "bashrc" ''
              # shellcheck shell=bash
              [[ $- == *i* ]] || return

              _bashrc_blesh=${pkgs.blesh}/share/blesh/ble.sh
              _bashrc_completion=${pkgs.bash-completion}/share/bash-completion/bash_completion
              _bashrc_fzf=${pkgs.fzf}/share/fzf

              source ${../shell/common.sh}
              ${lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
                source ${../shell/darwin.sh}
                ${lib.optionalString config.homebrew "_eval_brew"}
              ''}
              source ${./.bashrc}
            '';
          }
        )
      ];
    };
}
