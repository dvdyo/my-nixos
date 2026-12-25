{
  lib,
  config,
  ...
}:
let
  cfg = config.custom.services.sunshine;
  inherit (lib) mkEnableOption mkIf;
in
{
  options.custom.services.sunshine.enable = mkEnableOption "Enable sunshine";
  config = mkIf cfg.enable {
    services.sunshine = {
      enable = true;
      autoStart = false;
      # Keep CAP_SYS_ADMIN disabled (PipeWire capture works without it);
      # set to true only if DRM/KMS capture is required.
      capSysAdmin = false;
      # Avoid opening 9 ports across untrusted Wi-Fi; restrict to tailscale0 below.
      openFirewall = false;
    };

    networking.firewall.interfaces.tailscale0 = {
      allowedTCPPorts = [
        47984
        47989
        47990
        48010
      ];
      allowedUDPPorts = [
        47998
        47999
        48000
        48002
        48010
      ];
    };

    # Disable Avahi mDNS broadcasting enabled by default by upstream sunshine module
    # (clients connect over Tailscale instead of LAN discovery).
    services.avahi.enable = false;

    services.logind.settings.Login.HandleLidSwitch = "ignore";
  };
}
