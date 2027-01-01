# Surface Pro 7. Use the desktop apps without the workstation services.
{ lib, pkgs, pkgs-unstable, ... }:
let
  hostKeys = import ../../secrets/host-keys.nix;
  userKeys = import ../../secrets/user-keys.nix;
in
{
  imports = [
    ./hardware-configuration.nix
    ../../modules/ssh-client.nix
    (import ../../modules/nixos-keyd.nix {
      keyboardIds = [ ];
      keychronLayoutIds = [ "045e:09c0:8cef545f" ]; # Surface Type Cover keyboard
    })
    (import ../../modules/paseo.nix {
      hostName = "localhost";
      port = 9810;
      user = "jollof";
      desktop = true;
      envFile = ../../secrets/surface-pro-paseo-env.age;
    })
  ];

  boot.loader = {
    timeout = 1;
    efi.canTouchEfiVariables = true;
    grub = {
      enable = true;
      devices = [ "nodev" ];
      efiSupport = true;
      configurationLimit = 3;
      font = "${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSansMono.ttf";
      fontSize = 40;
    };
  };

  i18n.defaultLocale = "en_GB.UTF-8";
  console.keyMap = "uk";
  time.timeZone = "Europe/London";
  networking.hostName = "surface-pro";
  my.ssh.defaultUser = "jollof";
  networking.networkmanager.enable = true;
  services.resolved.enable = true;
  networking.networkmanager.dns = "systemd-resolved";

  # Allow key-based SSH over Tailscale and from private IPv4 networks (RFC 1918).
  programs.ssh.knownHosts = hostKeys.allKnownHosts;
  services.openssh = {
    enable = true;
    openFirewall = false;
    settings.PasswordAuthentication = false;
    settings.KbdInteractiveAuthentication = false;
  };
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 22 ];
  networking.firewall.extraCommands = ''
    iptables -w -A nixos-fw -s 10.0.0.0/8,172.16.0.0/12,192.168.0.0/16 -p tcp --dport 22 -j nixos-fw-accept
  '';

  # Set the local login password with nixos-enter --root /mnt -c 'passwd jollof'
  # after nixos-install, before rebooting.
  users.users.jollof = {
    isNormalUser = true;
    openssh.authorizedKeys.keys = hostKeys.trustedKeys ++ userKeys.trustedKeys;
    extraGroups = [ "wheel" "networkmanager" "video" "ydotool" "input" ];
    shell = pkgs.zsh;
  };

  nixpkgs.config.allowUnfree = true; # Brave in the core desktop
  hardware.graphics.enable = true;
  hardware.bluetooth.enable = true;
  services.blueman.enable = true;
  services.libinput.enable = true;
  # Hibernation saves memory to this file. Same size as modules/nixos-base.nix,
  # which this host does not import.
  swapDevices = [{
    device = "/var/lib/swapfile";
    size = 32 * 1024; # 32 GiB
  }];
  # Hibernate instead of sleeping. Ordinary sleep drains about 2.75% per hour.
  services.logind.settings.Login = {
    HandlePowerKey = "hibernate";
    HandleLidSwitch = "hibernate";
  };
  # The built-in clock has been wrong since the battery died (2026-12-31), so the
  # time is behind after hibernation. Check it online as soon as we wake.
  powerManagement.resumeCommands = ''
    ${pkgs.systemd}/bin/systemctl restart --no-block systemd-timesyncd.service
  '';
  services.udisks2.enable = true;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  services.postgresql.enable = false;
  services.spice-vdagentd.enable = false;

  programs.zsh.enable = true;
  services.envfs.enable = true; # /bin/bash in the desktop scripts
  environment.localBinInPath = true;
  environment.sessionVariables.XDG_CONFIG_HOME = "$HOME/.config";
  # Keep warnings visible while Hyprland starts and exports its session variables.
  environment.sessionVariables.UWSM_SILENT_START = "1";
  environment.sessionVariables.UWSM_WAIT_VARNAMES_SETTLETIME = "0";

  # Load the session binaries and their libraries while the login prompt is up.
  # A private runtime directory keeps this independent of the user's session.
  systemd.services.desktop-preload = {
    wantedBy = [ "graphical.target" ];
    after = [ "greetd.service" ];
    serviceConfig = {
      DynamicUser = true;
      RuntimeDirectory = "desktop-preload";
    };
    environment.XDG_RUNTIME_DIR = "/run/desktop-preload";
    environment.HOME = "/run/desktop-preload";
    script = ''
      ${pkgs.uwsm}/bin/uwsm --version
      ${pkgs.hyprland}/bin/Hyprland --version
      ${pkgs-unstable.noctalia}/bin/noctalia --version
    '';
  };

  # Skip decoding Hyprland's 8K background before Noctalia takes over.
  environment.etc."hypr/surface.lua".text = ''
    hl.config { misc = { disable_hyprland_logo = true } }
  '';
  systemd.user.tmpfiles.rules = [
    "L %h/.config/hypr/hyprland_custom.lua - - - - /etc/hypr/surface.lua"
  ];
  # Let the first desktop start before Paseo compiles its plugins.
  systemd.services.paseo.wantedBy = lib.mkForce [ ];
  systemd.timers.paseo = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "20s";
      AccuracySec = "1s";
    };
  };

  # Compress cold pages and keep local builds from competing for all 8 GB.
  zramSwap.enable = true;
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    max-jobs = 1;
    cores = 2;
  };
  system.stateVersion = "26.05";
}
