# Personal hosts use Tailscale. The work host supplies its office LAN range.
{ hostName, allowedClients ? "100.64.0.0/10 fd7a:115c:a1e0::/48" }:
{ ... }:

{
  services.caddy.virtualHosts.${hostName}.extraConfig = ''
    @outside not remote_ip ${allowedClients}
    respond @outside 403
    reverse_proxy 127.0.0.1:9999
  '';
}
