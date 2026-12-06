{ inputs, self, ... }: {
  flake.nixosModules.desktop-nixos =
    {
      config,
      lib,
      pkgs,
      username,
      ...
    }:
    {
      imports = (with self.nixosModules; [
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
        kernel
        nix-cfg
        nix-ld
        nvidia
        secure-boot
        users

        # desktop environment
        # hyprland
        kde
      ]) ++ [
        inputs.eac-nix.nixosModules.update
      ];

      # --------- Bootloader and updater ------------------
      # make eac-nix track system updates
      # and rebuild a new configuration with eac profile
      # when the flake gets updated
      programs.eac-nix.update = {
        enable = true;
        flake = self.outPath;
        configuration = "nixos-eac";
      };

      # temporary till i  upstream it to eac-nix fork
      systemd.services.eac-nix-update = lib.mkIf config.programs.eac-nix.update.enable (
        let
          cfg = config.programs.eac-nix.update;
          esp = config.boot.loader.efi.efiSysMountPoint;
          target = "path:${toString cfg.flake}#nixosConfigurations.${cfg.configuration}.config.system.build";
          updateWithNotify = pkgs.writeShellApplication {
            name = "eac-nix-update";
            runtimeInputs = [
              pkgs.coreutils
              config.nix.package
              pkgs.util-linux
            ];
            text = ''
              work=$(mktemp -d)
              notify_user() {
                local urgency=$1 summary=$2 body=$3
                local uid gid id_out
                uid=$(id -u ${lib.escapeShellArg username} 2>/dev/null) || return 0
                gid=$(id -g ${lib.escapeShellArg username} 2>/dev/null) || return 0
                if [[ -S /run/user/$uid/bus ]]; then
                  if id_out=$(setpriv --reuid="$uid" --regid="$gid" --clear-groups \
                    env DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \
                    XDG_RUNTIME_DIR="/run/user/$uid" \
                    ${lib.getExe pkgs.libnotify} -p -a "EAC NixOS" -u "$urgency" -i system-software-update \
                    "$summary" "$body" 2>&1); then
                    printf 'Notification sent (id=%s): %s\n' "$id_out" "$summary"
                  else
                    printf 'Notification failed: %s\n' "$id_out" >&2
                  fi
                else
                  printf 'No active user session bus at /run/user/%s/bus; skipping notification.\n' "$uid"
                fi
              }
              on_exit() {
                local rc=$?
                rm -rf -- "$work"
                if (( rc == 0 )); then
                  notify_user normal "EAC generation ready" "nixos-eac finished building and updated the EAC boot entry."
                else
                  notify_user critical "EAC build failed (exit $rc)" "Check logs: journalctl -u eac-nix-update"
                fi
                exit "$rc"
              }
              trap on_exit EXIT

              notify_user normal "EAC build started" "Building nixos-eac in the background..."

              nix build --no-update-lock-file --max-jobs 1 --cores 2 \
                --out-link "$work/system" ${lib.escapeShellArg "${target}.toplevel"}
              nix build --no-update-lock-file --max-jobs 1 --cores 2 \
                --out-link "$work/tool" ${lib.escapeShellArg "${target}.eacEspTool"}
              "$work/tool/bin/eac-nix-esp" install ${lib.escapeShellArg esp} "$work/system"
            '';
          };
        in
        {
          serviceConfig.ExecStart = lib.mkForce (lib.getExe updateWithNotify);
        }
      );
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

      # --------- Packages ------------------
      environment.systemPackages = with pkgs; [
        nano
      ];

      # -------- Extra Configuration -----------------
      services.hardware.openrgb = {
        enable = true;
        package = pkgs.openrgb-with-all-plugins;
        motherboard = "amd";
      };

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
    in
    {
      imports = with self.homeModules; [
        shell
        # alacritty
        btop
        catppuccin
        cava
        discord
        distrobox
        foot
        git
        # hyprland
        kde
        micro
        microsoft-edge
        nh
        only-office
        # quickshell
        reboot-to-eac
        reboot-to-windows
        rofi
        scrcpy
        spotify
        tmux
        vscode
        inputs.nix-index-database.homeModules.default
      ];

      features.distrobox.nvidia = true;

      home.shellAliases = {
        "..." = "cd ../..";
        clock = "${lib.getExe pkgs.tty-clock} -tcDBC 4";
        build-iso = "nix build ${dotfilesDir}#nixosConfigurations.iso-nixos.config.system.build.isoImage";
      };

      programs.nix-index-database.comma.enable = true;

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
          usbutils
          wayland-utils
          wl-clipboard
          xhost

          # nix utils
          nixd
          nixfmt
          nix-output-monitor
          mcp-nixos

          # development
          jdk25
          nodejs_22
          pnpm
          # python3
          uv
          android-tools

          # gui apps
          element-desktop
          handbrake
          transmission_4-qt
          vlc
          xournalpp
          teams-for-linux
          heroic
          kdePackages.kdenlive

          # gaming
          mangohud
          discover-overlay
        ])
        ++ (with pkgsUnstable; [
          google-antigravity-no-fhs
          google-antigravity-cli
          helium
          open-scq30
          postman
          inkscape
        ])
        ++ (with self'.packages; [
          obsidian
          claude-desktop
          prismlauncher-9
          cisco-packet-tracer_9
          epic-games-launcher
        ])
        ++ [
          gdu-clean
        ];
    };
}
