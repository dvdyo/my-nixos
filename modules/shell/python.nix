{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.shell.python;
  inherit (lib) mkEnableOption mkIf;
in
{
  options.custom.shell.python.enable = mkEnableOption "Enable Python";

  config = mkIf cfg.enable {
    environment.systemPackages = [ pkgs.python3 ];
  };
}
