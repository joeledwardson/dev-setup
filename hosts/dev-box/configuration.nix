# Sandbox box with a desktop (Minisforum mini PC "mobile 20", behind the PiKVM). Replaced pi-box.
{ pkgs, lib, commonGroups, inputs, ... }:
let
  ssh-keys = import ../../secrets/host-keys.nix;
  user-keys = import ../../secrets/user-keys.nix;
in
{
  imports = [
    inputs.register-snapshots.nixosModules.default
    ./identity.nix
    ./hardware-configuration.nix
    ./sparkyfitness-backup.nix
    ./web.nix
    ../../modules/nixos-agent-browser.nix

    # shared secrets are readable by claude; service secrets stay root-only
    (import ../../modules/nixos-secrets.nix { owner = "claude"; })
  ];

  age.secrets.awice-env = {
    file = ../../secrets/awice-env.age;
    owner = "claude";
    mode = "0400";
  };

  services.register-snapshots = {
    enable = true;
    user = "claude";
    dataDir = "/var/lib/register-snapshots";
    changesPage = "/home/claude/politician-trading-research/docs/changes.md";
  };

  # boot configuration
  boot.loader = {
    grub = {
      enable = true;
      devices = [ "nodev" ];
      efiSupport = true;
      configurationLimit = 5;
      gfxmodeEfi = "1024x768";
    };
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot";
    };
  };

  # tree of still-starting units on the boot console instead of scrolling log lines
  services.bootvine.enable = true;

  # =======================================
  # Graphics — AMD Radeon iGPU (open-source amdgpu + Mesa)
  # =======================================
  # amdgpu in the initrd drives the display from early boot, so the PiKVM shows the boot console
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
  hardware.amdgpu.initrd.enable = true;

  # =======================================
  # CPU boost off (fan buzz)
  # =======================================
  # Once warm, the fan buzzed briefly every few seconds at idle (~50°C). Most likely the fan
  # controller kept switching speed around a temperature step. Linux can't see or set the fan,
  # but with boost off the CPU tops out at 4.0 GHz instead of 5.2 GHz and idles cooler.
  systemd.tmpfiles.rules = [ "w /sys/devices/system/cpu/cpufreq/boost - - - - 0" ];

  # =======================================
  # Users
  # =======================================
  # sandboxes can only ssh to other sandboxes (see tailscale/acl.hujson)
  programs.ssh.knownHosts = ssh-keys.sandboxKnownHosts;

  users.users.claude = {
    isNormalUser = true;
    openssh.authorizedKeys.keys = ssh-keys.allKeys ++ user-keys.allKeys;
    description = "claude-code";
    initialPassword = "password";
    extraGroups = commonGroups ++ [ "input" ]; # neru needs `input` to grab keyboards (see modules/nixos-neru.nix)
  };
  # avoid devenv trust warnings
  nix.settings.trusted-users = [
    "root"
    "claude"
  ];

  # =======================================
  # Remote desktop (same setup as worker207)
  # =======================================
  # connect with `remmina -c vnc://claude@dev-box`
  environment.systemPackages = [ pkgs.wayvnc ];

  # wayvnc has no password, so only open it to the tailnet, not the home LAN
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 5900 ];

  # auto-start wayvnc when Hyprland is running
  systemd.user.services.wayvnc = {
    description = "wayvnc VNC server";
    after = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.wayvnc}/bin/wayvnc 0.0.0.0";
      Restart = "on-failure";
      RestartSec = 3;
    };
  };

  # target box with autologin → keyring can never unlock at login; only the client needs it (remmina)
  services.gnome.gnome-keyring.enable = lib.mkForce false;
  security.pam.services.greetd.enableGnomeKeyring = lib.mkForce false; # else PAM auto_starts the daemon anyway

  # auto-login claude and launch Hyprland via UWSM (activates graphical-session.target)
  services.greetd = {
    enable = true;
    settings = {
      initial_session = {
        command = "uwsm start hyprland-uwsm.desktop";
        user = "claude";
      };
      # mkForce: override nixos-extended-desktop's tuigreet prompt, this box has no one at the keyboard
      default_session = lib.mkForce {
        command = "uwsm start hyprland-uwsm.desktop";
        user = "claude";
      };
    };
  };
}
