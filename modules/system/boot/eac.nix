{
  flake.homeModules.reboot-to-eac =
    { pkgs, lib, ... }:
    let
      rebootToEac = pkgs.writeShellApplication {
        name = "reboot-to-eac";
        runtimeInputs = with pkgs; [
          efibootmgr
          systemd
        ];
        text = ''
          if [ -x /run/current-system/sw/bin/eac-nix-boot-next ]; then
            entries=$(efibootmgr)
            if [[ $entries != BootNext:* && $entries != *$'\n'BootNext:* ]]; then
              /run/current-system/sw/bin/eac-nix-boot-next
            fi
          fi
          exec systemctl reboot --boot-loader-entry=eac-nix-gaming.conf
        '';
      };
    in
    {
      xdg.desktopEntries.reboot-to-eac = {
        name = "Reboot to EAC Gaming";
        comment = "Restart the system and boot into the CachyOS EAC NixOS profile";
        icon = ../../../assets/EAC.png;
        exec = "pkexec ${lib.getExe rebootToEac}";
        categories = [ "System" ];
        terminal = false;
      };

      home.shellAliases = {
        restart-eac = "sudo ${lib.getExe rebootToEac}";
      };
    };
}
