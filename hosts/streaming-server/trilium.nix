{ ... }:
# Trilium notes, used mainly for its Canvas note type: a whiteboard for boxes,
# arrows and pasted images. Reached at https://trilium.joels-netflix.com (vhost
# in caddy.nix). Notes live in one SQLite file under /var/lib/trilium, and Trilium
# writes its own periodic backups next to it in /var/lib/trilium/backup.
#
# There's no password in this config: the first visit to the site asks you to
# set one, and Trilium stores it in its own database.
{
  services.trilium-server = {
    enable = true;
    # only caddy talks to it
    host = "127.0.0.1";
    # port from 9000 + crc32("trilium") % 900. the module's default, 8080, is
    # already taken by the mautrix bridges
    port = 9790;
  };

  # caddy runs on this same box, so trust it to pass on the visitor's real address.
  # without this every request looks like it came from caddy, and a few wrong
  # passwords from anyone lock everyone out of the sign-in page for 15 minutes.
  # the module has no option for it, so set the documented env var instead:
  # https://github.com/TriliumNext/Trilium/blob/main/docs/User%20Guide/User%20Guide/Installation%20%26%20Setup/Server%20Installation/2.%20Reverse%20proxy/Trusted%20proxy.md
  systemd.services.trilium-server.environment.TRILIUM_NETWORK_TRUSTEDREVERSEPROXY = "loopback";
}
