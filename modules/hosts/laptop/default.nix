{ self, ... }: {
  flake.nixosModules.laptop-nixos =
    {
      pkgs,
      ...
    }:
    {
      imports = with self.nixosModules; [
        tailscale
        microsoft-edge
        audio
        boot
        fonts
        kernel
        nix-cfg
        users
        kde
        docker
        catppuccin
      ];

      # Enable networking
      networking.networkmanager.enable = true;
      networking.firewall.allowedTCPPorts = [
        5000
        5005
      ];
      networking.firewall.allowedTCPPortRanges = [
        # ephemeral TCP range for ROS 1
        { from = 32768; to = 60999; }
      ];

      # Set your time zone.
      time.timeZone = "Africa/Cairo";

      # Select internationalisation properties.
      i18n.defaultLocale = "en_US.UTF-8";

      i18n.extraLocaleSettings = {
        LC_ADDRESS = "en_US.UTF-8";
        LC_IDENTIFICATION = "en_US.UTF-8";
        LC_MEASUREMENT = "en_US.UTF-8";
        LC_MONETARY = "en_US.UTF-8";
        LC_NAME = "en_US.UTF-8";
        LC_NUMERIC = "en_US.UTF-8";
        LC_PAPER = "en_US.UTF-8";
        LC_TELEPHONE = "en_US.UTF-8";
        LC_TIME = "en_US.UTF-8";
      };

      services.printing.enable = true;
      services.printing.drivers = [ pkgs.hplipWithPlugin ];
      programs.system-config-printer.enable = true;

      environment.systemPackages = with pkgs; [
        micro
        git
        efibootmgr
        kdePackages.print-manager
      ];

      hardware.bluetooth.enable = true;
      services.openssh.enable = true;

      system.stateVersion = "25.05";
    };

  flake.homeModules.laptop-nixos =
    {
      pkgs,
      pkgsUnstable,
      ...
    }:
    {
      imports = with self.homeModules; [
        btop
        catppuccin
        discord
        distrobox
        foot
        git
        micro
        microsoft-edge
        nh
        reboot-to-windows
        rofi
        shell
        spotify
        vscode
      ];

      home.packages =
        with pkgs;
        [
          vlc
          gdu
          jq
          killall
          nixd
          nixfmt
        ]
        ++ (with pkgsUnstable; [
          google-antigravity-cli
        ]);
    };
}
