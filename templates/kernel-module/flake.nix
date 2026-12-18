{
  description = "Out-of-tree Linux kernel module development environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/58ac2f0e900fb9d4929b18f4e4c5864aeabeb978";
    flake-parts.url = "github:hercules-ci/flake-parts/63bf28d1422cb81de4e64a29cb4c7b92ca5d97fc";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];

      perSystem =
        { pkgs, ... }:
        let
          # Swap to your host kernelPackages if compiling directly against the running NixOS kernel
          kernelPackages = pkgs.linuxPackages_latest;
        in
        {
          devShells.default = pkgs.mkShell {
            nativeBuildInputs = with pkgs; [
              gnumake
              gcc
              binutils
              bear
            ];

            buildInputs = [
              kernelPackages.kernel.dev
            ];

            KERNEL_DIR = "${kernelPackages.kernel.dev}/lib/modules/${kernelPackages.kernel.modDirVersion}/build";
          };
        };
    };
}
