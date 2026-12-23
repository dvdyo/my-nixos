{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.desktop.components.launchers.dmenus.tailscaleMenu;
  inherit (lib) mkEnableOption mkIf;

  tailscaleMenu = pkgs.writeShellApplication {
    name = "tailscale-menu";
    # Do NOT include pkgs.polkit here: its pkexec binary is not setuid on NixOS
    # and would shadow the setuid wrapper at /run/wrappers/bin/pkexec.
    runtimeInputs = with pkgs; [
      tailscale
      fuzzel
      jq
      wl-clipboard
      libnotify
      coreutils
    ];
    text = builtins.readFile ./tailscale-menu.sh;
  };

  tailscaleMenuDesktopItem = pkgs.makeDesktopItem {
    name = "tailscale-menu";
    desktopName = "Tailscale Menu";
    comment = "Manage Tailscale connection, exit nodes, and peers";
    icon = "preferences-system-network-sharing";
    exec = "${tailscaleMenu}/bin/tailscale-menu";
    terminal = false;
    categories = [
      "System"
      "Network"
    ];
    keywords = [
      "vpn"
      "tailnet"
      "exit-node"
      "network"
    ];
    noDisplay = false;
  };
in
{
  options.custom.desktop.components.launchers.dmenus.tailscaleMenu.enable =
    mkEnableOption "Fuzzel-integrated Tailscale connection and exit-node manager";

  config = mkIf cfg.enable {
    environment.systemPackages = [
      tailscaleMenu
      tailscaleMenuDesktopItem
    ];
  };
}
