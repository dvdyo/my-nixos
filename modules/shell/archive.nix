{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.shell.archive;
  inherit (lib) mkEnableOption mkIf;
in
{
  options.custom.shell.archive.enable = mkEnableOption "Enable archive tools";

  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      _7zip-zstd
      zip
      unzip
      unrar
      libarchive
    ];
  };
}
