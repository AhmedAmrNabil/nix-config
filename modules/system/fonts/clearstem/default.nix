{
  flake.nixosModules.clearstem =
    { pkgs, lib, ... }:
    let
      src = pkgs.fetchFromGitHub {
        owner = "aurora-silicon";
        repo = "clearstem";
        rev = "71b5a782a7308e774b6679647527a93caa5fa6e0";
        hash = "sha256-AjkLUtEq/TCulLjhhT91E4WhzbDs22K81wtr5+KPeZo=";
      };
      patch =
        pkg: file:
        pkg.overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [ "${src}/patches/${file}" ];
        });
      swap = pkg: file: {
        oldDependency = pkg;
        newDependency = patch pkg file;
      };

      replacements = [
        (swap pkgs.freetype "freetype2/0004-clearstem-stem-darkening-and-gamma.patch")
        (swap pkgs.cairo "cairo/0001-clearstem-polarity-linear-glyph-gamma.patch")
        (swap pkgs.gtk4 "gtk4/0001-clearstem-gsk-polarity-text-gamma.patch")
      ];
    in
    {
      system.replaceDependencies.replacements = replacements;
      system.extraDependencies = map (r: r.newDependency) replacements;

      environment.sessionVariables = {
        CLEARSTEM_MODE = "coretext";
        CLEARSTEM_DARKEN = "1";
        FREETYPE_PROPERTIES = "truetype:no-stem-darkening=0 cff:no-stem-darkening=0 autofitter:no-stem-darkening=0";
        QML_DISABLE_DISTANCEFIELD = "1";
        QT_SCALE_FACTOR_ROUNDING_POLICY = "PassThrough";
      };

      fonts.fontconfig = {
        antialias = lib.mkForce true;
        hinting.enable = lib.mkForce false;
        subpixel.rgba = lib.mkForce "none";
      };
    };
}
