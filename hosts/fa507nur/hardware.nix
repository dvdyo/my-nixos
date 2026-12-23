{
  config,
  lib,
  pkgs,
  modulesPath,
  ...
}:
{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
    ./disko.nix
  ];

  # CPU & Kernel
  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "usb_storage"
    "sd_mod"
    "msr" # for ryzenadj
  ];
  boot.initrd.kernelModules = [ ];
  boot.blacklistedKernelModules = [ "thunderbolt" ];
  boot.kernelModules = [ "kvm-amd" ];
  boot.extraModulePackages = [ ];
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
  # Graphics (Nvidia Only - No iGPU)
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      nvidia-vaapi-driver
    ];
  };
  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "nvidia";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
    NVD_BACKEND = "direct";
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
    QSG_RENDER_LOOP = "threaded";
  };
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    # Modesetting is required.
    modesetting.enable = true;
    # Nvidia power management. Required for stable suspend/resume on many laptops.
    powerManagement.enable = true;
    # Fine-grained power management. Turns off GPU when not in use.
    powerManagement.finegrained = false;
    # Use the NVidia open source kernel module (not to be confused with the
    # independent third-party "nouveau" open source driver).
    # Support is limited to the Turing and later architectures.
    open = true;
    # Enable the Nvidia settings menu,
    # accessible via `nvidia-settings`.
    nvidiaSettings = true;
    # Prime Offload options - DISABLED (No iGPU)
    # prime = ...
  };
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };

  # Reduce swapiness
  boot.kernel.sysctl = {
    "vm.swappiness" = 10;
  };
  # ASUS hardware defaults (replaces asusd/asusctl)
  systemd.services.asus-hardware-defaults = {
    description = "Set ASUS battery charge limit and static keyboard RGB";
    wantedBy = [ "multi-user.target" ];
    after = [
      "sysinit.target"
      "systemd-modules-load.service"
    ];
    serviceConfig.Type = "oneshot";
    path = [ pkgs.coreutils ];
    script = ''
      applied=0
      for _ in 1 2 3 4 5 6 7 8 9 10; do
        for bat in /sys/class/power_supply/BAT*/charge_control_end_threshold; do
          if [ -w "$bat" ]; then
            echo 80 > "$bat"
            applied=1
          fi
        done
        if [ "$applied" = 1 ]; then
          break
        fi
        sleep 1
      done

      if [ -w /sys/class/leds/asus::kbd_backlight/kbd_rgb_mode ]; then
        echo "0 0 68 30 11 1" > /sys/class/leds/asus::kbd_backlight/kbd_rgb_mode
      fi
    '';
  };
  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };
  # --- CPU thermal management ---
environment.systemPackages = [ pkgs.ryzenadj ];  # so you can run it manually

systemd.services.ryzen-temp-cap = {
  description = "Cap CPU Tctl at 87C";
  wantedBy = [ "multi-user.target" "suspend.target" ];
  after = [ "systemd-suspend.service" ];
  serviceConfig.Type = "oneshot";
  serviceConfig.ExecStart = "${pkgs.ryzenadj}/bin/ryzenadj --tctl-temp=87";
};
}
