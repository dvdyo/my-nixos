{
  lib,
  config,
  ...
}:
let
  cfg = config.custom.gaming;
  inherit (lib) mkEnableOption mkIf mkDefault;
in
{
  imports = [
    ./pineconemc.nix
    ./steam.nix
    ./lutris.nix
    ./rimsort.nix
  ];

  options.custom.gaming = {
    enable = mkEnableOption "Enable Gaming suite";
  };

  config = mkIf cfg.enable {
    custom.gaming = {
      pineconemc.enable = mkDefault false;
      steam.enable = mkDefault false;
      lutris.enable = mkDefault false;
      rimsort.enable = mkDefault false;
    };
  };
}
