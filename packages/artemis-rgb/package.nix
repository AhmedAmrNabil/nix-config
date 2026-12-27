{
  lib,
  stdenv,
  callPackage,
  buildDotnetModule,
  fetchFromGitHub,
  dotnetCorePackages,
  copyDesktopItems,
  makeDesktopItem,
  fontconfig,
  freetype,
  hidapi,
  krb5,
  libGL,
  libx11,
  libxcursor,
  libxext,
  libxi,
  libxrandr,
  libxkbcommon,
  wayland,
  dbus,
  udev,
  openssl,
  vulkan-loader,
  xdg-utils,
  zlib,
  withPlugins ? true,
}:

let
  plugins = callPackage ./plugins.nix { };
in
buildDotnetModule (finalAttrs: {
  pname = "artemis-rgb";
  version = "1.2026.1127.3";

  src = fetchFromGitHub {
    owner = "Artemis-RGB";
    repo = "Artemis";
    rev = "30eb23f302765cf643c886f7c95de9c15307f164";
    hash = "sha256-ACNsNWnlcIm+XrSRL/SQ8mk+nXxKtNZrlCLu9112FPo=";
  };

  strictDeps = true;
  __structuredAttrs = true;

  dotnet-sdk = dotnetCorePackages.sdk_10_0;
  dotnet-runtime = dotnetCorePackages.runtime_10_0;

  # StrawberryShake.Server's code generator tool targets net9.0
  env.DOTNET_ROLL_FORWARD = "Major";

  projectFile = "src/Artemis.UI.Linux/Artemis.UI.Linux.csproj";
  nugetDeps = ./deps.json;

  executables = [ "Artemis.UI.Linux" ];

  patches = [
    ./bundled-plugins.patch
  ];

  postPatch = ''
    # Disable self-updater by default since the installation lives in the read-only Nix store.
    substituteInPlace src/Artemis.UI/Services/Updating/UpdateService.cs \
      --replace-fail 'settingsService.GetSetting("UI.Updating.AutoCheck", true);' \
                     'settingsService.GetSetting("UI.Updating.AutoCheck", false);' \
      --replace-fail 'settingsService.GetSetting("UI.Updating.AutoInstall", true);' \
                     'settingsService.GetSetting("UI.Updating.AutoInstall", false);'
  '';

  nativeBuildInputs = [
    copyDesktopItems
  ];

  runtimeDeps = [
    stdenv.cc.cc.lib
    dbus
    fontconfig
    freetype
    hidapi
    krb5
    libGL
    libx11
    libxcursor
    libxext
    libxi
    libxrandr
    libxkbcommon
    openssl
    udev
    vulkan-loader
    wayland
    zlib
  ];

  makeWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [ xdg-utils ])
  ];

  postInstall = ''
    for size in 16x16 32x32 48x48 64x64 128x128 256x256; do
      install -Dm444 "src/Artemis.UI.Linux/Icons/$size/apps/artemis.png" \
        "$out/share/icons/hicolor/$size/apps/artemis.png"
    done
  ''
  + lib.optionalString withPlugins ''
    mkdir -p "$out/lib/artemis-rgb/Plugins"
    for pluginDir in "${plugins}/lib/artemis-rgb/Plugins"/*; do
      ln -s "$pluginDir" "$out/lib/artemis-rgb/Plugins/$(basename "$pluginDir")"
    done
  '';

  postFixup = ''
    mv "$out/bin/Artemis.UI.Linux" "$out/bin/artemis-rgb"
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "artemis-rgb";
      desktopName = "Artemis";
      comment = "Unified RGB lighting platform";
      exec = finalAttrs.meta.mainProgram;
      icon = "artemis";
      categories = [
        "Settings"
        "HardwareSettings"
      ];
      keywords = [
        "rgb"
        "lighting"
        "openrgb"
        "leds"
        "artemis"
      ];
      startupNotify = true;
      startupWMClass = "Artemis.UI.Linux";
    })
  ];

  passthru = {
    inherit plugins;
  };

  meta = {
    description = "Advanced unified RGB lighting platform";
    homepage = "https://artemis-rgb.com/";
    license = {
      fullName = "PolyForm Noncommercial License 1.0.0";
      shortName = "polyform-noncommercial-1.0.0";
      url = "https://polyformproject.org/licenses/noncommercial/1.0.0";
      free = false;
    };
    maintainers = with lib.maintainers; [ AhmedAmr ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "artemis-rgb";
  };
})
