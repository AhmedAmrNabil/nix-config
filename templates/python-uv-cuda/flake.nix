{
  description = "PyTorch / CUDA Python development environment with uv";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/58ac2f0e900fb9d4929b18f4e4c5864aeabeb978";
    flake-parts.url = "github:hercules-ci/flake-parts/63bf28d1422cb81de4e64a29cb4c7b92ca5d97fc";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
  };

  # Note: GPU execution on NixOS requires host NVIDIA drivers (/run/opengl-driver/lib).
  # Wheels that ship standalone native executables (not just .so libs) may still need nix-ld.

  outputs =
    inputs@{ flake-parts, nixpkgs, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      perSystem =
        { pkgs, system, lib, ... }:
        let
          python = pkgs.python3;
        in
        {
          _module.args.pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };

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

              TRITON_LIBCUDA_PATH = "/run/opengl-driver/lib";
              SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
              LD_LIBRARY_PATH = lib.makeLibraryPath [
                "/run/opengl-driver"
                pkgs.stdenv.cc.cc
                pkgs.zlib
              ];
            };
          };
        };
    };
}
