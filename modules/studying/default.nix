{
  lib,
  config,
  ...
}:
let
  cfg = config.custom.studying;
  inherit (lib) mkEnableOption mkIf mkDefault;
in
{
  imports = [
    ./ciscoPacketTracer
    ./anki.nix
    ./docling.nix
  ];

  options.custom.studying = {
    enable = mkEnableOption "Enable studying suite";
  };

  config = mkIf cfg.enable {
    custom.studying = {
      ciscoPacketTracer.enable = mkDefault false;
      anki.enable = mkDefault false;
      docling.enable = mkDefault false;
    };
  };
}
