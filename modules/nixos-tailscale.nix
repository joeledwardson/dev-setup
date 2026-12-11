# Tailscale for non-work devices. Tags and login are set when you connect:
# `sudo tailscale up --advertise-tags=tag:sandbox` (or tag:trusted), see tailscale/acl.hujson
# tray: Trayscale tray icon for headful boxes. operator: user who can drive tailscale without sudo
{ tray ? false, operator ? null }:
{ pkgs, lib, ... }:

{
  services.tailscale = {
    enable = true;
    # tailscale ssh off, openssh + keys in secrets/user-keys.nix instead
    # (explicit =false, prefs persist so dropping --ssh would leave it on)
    extraSetFlags = [ "--ssh=false" ] ++ lib.optional (operator != null) "--operator=${operator}";
  };

  environment.systemPackages = lib.mkIf tray [ pkgs.trayscale ];

  # --hide-window starts it minimised to the tray
  systemd.user.services.trayscale = lib.mkIf tray {
    description = "Trayscale (Tailscale tray UI)";
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = "/run/current-system/sw/bin/trayscale --hide-window";
      Restart = "on-failure";
      RestartSec = 3;
    };
  };
}
