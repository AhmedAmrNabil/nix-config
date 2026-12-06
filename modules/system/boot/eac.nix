{
  flake.homeModules.reboot-to-eac =
    { pkgs, lib, ... }:
    let
      rebootToEac = pkgs.writeShellApplication {
        name = "reboot-to-eac";
        runtimeInputs = with pkgs; [
          efibootmgr
          gnused
          systemd
        ];
        text = ''
          if [ -x /run/current-system/sw/bin/eac-nix-boot-next ]; then
            eac_id=$(efibootmgr -v | sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\)\*.*\\efi\\eac-nix\\systemd-bootx64\.efi.*/\1/Ip' | head -n1)
            first_order=$(efibootmgr | sed -n 's/^BootOrder: \([0-9A-Fa-f]\{4\}\).*/\1/p')
            if [ -n "$eac_id" ] && [ "''${eac_id,,}" != "''${first_order,,}" ]; then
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
