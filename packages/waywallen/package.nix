{
  lib,
  stdenv,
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
  git,
  makeWrapper,
  wrapGAppsHook4,
  autoPatchelfHook,
  libpulseaudio,
  wayland,
  wayland-protocols,
  wayland-scanner,
  ffmpeg,
  libgbm,
  libva,
  fontconfig,
  freetype,
  harfbuzz,
  expat,
  icu,
  openssl,
  dav1d,
  lz4,
  libjxl,
  zlib,
  openal,
  vulkan-loader,
  vulkan-headers,
  libGL,
  libxkbcommon,
  libxcb,
  libx11,
  libxext,
  libxrender,
  libxi,
  pipewire,
  webkitgtk_6_0,
  gtk4,
  glib-networking,
  gsettings-desktop-schemas,
}:

let
  llvmPkgs = llvmPackages_22;
  inherit (lito) llvmSdk;
in
llvmPkgs.stdenv.mkDerivation (finalAttrs: {
  pname = "waywallen";
  version = "0.7.2";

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
    lito
    pkg-config
    cmake
    ninja
    protobuf
    cargo
    rustc
    glslang
    git
    wayland-scanner
    makeWrapper
    wrapGAppsHook4
    autoPatchelfHook
    llvmPkgs.lld
    llvmPkgs.llvm
  ];

  buildInputs = [
    libpulseaudio
    wayland
    wayland-protocols
    ffmpeg
    libgbm
    libva
    fontconfig
    freetype
    harfbuzz
    expat
    icu
    openssl
    dav1d
    lz4
    libjxl
    zlib
    openal
    vulkan-loader
    vulkan-headers
    libGL
    libxkbcommon
    libxcb
    libx11
    libxext
    libxrender
    libxi
    pipewire
    webkitgtk_6_0
    gtk4
    glib-networking
    gsettings-desktop-schemas
    stdenv.cc.cc.lib
    llvmPkgs.libclang.dev
    llvmPkgs.llvm.dev
  ];

  dontUseCmakeConfigure = true;
  dontUseNinjaBuild = true;
  dontUseNinjaInstall = true;
  dontWrapGApps = true;

  appendRunpaths = [
    "${placeholder "out"}/lib"
  ];

  # Libraries loaded dynamically via dlopen at runtime (Vulkan, OpenGL/EGL, Wayland, X11, audio, VA-API, WebKitGTK 6.0 / GTK 4).
  runtimeDependencies = map lib.getLib [
    vulkan-loader
    libGL
    wayland
    libgbm
    libva
    libpulseaudio
    pipewire
    libxkbcommon
    libxcb
    libx11
    libxext
    libxrender
    libxi
    openal
    ffmpeg
    webkitgtk_6_0
    gtk4
  ];

  hardeningDisable = [ "fortify" ];

  buildPhase = ''
    runHook preBuild

    export HOME="$TMPDIR/home"
    export XDG_DATA_HOME="$TMPDIR/xdg-data"
    export XDG_CACHE_HOME="$TMPDIR/xdg-cache"
    export CARGO_HOME="$TMPDIR/cargo-home"
    mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$CARGO_HOME"

    export LITO_ALLOWED_ROOTS="/nix/store"
    export LIBCLANG_PATH="${llvmPkgs.libclang.lib}/lib"
    export LD_LIBRARY_PATH="${lib.makeLibraryPath finalAttrs.buildInputs}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export PATH="$PATH:${llvmPkgs.clang-unwrapped}/bin"
    git config --global --add safe.directory '*'

    # Stage the source bundle in $TMPDIR:
    # 1. Copy `v1/git` so compiled source locations do not retain a runtime
    #    store reference to the full `litoDeps` FOD.
    # 2. Work around Cargo resolving `directory = "vendor"` in `--config <hash>/config.toml`
    #    relative to `dirname(dirname(config.toml))` (`v1/cargo/vendor`).
    mkdir -p "$TMPDIR/source-bundle/v1/cargo"
    for entry in "$litoDeps/v1"/*; do
      name=$(basename "$entry")
      case "$name" in
        cargo) continue ;;
        git) cp -r --no-preserve=mode "$entry" "$TMPDIR/source-bundle/v1/git" ;;
        *) ln -s "$entry" "$TMPDIR/source-bundle/v1/$name" ;;
      esac
    done
    for entry in "$litoDeps/v1/cargo"/*; do
      ln -s "$entry" "$TMPDIR/source-bundle/v1/cargo/$(basename "$entry")"
      ln -s "$entry/vendor" "$TMPDIR/source-bundle/v1/cargo/vendor"
    done

    lito build \
      --no-config \
      --frozen \
      --use-env-flags \
      --profile release \
      --source-bundle "$TMPDIR/source-bundle" \
      -c "packages.luato.features=['vendored']" \
      -c "toolchain.cc='${llvmSdk}/bin/clang'" \
      -c "toolchain.cxx='${llvmSdk}/bin/clang++'" \
      -c "toolchain.ar='${llvmSdk}/bin/llvm-ar'" \
      -c "toolchain.ld='${llvmSdk}/bin/ld.lld'" \
      -j "$NIX_BUILD_CORES"

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    lito install \
      --no-config \
      --frozen \
      --use-env-flags \
      --profile release \
      --source-bundle "$TMPDIR/source-bundle" \
      -c "packages.luato.features=['vendored']" \
      -c "toolchain.cc='${llvmSdk}/bin/clang'" \
      -c "toolchain.cxx='${llvmSdk}/bin/clang++'" \
      -c "toolchain.ar='${llvmSdk}/bin/llvm-ar'" \
      -c "toolchain.ld='${llvmSdk}/bin/ld.lld'" \
      --prefix "$out" \
      -j "$NIX_BUILD_CORES"

    runHook postInstall
  '';

  postFixup = ''
    wrapProgram "$out/bin/waywallen-web-helper" \
      "''${gappsWrapperArgs[@]}"
  '';

  doCheck = false;

  passthru = {
    withPlugins =
      plugins:
      symlinkJoin {
        pname = "${finalAttrs.pname}-with-plugins";
        inherit (finalAttrs) version;
        paths = [ finalAttrs.finalPackage ];
        nativeBuildInputs = [ makeWrapper ];
        postBuild = ''
          rm "$out/bin/waywallen"
          makeWrapper "${finalAttrs.finalPackage}/bin/waywallen" "$out/bin/waywallen" \
            ${lib.concatMapStringsSep " \\\n            " (
              p: ''--add-flags "--plugin ${p}/share/waywallen"''
            ) plugins}
        '';
        inherit (finalAttrs) meta;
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
