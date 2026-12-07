# Work-from-home desktop: Ryzen 9 7940HS mini PC (Radeon 780M iGPU), driven over PiKVM.
{
  commonGroups,
  ...
}:
let
  ssh-keys = import ../../secrets/host-keys.nix;
  user-keys = import ../../secrets/user-keys.nix;
in
{
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
    # gcal secrets are trusted-only and were re-keyed from a sandbox, which can't read them.
    # To enable: run `task secrets:update` on a trusted host, then set enableGcal = true.
    (import ../../modules/nixos-secrets.nix {
      owner = "jollof";
      enableGcal = false;
    })
    # port from 9000 + crc32("paseo") % 900
    # no caddy here: open http://localhost:9810 directly, browsers treat localhost as secure
    (import ../../modules/paseo.nix { hostName = "localhost"; port = 9810; user = "jollof"; desktop = true; })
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

  # Define your hostname.
  networking.hostName = "joel-wfh-rdp";
  my.ssh.defaultUser = "jollof";

  # =======================================
  # Graphics — AMD Radeon 780M (open-source amdgpu + Mesa)
  # =======================================
  # amdgpu in the initrd drives the display from early boot, so the PiKVM shows the boot console
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
  hardware.amdgpu.initrd.enable = true;

  # =======================================
  # Bluetooth Configuration
  # =======================================
  hardware.bluetooth = {
    enable = true; # enables support for Bluetooth
    powerOnBoot = true; # powers up the default Bluetooth controller on boot
  };

  # bluetooth GUI service
  services.blueman.enable = true;

  # =======================================
  # Accounts Configuration
  # =======================================
  # trusted machines can ssh anywhere, so know every host's key
  programs.ssh.knownHosts = ssh-keys.allKnownHosts;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.jollof = {
    isNormalUser = true;
    openssh.authorizedKeys.keys = ssh-keys.trustedKeys ++ user-keys.trustedKeys;
    description = "jollof";
    initialPassword = "password";
    extraGroups = commonGroups ++ [ "input" ]; # Neru needs access to keyboards.
    packages = [ ];
  };
  # this stops devenv complaing every time we enter into a shell
  nix.settings.trusted-users = [
    "root"
    "jollof"
  ];
}
