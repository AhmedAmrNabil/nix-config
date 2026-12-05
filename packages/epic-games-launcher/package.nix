{
  lib,
  appimageTools,
  fetchurl,
}:
let
  pname = "epic-games-launcher";
  version = "0.129.0";

  src = fetchurl {
    name = "EpicGamesLauncher-x86_64-5d01cb1f2b8f4e768ad1967b25bba3d1.AppImage";
    url = "https://launcher-public-service-prod06.ol.epicgames.com/launcher/api/installer/download/EpicGamesLauncher-x86_64.AppImage";
    hash = "sha256-GNbM//lMC7ZaT5/EJAAeZCNjii0IC41T+TkiknMdBYo=";
  };

  appimageContents = appimageTools.extract {
    inherit pname version src;
  };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraPkgs =
    pkgs: with pkgs; [
      colord
      dbus
      glib.bin
      gnutls.out
      libgpg-error
      python3
    ];

  extraBwrapArgs = [
    "--setenv EGL_DISABLE_SELF_UPDATE 1"
  ];

  extraInstallCommands = ''
    install -Dm444 ${appimageContents}/usr/share/applications/epic-games-launcher.desktop \
      $out/share/applications/epic-games-launcher.desktop
    substituteInPlace $out/share/applications/epic-games-launcher.desktop \
      --replace-fail "Exec=EpicGamesLauncher" "Exec=${pname}"

    mkdir -p $out/share/icons
    cp -r --no-preserve=mode ${appimageContents}/usr/share/icons/* $out/share/icons/
  '';

  meta = {
    description = "Epic Games Launcher";
    homepage = "https://store.epicgames.com/";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = pname;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
