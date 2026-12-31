{ pkgs, pkgs-unstable, ... }:
{
  environment.systemPackages = [ pkgs-unstable.noctalia ];
  services.upower.enable = true;

  systemd.user.services.notification-code = import ./notification-code.nix { inherit pkgs; };

  systemd.user.services.noctalia = {
    description = "Noctalia desktop shell";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    wants = [ "notification-code.service" ];
    after = [ "graphical-session-pre.target" "notification-code.service" ];
    # SwayNC can already own notifications when switching an existing session.
    conflicts = [ "swaync.service" ];
    path = [ "/run/current-system/sw" ];
    # Noctalia loads TOML files alphabetically, then applies changes from Settings.
    # Manage only our defaults and plugin, leaving local config.toml untouched.
    preStart = ''
      directory="$HOME/.config/noctalia"
      mkdir -p "$directory/plugins"
      ln -sfnT ${../configs/noctalia/config.toml} "$directory/00-dev-setup.toml"
      ln -sfnT ${../configs/noctalia/plugins/desktop} "$directory/plugins/desktop"
    '';
    # A systemd user service has no login session of its own. Follow the
    # graphical session so Noctalia receives logind lock requests.
    script = ''
      export XDG_SESSION_ID="$(${pkgs.systemd}/bin/loginctl show-user "$USER" -p Display --value)"
      # Apps launched by Noctalia need firefox-open-url to find the last-used profile.
      export PATH="$HOME/.local/bin:$PATH"
      exec ${pkgs-unstable.noctalia}/bin/noctalia
    '';
    serviceConfig = {
      Type = "notify";
      Restart = "on-failure";
      RestartSec = 2;
    };
  };
}
