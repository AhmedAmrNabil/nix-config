{
  description = "C/C++ CMake development environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/58ac2f0e900fb9d4929b18f4e4c5864aeabeb978";
    flake-parts.url = "github:hercules-ci/flake-parts/63bf28d1422cb81de4e64a29cb4c7b92ca5d97fc";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      perSystem =
        { pkgs, ... }:
        {
          devShells.default = pkgs.mkShell {
            nativeBuildInputs =
              with pkgs;
              [
                cmake
                ninja
                pkg-config
                just
                gdb
              ]
              ++ pkgs.lib.optionals pkgs.stdenv.isLinux [
                linuxPackages.perf
              ];

            buildInputs = with pkgs; [
              # Add native libraries here (e.g. libusb1, hidapi, glfw)
            ];
          };
        };
    };
}
