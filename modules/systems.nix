{
  inputs,
  self,
  withSystem,
  lib,
  ...
}:
let
  defaultHost = {
    arch = "x86_64-linux";
    username = "btngana";
    homeDir = "/home/btngana";
    dotfilesDir = "/home/btngana/dotfiles";
    hasStandaloneHome = true;
  };

  hosts = {
    desktop-nixos = defaultHost;
    nixos-eac = defaultHost // {
      hostName = "desktop-nixos";
      hasStandaloneHome = false;
    };
    laptop-nixos = defaultHost;
    wsl-nixos = defaultHost;
    daedalus = defaultHost;
    iso-nixos = defaultHost // {
      username = "nixos";
      hasStandaloneHome = false;
    };
  };
in
{
  flake.nixosConfigurations = builtins.mapAttrs (
    name: host:
    withSystem host.arch (
      {
        pkgs,
        pkgsUnstable,
        pkgsLocal,
        self',
        inputs',
        ...
      }:
      inputs.nixpkgs.lib.nixosSystem {
        system = host.arch;

        specialArgs = {
          inherit (host) username homeDir dotfilesDir;
          inherit
            pkgsUnstable
            pkgsLocal
            self'
            inputs'
            ;
        };

        modules = [
          {
            nixpkgs.pkgs = pkgs;
            # add custom hostname if provided, otherwise use the default hostname = key of the host
            networking.hostName = host.hostName or name;
          }
          self.nixosModules.${name}
        ];
      }
    )
  ) hosts;

  flake.homeConfigurations = lib.mapAttrs' (name: host: {
    name = "${host.username}@${name}";
    value = withSystem host.arch (
      {
        pkgs,
        pkgsUnstable,
        pkgsLocal,
        self',
        inputs',
        ...
      }:
      inputs.home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        extraSpecialArgs = {
          inherit (host) username homeDir dotfilesDir;
          inherit
            pkgsUnstable
            pkgsLocal
            self'
            inputs'
            ;
        };
        modules = [
          self.homeModules.${name}
          self.homeModules.utils
          {
            home.username = host.username;
            home.homeDirectory = host.homeDir;
            home.stateVersion = "25.11";
            programs.home-manager.enable = true;
            home.shell.enableFishIntegration = true;
            home.shell.enableBashIntegration = true;
            home.shell.enableZshIntegration = true;
          }
        ];
      }
    );
  }) (lib.filterAttrs (name: host: host.hasStandaloneHome == true) hosts);
}
