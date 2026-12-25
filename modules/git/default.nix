{
  lib,
  config,
  pkgs,
  username,
  ...
}:
let
  cfg = config.custom.git;
  inherit (lib) mkEnableOption mkOption mkIf optionalAttrs;
  inherit (lib.types) nullOr str;
in
{
  options.custom.git = {
    enable = mkEnableOption "Enable Git";
    userName = mkOption {
      type = str;
      default = username;
      description = "Git user name";
    };
    userEmail = mkOption {
      type = nullOr str;
      default = null;
      description = "Git user email";
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs;
    [
      git
      lazygit
    ];

    custom.hjem.cfg.rum.programs.git = {
      enable = true;
      package = null;
      settings = {
        user = {
          name = cfg.userName;
        }
        // optionalAttrs (cfg.userEmail != null) {
          email = cfg.userEmail;
        };
        init.defaultBranch = "main";
        pull.rebase = true;
      };
    };
  };
}
