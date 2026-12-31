# setup keyd daemon with my custom keyboard configuration, for a specific set of keyboard IDs
#
# to check the name of a key (for escape, control etc), run `sudo keyd monitor`

{ keyboardIds, keychronLayoutIds ? [] }:
{ lib, ... }:
let
  main = {
    capslock = "esc";
    # Keep Space clear for typing and Left Alt available to applications.
    rightalt = "overload(custom, layer(altgr))";
  };
  navigation = {
    a = "left";
    s = "down";
    w = "up";
    d = "right";
    k = "pageup";
    j = "pagedown";
    # Match Super + comma and period in Hyprland.
    comma = "scrolldown";
    dot = "scrollup";
    x = "delete";
    i = "insert";
  };
in {
  # Neru (keyboard navigation, modules/nixos-neru.nix) needs no exclusion in
  # the [ids] list: keyd matches these physical keyboards by explicit ID, so it
  # never auto-grabs Neru's virtual devices. In compositor-bindings mode Neru
  # also creates no virtual keyboard at all (only a uinput scroll wheel, which
  # keyd ignores). keyd is a system service, so it starts before Neru's user
  # service — the order the Neru docs want. Nothing to do here, just documented.
  services.keyd = {
    enable = true;
    keyboards = {
      default = lib.mkIf (keyboardIds != []) {
        ids = keyboardIds;
        settings = {
          inherit main;
          custom = navigation // {
            q = "home";
            e = "end";
          };
        };
      };

      # Match the SPECIAL layer in the joelyboy Keychron Q4 and V1 keymaps.
      laptop = lib.mkIf (keychronLayoutIds != []) {
        ids = keychronLayoutIds;
        settings = {
          inherit main;
          custom = navigation // {
            h = "home";
            l = "end";
            z = "capslock";

            q = "brightnessdown";
            e = "brightnessup";
            p = "playpause";
            leftbrace = "volumedown";
            rightbrace = "volumeup";

            "1" = "f1";
            "2" = "f2";
            "3" = "f3";
            "4" = "f4";
            "5" = "f5";
            "6" = "f6";
            "7" = "f7";
            "8" = "f8";
            "9" = "f9";
            "0" = "f10";
            minus = "f11";
            equal = "f12";
          };
        };
      };
    };
  };
}

