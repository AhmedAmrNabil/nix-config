{
  flake.homeModules.yorha =
    { pkgs, lib, ... }:
    let
      python = pkgs.python3.withPackages (ps: [ ps.pillow ]);
      yorha-helper = pkgs.writeShellApplication {
        name = "yorha-helper";
        runtimeInputs = [
          python
          pkgs.playerctl
          pkgs.wireplumber
          pkgs.rofi
          pkgs.kdePackages.kdialog
          pkgs.librsvg
          pkgs.pciutils
          pkgs.glib
          pkgs.xdg-utils
        ];
        text = ''
          exec ${lib.getExe python} ${./yorha_helper.py} "$@"
        '';
      };
    in
    {
      home.packages = [ yorha-helper ];

      systemd.user.services.yorha-helper = {
        Unit = {
          Description = "YoRHa Terminal Wallpaper Helper";
          PartOf = [ "graphical-session.target" ];
          After = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart = "${lib.getExe yorha-helper}";
          Restart = "on-failure";
          RestartSec = 3;
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };
    };
}
