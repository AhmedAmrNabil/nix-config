{ inputs, self, ... }: {
  flake.nixosModules.desktop-nixos =
    {
      pkgs,
      self',
      username,
      lib,
      ...
    }:
    {
      imports =
        (with self.nixosModules; [
          # apps
          catppuccin
          distrobox
          gpu-screen-recorder
          microsoft-edge
          obs
          open-tablet-driver
          scrcpy
          steam

          # services
          docker
          podman
          tailscale
          # virt-manager
          v4l2loopback

          # system
          audio
          boot
          ddcci
          fonts
          clearstem
          kernel
          nix-cfg
          nix-ld
          nvidia
          plymouth
          secure-boot
          users

          # desktop environment
          # hyprland
          kde
        ])
        ++ [
          inputs.eac-nix.nixosModules.update
          inputs.flydigitool.nixosModules.default
        ];

      # --------- Bootloader and updater ------------------
      # make eac-nix track system updates
      # and rebuild a new configuration with eac profile
      # when the flake gets updated
      programs.eac-nix.update = {
        enable = true;
        flake = self.outPath;
        configuration = "nixos-eac";
        useCachyosDrivers = true;
      };
      # --------- Networking ------------------
      # Hostname is defined in mkSystem, so it can be set per-host.
      networking.networkmanager.enable = true; # Easiest to use and most distros use this by default.
      networking.modemmanager.enable = false; # disable unused, speeds up boot

      # Netlify servers ip's are blocked from the ISP for some reason
      # this is a workaround to make them accessible
      networking.extraHosts = ''
        75.2.60.5 kops.sigs.k8s.io
        75.2.60.5 docs.kargo.io
        75.2.60.5 flakehub.com
        75.2.60.5 search.nixos.org
        75.2.60.5 flake.parts
        75.2.60.5 nix.dev
        75.2.60.5 status.nixos.org
      '';

      services.cloudflare-warp.enable = true;

      # https://emudhra.we-have-a-problem.com
      security.pki.caCertificateBlacklist = [
        "Comodo AAA Services root"
        # "emSign ECC Root CA - G3"
      ];

      hardware.bluetooth.enable = true;

      # --------- Timezone and clock ------------------
      time.timeZone = "Africa/Cairo";
      time.hardwareClockInLocalTime = false;

      # --------- Services ------------------
      services.openssh.enable = true;

      # disable some services that are not needed
      systemd.services.NetworkManager-wait-online.enable = false;
      services.fwupd.enable = false;

      # Sunshine configuration
      services.sunshine = {
        enable = true;
        autoStart = true;
        capSysAdmin = true; # needed for KMS capture on Wayland
        openFirewall = true;
      };
      systemd.user.services.sunshine.wants = lib.mkForce [ ];
      hardware.uinput.enable = true;
      users.users.${username}.extraGroups = [ "uinput" ];

      # EarlyOOM
      services.earlyoom = {
        enable = true;
        enableNotifications = true;
        freeMemThreshold = 5;
        freeSwapThreshold = 10;
        extraArgs = [
          # earlyoom matches the 15-char kernel `comm` name
          "--avoid"
          "^(systemd|kwin_wayland|plasmashell|sshd|gamescope|wineserver)$|\\.exe$"
          "--prefer"
          "^(WebKitWebProces|Isolated Web Co|firefox|chromium|chrome|electron|discord|vesktop)$"
        ];
      };

      # --------- Packages ------------------
      environment.systemPackages = with pkgs; [
        nano
        self'.packages.waywallen-display
        self'.packages.waywallen-with-plugins
      ];

      # -------- Extra Configuration -----------------
      services.hardware.openrgb = {
        enable = true;
        package = self'.packages.openrgb-with-all-plugins;
        motherboard = "amd";
      };
      programs.flydigitool.enable = true;

      programs.localsend.enable = true;
      documentation.nixos.enable = false;

      system.stateVersion = "25.05";
    };

  flake.homeModules.desktop-nixos =
    {
      pkgs,
      self',
      pkgsUnstable,
      lib,
      dotfilesDir,
      ...
    }:
    let
      # gdu wrapper that skips mounted fs and /run and /mnt
      gdu-clean = pkgs.writeShellScriptBin "gdu-clean" ''
        #bash
        IGNORE=$(
          findmnt --raw --noheadings --output TARGET,FSTYPE \
            | awk '$2 == "fuseblk" {print $1}' \
            | paste -sd "," -
        )

        IGNORE="$IGNORE,/run,/mnt"
        exec ${lib.getExe pkgs.gdu} --ignore-dirs "$IGNORE" "$@"
      '';
      safeeyes-full = pkgs.safeeyes.overridePythonAttrs (old: {
        dependencies =
          old.dependencies ++ old.optional-dependencies.healthstats ++ old.optional-dependencies.wayland;
      });
    in
    {
      imports = with self.homeModules; [
        # alacritty
        # hyprland
        # quickshell
        btop
        catppuccin
        cava
        discord
        distrobox
        foot
        git
        kde
        micro
        microsoft-edge
        nh
        only-office
        reboot-to-eac
        reboot-to-windows
        rofi
        scrcpy
        shell
        spotify
        tmux
        vscode
        yorha
        inputs.nix-index-database.homeModules.default
      ];

      features.distrobox.nvidia = true;

      home.shellAliases = {
        "..." = "cd ../..";
        clock = "${lib.getExe pkgs.tty-clock} -tcDBC 4";
        build-iso = "nix build ${dotfilesDir}#nixosConfigurations.iso-nixos.config.system.build.isoImage";
      };

      programs.nix-index-database.comma.enable = true;
      services.safeeyes = {
        enable = true;
        package = safeeyes-full;
      };


      xdg.configFile."systemd/user/app-epic\\x2dgames\\x2dlauncher@.service.d/memory.conf".text = ''
        [Service]
        MemoryHigh=3G
        MemoryMax=4G
        MemorySwapMax=0
      '';

      home.packages =
        (with pkgs; [
          # cli utils
          ffmpeg_8-full
          gdu
          jq
          killall
          opencode
          pciutils
          tty-clock
          timr-tui
          usbutils
          wayland-utils
          wl-clipboard
          xhost

          # nix utils
          nixd
          nixfmt
          mcp-nixos

          # development
          jdk21
          nodejs_22
          pnpm
          # python3
          uv
          androidenv.androidPkgs.platform-tools

          # gui apps
          handbrake
          transmission_4-qt
          vlc
          xournalpp
          obsidian
          teams-for-linux
          heroic

          # gaming
          prismlauncher

          (fetch.overrideAttrs (old: {
            src = pkgs.fetchFromGitHub {
              owner = "areofyl";
              repo = "fetch";
              rev = "v3.0.0";
              hash = "sha256-C++blAWwUyGgNe32jXySATX4I/bbkFTXwuBNkWAgZUw=";
            };
          }))
        ])
        ++ (with pkgsUnstable; [
          epic-games-launcher
          gh
          google-antigravity-cli
          google-antigravity-no-fhs
          helium
          inkscape
          open-scq30
        ])
        ++ (with self'.packages; [
          artemis-rgb
          (discord-phoenix.override {
            patchAccessGate = true;
            useFHSEnv = false;
          })
          mystify
        ])
        ++ [
          gdu-clean
        ];
    };
}
