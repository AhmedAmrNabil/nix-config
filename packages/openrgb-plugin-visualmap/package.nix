{
  lib,
  stdenv,
  fetchFromGitLab,
  pkg-config,
  qt6,
}:

stdenv.mkDerivation {
  pname = "openrgb-plugin-visual-map";
  version = "1.0-unstable-2026-10-12";

  src = fetchFromGitLab {
    owner = "OpenRGBDevelopers";
    repo = "OpenRGBVisualMapPlugin";
    rev = "72c1f5603d5fd13789f5f4762c8da7f02709da32";
    fetchSubmodules = true;
    hash = "sha256-Zo+60EVuia0KUGD8fLOR7cySu9GYDrClPTZA3j/07B4=";
  };

  nativeBuildInputs = [
    pkg-config
    qt6.qmake
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
  ];

  dontWrapQtApps = true;

  qmakeFlags = [
    "PREFIX=${placeholder "out"}"
  ];

  meta = {
    description = "OpenRGB plugin to group and organize devices on a spatial map";
    homepage = "https://gitlab.com/OpenRGBDevelopers/OpenRGBVisualMapPlugin";
    license = lib.licenses.gpl2Plus;
    platforms = lib.platforms.linux;
  };
}
