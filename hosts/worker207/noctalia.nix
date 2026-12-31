{ config, lib, pkgs, pkgs-unstable, ... }:
let
  user = "claude";
  home = config.users.users.${user}.home;
  defaults = ../../trial/config/noctalia;
  settings = pkgs.writeText "noctalia-worker207.toml" (builtins.replaceStrings
    [ "/tmp/shared/art" ]
    [ "${home}/.config/hypr/wallpapers" ]
    (builtins.readFile (defaults + "/config.toml")));
in
{
  environment.systemPackages = [
    pkgs-unstable.noctalia
    (pkgs.callPackage ../../pkgs/dictate { })
  ];

  programs.waybar.enable = lib.mkForce false;
  services.hypridle.enable = lib.mkForce false;

  systemd.user.services = {
    hypridle.enable = false;
    hyprpaper.enable = false;
    swayosd-server.enable = false;
    cliphist.enable = false;
    wl-clip-persist.enable = false;
    swaync.enable = false;

    notification-code = import ../../trial/notification-code.nix { inherit pkgs user; };

    noctalia = {
      description = "Noctalia desktop shell";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session-pre.target" "notification-code.service" ];
      unitConfig.ConditionUser = user;
      path = [ "/run/current-system/sw" ];
      # Seed a writable configuration once so changes in Settings survive restarts.
      preStart = ''
        directory="$HOME/.config/noctalia"
        mkdir -p "$directory/plugins"
        if [ ! -e "$directory/config.toml" ]; then
          install -m 600 ${settings} "$directory/config.toml"
        fi
        ln -sfnT ${defaults}/plugins/desktop "$directory/plugins/desktop"
      '';
      # A systemd user service has no login session of its own. Follow the
      # graphical session so Noctalia receives logind lock requests.
      script = ''
        export XDG_SESSION_ID="$(${pkgs.systemd}/bin/loginctl show-user "$USER" -p Display --value)"
        exec ${pkgs-unstable.noctalia}/bin/noctalia
      '';
      serviceConfig = {
        Type = "notify";
        Restart = "on-failure";
        RestartSec = 2;
      };
    };
  };
}
