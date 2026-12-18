{
  description = "Python + uv development environment";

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
        { pkgs, lib, ... }:
        let
          python = pkgs.python3;
        in
        {
          devShells.default = pkgs.mkShell {
            packages = [
              pkgs.uv
              python
            ];

            env = {
              # Force uv to use nixpkgs Python instead of downloading standalone binaries (works without nix-ld)
              UV_PYTHON = lib.getExe python;
              UV_PYTHON_DOWNLOADS = "never";
              UV_NO_MANAGED_PYTHON = "1";

              # Allow precompiled manylinux wheels installed by uv to find C++ stdlib and zlib on NixOS
              LD_LIBRARY_PATH = lib.makeLibraryPath [
                pkgs.stdenv.cc.cc
                pkgs.zlib
              ];
            };
          };
        };
    };
}
