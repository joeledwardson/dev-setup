# Shared by NixOS work devices. The Mac mini sets its own Tailscale in hosts/joels-mac-mini/darwin.nix.
{ config, ... }:
let
  work = import ./work-network.nix;
in
{
  # static work-LAN IPs, so ssh/VNC by name works without a VPN
  networking.hosts = {
    ${work.joels-mac-mini} = [ "joels-mac-mini" ];
    ${work.joel-desktop-work} = [ "joel-desktop-work" ];
    ${work.worker207} = [ "worker207" ];
  };

  # report to the work Beszel hub on worker207. the universal token registers each box
  # by hostname on first connect, so there's nothing to add by hand in the hub
  age.secrets.beszel-work-agent-env.file = ../secrets/beszel-work-agent-env.age;
  services.beszel.agent = {
    enable = true;
    environment = {
      HUB_URL = "https://beszel.${work.domain}";
      DISABLE_SSH = "true";
      DATA_DIR = "/var/lib/beszel-agent";
    };
    environmentFile = config.age.secrets.beszel-work-agent-env.path;
  };
  systemd.services.beszel-agent.serviceConfig.StateDirectory = "beszel-agent";
}
