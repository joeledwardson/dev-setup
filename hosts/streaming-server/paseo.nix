# paseo coding agents running on this box, at https://streaming-paseo.joels-netflix.com
# the *.joels-netflix.com wildcard record and cert already point here, so this only adds a vhost to caddy.nix's caddy
{ ... }:

{
  imports = [
    # port from 9000 + crc32("paseo") % 900
    (import ../../modules/paseo.nix { hostName = "streaming-paseo.joels-netflix.com"; port = 9810; user = "claude"; })
  ];
}
