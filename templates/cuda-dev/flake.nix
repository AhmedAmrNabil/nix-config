{
  description = "CUDA + Python development environment with CUDA toolkit, runtime, and uv";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/58ac2f0e900fb9d4929b18f4e4c5864aeabeb978";
    flake-parts.url = "github:hercules-ci/flake-parts/63bf28d1422cb81de4e64a29cb4c7b92ca5d97fc";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
  };

  outputs =
    inputs@{ flake-parts, nixpkgs, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      perSystem =
        {
          pkgs,
          system,
          lib,
          ...
        }:
        let
          python = pkgs.python3;
          cudaToolkit = pkgs.cudaPackages.cudatoolkit;
          cudaStdenv = pkgs.cudaPackages.backendStdenv;
        in
        {
          _module.args.pkgs = import nixpkgs {
            inherit system;
            config = {
              allowUnfree = true;
              cudaSupport = true;
            };
          };

          # Use backendStdenv so nvcc always gets a compatible host compiler
          devShells.default = (pkgs.mkShell.override { stdenv = cudaStdenv; }) {
            packages = [
              cudaToolkit
              pkgs.cmake
              pkgs.ninja
              pkgs.pkg-config
              pkgs.uv
              python
            ];

            env = {
              CUDA_PATH = "${cudaToolkit}";
              CUDA_HOME = "${cudaToolkit}";
              TRITON_LIBCUDA_PATH = "/run/opengl-driver/lib";

              # Force uv to use nixpkgs Python instead of downloading standalone binaries (works without nix-ld)
              UV_PYTHON = lib.getExe python;
              UV_PYTHON_DOWNLOADS = "never";
              UV_NO_MANAGED_PYTHON = "1";

              SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
              LD_LIBRARY_PATH = lib.makeLibraryPath [
                "/run/opengl-driver"
                cudaToolkit
                cudaStdenv.cc.cc
                pkgs.zlib
              ];
            };
          };
        };
    };
}
