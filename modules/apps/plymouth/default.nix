{
  flake.nixosModules.plymouth =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      boot.plymouth = {
        enable = true;
        logo = "${pkgs.nixos-icons}/share/icons/hicolor/64x64/apps/nix-snowflake-white.png";
        extraConfig = ''
          DeviceScale=1
        '';
      };

      boot.kernelParams = [
        "quiet"
        "plymouth.use-simpledrm"
      ];

      # Keep the last splash frame on screen until the display manager/compositor takes over
      # instead of dropping back to fbcon/tty1 text before KDE starts.
      systemd.services.plymouth-quit.serviceConfig.ExecStart = [
        ""
        "-${lib.getExe' config.boot.plymouth.package "plymouth"} quit --retain-splash"
      ];
    };
}
