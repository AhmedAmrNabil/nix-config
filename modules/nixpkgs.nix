{ inputs, self, ... }:
{
  perSystem =
    { system, ... }:
    let
      localPkgsPath = "/home/btngana/coding/nix/nixpkgs";
      hasLocal = builtins.pathExists localPkgsPath;

      overlays = [
        self.overlays.default
        inputs.antigravity-nix.overlays.default
        inputs.helium.overlays.default
      ];

      pkgs = import inputs.nixpkgs {
        inherit system overlays;
        config.allowUnfree = true;
        config.nvidia.acceptLicense = true;
        config.permittedInsecurePackages = [
          "electron-41.10.7"
        ];
        config.problems.handlers = {
          "gtk+".broken = "warn"; # or "ignore"
        };
      };

      pkgsUnstable = import inputs.nixpkgs-unstable {
        inherit system overlays;
        config.allowUnfree = true;
        config.nvidia.acceptLicense = true;
        config.permittedInsecurePackages = [
          "electron-41.10.7"
        ];
        config.problems.handlers = {
          "gtk+".broken = "warn"; # or "ignore"
        };
      };

      pkgsLocal =
        if hasLocal then
          import inputs.nixpkgs-local {
            inherit system overlays;
            config.allowUnfree = true;
          }
        else
          null;
    in
    {
      _module.args = {
        inherit pkgs pkgsUnstable pkgsLocal;
      };

      legacyPackages = pkgs // {
        unstable = pkgsUnstable;
        local = pkgsLocal;
      };
    };
}
