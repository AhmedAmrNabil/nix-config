{ inputs, ... }:
{
  flake.nixosModules.steam =
    {
      pkgs,
      ...
    }:
    let
      pkgs2511 = inputs.nixpkgs-2511.legacyPackages.${pkgs.stdenv.hostPlatform.system};

      # steamrt4 ships glibc 2.41 and compiles libSDL3 without libusb, while nixpkgs
      # 26.11+ sdl3 requires a newer glibc. Pull nixos-25.11's libusb-enabled sdl3
      # (GLIBC_2.38) and patch its RPATH so steamrt4 uses /usr/lib/x86_64-linux-gnu
      # while host steam-launch-wrapper falls back to the GC-rooted Nix store deps.
      steamSdl3Libusb =
        pkgs.runCommand "steam-sdl3-libusb"
          {
            nativeBuildInputs = [ pkgs.patchelf ];
          }
          ''
            mkdir -p "$out/lib"
            cp -L "${pkgs2511.sdl3.lib}/lib/libSDL3.so.0" "$out/lib/libSDL3.so.0"
            cp -L "${pkgs2511.libjack2}/lib/libjack.so.0" "$out/lib/libjack.so.0"
            chmod 755 "$out/lib/libSDL3.so.0" "$out/lib/libjack.so.0"

            SDL_RPATH=$(patchelf --print-rpath "${pkgs2511.sdl3.lib}/lib/libSDL3.so.0" | tr ':' '\n' | grep -v 'glibc' | paste -sd:)
            JACK_RPATH=$(patchelf --print-rpath "${pkgs2511.libjack2}/lib/libjack.so.0" | tr ':' '\n' | grep -v 'glibc' | paste -sd:)

            patchelf --set-rpath "\$ORIGIN:/usr/lib/x86_64-linux-gnu:$SDL_RPATH" "$out/lib/libSDL3.so.0"
            patchelf --set-rpath "\$ORIGIN:/usr/lib/x86_64-linux-gnu:$JACK_RPATH" "$out/lib/libjack.so.0"
          '';

      # Steam launch wrapper for Proton WGI 4-motor trigger rumble: `proton-wgi %command%`
      protonWgi = pkgs.writeShellScriptBin "proton-wgi" ''
        export PRESSURE_VESSEL_FILESYSTEMS_RO="${steamSdl3Libusb}''${PRESSURE_VESSEL_FILESYSTEMS_RO:+:$PRESSURE_VESSEL_FILESYSTEMS_RO}"
        export LD_PRELOAD="${steamSdl3Libusb}/lib/libSDL3.so.0''${LD_PRELOAD:+:$LD_PRELOAD}"
        export SDL_HIDAPI_LIBUSB=1
        export SDL_HIDAPI_LIBUSB_WHITELIST=0
        export SDL_JOYSTICK_HIDAPI=1
        export SDL_JOYSTICK_HIDAPI_XBOX=1
        export SDL_JOYSTICK_HIDAPI_XBOX_ONE=1
        exec "$@"
      '';

    # 
    in
    {
      programs.gamemode.enable = true;
      programs.steam = {
        enable = true;
        package = pkgs.steam.override {
          extraPkgs = (
            pkgs:
            (with pkgs; [
              gamemode
            ])
            ++ [
              protonWgi
            ]
          );
        };
        remotePlay.openFirewall = true;
        dedicatedServer.openFirewall = true;
        gamescopeSession.enable = true;
      };

      environment.systemPackages = with pkgs; [
        mangohud
        gamescope-wsi
        protonup-qt
      ];
    };
}
