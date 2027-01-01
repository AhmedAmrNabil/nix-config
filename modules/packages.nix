{ self, ... }: {
  perSystem =
    { pkgs, lib, ... }:

    let
      d = self.lastModifiedDate;
      buildDate = "${builtins.substring 0 4 d}-${builtins.substring 4 2 d}-${builtins.substring 6 2 d}";

      variants = [
        /*nixfmt:disable*/
        # AOSP Variants
        { name = "aosp"; romType = "aosp"; withRoot = false; rootSolution = "none"; withSusfs = false; }
        { name = "resukisu-aosp"; romType = "aosp"; withRoot = true; rootSolution = "resukisu"; withSusfs = false; } 
        { name = "ksu-next-aosp"; romType = "aosp"; withRoot = true; rootSolution = "ksu-next"; withSusfs = false; } 
        { name = "resukisu-susfs-aosp"; romType = "aosp"; withRoot = true; rootSolution = "resukisu"; withSusfs = true; } 
        { name = "ksu-next-susfs-aosp"; romType = "aosp"; withRoot = true; rootSolution = "ksu-next"; withSusfs = true; }

        # One UI Variants (mapped to 'main' on stock)
        { name = "oneui"; romType = "oneui"; withRoot = false; rootSolution = "none"; withSusfs = false; }
        { name = "resukisu-oneui"; romType = "oneui"; withRoot = true; rootSolution = "resukisu"; withSusfs = false; }
        { name = "ksu-next-oneui"; romType = "oneui"; withRoot = true; rootSolution = "ksu-next"; withSusfs = false; }
        { name = "resukisu-susfs-oneui"; romType = "oneui"; withRoot = true; rootSolution = "resukisu"; withSusfs = true; }
        { name = "ksu-next-susfs-oneui"; romType = "oneui"; withRoot = true; rootSolution = "ksu-next"; withSusfs = true; }
        /*nixfmt:enable*/
      ];

      allA52sKernelPackages = lib.listToAttrs (
        map (v: {
          name = "a52sxq-kernel-${v.name}";
          value = pkgs.callPackage ../packages/a52sxq-kernel/package.nix {
            inherit buildDate;
            inherit (v)
              withSusfs
              romType
              withRoot
              rootSolution
              ;
          };
        }) variants
      );

      autoPackages = lib.filterAttrs (_: v: lib.isDerivation v) (
        lib.removeAttrs
          (lib.packagesFromDirectoryRecursive {
            inherit (pkgs) callPackage newScope;
            directory = ../packages;
          })
          [
            "kdeconnect-kde"
            "a52sxq-kernel"
          ]
      );
      kdeconnect-kde = pkgs.kdePackages.callPackage ../packages/kdeconnect-kde/package.nix { };
      customPackages = autoPackages // {
        inherit kdeconnect-kde;
      };
    in
    {
      packages =
        allA52sKernelPackages
        // customPackages
        // {
          openrgb-with-all-plugins = pkgs.openrgb.withPlugins [
            pkgs.openrgb-plugin-effects
            pkgs.openrgb-plugin-hardwaresync
            autoPackages.openrgb-plugin-visualmap
          ];
          waywallen-with-plugins = autoPackages.waywallen.withPlugins [
            autoPackages.open-wallpaper-engine
          ];
          update-pkgs = pkgs.writeShellApplication {
            name = "update-pkgs";
            runtimeInputs = [ pkgs.nix-update ];
            text = ''
              for pkg in ${
                lib.escapeShellArgs (builtins.attrNames (lib.filterAttrs (_: v: v ? updateScript) customPackages))
              }; do
                echo "==> Updating $pkg"
                nix-update --flake --use-update-script "$pkg" "$@" || echo "FAILED: $pkg"
              done
            '';
          };
        };
    };
}
