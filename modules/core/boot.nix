{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.core.boot;
  inherit (lib) mkEnableOption mkIf;
in
{
  options.custom.core.boot.enable = mkEnableOption "Enable Standard UEFI Bootloader (systemd-boot)";

  config = mkIf cfg.enable {
    boot.kernelPackages = pkgs.linuxPackages;
    boot.loader.systemd-boot = {
      enable = true;
      editor = false;
    };
    boot.loader.efi.canTouchEfiVariables = true;
  };
}
