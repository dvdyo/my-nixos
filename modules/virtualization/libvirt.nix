{
  lib,
  config,
  pkgs,
  username,
  ...
}:
let
  cfg = config.custom.virtualization.libvirt;
  inherit (lib) mkEnableOption mkIf mkOption;
in
{
  options.custom.virtualization.libvirt = {
    enable = mkEnableOption "Enable Libvirt/QEMU virtualization host";

    gui.enable = mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to install virt-manager";
    };
  };

  config = mkIf cfg.enable {
    # Core Services
    virtualisation.libvirtd = {
      enable = true;
      qemu.swtpm.enable = true;
    };
    # Optional GUI
    programs.virt-manager.enable = cfg.gui.enable;

    # Keep only kvm (avoid root-equivalent libvirtd group); qemu:///system
    # remains accessible via Polkit (passwordless read-only, auth_admin_keep manage).
    users.users.${username}.extraGroups = [
      "kvm"
    ];
  };
}
