{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.desktop.clipboard.clipsuite;
  inherit (lib) mkEnableOption mkIf getExe getExe';

  # Default cliphist to volatile tmpfs ($XDG_RUNTIME_DIR/cliphist.db) so clipboard
  # history is cleared on logout/reboot instead of persisting plaintext on disk.
  cliphist = pkgs.symlinkJoin {
    name = "cliphist";
    paths = [ pkgs.cliphist ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/cliphist" \
        --run 'if [ -z "''${CLIPHIST_DB_PATH:-}" ] && [ -n "''${XDG_RUNTIME_DIR:-}" ]; then export CLIPHIST_DB_PATH="$XDG_RUNTIME_DIR/cliphist.db"; fi'
    '';
    meta.mainProgram = "cliphist";
  };
in
{
  options.custom.desktop.clipboard.clipsuite = {
    enable = mkEnableOption "clipboard suite";
  };

  config = mkIf cfg.enable {
    environment.systemPackages = [
      pkgs.wl-clipboard
      cliphist
    ];
    systemd.user.services.cliphist-text = {
      description = "cliphist text clipboard listener";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        ExecStart = "${getExe' pkgs.wl-clipboard "wl-paste"} --type text --watch ${getExe cliphist} store";
        Restart = "on-failure";
        RestartSec = "1s";
      };
    };

    systemd.user.services.cliphist-image = {
      description = "cliphist image clipboard listener";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        ExecStart = "${getExe' pkgs.wl-clipboard "wl-paste"} --type image --watch ${getExe cliphist} store";
        Restart = "on-failure";
        RestartSec = "1s";
      };
    };

  };
}
