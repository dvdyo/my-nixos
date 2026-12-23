{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.desktop.components.launchers.dmenus.powerMenu;
  inherit (lib)
    mkEnableOption
    mkIf
    concatMapStrings
    optional
    optionals
    ;

  # Builds one writeShellApplication by concatenating lib.sh (when used) with a
  # script-specific file. shellcheck runs on the combined result at build time,
  # so a broken function reference fails the build rather than at runtime.
  mkPowerScript =
    {
      name,
      scriptFile,
      extraRuntimeInputs ? [ ],
      withLib ? true,
    }:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs =
        [ pkgs.libnotify ]
        ++ optionals withLib [ pkgs.fuzzel ]
        ++ extraRuntimeInputs;
      text = concatMapStrings (f: builtins.readFile f + "\n") (
        optional withLib ./lib.sh ++ [ scriptFile ]
      );
    };

  poweroff = mkPowerScript {
    name = "power-off";
    scriptFile = ./poweroff.sh;
    extraRuntimeInputs = [ pkgs.systemd ];
  };
  reboot = mkPowerScript {
    name = "power-reboot";
    scriptFile = ./reboot.sh;
    extraRuntimeInputs = [ pkgs.systemd ];
  };
  softReboot = mkPowerScript {
    name = "power-soft-reboot";
    scriptFile = ./soft-reboot.sh;
    extraRuntimeInputs = [ pkgs.systemd ];
  };
  rebootUefi = mkPowerScript {
    name = "power-reboot-uefi";
    scriptFile = ./reboot-uefi.sh;
    extraRuntimeInputs = [ pkgs.systemd ];
  };
  lock = mkPowerScript {
    name = "power-lock";
    scriptFile = ./lock.sh;
    extraRuntimeInputs = [ pkgs.gtklock ];
    withLib = false;
  };
  logout = mkPowerScript {
    name = "power-logout";
    scriptFile = ./logout.sh;
    extraRuntimeInputs = [ pkgs.niri ];
  };

  mkPowerDesktopItem =
    name: desktopName: comment: icon: pkg:
    pkgs.makeDesktopItem {
      inherit
        name
        desktopName
        comment
        icon
        ;
      exec = "${pkg}/bin/${pkg.meta.mainProgram or pkg.name}";
      terminal = false;
      categories = [
        "System"
        "Utility"
      ];
      noDisplay = false;
    };

  poweroffDesktopItem =
    mkPowerDesktopItem "power-off" "Power Off" "Shut down the system" "system-shutdown" poweroff;
  rebootDesktopItem =
    mkPowerDesktopItem "power-reboot" "Reboot" "Restart the system" "system-reboot" reboot;
  softRebootDesktopItem =
    mkPowerDesktopItem "power-soft-reboot" "Soft Reboot" "Restart userspace without firmware reinit"
      "system-reboot"
      softReboot;
  rebootUefiDesktopItem =
    mkPowerDesktopItem "power-reboot-uefi" "Reboot to UEFI" "Restart into UEFI firmware setup"
      "system-reboot"
      rebootUefi;
  lockDesktopItem =
    mkPowerDesktopItem "power-lock" "Lock" "Lock the screen" "system-lock-screen" lock;
  logoutDesktopItem =
    mkPowerDesktopItem "power-logout" "Log Out" "End the current session" "system-log-out" logout;
in
{
  options.custom.desktop.components.launchers.dmenus.powerMenu.enable =
    mkEnableOption "Fuzzel-searchable power commands (lock/logout/poweroff/reboot/soft-reboot/reboot-uefi)";

  config = mkIf cfg.enable {
    environment.systemPackages = [
      poweroff
      reboot
      softReboot
      rebootUefi
      lock
      logout
      poweroffDesktopItem
      rebootDesktopItem
      softRebootDesktopItem
      rebootUefiDesktopItem
      lockDesktopItem
      logoutDesktopItem
    ];
  };
}
