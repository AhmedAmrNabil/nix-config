{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  alsa-lib,
  openssl,
  vulkan-loader,
  wayland,
  libxkbcommon,
  libx11,
  libxcursor,
  libxi,
  libxcb,
  coreutils,
  imagemagick,
  makeFontsConf,
  nix-update-script,
}:
let
  runtimeLibs = [
    vulkan-loader
    wayland
    libxkbcommon
    libx11
    libxcursor
    libxi
    libxcb
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "mystify";
  version = "0.10.3";

  src = fetchFromGitHub {
    owner = "Angelydapeely56";
    repo = "Mystify";
    tag = "v${finalAttrs.version}";
    hash = "sha256-EPZzbld+pSZCNQRFGLG6yMLBAmQrutU4clnJbtLbmIE=";
  };

  cargoHash = "sha256-+D5eWqQAjwlOBok94wRSI43nEDFja0NWL0Oi9Ne5cIE=";

  strictDeps = true;
  __structuredAttrs = true;

  patches = [
    ./0001-disable-updater.patch
    ./0002-sync-mpris-on-wake.patch
  ];

  postPatch = lib.optionalString finalAttrs.finalPackage.doCheck ''
    substituteInPlace crates/mystify/src/updater.rs \
      --replace-fail 'exec /bin/mv' 'exec ${lib.getExe' coreutils "mv"}' \
      --replace-fail 'format!("{}:/usr/bin:/bin", bin.display())' \
        'format!("{}:{}", bin.display(), std::env::var("PATH").unwrap_or_default())'
  '';

  nativeBuildInputs = [
    imagemagick
    pkg-config
  ];

  buildInputs = [
    alsa-lib
    openssl
  ];

  cargoBuildFlags = [
    "-p"
    "mystify"
  ];

  doCheck = true;

  # fix fontconfig not finding fonts in the sandbox
  preCheck = ''
    export FONTCONFIG_FILE="${makeFontsConf { fontDirectories = [ ]; }}"
  '';

  postInstall = ''
    # symlink Mystify binary to mystify for convenience
    ln -s Mystify $out/bin/mystify

    # install desktop file and icons
    install -Dm644 packaging/linux/mystify.desktop $out/share/applications/mystify.desktop
    install -Dm644 assets/logo-256.png $out/share/icons/hicolor/256x256/apps/mystify.png
    install -Dm644 assets/icon-64.png $out/share/icons/hicolor/64x64/apps/mystify.png

    # generate other sizes from the 256x256 logo
    for size in 16 24 32 48 128; do
      mkdir -p "$out/share/icons/hicolor/''${size}x''${size}/apps"
      magick assets/logo-256.png -resize "''${size}x''${size}" \
        "$out/share/icons/hicolor/''${size}x''${size}/apps/mystify.png"
    done
  '';

  postFixup = ''
    patchelf --add-rpath "${lib.makeLibraryPath runtimeLibs}" $out/bin/Mystify
  '';

  passthru = {
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Independent, GPU-rendered Spotify desktop client written in Rust";
    homepage = "https://github.com/Angelydapeely56/Mystify";
    changelog = "https://github.com/Angelydapeely56/Mystify/releases/tag/v${finalAttrs.version}";
    license = with lib.licenses; [
      mit
      # Bundled PlayPlay resources are CC BY-NC-SA 4.0 (non-commercial)
      cc-by-nc-sa-40
      # Bundled Unihan lyrics reading dictionary
      unicode-30
    ];
    mainProgram = "Mystify";
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ AhmedAmr ];
  };
})
