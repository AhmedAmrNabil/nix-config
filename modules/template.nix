{ config, ... }:
{
  flake.templates = {
    package = {
      path = ../templates/package;
      description = "A simple Nix package flake";
    };

    minimal = {
      path = ../templates/minimal;
      description = "Minimal flake-parts devShell with pinned nixpkgs";
    };

    python-uv = {
      path = ../templates/python-uv;
      description = "Python + uv devShell using nixpkgs Python";
    };

    python-uv-cuda = {
      path = ../templates/python-uv-cuda;
      description = "Python + uv + CUDA/PyTorch devShell with host GPU driver paths";
    };

    cuda-dev = {
      path = ../templates/cuda-dev;
      description = "CUDA compilation & development devShell with cudatoolkit, runtime, CMake, and Python + uv";
    };

    android = {
      path = ../templates/android;
      description = "Android Gradle app / LSPosed module devShell and build apps";
    };

    cpp-cmake = {
      path = ../templates/cpp-cmake;
      description = "C/C++ CMake + Ninja devShell with debugging and profiling tools";
    };

    kernel-module = {
      path = ../templates/kernel-module;
      description = "Out-of-tree Linux kernel module devShell with kernel headers";
    };

    default = config.flake.templates.minimal;
  };
}
