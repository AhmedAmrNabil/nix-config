{ inputs, ... }: {
  flake.nixosModules.secure-boot =
    { lib, pkgs, ... }:
    {
      imports = [
        inputs.lanzaboote.nixosModules.lanzaboote
      ];

      environment.systemPackages = [ pkgs.sbctl ];

      # lanzaboote is complete replacement for systemd-boot
      # it also uses systemd-boot's configuration
      # so its a drop-in replacement for systemd-boot
      boot.loader.systemd-boot.enable = lib.mkForce false;
      boot.lanzaboote = {
        enable = true;
        pkiBundle = "/var/lib/sbctl";
      };
    };
}
