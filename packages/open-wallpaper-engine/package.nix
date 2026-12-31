{
  lib,
  fetchFromGitHub,
  lito,
  waywallen,
  llvmPackages_22,
  pkg-config,
  cmake,
  ninja,
  glslang,
  wayland-scanner,
  autoPatchelfHook,
  # Scene / Vulkan / audio / media deps
  vulkan-loader,
  vulkan-headers,
  libGL,
  libdrm,
  libgbm,
  libva,
  ffmpeg-headless,
  lz4,
  openal,
  freetype,
  harfbuzz,
  fontconfig,
  expat,
  libpulseaudio,
  # Wayland / X11 / CEF deps
  wayland,
  libxkbcommon,
  libxcb,
  libx11,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxrandr,
  libxrender,
  libxscrnsaver,
  libxi,
  libxtst,
  libxshmfence,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  glib,
  gtk3,
  nspr,
  nss,
  pango,
  pciutils,
  systemdLibs,
}:

llvmPackages_22.stdenv.mkDerivation (finalAttrs: {
  pname = "open-wallpaper-engine";
  version = "0.4.3";

  src = fetchFromGitHub {
    owner = "waywallen";
    repo = "open-wallpaper-engine";
    tag = "v${finalAttrs.version}";
    hash = "sha256-eI2+3vDw6+KLvtA5ItdUw+S+Y8K+9NbpE1y6Lju4ZB0=";
  };

  litoDeps = lito.fetchDeps {
    inherit (finalAttrs) pname version src;
    hash = "sha256-YVrd0PKbMqVXu7/2D/71pYcbk4Ek4nKNCEuXVwJ2rlE=";
  };

  nativeBuildInputs = [
    lito.configHook
    lito.installHook
    llvmPackages_22.clang-tools
    pkg-config
    cmake
    ninja
    glslang
    wayland-scanner
    autoPatchelfHook
  ];

  buildInputs = [
    waywallen.bridge
    vulkan-loader
    vulkan-headers
    libGL
    libdrm
    libgbm
    libva
    ffmpeg-headless
    lz4
    openal
    freetype
    harfbuzz
    fontconfig
    expat
    libpulseaudio
    wayland
    libxkbcommon
    libxcb
    libx11
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    libxrender
    libxscrnsaver
    libxi
    libxtst
    libxshmfence
    alsa-lib
    at-spi2-atk
    at-spi2-core
    cairo
    cups
    dbus
    glib
    gtk3
    nspr
    nss
    pango
    systemdLibs
  ];

  dontBuild = true;

  litoFlags = [
    "-p"
    "owe-waywallen-plugin"
  ];

  # Strip unneeded local symbols in fixupPhase while preserving dynamic symbols.
  stripDebugFlags = [ "--strip-unneeded" ];

  appendRunpaths = [
    "$ORIGIN"
    "${waywallen.bridge}/lib"
  ]
  ++ map (p: "${lib.getLib p}/lib") finalAttrs.runtimeDependencies;

  # Libraries loaded dynamically via dlopen at runtime (Vulkan, OpenGL/EGL, Wayland, X11, OpenAL, VA-API, CEF).
  # Also added to appendRunpaths so dlopen() calls inside libcef.so (e.g. ANGLE loading libEGL.so.1) find them.
  runtimeDependencies = map lib.getLib [
    waywallen.bridge
    vulkan-loader
    libGL
    libdrm
    libgbm
    libva
    ffmpeg-headless
    openal
    libpulseaudio
    wayland
    libxkbcommon
    libxcb
    libx11
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    libxrender
    libxscrnsaver
    libxi
    libxtst
    libxshmfence
    alsa-lib
    gtk3
    nss
    nspr
    dbus
    cups
    pciutils
    systemdLibs
  ];

  hardeningDisable = [ "fortify" ];
  NIX_CFLAGS_COMPILE = "-Wno-unused-command-line-argument";

  preFixup = ''
    addAutoPatchelfSearchPath "$out/bin/weweb"
  '';

  doCheck = false;

  meta = with lib; {
    description = "Open-source Wallpaper Engine scene and web plugin for Waywallen";
    homepage = "https://github.com/waywallen/open-wallpaper-engine";
    license = licenses.gpl2Only;
    platforms = platforms.linux;
    mainProgram = "owe-scene";
  };
})
