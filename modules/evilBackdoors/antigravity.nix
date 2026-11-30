{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.evilBackdoors.antigravity-cli;
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;
in
{
  options.custom.evilBackdoors.antigravity-cli = {
    enable = mkEnableOption "Enable Gemini Antigravity";
    projectId = mkOption {
      type = types.str;
      default = "";
      description = "Google Cloud Project ID";
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = [ pkgs.antigravity-cli ];

    environment.sessionVariables = mkIf (cfg.projectId != "") {
      GOOGLE_CLOUD_PROJECT = cfg.projectId;
    };
  };
}
