{
  lib,
  inputs,
  ...
}:
{
  flake.nixosModules.nix-cfg = { username, homeDir, ... }: {

    imports = [
      inputs.determinate.nixosModules.default
    ];

    nix.settings = {
      warn-dirty = false;
      use-xdg-base-directories = true;
      keep-going = true;
      trusted-users = [
        username
        "@wheel"
      ];
      substituters = [
        "https://nix-community.cachix.org"
        "https://cache.nixos.org"
        "https://hyprland.cachix.org"
        "https://noctalia.cachix.org"
        "https://cache.nixos-cuda.org"
        "https://ahmed-amr.cachix.org"
        "https://ngi-forge.cachix.org"
        "https://install.determinate.systems"
        "https://nix-gaming.cachix.org"
      ];
      trusted-public-keys = [
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
        "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
        "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
        "ahmed-amr.cachix.org-1:gwUGJSgbW4JiorIqExv1r9uujfyS5Blc8S6L34gxUl0="
        "ngi-forge.cachix.org-1:PK0qK+LhWt4GQVpUtPapyXWxJSM1GhtmPW6CRCoygz0="
        "cache.flakehub.com-3:hJuILl5sVK4iKm86JzgdXW12Y2Hwd5G07qKtHTOcDCM="
        "nix-gaming.cachix.org-1:nbjlureqMbRAxR1gJ/f3hxemL9svXaZF/Ees8vCUUs4="
      ];
      trusted-substituters = [ "https://hyprland.cachix.org" ];

      # enable nix flakes
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      nix-path = [ "nixpkgs=flake:nixpkgs" ];

      # Determinate nix parallel evaluation
      eval-cores = 0; # Evaluate across all cores
    };

    nix.extraOptions = ''
      !include ${homeDir}/.config/nix/nix.conf
    '';

    nix.optimise.automatic = true;
    nix.gc = {
      automatic = true;
      dates = "daily";
    };

    # don't delete flake inputs from the nix store
    system.extraDependencies = lib.mapAttrsToList (_: input: input.outPath) inputs;

    nix.registry = lib.mapAttrs (_: flake: { inherit flake; }) inputs // {
      unfree.flake = inputs.self;
    };

  };
}
