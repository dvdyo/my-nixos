{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.desktop.components.launchers.dmenus.audioMenu;
  inherit (lib) mkEnableOption mkIf;

  audioMenu = pkgs.writeShellApplication {
    name = "audio-menu";
    runtimeInputs = with pkgs; [
      pipewire # pw-dump
      wireplumber # wpctl
      jq
      fuzzel
      libnotify # notify-send
      coreutils
      gawk
    ];
    text = builtins.readFile ./audio-menu.sh;
  };

  audioMenuDesktopItem = pkgs.makeDesktopItem {
    name = "audio-menu";
    desktopName = "Audio Menu";
    comment = "Switch default PipeWire audio output or input device";
    icon = "multimedia-volume-control";
    exec = "${audioMenu}/bin/audio-menu";
    terminal = false;
    categories = [
      "AudioVideo"
      "Audio"
      "Utility"
    ];
    keywords = [
      "sound"
      "volume"
      "output"
      "input"
      "sink"
      "source"
      "microphone"
      "headphones"
      "speakers"
    ];
    noDisplay = false;
  };
in
{
  options.custom.desktop.components.launchers.dmenus.audioMenu.enable =
    mkEnableOption "Fuzzel-integrated PipeWire/WirePlumber audio output and input switcher";

  config = mkIf cfg.enable {
    environment.systemPackages = [
      audioMenu
      audioMenuDesktopItem
    ];
  };
}
