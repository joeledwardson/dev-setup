# paseo daemon and its web UI, run as <user>, at https://<hostName> via caddy (the host sets up caddy and its cert)
# without caddy enabled the vhost is inert: use hostName "localhost" and open http://localhost:<port>
# login: add a direct connection to the web UI's own URL, password from `sudo cat /run/agenix/paseo-env`
# desktop = true also installs the Electron desktop app; only useful on hosts with a graphical session
# the official Paseo flake supplies the version-matched server and CLI
{ hostName, port, user, desktop ? false }:
{ pkgs, config, inputs, ... }:

let
  nodejs = pkgs.nodejs_22;
  paseoPackages = inputs.paseo.packages.${pkgs.stdenv.hostPlatform.system};
  upstream = paseoPackages.paseo;
  paseo = upstream.overrideAttrs (old: {
    # Paseo's Nix build skips postinstall, which patches bottom-sheet before bundling the web UI.
    preBuild = (old.preBuild or "") + ''
      npm run postinstall
    '';
  });
  paseoDesktop = paseoPackages.desktop.overrideAttrs (old: {
    # Same reason as the daemon, but here it breaks the renderer outright: the electron
    # export bundles the web UI against unpatched deps, and the app dies on first render
    # with a minified React error #130 (undefined element type). Upstream issue #7673.
    preBuild = (old.preBuild or "") + ''
      npm run postinstall
    '';
  });
  # Plugins are loaded as "directory" sources from /etc/paseo/plugins/<id>.
  # The daemon compiles their TypeScript itself, but never runs a manifest "build" step
  # or installs npm dependencies for a directory source, so any node_modules come from here.
  # Pin: bump the version/rev AND every hash together (set npmDepsHash to lib.fakeHash to get the new one).

  # Canvas, https://paseo.sh/plugins/supermomonga/canvas
  # The npm artifact ships its rendering assets prebuilt, plus an npm-shrinkwrap.json for its runtime deps.
  canvasTarball = pkgs.fetchurl {
    url = "https://registry.npmjs.org/paseo-canvas/-/paseo-canvas-0.3.1.tgz";
    hash = "sha256-+DAVAntW6u7/ElvtPTD1ljodMphIdNBdTKVGMSX64mc=";
  };
  # fetchNpmDeps reads package-lock.json, not npm-shrinkwrap.json
  canvasSource = pkgs.runCommand "paseo-canvas-0.3.1-source" { } ''
    mkdir -p $out
    tar -xzf ${canvasTarball} -C $out --strip-components=1
    cp $out/npm-shrinkwrap.json $out/package-lock.json
  '';
  canvasPlugin = pkgs.stdenv.mkDerivation {
    pname = "paseo-plugin-canvas";
    version = "0.3.1";
    src = canvasSource;
    npmDeps = pkgs.fetchNpmDeps {
      src = canvasSource;
      hash = "sha256-D7lamwV9hEr1ZfhUOk+h0GaupcV7SB3Lzyqs5f0wLqo=";
    };
    npmInstallFlags = [ "--omit=dev" ];
    nativeBuildInputs = [ nodejs pkgs.npmHooks.npmConfigHook ];
    dontBuild = true;
    installPhase = "cp -r . $out";
  };

  # Follow-up, https://paseo.sh/plugins/tomgrin10/follow-up
  # Imports only modules the daemon provides, so the unpacked npm artifact is the whole plugin.
  # 2.7.2 is the first release that writes its hooks from $HOME (tomgrin10/paseo-follow-up#589), which keeps the
  # dotbot-linked Claude and Codex hook files identical on every machine.
  # 2.8.0 stops Setup and What's new freezing Paseo when they open over one of Paseo's own dialogs.
  followUpTarball = pkgs.fetchurl {
    url = "https://registry.npmjs.org/paseo-follow-up/-/paseo-follow-up-2.8.1.tgz";
    hash = "sha512-/TFap8pudVxMqvCVpCm1MVT8fMyF4rn/9BMofAVcXwZmFTYGAosukNjsn883JEd4Srx4VSHYJmQBOCPHdYX+UA==";
  };
  followUpPlugin = pkgs.runCommand "paseo-plugin-follow-up-2.8.1" { } ''
    mkdir -p $out
    tar -xzf ${followUpTarball} -C $out --strip-components=1
  '';

  # Host monitor, https://paseo.sh/plugins/a31521424/host-monitor
  # Not on npm. Lives in a subdirectory of a Git repo and has no dependencies.
  paseoKitSource = pkgs.fetchFromGitHub {
    owner = "a31521424";
    repo = "paseo-kit";
    rev = "c1e9e5bef734a4aa83e082c448e66f7aaf14af03";
    hash = "sha256-e37jaxdfrVz2+ztcsDxbD9Y2kp7kat+jwnG3lIvHLTY=";
  };
  hostMonitorPlugin = "${paseoKitSource}/plugins/host-monitor";

  # Host switch, https://paseo.sh/plugins/binochoi/host-switch
  # Paseo compiles the TypeScript and supplies all runtime dependencies.
  hostSwitchTarball = pkgs.fetchurl {
    url = "https://registry.npmjs.org/paseo-host-switch/-/paseo-host-switch-0.1.3.tgz";
    hash = "sha512-5ja3sh6eGJReQo6EMkqRhhn1Smu79ctDU26YVdCm+zWXq8665mgQb7aTmR5k9nBHhs+SU511OITuzbaLPs57YA==";
  };
  hostSwitchPlugin = pkgs.runCommand "paseo-plugin-host-switch-0.1.3" { } ''
    mkdir -p $out
    tar -xzf ${hostSwitchTarball} -C $out --strip-components=1

    # Each host listens before it first becomes active and reads its saved shortcut.
    substituteInPlace "$out/shared/settings.ts" --replace-fail '"KeyJ"' '"KeyH"'

    # Paseo keeps New workspace mounted behind Settings. Only cycle a visible picker.
    picker="page.document.querySelector('[data-testid=\"new-workspace-project-picker-trigger\"]')"
    substituteInPlace "$out/client/web.ts" \
      --replace-fail "$picker" "$picker?.getClientRects().length"
  '';

  # Better Paseo, https://paseo.sh/plugins/roundreddot/better-paseo
  # Not on npm. Paseo never runs manifest build steps for a directory source, and compiling
  # the client from source needs devDependencies, so this runs the build step itself.
  betterPaseoSource = pkgs.fetchFromGitHub {
    owner = "RoundRedDot";
    repo = "better-paseo";
    rev = "a97ad43562d168fc1613f94906ad19fcf2c72f87";
    hash = "sha256-gWcI5uRJUeVvAaxr9pMJthPbAWjsbAonMGQk2gwDxL4=";
  };
  # Keybindings, https://paseo.sh/plugins/lmgarret/keybindings
  # Ships plain TypeScript with no runtime dependencies and no build step, so the unpacked npm
  # artifact is the whole plugin. It supplies ~/.paseo/keybindings.json (see install.conf.yaml).
  keybindingsTarball = pkgs.fetchurl {
    url = "https://registry.npmjs.org/@lmgarret/paseo-keybindings/-/paseo-keybindings-0.4.0.tgz";
    hash = "sha256-Cnl4vwvZF/sSlp3yY+sgo2E9Nv65VgRVoTUd4u5JPyg=";
  };
  keybindingsPlugin = pkgs.runCommand "paseo-plugin-keybindings-0.4.0" { } ''
    mkdir -p $out
    tar -xzf ${keybindingsTarball} -C $out --strip-components=1
  '';
  betterPaseoPlugin = pkgs.stdenv.mkDerivation {
    pname = "paseo-plugin-better-paseo";
    version = "1.7.0";
    src = betterPaseoSource;
    npmDeps = pkgs.fetchNpmDeps {
      src = betterPaseoSource;
      hash = "sha256-cdqAerqUMp1YYdA/3Gf89ZrnYTbVMdw1OlOTv24Lz2A=";
    };
    npmInstallFlags = [ "--omit=dev" ];
    nativeBuildInputs = [ nodejs pkgs.npmHooks.npmConfigHook ];
    # the manifest's second build step; --force because this is not Paseo's staging directory
    buildPhase = "node scripts/build-client.mjs --install --force";
    installPhase = "cp -r . $out";
  };
in {
  # Stable paths for the plugins: ~/.paseo/config.json is a dotbot symlink, so it cannot
  # carry host-specific store paths.
  environment.etc."paseo/plugins/canvas".source = canvasPlugin;
  environment.etc."paseo/plugins/follow-up".source = followUpPlugin;
  environment.etc."paseo/plugins/host-monitor".source = hostMonitorPlugin;
  environment.etc."paseo/plugins/host-switch".source = hostSwitchPlugin;
  environment.etc."paseo/plugins/better-paseo".source = betterPaseoPlugin;
  environment.etc."paseo/plugins/keybindings".source = keybindingsPlugin;

  # holds PASEO_PASSWORD, needed by every web, phone or CLI client
  age.secrets.paseo-env.file = ../secrets/paseo-env.age;

  environment.systemPackages = [ paseo ] ++ pkgs.lib.optional desktop paseoDesktop;

  systemd.services.paseo = {
    description = "paseo daemon and web UI";
    # Paseo 0.21.3 ignores new plugin sources on config reload.
    restartTriggers = [ hostSwitchPlugin ];
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    # agents (claude, codex, git...) launch from here, so give it the same tools a login shell gets
    path = [ nodejs "/run/current-system/sw" "/etc/profiles/per-user/${user}" ];
    environment = {
      # localhost only, caddy does the https
      PASEO_LISTEN = "127.0.0.1:${toString port}";
      # the follow-up plugin ignores PASEO_LISTEN and otherwise dials the default port 6767
      PASEO_DAEMON_URL = "ws://127.0.0.1:${toString port}/ws";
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
