{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.desktop.components.launchers.dmenus.rofimoji;
  inherit (lib) mkEnableOption mkIf;

  rofimojiDesktopItem = pkgs.makeDesktopItem {
    name = "rofimoji";
    desktopName = "Rofimoji";
    comment = "Pick emojis, nerd fonts, and symbols";
    icon = "face-smile";
    exec = "${pkgs.rofimoji}/bin/rofimoji";
    terminal = false;
    categories = [ "Utility" ];
    noDisplay = false;
  };
in
{
  options.custom.desktop.components.launchers.dmenus.rofimoji.enable =
    mkEnableOption "rofimoji enable";

  config = mkIf cfg.enable {
    environment.systemPackages = [
      pkgs.rofimoji
      rofimojiDesktopItem
    ];

    custom.hjem.cfg.xdg.config.files."rofimoji.rc".text = ''
      prompt = " "
      files = [nerd_font, kaomoji, gothic]
      selector = fuzzel
      clipboarder = wl-copy
      action = copy
    '';
  };
}
