{
  inputs,
  username,
  ...
}:
{
  imports = [
    ./hardware.nix
    inputs.disko.nixosModules.disko
    ../../roles/workstation.nix
  ];
  system.stateVersion = "26.05";
  networking.hostName = "fa507nur";
  # Change this after first login
  users.users.${username}.initialPassword = "password";

  custom.services.openssh.authorizedKeyFiles = [
    ../../modules/services/openssh/authorized_keys
  ];

  custom.git.userEmail = "153532812+dvdyo@users.noreply.github.com";
}
