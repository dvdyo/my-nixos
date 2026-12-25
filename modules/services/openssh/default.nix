{
  lib,
  config,
  username,
  ...
}:
let
  cfg = config.custom.services.openssh;
  inherit (lib) mkEnableOption mkIf mkOption types;
in
{
  options.custom.services.openssh = {
    enable = mkEnableOption "Enable openssh";
    authorizedKeys = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "SSH public keys authorized for the main user.";
    };
    authorizedKeyFiles = mkOption {
      type = types.listOf types.path;
      default = [ ];
      description = "Paths to authorized_keys files for the main user.";
    };
  };

  config = mkIf cfg.enable {
    services.sshguard.enable = true;
    services.openssh = {
      enable = true;
      startWhenNeeded = false;
      # Restrict SSH to tailscale0 rather than exposing port 22 on untrusted Wi-Fi.
      openFirewall = false;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        AllowUsers = [ username ];
      };
    };

    networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 22 ];

    users.users.${username}.openssh.authorizedKeys = {
      keys = cfg.authorizedKeys;
      keyFiles = cfg.authorizedKeyFiles;
    };
  };
}
