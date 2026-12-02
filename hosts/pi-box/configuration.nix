{ pkgs, lib, commonGroups, modulesPath, ... }:

let
  ssh-keys = import ../../secrets/host-keys.nix;
  user-keys = import ../../secrets/user-keys.nix;
in {
  imports = [
    # build image: nix build .#nixosConfigurations.pi-box.config.system.build.sdImage
    "${modulesPath}/installer/sd-card/sd-image-aarch64.nix"

    ./sparkyfitness-backup.nix

    # shared secrets are readable by claude; service secrets stay root-only
    (import ../../modules/nixos-secrets.nix { owner = "claude"; })
  ];

  # USB storage drivers are needed to boot from the SSD
  boot.initrd.availableKernelModules =
    [ "xhci_pci" "usbhid" "usb_storage" "uas" ];

  # use zram instead of the default 32GB swapfile
  swapDevices = lib.mkForce [ ];
  zramSwap.enable = true;

  networking.hostName = "pi-box";
  my.ssh.defaultUser = "claude";
  # home Wi-Fi reserves 192.168.1.250 for TV access

  # sandboxes can only ssh to other sandboxes (see tailscale/acl.hujson)
  programs.ssh.knownHosts = ssh-keys.sandboxKnownHosts;

  users.users = {
    claude = {
      isNormalUser = true;
      openssh.authorizedKeys.keys = ssh-keys.allKeys ++ user-keys.allKeys;
      description = "claude-code";
      initialPassword = "password";
      extraGroups = commonGroups;
    };
  };
  # avoid devenv trust warnings
  nix.settings.trusted-users = [ "root" "claude" ];

  services.tailscale.extraUpFlags = [ "--advertise-tags=tag:sandbox" ];
  services.tailscale.enable = true;

  # kitty terminal support for SSH
  environment.systemPackages = [ pkgs.kitty.terminfo ];
}
