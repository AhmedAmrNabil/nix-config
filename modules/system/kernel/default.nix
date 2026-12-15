{
  flake.nixosModules.kernel = { pkgs, ... }: {
    boot.kernelPackages = pkgs.linuxPackages_7_3;

    boot.kernelModules = [
      "ntsync"
    ];
  };
}
