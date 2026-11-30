{
  lib,
  config,
  ...
}:
let
  cfg = config.custom.evilBackdoors;
  inherit (lib) mkEnableOption mkIf mkDefault;
in
{
  imports = [
    ./antigravity.nix
    ./codex.nix

  ];

  options.custom.evilBackdoors = {
    enable = mkEnableOption "Enable Evil Backdoors";
  };

  config = mkIf cfg.enable {
    custom.evilBackdoors = {
      antigravity-cli.enable = mkDefault false;
      codex.enable = mkDefault true;
    };
  };
}
