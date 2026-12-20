{ hostName, allowedClients }:
{ ... }:

{
  services.caddy.virtualHosts.${hostName}.extraConfig = ''
    @outside not remote_ip ${allowedClients}
    respond @outside 403
    reverse_proxy 127.0.0.1:9999
  '';
}
