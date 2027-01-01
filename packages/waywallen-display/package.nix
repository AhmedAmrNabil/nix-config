{
  lib,
  stdenv,
  fetchFromGitHub,
  nix-update-script,
  cmake,
  ninja,
  pkg-config,
  gettext,
  libGL,
  vulkan-headers,
  vulkan-loader,
  qt6,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "waywallen-display";
  version = "0.4.10";

  src = fetchFromGitHub {
    owner = "waywallen";
    repo = "waywallen-display";
    tag = "v${finalAttrs.version}";
    hash = "sha256-dd6mn6HZI000NVIyL87jQJrYUt2IdtiTrTzIUa4cOdI=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    gettext
  ];

  buildInputs = [
    libGL
    vulkan-headers
    vulkan-loader
    qt6.qtbase
    qt6.qtdeclarative
  ];

  dontWrapQtApps = true;

  cmakeFlags = [
    (lib.cmakeBool "WAYWALLEN_DISPLAY_WITH_EGL" true)
    (lib.cmakeBool "WAYWALLEN_DISPLAY_WITH_VULKAN" true)
    (lib.cmakeBool "WAYWALLEN_DISPLAY_PLUGIN_QML" true)
    (lib.cmakeFeature "QML_INSTALL_DIR" "${placeholder "out"}/${qt6.qtbase.qtQmlPrefix}")
  ];

  postInstall = ''
    cmake --install . --component kde_extension --prefix "$out/share/plasma/wallpapers"
  '';

  postFixup = ''
    # Backends resolve libEGL.so.1, libGLESv2.so.2, and libvulkan.so.1 via dlopen at runtime.
    rpath="${
      lib.makeLibraryPath [
        libGL
        vulkan-loader
      ]
    }"
    for so in \
      "$out"/lib/libwaywallen_display.so* \
      "$out/${qt6.qtbase.qtQmlPrefix}"/Waywallen/Display/*.so; do
      if [ -f "$so" ] && [ ! -L "$so" ]; then
        patchelf --add-rpath "$rpath" "$so"
      fi
    done
  '';

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "Desktop display integration and KDE Plasma 6 wallpaper plugin for waywallen";
    homepage = "https://github.com/waywallen/waywallen-display";
    license = with licenses; [
      mit
      gpl2Plus
    ];
    platforms = platforms.linux;
  };
})
