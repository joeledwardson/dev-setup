# Shared by NixOS work devices. The Mac mini sets its own Tailscale in hosts/joels-mac-mini/darwin.nix.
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
}
