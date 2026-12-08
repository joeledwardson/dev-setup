# Sandbox box with a desktop (Minisforum mini PC "mobile 20", behind the PiKVM). Replaced pi-box.
{ commonGroups, ... }:
let
  ssh-keys = import ../../secrets/host-keys.nix;
  user-keys = import ../../secrets/user-keys.nix;
in
{
  imports = [
    ./hardware-configuration.nix
    ./sparkyfitness-backup.nix

    # shared secrets are readable by claude; service secrets stay root-only
    (import ../../modules/nixos-secrets.nix { owner = "claude"; })
  ];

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

  networking.hostName = "dev-box";
  my.ssh.defaultUser = "claude";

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

  services.tailscale.enable = true;
  services.tailscale.extraUpFlags = [ "--advertise-tags=tag:sandbox" ];
}
