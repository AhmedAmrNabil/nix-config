final: prev: {
  openrgb = prev.openrgb.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ./autostart-path.patch
      ./gk6plus.patch
    ];
  });
}
