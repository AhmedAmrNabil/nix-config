{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
  pkg-config,
  gettext,
  wrapGAppsHook4,
  glib,
  gtk4,
  libadwaita,
  adwaita-icon-theme,
  sdl3,
  libevdev,
  udev,
  pipewire,
  desktop-file-utils,
  appstream,
  dbus,
  nix-update-script,
  withPipewire ? true,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "haptika";
  version = "2.0.0";

  src = fetchFromGitHub {
    owner = "Gabriel2Silva";
    repo = "Haptika";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Cne/iV304YJmt+yftpVbNjqJUfrcJJmgiF0bd4pgrAo=";
  };

  strictDeps = true;
  __structuredAttrs = true;

  postPatch = lib.optionalString finalAttrs.finalPackage.doCheck ''
    substituteInPlace tests/test_inputplumber_monitor.c \
      --replace-fail '"--session"' '"--config-file=${dbus}/share/dbus-1/session.conf"'
  '';

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    gettext
    glib
    gtk4
    wrapGAppsHook4
  ];

  buildInputs = [
    glib
    gtk4
    libadwaita
    adwaita-icon-theme
    sdl3
    libevdev
    udev
  ]
  ++ lib.optionals withPipewire [
    pipewire
  ];

  mesonFlags = [
    (lib.mesonEnable "pipewire" withPipewire)
  ];

  doCheck = true;

  nativeCheckInputs = [
    desktop-file-utils
    appstream
    dbus
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Linux gamepad tester built with GTK 4, Libadwaita, and SDL3";
    homepage = "https://github.com/Gabriel2Silva/Haptika";
    license = with lib.licenses; [
      gpl3Plus
      ofl
    ];
    mainProgram = "haptika";
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ AhmedAmr ];
  };
})
