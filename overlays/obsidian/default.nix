final: prev: {
  obsidian = prev.obsidian.overrideAttrs (old: {
    buildInputs = (old.buildInputs or [ ]) ++ [
      prev.fontconfig
      prev.stdenv.cc.cc.lib
    ];

    postInstall = (old.postInstall or "") + ''
      # Keep native .node addons (e.g. get-fonts) unpacked next to app.asar
      # so autoPatchelfHook patches them and dlopen finds libstdc++/libfontconfig.
      if [ -d app-src ]; then
        rm -f $out/share/obsidian/app.asar
        asar pack --unpack='*.node' app-src $out/share/obsidian/app.asar
        chmod 444 $out/share/obsidian/app.asar
      elif [ -d resources/app.asar.unpacked ]; then
        cp -a resources/app.asar.unpacked $out/share/obsidian/
      fi

      # Force packaged mode and inherit argv0 in the Electron wrapper.
      substituteInPlace $out/bin/obsidian \
        --replace-fail 'exec "' $'export ELECTRON_FORCE_IS_PACKAGED=1\nexec -a "$0" "'

      # Use the bundled release icon.png for accuracy to upstream Obsidian.
      install -m 444 resources/icon.png $out/share/obsidian/icon.png
      for size in 16 24 32 48 64 128 256 512; do
        magick resources/icon.png -resize "$size"x"$size" \
          "$out/share/icons/hicolor/$size"x"$size/apps/obsidian.png"
      done
    '';
  });
}
