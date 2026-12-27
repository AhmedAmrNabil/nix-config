self: super: {
  prismlauncher-unwrapped = super.prismlauncher-unwrapped.overrideAttrs (oldAttrs: {
    patches = (oldAttrs.patches or [ ]) ++ [ ./main.patch ];
  });
}
