# paseo daemon and its web UI, run as <user>, at https://<hostName> via caddy (needs tailnet-caddy.nix for the cert)
# without caddy enabled the vhost is inert: use hostName "localhost" and open http://localhost:<port>
# login: add a direct connection to the web UI's own URL, password from `sudo cat /run/agenix/paseo-env`
# the official Paseo flake supplies the version-matched server and CLI
{ hostName, port, user }:
{ pkgs, config, inputs, ... }:

let
  nodejs = pkgs.nodejs_22;
  upstream = inputs.paseo.packages.${pkgs.stdenv.hostPlatform.system}.paseo;
  # 0.17.5 ships a mismatched npm dependency hash. Later releases use their own hash.
  paseoWithDeps = if upstream.version == "0.17.5" then upstream.override {
    npmDepsHash = "sha256-B2hX/4xDGTtFC2LBRL/0US3YERfM/cDXvu8cjztpsd8=";
  } else upstream;
  paseo = paseoWithDeps.overrideAttrs (old: {
    # Paseo's Nix build skips postinstall, which patches bottom-sheet before bundling the web UI.
    preBuild = (old.preBuild or "") + ''
      npm run postinstall
    '';
  });
  # Design canvas plugin, same unpacked npm artifact the registry install produces.
  # The daemon bundles its TypeScript itself, so the package needs no node_modules.
  # Pin: bump the version AND the hash together; check https://paseo.sh/plugins/961853266hyt/design-canvas
  designCanvasTarball = pkgs.fetchurl {
    url = "https://registry.npmjs.org/paseo-design-canvas/-/paseo-design-canvas-0.4.1.tgz";
    hash = "sha256-HHFadqKcnvC9KbeaXSna56h29nxUHAzPj5U9OjROXo8=";
  };
  designCanvasPlugin = pkgs.runCommand "paseo-plugin-design-canvas-0.4.1" { } ''
    mkdir -p $out
    tar -xzf ${designCanvasTarball} -C $out --strip-components=1
  '';
in {
  # Stable path for the plugin: ~/.paseo/config.json is a dotbot symlink, so it cannot
  # carry host-specific store paths. Bump the version+hash above to update.
  environment.etc."paseo/plugins/design-canvas".source = designCanvasPlugin;

  # holds PASEO_PASSWORD, needed by every web, phone or CLI client
  age.secrets.paseo-env.file = ../secrets/paseo-env.age;

  environment.systemPackages = [ paseo ];

  systemd.services.paseo = {
    description = "paseo daemon and web UI";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    # agents (claude, codex, git...) launch from here, so give it the same tools a login shell gets
    path = [ nodejs "/run/current-system/sw" "/etc/profiles/per-user/${user}" ];
    environment = {
      # localhost only, caddy does the https
      PASEO_LISTEN = "127.0.0.1:${toString port}";
      PASEO_WEB_UI_ENABLED = "true";
      # the daemon answers 403 "Invalid Host header" to any hostname not listed here
      PASEO_HOSTNAMES = hostName;
    };
    serviceConfig = {
      User = user;
      ExecStart = "${paseo}/bin/paseo-server";
      EnvironmentFile = config.age.secrets.paseo-env.path;
      Restart = "on-failure";
    };
  };

  services.caddy.virtualHosts.${hostName}.extraConfig = "reverse_proxy localhost:${toString port}";
}
