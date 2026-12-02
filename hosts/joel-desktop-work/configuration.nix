# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).desktopconfig

{
  config,
  pkgs,
  pkgs-unstable,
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
      owner = "joelyboy";
      enableGcal = true;
    })
    # port from 9000 + crc32("paseo") % 900
    # no caddy here: open http://localhost:9810 directly, browsers treat localhost as secure
    (import ../../modules/paseo.nix { hostName = "localhost"; port = 9810; user = "joelyboy"; desktop = true; })
  ];

  # Build pi-box locally using QEMU to run ARM64 build steps.
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  # pstore: on kernel panic, writes ring buffer to EFI memory before dying.
  # Survives reboot — read at /sys/fs/pstore/ afterwards.
  # Only fires on actual panics, not silent hard hangs (use netconsole for those).
  boot.kernelParams = [
    "pstore.backend=efi"

    # DIAGNOSTIC: Ryzen 5800X can hang silently at maximum idle depth (CC6 C-state) —
    # symptoms are exactly the overnight freezes: no SSH, no SysRq, journal stops cold.
    # This limits the CPU to C-state 1 (light sleep only) to test that theory.
    # Costs some idle power. Remove once confirmed not the cause, or fix properly in
    # BIOS: Global C-State Control → disabled, Power Supply Idle Control → Typical Current Idle.
    "processor.max_cstate=1"
  ];

  # turn silent CPU lockups into panics so pstore captures them, then auto-reboot after 30s
  boot.kernel.sysctl = {
    "kernel.softlockup_panic" = 1;
    "kernel.hardlockup_panic" = 1;
    "kernel.panic" = 30;
  };

  # stream kernel log over UDP to worker207 (receiver: `journalctl -u netconsole-receiver` there).
  # survives hard hangs the disk journal never sees.
  # format: <src-port>@<src-ip>/<iface>,<dst-port>@<dst-ip>/<dst-mac>
  boot.extraModprobeConfig = ''
    options netconsole netconsole=6665@10.144.0.15/enp7s0,6666@10.144.50.107/70:15:fb:84:30:aa
  '';
  # loaded once enp7s0 exists — loading at early boot fails ("enp7s0 doesn't exist") as udev hasn't renamed the NIC yet
  systemd.services.netconsole = {
    description = "load netconsole once enp7s0 exists";
    wants = [ "sys-subsystem-net-devices-enp7s0.device" ];
    after = [ "sys-subsystem-net-devices-enp7s0.device" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.kmod}/bin/modprobe netconsole";
    };
  };

  # DIAGNOSTIC: core 6 (threads cpu6 + cpu14) threw identical uncorrected MCEs (Bank 5, data fabric sync flood
  # reset) on 2026-11-24 and 2026-11-25, on two BIOS/microcode versions. take it offline to confirm it's faulty.
  systemd.services.offline-core-6 = {
    description = "take suspected faulty CPU core 6 offline";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = [
        "${pkgs.bash}/bin/bash -c 'echo 0 > /sys/devices/system/cpu/cpu14/online'"
        "${pkgs.bash}/bin/bash -c 'echo 0 > /sys/devices/system/cpu/cpu6/online'"
      ];
      ExecStop = [
        "${pkgs.bash}/bin/bash -c 'echo 1 > /sys/devices/system/cpu/cpu6/online'"
        "${pkgs.bash}/bin/bash -c 'echo 1 > /sys/devices/system/cpu/cpu14/online'"
      ];
    };
  };

  boot.loader = {
    grub = {
      enable = true;
      devices = [ "nodev" ];
      efiSupport = true;
      useOSProber = true;
      configurationLimit = 5;
      gfxmodeEfi = "1024x768";
    };
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot";
    };
  };

  # mount spare disk
  fileSystems."/mnt/joelyboy/spare" = {
    device = "/dev/disk/by-label/SPARE-DISK";
    fsType = "ext4";
    options = [
      "nofail" # prevent system failure if disk is missing/broken
      "rw"
    ];
  };

  # tree of still-starting units on the boot console instead of scrolling log lines
  services.bootvine.enable = true;

  networking.hostName = "joel-desktop-work"; # Define your hostname.
  my.ssh.defaultUser = "joelyboy";

  programs.obs-studio = {
    enable = true;

    # optional Nvidia hardware acceleration
    package = (pkgs.obs-studio.override { cudaSupport = true; });
  };

  # add VM support
  environment.systemPackages = with pkgs; [
    vagrant
    thunderbird # email client (trial: this host only)

    # Mailspring (trial): Electron app, so force native Wayland + gnome-keyring
    # the way element/obsidian are handled; the .deb has no commandLineArgs knob.
    (symlinkJoin {
      name = "mailspring";
      paths = [ mailspring ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/mailspring \
          --add-flags "--ozone-platform-hint=auto" \
          --add-flags "--password-store=gnome-libsecret"

        # the packaged .desktop launches the *unwrapped* binary (no keyring flag),
        # so app-menu launches hit Mailspring's "Password Management Error".
        # repoint it at this wrapper so the launcher passes the flag too.
        desktop=$out/share/applications/Mailspring.desktop
        cp --remove-destination "${mailspring}/share/applications/Mailspring.desktop" "$desktop"
        substituteInPlace "$desktop" \
          --replace-fail "Exec=${mailspring}/bin/mailspring" "Exec=$out/bin/mailspring"
      '';
    })
  ];

  # declarative flatpak (nix-flatpak): email clients, this host only
  services.flatpak = {
    enable = true;
    packages = [
      { appId = "io.github.hkdb.Aerion"; origin = "flathub"; }
      # Sealwax (official Flatpak). The flatpakref carries the repo URL + GPG key,
      # so no separate remote declaration is needed. Pinned to v1.6.5; bump the
      # version and sha256 together (the hash is of the .flatpakref file itself).
      {
        appId = "io.github.pixdevsapps.Sealwax";
        flatpakref = "https://github.com/PixDevsApps/sealwax/releases/download/v1.6.5/io.github.pixdevsapps.Sealwax.flatpakref";
        sha256 = "sha256-Tri2kLsz5g2Oui1oaAWpl01xs6W0sc4VntrasinyyRc=";
      }
    ];
  };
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
  # Ollama (local LLMs)
  # =======================================
  # force the CUDA module up at boot, not lazily on first use
  boot.kernelModules = [ "nvidia_uvm" ];

  # don't start Ollama until the NVIDIA driver is initialised
  # previously I got total_vram="0 B" in the logs on startup? indicating it couldn't see the VRAM?
  systemd.services.ollama = {
    after = [ "nvidia-persistenced.service" ];
    wants = [ "nvidia-persistenced.service" ];
  };

  services.ollama = {
    enable = true;
    loadModels = [ "gpt-oss:20b" ];
    host = "0.0.0.0";
    package = pkgs-unstable.ollama-cuda;
    environmentVariables = {
      OLLAMA_FLASH_ATTENTION = "1"; # my card (RTX 3060) is modern enough for this
      OLLAMA_KV_CACHE_TYPE = "q8_0"; # free up some VRAM
    };

  };
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 11434 ];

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
  # NVIDIA Configuration
  # =======================================
  hardware.graphics = {
    enable = true;
  };

  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {
    modesetting.enable = true;
    open = false;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;

    # Keeps the driver resident in memory so the GPU doesn't drop to P8 between
    # frames — prevents the P8→active transition stutter on Wayland compositing.
    nvidiaPersistenced = true;

    # Disabled: nvidia-powerd is a documented contributor to hard Wayland freezes
    # on driver 580.x–595.x. See mdx-docs/docs/dev-log/2026-05.md — NixOS boot investigation.
    powerManagement.enable = false;
    powerManagement.finegrained = false;
  };

  # NOTE: NVreg_PreserveVideoMemoryAllocations=1 was removed.
  # It requires powerManagement.enable=true to provide the procfs suspend interface.
  # With powerManagement.enable=false, it causes suspend to fail (error -5), leaving
  # the NVIDIA driver in a corrupted state that causes full system hangs hours later.

  # trusted machines can ssh anywhere, so know every host's key
  programs.ssh.knownHosts = ssh-keys.allKnownHosts;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.joelyboy = {
    isNormalUser = true;
    openssh.authorizedKeys.keys = ssh-keys.trustedKeys ++ user-keys.trustedKeys;
    description = "joelyboy";
    initialPassword = "password";
    # add libvrtd groups (see https://wiki.nixos.org/wiki/Virt-manager)
    # `input` lets neru grab the keyboard (see modules/nixos-neru.nix)
    extraGroups = commonGroups ++ [ "libvirtd" "input" ];
    packages = with pkgs; [ drawio ];
  };
  # this stops devenv complaing every time we enter into a shell
  nix.settings.trusted-users = [
    "root"
    "joelyboy"
  ];
}
