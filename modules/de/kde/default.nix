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

      systemd.user.services.xdg-desktop-portal = {
        overrideStrategy = "asDropin";
        unitConfig = {
          Requisite = [ "plasma-kwin_wayland.service" ];
          PartOf = [ "plasma-kwin_wayland.service" ];
        };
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
        kde-fix-icons = lib.hm.dag.entryAfter [ "installPackages" "linkGeneration" ] ''
          run rm -f "${config.xdg.cacheHome}"/ksycoca*
          if command -v kbuildsycoca6 >/dev/null 2>&1; then
            run kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
          fi
        '';
      };

      # fix laggy kde
      # see: https://github.com/NixOS/nixpkgs/issues/363068#issuecomment-5209282821
      xdg.dataFile."plasma/desktoptheme/default/translucent/colors".text = "";

      # use Vulkan RHI backend for plasmashell (recommended for waywallen-display on NVIDIA)
      xdg.configFile."systemd/user/plasma-plasmashell.service.d/override.conf".text = ''
        [Service]
        Environment=QSG_RHI_BACKEND=vulkan
      '';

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
