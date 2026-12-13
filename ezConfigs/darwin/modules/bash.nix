{
  inputs,
  pkgs,
  config,
  lib,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  mypkgs = inputs.self.packages.${system};

  bash = mypkgs.bash.passthru.configuration.apply {
    homebrew = config.darwin.bash.homebrew;
  };
in
{
  options.darwin.bash = {
    homebrew = lib.mkOption {
      type = lib.types.bool;
      default = config.darwin.zsh.homebrew or false;
      defaultText = lib.literalExpression "config.darwin.zsh.homebrew";
      description = "Load the homebrew shell env in bash";
    };
    package = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      default = bash.wrapper;
      description = "The configured bash wrapper package";
    };
  };

  # hiPrio so it wins over the bashInteractive nix-darwin adds by default.
  config.environment.systemPackages = [ (lib.hiPrio config.darwin.bash.package) ];
}
