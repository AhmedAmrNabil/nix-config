{
  lib,
  mkKdeDerivation,
  replaceVars,
  sshfs,
  qtbase,
  qtmultimedia,
  pkg-config,
  wayland,
  wayland-protocols,
  libei,
  libevdev,
  libfakekey,
  qtconnectivity,
  scrcpy,
  androidenv,
  fetchFromGitHub,
}:
let
  # use adb version that has mDNS support, which is required for this KDE Connect fork to work properly
  android-tools = androidenv.androidPkgs.platform-tools;
  scrcpy' = scrcpy.override { inherit android-tools; };
in
mkKdeDerivation {
  pname = "kdeconnect-kde";
  version = "28.08.2-unstable";

  src = fetchFromGitHub {
    owner = "youssefnoser";
    repo = "kdeconnect-kde";
    rev = "openapp";
    hash = "sha256-BW5o9VeC0sl+jh0XxI4dpRYwP5Z789tKf3CcPQruAwA=";
  };

  patches = [
    (replaceVars ./hardcode-sshfs-path.patch {
      sshfs = lib.getExe sshfs;
    })
  ];

  # Hardcoded as a QString, which is UTF-16 so Nix can't pick it up automatically
  postFixup = ''
    mkdir -p $out/nix-support
    echo "${sshfs}" > $out/nix-support/depends
  '';

  extraNativeBuildInputs = [ pkg-config ];
  extraBuildInputs = [
    qtconnectivity
    qtmultimedia
    wayland
    wayland-protocols
    libei
    libevdev
    libfakekey
  ];

  qtWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    "${lib.makeBinPath [
      android-tools
      scrcpy'
    ]}"
  ];

  extraCmakeFlags = [
    "-DQtWaylandScanner_EXECUTABLE=${qtbase}/libexec/qtwaylandscanner"
  ];
}
