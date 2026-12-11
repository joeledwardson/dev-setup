# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{
  pkgs,
  inputs,
  config,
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
    (import ../../modules/nixos-secrets.nix {
      owner = "jollof";
      enableGcal = true;
    })
    # port from 9000 + crc32("paseo") % 900
    # no caddy here: open http://localhost:9810 directly, browsers treat localhost as secure
    (import ../../modules/paseo.nix { hostName = "localhost"; port = 9810; user = "jollof"; desktop = true; })
  ];

  # =======================================
  # Boot Configuration
  # =======================================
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
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  environment.systemPackages = with pkgs; [
    vagrant
    inputs.agenix.packages.${pkgs.system}.default # agenix CLI
  ];

  # =======================================
  # Virtualisation Configuration
  # =======================================
  # add VM support (vagrant) and test out stremio for streaming server
  virtualisation = {
    libvirtd = {
      enable = true;
      qemu.swtpm.enable = true; # TPM support
      onBoot = "ignore"; # Don't auto-start VMs on boot
    };
    spiceUSBRedirection.enable = true;
  };
  programs.virt-manager.enable = true;

  # =======================================
  # Mount Configuration
  # =======================================

  # # mount windows from other partition
  # fileSystems."/mnt/jollof/windows" = {
  #   device = "/dev/disk/by-label/windows";
  #   fsType = "ntfs3";
  #   options = [
  #     "nofail" # prevent system failure if i typed something wrong
  #     "rw"
  #     "uid=1002"
  #     "gid=100"
  #     "dmask=022"
  #     "fmask=133"
  #   ];
  # };

  # tree of still-starting units on the boot console instead of scrolling log lines
  services.bootvine.enable = true;

  # =======================================
  # Networking Configuration
  # =======================================
  # Define your hostname.
  networking.hostName = "jollof-home";
  my.ssh.defaultUser = "jollof";

  # =======================================
  # NVIDIA Configuration
  # =======================================

  hardware.graphics = {
    enable = true;
  };

  # Load NVIDIA driver for Xorg and Wayland
  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {
    # Modesetting is required for most Wayland compositors
    modesetting.enable = true;

    # Use the NVidia open source kernel module (for Turing and newer GPUs)
    # RTX 4070 is Ada Lovelace, so this should work well
    open = false; # Set to true if you want to try the open source module

    # Enable the Nvidia settings menu
    nvidiaSettings = true;

    # Optionally, you may select a specific driver version
    package = config.boot.kernelPackages.nvidiaPackages.stable; # or .stable or .beta

    # Enable power management (can cause sleep/suspend issues on some laptops)
    powerManagement.enable = true;
    powerManagement.finegrained = false;
  };

  # trusted machines can ssh anywhere, so know every host's key
  programs.ssh.knownHosts = ssh-keys.allKnownHosts;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.jollof = {
    isNormalUser = true;
    openssh.authorizedKeys.keys = ssh-keys.trustedKeys ++ user-keys.trustedKeys;
    description = "jollof";
    initialPassword = "password";
    extraGroups = commonGroups ++ [ "input" ]; # Neru needs access to keyboards.
    packages = [ pkgs.recyclarr ];
  };
  # this stops devenv complaing every time we enter into a shell
  nix.settings.trusted-users = [
    "root"
    "jollof"
  ];

  # =======================================
  # Additional Configuration
  # =======================================
  programs.obs-studio = {
    enable = true;

    # optional Nvidia hardware acceleration
    package = (pkgs.obs-studio.override { cudaSupport = true; });
  };
}
