{
  lib,
  stdenv,
  fetchFromGitLab,
  pkg-config,
  qt6Packages,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "openrgb-plugin-visualmap";
  version = "1.0";

  src = fetchFromGitLab {
    owner = "OpenRGBDevelopers";
    repo = "OpenRGBVisualMapPlugin";
    tag = "release_${finalAttrs.version}";
    hash = "sha256-3gkshCvoOfneLO8IlXRGAxie+r6BYH+Tmrz6A5vkZgo=";
    fetchSubmodules = true;
  };

  nativeBuildInputs = [
    pkg-config
    qt6Packages.qmake
    qt6Packages.wrapQtAppsHook
  ];

  buildInputs = [
    qt6Packages.qtbase
  ];

  meta = {
    description = "OpenRGB plugin to group and organize devices on a spatial map";
    homepage = "https://gitlab.com/OpenRGBDevelopers/OpenRGBVisualMapPlugin";
    license = lib.licenses.gpl2Plus;
    platforms = lib.platforms.linux;
  };
})
