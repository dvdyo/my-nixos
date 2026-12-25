{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.media.easyeffects;
  inherit (lib) mkEnableOption mkIf;
in
{
  options.custom.media.easyeffects = {
    enable = mkEnableOption "Enable easyeffects";
  };

  config = mkIf cfg.enable {
    environment.systemPackages = [ pkgs.easyeffects ];

    systemd.user.services.easyeffects = {
      description = "EasyEffects Audio Processing Service";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [
        "graphical-session.target"
        "pipewire.service"
        "wireplumber.service"
      ];
      serviceConfig = {
        ExecStart = "${lib.getExe pkgs.easyeffects} --service-mode --hide-window";
        Restart = "on-failure";
        RestartSec = "3s";
      };
    };

    custom.hjem.cfg.xdg.data.files = {
      "easyeffects/input/clean-mic.json".source = ./presets/clean-mic.json;
      "easyeffects/input/clean-mic-deepfilter.json".source = ./presets/clean-mic-deepfilter.json;
      "easyeffects/autoload/input/alsa_input.pci-0000_05_00.6.analog-stereo:Internal Microphone.json".source =
        ./autoload/internal-mic.json;
    };
  };
}
