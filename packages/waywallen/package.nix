{
  lib,
  symlinkJoin,
  fetchFromGitHub,
  lito,
  llvmPackages_22,
  pkg-config,
  cmake,
  ninja,
  protobuf,
  cargo,
  rustc,
  glslang,
  makeWrapper,
  wrapGAppsHook4,
  autoPatchelfHook,
  libpulseaudio,
  wayland,
  wayland-protocols,
  wayland-scanner,
  ffmpeg-headless,
  libgbm,
  libva,
  fontconfig,
  freetype,
  harfbuzz,
  expat,
  icu,
  openssl,
  libjxl,
  lua5_5,
  sqlite,
  zstd,
  vulkan-loader,
  vulkan-headers,
  libGL,
  libxkbcommon,
  libxcb,
  libx11,
  libxext,
  libxrender,
  libxi,
  webkitgtk_6_0,
  gtk4,
  glib-networking,
  gsettings-desktop-schemas,
}:

llvmPackages_22.stdenv.mkDerivation (finalAttrs: {
  pname = "waywallen";
  version = "0.7.2";

  outputs = [
    "out"
    "bridge"
  ];
  outputDev = "bridge";
  propagatedBuildOutputs = [ ];

  src = fetchFromGitHub {
    owner = "waywallen";
    repo = "waywallen";
    tag = "v${finalAttrs.version}";
    hash = "sha256-ZJWBz+/FVmQhckdyLM4Zfn/WRWw6DpoRwk6mXR6jrSM=";
  };

  litoDeps = lito.fetchDeps {
    inherit (finalAttrs) pname version src;
    withCargo = true;
    hash = "sha256-+uXZWzQVpiko5FWskLLy1+HHNT8A6mmLSs6qLjZznFQ=";
  };

  nativeBuildInputs = [
    lito.configHook
    lito.installHook
    pkg-config
    cmake
    ninja
    protobuf
    cargo
    rustc
    glslang
    wayland-scanner
    makeWrapper
    wrapGAppsHook4
    autoPatchelfHook
  ];

  buildInputs = [
    libpulseaudio
    wayland
    wayland-protocols
    ffmpeg-headless
    libgbm
    libva
    fontconfig
    freetype
    harfbuzz
    expat
    icu
    openssl
    libjxl
    lua5_5
    sqlite
    zstd
    vulkan-loader
    vulkan-headers
    libGL
    libxkbcommon
    libxcb
    libx11
    libxext
    libxrender
    libxi
    webkitgtk_6_0
    gtk4
    glib-networking
    gsettings-desktop-schemas
  ];

  dontWrapGApps = true;
  dontBuild = true;

  env = {
    LIBSQLITE3_SYS_USE_PKG_CONFIG = 1;
    ZSTD_SYS_USE_PKG_CONFIG = 1;
  };

  # lito's release profile defaults to strip = none; strip unneeded local symbols
  # in fixupPhase while preserving dynamic symbols needed by dlopen / bridge links.
  stripDebugFlags = [ "--strip-unneeded" ];

  appendRunpaths = [
    "${placeholder "bridge"}/lib"
  ];

  # Libraries loaded dynamically via dlopen at runtime (Vulkan, OpenGL/EGL, Wayland, X11, audio, VA-API, WebKitGTK 6.0 / GTK 4).
  runtimeDependencies = map lib.getLib [
    vulkan-loader
    libGL
    wayland
    libgbm
    libva
    libpulseaudio
    libxkbcommon
    libxcb
    libx11
    libxext
    libxrender
    libxi
    ffmpeg-headless
    webkitgtk_6_0
    gtk4
  ];

  hardeningDisable = [ "fortify" ];

  # Allow bare single-component PATH names (e.g. WAYWALLEN_LAUNCHER=waywallen)
  # in XDG autostart entries instead of hardcoding /nix/store paths.
  postPatch = ''
    substituteInPlace src/system/autostart/desktop.rs \
      --replace-fail 'if !path.is_absolute()' 'if (!path.is_absolute() && path.components().count() != 1)'
  '';

  postInstall = ''
    mkdir -p "$bridge/lib"
    mv "$out/lib/libwaywallen-bridge.so" "$bridge/lib/"
    rm -f "$out/bin/waywallen-i18n"
  '';

  preFixup = ''
    addAutoPatchelfSearchPath "$bridge/lib"
  '';

  postFixup = ''
    wrapProgram "$out/bin/waywallen" \
      --set-default WAYWALLEN_LAUNCHER waywallen
    wrapProgram "$out/bin/waywallen-web-helper" \
      "''${gappsWrapperArgs[@]}"
  '';

  doCheck = false;

  passthru = {
    withPlugins =
      plugins:
      symlinkJoin {
        pname = "${finalAttrs.pname}-with-plugins";
        inherit (finalAttrs) version meta;
        paths = [ finalAttrs.finalPackage ];
        nativeBuildInputs = [ makeWrapper ];
        postBuild = ''
          rm "$out/bin/waywallen"
          makeWrapper "${lib.getExe finalAttrs.finalPackage}" "$out/bin/waywallen" \
            ${lib.concatMapStringsSep " \\\n            " (
              p: ''--add-flags "--plugin ${p}/share/waywallen"''
            ) plugins}
        '';
      };
  };

  meta = with lib; {
    description = "Wallpaper Manager for Linux";
    homepage = "https://github.com/waywallen/waywallen";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "waywallen";
  };
})
