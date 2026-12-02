# Shared by NixOS work devices. The Mac mini sets its own Tailscale in hosts/joels-mac-mini/darwin.nix.
{
  # TODO: Disable Tailscale once the work Matrix setup replaces this workflow.
  services.tailscale.enable = true;

  # static work-LAN IPs, so ssh/VNC by name works without Tailscale MagicDNS
  networking.hosts = {
    "10.144.50.222" = [ "joels-mac-mini" ];
    "10.144.0.15" = [ "joel-desktop-work" ];
    "10.144.50.107" = [ "worker207" ];
  };
}
