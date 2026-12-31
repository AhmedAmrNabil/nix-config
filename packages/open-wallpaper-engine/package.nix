{
  lib,
  stdenv,
  fetchFromGitHub,
  lito,
  waywallen,
  llvmPackages_22,
  pkg-config,
  cmake,
  ninja,
  glslang,
  git,
  wayland-scanner,
  autoPatchelfHook,
  # Scene / Vulkan / audio / media deps
  vulkan-loader,
  vulkan-headers,
  libGL,
  libdrm,
  libgbm,
  libva,
  ffmpeg,
  dav1d,
  lz4,
  libjxl,
  zlib,
  openal,
  freetype,
  harfbuzz,
  fontconfig,
  expat,
  icu,
  openssl,
  libpulseaudio,
  pipewire,
  # Wayland / X11 / CEF deps
  wayland,
  wayland-protocols,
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
  systemd,
}:

let
  llvmPkgs = llvmPackages_22;
  inherit (lito) llvmSdk;
in
llvmPkgs.stdenv.mkDerivation (finalAttrs: {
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
    lito
    pkg-config
    cmake
    ninja
    glslang
    git
    wayland-scanner
    autoPatchelfHook
    llvmPkgs.lld
    llvmPkgs.llvm
  ];

  buildInputs = [
    waywallen
    vulkan-loader
    vulkan-headers
    libGL
    libdrm
    libgbm
    libva
    ffmpeg
    dav1d
    lz4
    libjxl
    zlib
    openal
    freetype
    harfbuzz
    fontconfig
    expat
    icu
    openssl
    libpulseaudio
    pipewire
    wayland
    wayland-protocols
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
    systemd
    stdenv.cc.cc.lib
    llvmPkgs.libclang.dev
    llvmPkgs.llvm.dev
  ];

  dontUseCmakeConfigure = true;
  dontUseNinjaBuild = true;
  dontUseNinjaInstall = true;
  dontBuild = true;

  appendRunpaths = [
    "$ORIGIN"
    "${waywallen}/lib"
  ]
  ++ map (p: "${lib.getLib p}/lib") finalAttrs.runtimeDependencies;

  # Libraries loaded dynamically via dlopen at runtime (Vulkan, OpenGL/EGL, Wayland, X11, OpenAL, VA-API, CEF).
  # Also added to appendRunpaths so dlopen() calls inside libcef.so (e.g. ANGLE loading libEGL.so.1) find them.
  runtimeDependencies = map lib.getLib [
    waywallen
    vulkan-loader
    libGL
    libdrm
    libgbm
    libva
    ffmpeg
    openal
    libpulseaudio
    pipewire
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
    systemd
  ];

  hardeningDisable = [ "fortify" ];
  NIX_CFLAGS_COMPILE = "-Wno-unused-command-line-argument";

  installPhase = ''
    runHook preInstall

    export HOME="$TMPDIR/home"
    export XDG_DATA_HOME="$TMPDIR/xdg-data"
    export XDG_CACHE_HOME="$TMPDIR/xdg-cache"
    mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME"

    export LITO_ALLOWED_ROOTS="/nix/store"
    export LIBCLANG_PATH="${llvmPkgs.libclang.lib}/lib"
    export LD_LIBRARY_PATH="${lib.makeLibraryPath finalAttrs.buildInputs}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export PATH="$PATH:${llvmPkgs.clang-unwrapped}/bin"
    git config --global --add safe.directory '*'

    # Copy `v1/git` so compiled source locations do not retain a runtime
    # store reference to the full `litoDeps` FOD.
    mkdir -p "$TMPDIR/source-bundle/v1"
    for entry in "$litoDeps/v1"/*; do
      name=$(basename "$entry")
      case "$name" in
        git) cp -r --no-preserve=mode "$entry" "$TMPDIR/source-bundle/v1/git" ;;
        *) ln -s "$entry" "$TMPDIR/source-bundle/v1/$name" ;;
      esac
    done

    # Third-party CMake deps (CEF, glslang, Eigen, QuickJS) do not use C++20 modules;
    # disabling CMake 4's automatic module scan avoids clang-scan-deps missing Nix's
    # clang-wrapper system include flags when scanning libstdc++'s std.cc.
    cat > "$TMPDIR/cmake-wrapper" <<'EOF'
    #!${llvmPkgs.stdenv.shell}
    case "''${1:-}" in
      --build|--install|-E|--version|--help|--find-package)
        exec ${cmake}/bin/cmake "$@"
        ;;
      *)
        exec ${cmake}/bin/cmake -DCMAKE_CXX_SCAN_FOR_MODULES=OFF "$@"
        ;;
    esac
    EOF
    chmod +x "$TMPDIR/cmake-wrapper"

    lito install \
      -p owe-waywallen-plugin \
      --no-config \
      --frozen \
      --use-env-flags \
      --profile release \
      --source-bundle "$TMPDIR/source-bundle" \
      -c "toolchain.cc='${llvmSdk}/bin/clang'" \
      -c "toolchain.cxx='${llvmSdk}/bin/clang++'" \
      -c "toolchain.ar='${llvmSdk}/bin/llvm-ar'" \
      -c "toolchain.ld='${llvmSdk}/bin/ld.lld'" \
      -c "tools.cmake.executable='$TMPDIR/cmake-wrapper'" \
      --prefix "$out" \
      -j "$NIX_BUILD_CORES"

    runHook postInstall
  '';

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
