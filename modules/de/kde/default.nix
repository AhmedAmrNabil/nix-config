{ inputs, ... }: {
  flake.nixosModules.kde =
    {
      pkgs,
      username,
      self',
      lib,
      ...
    }:
    let
      inherit (pkgs) kdePackages;
    in
    {
      services = {
        desktopManager.plasma6.enable = true;
        displayManager.plasma-login-manager.enable = true;
        xserver.enable = true;
      };

      # remove newly added plasma6 applications in 26.11 that I don't use
      programs.kde-pim.enable = false;

      security.polkit.enable = true;
      powerManagement.enable = true;

      programs.kdeconnect.enable = true;
      programs.kdeconnect.package = lib.mkForce self'.packages.kdeconnect-kde;
      # open adb mdns port for kdeconnect-kde to work properly
      networking.firewall.allowedUDPPorts = [ 5353 ];

      environment.systemPackages = [
        kdePackages.sddm-kcm
        kdePackages.kdialog
        kdePackages.partitionmanager
        pkgs.scrcpy
        pkgs.android-tools
        pkgs.unrar
      ];

      # Remove unused packages
      environment.plasma6.excludePackages = with kdePackages; [
        elisa
        kate
        okular
        khelpcenter
        kinfocenter
        qrca
        kio-extras
      ];

      services.displayManager.autoLogin = {
        enable = true;
        user = username;
      };

      security.pam.services.${username}.kwallet = {
        enable = true;
        package = kdePackages.kwallet-pam;
      };
    };

  flake.homeModules.kde =
    {
      config,
      lib,
      inputs',
      ...
    }:
    {
      imports = [
        inputs.plasma-manager.homeModules.plasma-manager
      ];

      # fix kde app launcher not showing new applications added by home-manager rebuild
      home.activation = {
        kde-fix-icons = lib.hm.dag.entryAfter [ "installPackages" ] ''
          rm -rf ${config.home.homeDirectory}/.cache/ksycoca*
        '';
      };

      # fix laggy kde
      # see: https://github.com/NixOS/nixpkgs/issues/363068#issuecomment-5209282821
      xdg.dataFile."plasma/desktoptheme/default/translucent/colors".text = "";

      programs.plasma = {
        enable = true;
        configFile = {
          # speedup alt+tab window switcher
          kwinrc.TabBox.DelayTime = 0;
          dolphinrc.IconsMode.DefaultSize = 112;
          dolphinrc.IconsMode.PreviewSize = 112;
        };
      };

      home.packages = [
        inputs'.plasma-manager.packages.rc2nix
      ];
    };
}
