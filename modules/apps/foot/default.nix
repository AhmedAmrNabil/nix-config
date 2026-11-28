{
  flake.homeModules.foot = {
    programs.foot = {
      enable = true;
      settings = {
        main = {
          font = "JetBrainsMono Nerd Font:size=14,Noto Sans Arabic:size=14";
          font-bold = "JetBrainsMono Nerd Font:weight=bold:size=14,Noto Sans Arabic:weight=bold:size=14";
          box-drawings-uses-font-glyphs = "no";
          dpi-aware = "no";
          initial-window-size-pixels = "1200x700";
          pad = "3x0 center";
        };
        url = {
          launch = "xdg-open \${url}";
        };

        cursor = {
          style = "underline";
        };
        colors-dark = {
          alpha = 0.90;
        };
        key-bindings = {
          clipboard-paste = "Control+v XF86Paste";
        };
      };
    };
  };
}
