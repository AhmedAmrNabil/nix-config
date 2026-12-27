let
  scrcpyCameraIdx = 2;
in
{
  flake.nixosModules.scrcpy = {
    hardware.v4l2loopback = {
      enable = true;
      devices = {
        "scrcpy-cam" = {
          name = "scrcpy Cam";
          index = scrcpyCameraIdx;
        };
      };
    };
  };

  flake.homeModules.scrcpy =
    {
      pkgs,
      ...
    }:
    let
      android-tools = pkgs.androidenv.androidPkgs.platform-tools;
      scrcpy = pkgs.scrcpy.override { inherit android-tools; };
    in
    {
      home.packages = [
        scrcpy
        (pkgs.writeShellScriptBin "start-scrcpy-camera" ''
          #bash
          exec ${scrcpy}/bin/scrcpy \
            --video-source=camera \
            --v4l2-sink=/dev/video${toString scrcpyCameraIdx} \
            --camera-id=0 \
            --camera-size=1280x720 \
            --no-audio \
            --no-audio-playback "$@"
        '')
      ];
    };
}
