{
  lib,
  config,
  username,
  ...
}:
let
  cfg = config.custom.services.networkManager;
  inherit (lib) mkEnableOption mkIf;
in
{
  options.custom.services.networkManager = {
    enable = mkEnableOption "Enable NetworkManager";
  };

  config = mkIf cfg.enable {
    networking.networkmanager = {
      enable = true;
      dns = "systemd-resolved";
      wifi.backend = "iwd";
    };

    # With the iwd backend, MAC randomization must be configured in iwd directly.
    # "network" generates a stable per-SSID randomized MAC (hides hardware MAC
    # across networks while staying consistent on your home router).
    networking.wireless.iwd.settings.General = {
      AddressRandomization = "network";
    };

    # Enable systemd-resolved for DNS caching and better integration
    services.resolved = {
      enable = true;
      settings.Resolve = {
        DNSOverTLS = "opportunistic";
        DNSSEC = "allow-downgrade";
        Domains = [ "~." ];
        DNS = [ "1.1.1.1#cloudflare-dns.com" ];
        FallbackDNS = [
          "9.9.9.9#dns.quad9.net"
          "8.8.8.8#dns.google"
        ];
      };
    };

    # Add user to the group automatically using the global username arg
    users.users.${username}.extraGroups = [ "networkmanager" ];

    # Disable wait-online to speed up boot times
    systemd.services.NetworkManager-wait-online.enable = false;
  };
}
