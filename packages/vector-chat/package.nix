{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  wrapGAppsHook4,
  glib-networking,
  openssl,
  webkitgtk_4_1,
  libayatana-appindicator,
  alsa-lib,
  librsvg,
  gst_all_1,
  cmake,
  clang,
  nasm,
  vulkan-headers,
  shaderc,
  spirv-headers,
  llvmPackages,
  vulkan-loader,
  zstd,
  ffmpeg,
  libxkbcommon,
  wayland,
  libxcb,
  libx11,
  fontconfig,
  freetype,
  gtk3,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "vector-chat";
  version = "0.6.0-26";

  src = fetchFromGitHub {
    owner = "VectorPrivacy";
    repo = "Vector";
    rev = "v${finalAttrs.version}";
    hash = "sha256-YW0C8moue/my0ac1DFIJW+G0uCknLF81bT4+nD/yb9E=";
  };

  cargoHash = "sha256-HB5bObHGFB3AGle0Kwdn72DSypm0JA52rXiRE4sMOVc=";

  cargoRoot = "crates/vector-app";
  buildAndTestSubdir = finalAttrs.cargoRoot;

  nativeBuildInputs = [
    pkg-config
    nasm
    cmake
    clang
    vulkan-headers
    shaderc
    spirv-headers

    wrapGAppsHook4
  ];

  buildInputs = [
    glib-networking
    openssl
    webkitgtk_4_1
    libayatana-appindicator
    gtk3

    alsa-lib
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    librsvg

    zstd
    ffmpeg
    libxkbcommon
    wayland
    libxcb
    libx11
    fontconfig
    freetype
    vulkan-loader
  ];

  env = {
    # Required for whisper-rs bindgen
    LIBCLANG_PATH = "${llvmPackages.libclang.lib}/lib";
    # Vulkan support for whisper-rs
    VULKAN_SDK = "${vulkan-headers}";
  };

  # skipping docs tests
  cargoTestFlags = [
    "--tests"
  ];

  meta = {
    description = "Private, encrypted Nostr messenger";
    homepage = "https://github.com/VectorPrivacy/Vector";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "vector-app";
  };
})
