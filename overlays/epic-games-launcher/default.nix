self: super: {
  epic-games-launcher = super.epic-games-launcher.override {
    extraEnv = {
      PROTON_PREFER_SDL = "1";
      # fixes nvidia bug in fortnite performance mode
      VKD3D_DISABLE_EXTENSIONS = "VK_NV_raw_access_chains";
    };
    steam = super.steam // {
      buildRuntimeEnv =
        args:
        super.steam.buildRuntimeEnv (
          args
          // {
            # Workaround for GE-Proton#1080 / Proton#9939: GE-Proton prepends an older
            # bundled libxkbcommon.so.0 onto LD_LIBRARY_PATH, breaking sdl2-compat -> libSDL3.
            extraProfile = (args.extraProfile or "") + ''
              export LD_PRELOAD="${super.lib.getLib super.libxkbcommon}/lib/libxkbcommon.so.0''${LD_PRELOAD:+:$LD_PRELOAD}"
            '';
          }
        );
    };
  };
}
