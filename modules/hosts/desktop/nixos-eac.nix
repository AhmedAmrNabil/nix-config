{ inputs, self, ... }: {

  # this is a custom nixos configuration for the EAC profile, which is a secure-boot enabled profile
  # it uses all the configuration from desktop-nixos
  # but disables the bootloader and updater, and enables the eac-nix
  # which replaces ordinary lanzaboote, kernel and nvidia drivers with vendored ones from cachy-OS
  flake.nixosModules.nixos-eac =
    { lib, ... }:
    {
      imports = [
        self.nixosModules.desktop-nixos
        inputs.eac-nix.nixosModules.default
      ];

      # Keep ordinary bootloader/updater disabled inside the EAC profile
      boot.lanzaboote.enable = lib.mkForce false;
      programs.eac-nix.update.enable = lib.mkForce false;

      # Omit locally built out-of-tree modules (e.g. ddcci-driver); module.sig_enforce=1 blocks them
      # if some modules configured in desktop-nixos had in tree signed modules
      # then they will work file, else they won't load and will be ignored, which is the desired behavior
      # ex: v4l2loopback is an out-of-tree module, but it has a signed in-tree module, so it will work fine
      boot.extraModulePackages = lib.mkForce [ ];

      programs.flydigitool.enable = lib.mkForce false;

      programs.eac-nix = {
        enable = true;
        nvidia.enable = true;
      };
    };
}
