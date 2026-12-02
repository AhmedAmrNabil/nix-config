{
  flake.nixosModules.distrobox = {
    hardware.nvidia-container-toolkit.enable = true;
  };

  flake.homeModules.distrobox =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      home = config.home.homeDirectory;
      code-ros = pkgs.writeShellScript "code-ros" ''
        exec ${home}/.nix-profile/bin/code \
          --user-data-dir=/run/host${home}/.config/Code \
          --extensions-dir=/run/host${home}/.vscode/extensions \
          "$@"
      '';
      vscode = config.programs.vscode.package;

      code-ros-desktop = pkgs.runCommand "code-ros.desktop" { } ''
        mkdir -p $out
        sed \
          -e '0,/^Name=/s|^Name=.*|Name=Visual Studio Code (ROS)|' \
          -e 's|^Exec=code |Exec=distrobox enter ros -- ${code-ros} |' \
          -e '/^MimeType=/d' \
          ${vscode}/share/applications/code.desktop > $out/code-ros.desktop
      '';

      # NVIDIA compatibility libraries for ROS GUI applications
      nvidia = config.features.distrobox.nvidia;

      nvidiaCompatLibs = [
        "libdrm.so.2"
        "libdbus-1.so.3"
        "libX11.so.6"
        "libxcb.so.1"
        "libXau.so.6"
        "libXdmcp.so.6"
      ];

      nvidiaHooks = [
        "mkdir -p /usr/local/lib/nvidia-compat"
      ]
      ++ map (
        l: "ln -sfn /usr/lib/x86_64-linux-gnu/${l} /usr/local/lib/nvidia-compat/${l}"
      ) nvidiaCompatLibs;

    in
    {
      options.features.distrobox.nvidia = lib.mkEnableOption "NVIDIA GPU passthrough for distrobox containers";

      config = {
        xdg.dataFile."applications/code-ros.desktop".source = "${code-ros-desktop}/code-ros.desktop";
        programs.distrobox = {
          enable = true;
          enableSystemdUnit = true;
          settings = {
            container_manager = "docker";
          };
          containers.ros = {
            # if gui apps show blackscreen try this env var
            # LD_LIBRARY_PATH=/usr/local/lib/nvidia-compat
            # if it still doesnt work try this env var
            # LD_LIBRARY_PATH=/usr/lib/x86_64-linux-gnu:$LD_LIBRARY_PATH <app>
            additional_packages = lib.concatStringsSep " " [
              "ros-noetic-moveit"
              "ros-noetic-ruckig"
              "ros-noetic-rqt"
              "ros-noetic-rqt-common-plugins"
              "ros-noetic-ros-controllers"
              "ros-noetic-navigation"
              "ros-noetic-slam-gmapping"
              "ros-noetic-robot-pose-ekf"
              "ros-noetic-teb-local-planner"
              "ros-noetic-explore-lite"
              "ros-noetic-teleop-twist-keyboard"
              "python3-vcstool"
            ];
            image = "docker.io/osrf/ros:noetic-desktop-full";
            home = "${home}/ros-home";
            exported_bins = "/usr/local/bin/code-ros";
            init_hooks = [
              "ln -sfn ${code-ros} /usr/local/bin/code-ros"
              "ln -sfn ${home}/.nix-profile/bin/fish /usr/local/bin/fish"
              "grep -qx /usr/local/bin/fish /etc/shells || echo /usr/local/bin/fish >> /etc/shells"
              "chsh -s /usr/local/bin/fish ${config.home.username}"
            ]
            ++ lib.optionals nvidia nvidiaHooks;
            volume = lib.concatStringsSep " " [
              "${home}/.config:${home}/ros-home/.config"
              "${home}/.bashrc:${home}/ros-home/.bashrc:ro"
              "${home}/.profile:${home}/ros-home/.profile:ro"
              "${home}/.bash_profile:${home}/ros-home/.bash_profile:ro"
            ];
          }
          // lib.optionalAttrs nvidia {
            additional_flags = "--device nvidia.com/gpu=all";
          };
        };
      };
    };
}

# source devel/setup.bash
# export DISABLE_ROS1_EOL_WARNINGS=1

# if [ -n "$CONTAINER_ID" ]; then
#   wrap_dir="$(direnv_layout_dir)/ros-wrappers"
#   mkdir -p "$wrap_dir"

#   for cmd in rviz rqt gazebo gzclient gzserver roslaunch rosrun; do
#     cat > "$wrap_dir/$cmd" <<EOF
# #!/usr/bin/env bash
# # drop this wrapper dir from PATH so we call the real binary, not ourselves
# PATH=\${PATH//$wrap_dir:/}
# export LD_LIBRARY_PATH=/usr/local/lib/nvidia-compat\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}
# exec $cmd "\$@"
# EOF
#     chmod +x "$wrap_dir/$cmd"
#   done

#   PATH_add "$wrap_dir"
# fi
