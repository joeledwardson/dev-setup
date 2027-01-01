{ pkgs, commonGroups, ... }:

let
  ssh-keys = import ../../secrets/host-keys.nix;
  user-keys = import ../../secrets/user-keys.nix;
in {
  imports = [
    ./hardware-configuration.nix

    ./matrix.nix
    ./sparkyfitness.nix
    ./sparky-fitness-ui.nix
    ./sparky-bot.nix
    ./nixflix.nix
    ./aurral.nix
    ./immich.nix
    ./caddy.nix
    ./gatus.nix
    ./homepage.nix
    ./glance.nix
    ./pages.nix
    ./paseo.nix
    ./trilium.nix

    (import ../../modules/nixos-secrets.nix { owner = "claude"; })
  ];

  fileSystems."/mnt/big-hdd" = {
    device = "/dev/disk/by-uuid/115e7867-fda1-4601-94b5-61c1a3b2cfd5";
    fsType = "ext4";
    # Allow boot without the external HDD.
    options = [ "nofail" "x-systemd.device-timeout=10s" ];
  };

  boot.loader = {
    grub = {
      enable = true;
      devices = [ "nodev" ];
      efiSupport = true;
      useOSProber = true;
      configurationLimit = 10;
      gfxmodeEfi = "1024x768";
    };
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot";
    };
  };

  # Beszel hub: http://streaming-server:8090; state in /var/lib/beszel-hub.
  services.beszel.hub = {
    enable = true;
    host = "0.0.0.0";
    port = 8090;
    # Used for the system links in alert notifications; defaults to localhost:8090.
    environment.APP_URL = "https://beszel.joels-netflix.com";
  };

  # QEMU support for building pi-box images on this x86 host.
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  networking.hostName = "streaming-server";
  my.ssh.defaultUser = "claude";

  # sandboxes can only ssh to other sandboxes (see tailscale/acl.hujson)
  programs.ssh.knownHosts = ssh-keys.sandboxKnownHosts;

  users.users = {
    claude = {
      isNormalUser = true;
      openssh.authorizedKeys.keys = ssh-keys.allKeys ++ user-keys.allKeys;
      description = "claude-code";
      initialPassword = "password";
      extraGroups = commonGroups ++ [ "immich" ];
    };
  };
  # Allow these users to configure Nix builds through devenv.
  nix.settings.trusted-users = [ "root" "claude" ];

  services.tailscale.permitCertUid = "claude";

  # Install terminal definitions for Kitty SSH sessions.
  environment.systemPackages = [ pkgs.kitty.terminfo ];

  services.ollama.enable = true;
}
