# Core desktop: minimum packages for a functional Hyprland desktop
{ pkgs, inputs, ... }:
let
  xa11y = pkgs.callPackage ../packages/xa11y.nix { };
in
{

  # block list for vimium sites (handled at the brave level NOT at the vimium extension config level)
  environment.etc."brave/policies/managed/vimium.json".text =
    builtins.toJSON {
      ExtensionSettings."dbepggeogbaibhgnhhndojpepiihcmeb" = {
        runtime_blocked_hosts = [
          "*://mail.google.com"
          "*://pikvm.lcasino.work"
        ];
      };
    };

  environment.systemPackages = with pkgs; [
    ### terminal + browser
    kitty
    # Chromium normally hides its accessibility tree on Linux. Keep it enabled
    # so xa11y can address controls by role/name instead of screen coordinates.
    (brave.override { commandLineArgs = "--force-renderer-accessibility"; })
    xa11y

    ### desktop core (referenced by hyprland.conf)
    networkmanagerapplet # nm-applet tray icon
    pavucontrol # pulse audio GTK volume control
    cliphist # wayland-native clipboard history manager
    fuzzel # new launcher to replace rofi/wofi
    hyprpaper # hyprland wallpaper
    hyprshot # screenshotting tool
    grim # Screenshot utility
    slurp # Region selection tool
    wf-recorder # screen recording, driven by the Super+X menu (screenshot.sh)
    wl-clipboard # Command-line copy/paste utilities
    brightnessctl # backlight control (used in hyprland.conf keybinds)
    swayosd # OSD popups for volume/brightness/caps (used in hyprland.conf keybinds)
    playerctl # MPRIS media control (XF86AudioPlay/Pause/Next/Prev keybinds → Brave/Chromium etc.)
    hyprsunset # blue light filter
    wev # debug hyprland key events (equivalent of xev on X11)
    swaynotificationcenter # notifications
    libnotify # send notifications to daemon
    swaylock # fallback lock screen if the Matrix one breaks: `swaylock -f`
    # Matrix rain lock screen (configs/hypr/scripts/lock.sh)
    swaylock-plugin # swaylock that runs any program as the background
    windowtolayer # turns the alacritty window into that background
    alacritty # documented to work with windowtolayer; kitty is untested
    neo # the Matrix rain itself
    xdg-utils # for "open with..." integrations
    rofimoji # emoji picker
    dragon-drop # drag and drop utility

    ### theming (set in hyprland.conf dconf exec-once)
    tokyonight-gtk-theme
    flat-remix-icon-theme

  ];

  systemd.user.services.hyprpaper = {
    description = "Hyprland wallpaper daemon";
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.hyprpaper}/bin/hyprpaper";
      Restart = "on-failure";
    };
  };

  systemd.user.services.swayosd-server = {
    description = "SwayOSD — OSD popups for volume/brightness";
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.swayosd}/bin/swayosd-server";
      Restart = "on-failure";
    };
  };

  systemd.user.services.udiskie = {
    description = "udiskie automount tray daemon";
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    path = [ pkgs.xdg-utils ];
    serviceConfig = {
      ExecStart = "${pkgs.udiskie}/bin/udiskie --tray --notify";
      Restart = "on-failure";
    };
  };

  systemd.user.services.cliphist = {
    description = "Clipboard history daemon";
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart =
        "${pkgs.bash}/bin/bash -c '${pkgs.wl-clipboard}/bin/wl-paste --watch ${pkgs.cliphist}/bin/cliphist store'";
      Restart = "on-failure";
    };
  };

  # wayland bins off clipboard afterr app closes, this keeps it
  systemd.user.services.wl-clip-persist = {
    description = "Keep clipboard contents alive after the source app exits";
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart =
        "${pkgs.wl-clip-persist}/bin/wl-clip-persist --clipboard regular --ignore-event-on-error --disable-timestamps";
      Restart = "on-failure";
    };
  };

  # Fonts only matter on hosts that actually draw glyphs, so they live here
  # rather than in nixos-base.nix.
  # symbols-only carries every Nerd Font icon glyph; fontconfig falls back to it
  # for codepoints the text font lacks, so tmux/eza/yazi icons survive whichever
  # monospace is picked below — including an unpatched font.
  # To audition the others live: restart kitty, then `kitten choose-fonts`.
  fonts = {
    packages = with pkgs; [
      nerd-fonts.hack
      nerd-fonts.symbols-only
      nerd-fonts.geist-mono
      nerd-fonts.roboto-mono
      nerd-fonts.jetbrains-mono
      nerd-fonts.commit-mono
    ];
    fontconfig = {
      defaultFonts = {
        monospace = [ "Hack Nerd Font" ];
        sansSerif = [ "DejaVu Sans" ];
        serif = [ "DejaVu Serif" ];
      };
    };
  };

  programs.thunar = {
    enable = true;
    plugins = with pkgs.xfce; [ thunar-archive-plugin thunar-volman ];
  };

  # thunar dependencies
  programs.xfconf.enable = true; # save thunar preferences
  services.gvfs.enable = true; # mount, trash, and other functionalities
  services.tumbler.enable = true; # thumbnail support for images

  # System-wide xfconf defaults; values in ~/.config/xfce4/xfconf override these
  environment.etc."xdg/xfce4/xfconf/xfce-perchannel-xml/thunar.xml".text = ''
    <?xml version="1.0" encoding="UTF-8"?>
    <channel name="thunar" version="1.0">
      <property name="last-sort-column" type="string" value="THUNAR_COLUMN_DATE_MODIFIED"/>
      <property name="last-sort-order" type="string" value="GTK_SORT_DESCENDING"/>
    </channel>
  '';

  # add qt styling
  qt = {
    enable = true;
    platformTheme = "gtk2"; # or "gnome", "gtk3", "qt5ct"
    style = "adwaita-dark"; # or "breeze", "fusion", etc.
  };

  # =======================================
  # Boot behaviour
  # =======================================
  # NM-wait-online blocks graphical.target for 35s+ while waiting for DHCP.
  # Docker depends on network-online.target (upstream default), so it drags
  # the entire graphical.target chain behind it. On a desktop we don't need
  # the network fully online before the session starts.
  # See: mdx-docs/docs/dev-log/2026-05.md — NixOS boot investigation
  systemd.services.NetworkManager-wait-online.enable = false;

  # Add memtest86+ to GRUB menu — useful for diagnosing RAM/hardware faults
  boot.loader.grub.memtest86.enable = true;

  # =======================================
  # Wayland Configuration
  # =======================================
  programs.nm-applet.enable = true;
  # ydotool: Wayland input simulation. Runs ydotoold (root UID but sandboxed to
  # /dev/uinput only) and gates the client socket behind the `ydotool` group.
  programs.ydotool.enable = true;
  # xa11y normally invokes widgets through AT-SPI. Gestures and global shortcuts
  # fall back to a virtual input device, so reuse the already privileged ydotool
  # group rather than granting the broader input group to every desktop user.
  services.udev.extraRules = ''
    KERNEL=="uinput", GROUP="ydotool", MODE="0660", OPTIONS+="static_node=uinput"
  '';
  programs.waybar = { enable = true; };
  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };
  # swaylock needs a PAM entry to authenticate — without this passwords won't work
  security.pam.services.swaylock = { };
  security.pam.services.swaylock-plugin = { };

  # Locks the screen after 5 idle minutes and turns it off once locked
  # (configs/hypr/hypridle.conf).
  services.hypridle.enable = true;
  # The NixOS unit only puts hyprland, hyprlock and procps on PATH, so
  # lock.sh couldn't find swaylock-plugin, alacritty or neo. Give it the
  # system profile instead.
  systemd.user.services.hypridle.path = [ "/run/current-system/sw" ];

  # XDG Portal for desktop integration
  # NOTE: programs.hyprland.enable already adds xdg-desktop-portal-hyprland
  # Do NOT enable wlr - it conflicts with hyprland's portal (which is a fork of wlr)
  # See: https://wiki.hypr.land/Hypr-Ecosystem/xdg-desktop-portal-hyprland/
  xdg.portal = {
    enable = true;
    extraPortals = [
      pkgs.xdg-desktop-portal-gtk
    ]; # needed for file picker (XDPH doesn't implement one)
  };

  # wayland variable (should) make chromium/electron apps run better, see here
  # https://nixos.wiki/wiki/Wayland
  # Linux's Android-UIAutomator equivalent: applications publish semantic UI
  # trees over the AT-SPI D-Bus service for inspection and native actions.
  services.gnome.at-spi2-core.enable = true;
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    AT_SPI_CLIENT = "true";
    ACCESSIBILITY_ENABLED = "1";
    MOZ_ACCESSIBILITY_ATK2 = "1";
  };
}
