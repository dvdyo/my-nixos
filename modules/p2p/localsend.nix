{
  lib,
  config,
  ...
}:
let
  cfg = config.custom.p2p.localsend;
  inherit (lib) mkEnableOption mkIf;
in
{
  options.custom.p2p.localsend = {
    enable = mkEnableOption "Enable localsend";
    openLanFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open LocalSend port 53317 on all interfaces (needed for LAN multicast discovery without Tailscale).";
    };
  };

  config = mkIf cfg.enable {
    programs.localsend = {
      enable = true;
      openFirewall = cfg.openLanFirewall;
    };

    networking.firewall.interfaces.tailscale0 = {
      allowedTCPPorts = [ 53317 ];
      allowedUDPPorts = [ 53317 ];
    };
  };
}
