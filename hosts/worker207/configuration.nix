# Configures worker207's hardware, networking and desktop services.
{ pkgs, lib, commonGroups, ... }:
let
  ssh-keys = import ../../secrets/host-keys.nix;
  user-keys = import ../../secrets/user-keys.nix;
in
{
  imports = [
    ./hardware-configuration.nix
    ./web.nix
    ../../modules/nixos-agent-browser.nix
    (import ../../modules/nixos-secrets.nix { owner = "claude"; })
  ];

  # Beszel agent (see nixos-work.nix) also reports disk health
  services.beszel.agent.smartmon.enable = true;

  # =======================================
  # Boot Configuration
  # =======================================
  boot.loader = {
    grub = {
      enable = true;
      devices = [ "nodev" ];
      efiSupport = true;
      configurationLimit = 10;
    };
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot";
    };
  };

  # =======================================
  # Graphics — AMD Radeon RX 6600 (open-source amdgpu + Mesa)
  # =======================================
  # Mesa is already pulled in implicitly by programs.hyprland (nixos-core-desktop);
  # this makes it explicit, and loads amdgpu in the initrd so the display is
  # driven by the real driver from early boot (useful when watching via PiKVM)
  hardware.graphics.enable = true;
  hardware.amdgpu.initrd.enable = true;

  # =======================================
  # Networking Configuration
  # =======================================
  networking.hostName = "worker207";
  my.ssh.defaultUser = "claude";

  # Keep the Intel Wi-Fi adapter continuously active for interactive SSH.
  # netconsole: stream kernel log over UDP to joel-desktop-work (receiver: `journalctl -u netconsole-receiver` there).
  # survives hard hangs the disk journal never sees. If the log just stops with no panic, the box lost power.
  # format: <src-port>@<src-ip>/<iface>,<dst-port>@<dst-ip>/<dst-mac>
  boot.extraModprobeConfig = ''
    options iwlmvm power_scheme=1
    options netconsole netconsole=6665@10.144.50.107/eno1,6666@10.144.0.15/3c:7c:3f:24:93:99
  '';
  # loaded once ethernet is up — netconsole sends from the interface directly, so it needs a live link
  # 10.144.50.107 is the firewall's static DHCP mapping for eno1's MAC (c8:ff:bf:05:36:07)
  systemd.services.netconsole = {
    description = "load netconsole once eno1 is online";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" "sys-subsystem-net-devices-eno1.device" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.kmod}/bin/modprobe netconsole";
    };
  };

  # pstore: on kernel panic, writes ring buffer to EFI memory before dying.
  # Survives reboot — read at /sys/fs/pstore/ afterwards.
  boot.kernelParams = [ "pstore.backend=efi" ];

  # turn silent CPU lockups into panics so pstore captures them, then auto-reboot after 30s
  boot.kernel.sysctl = {
    "kernel.softlockup_panic" = 1;
    "kernel.hardlockup_panic" = 1;
    "kernel.panic" = 30;
  };

  # wayvnc remote desktop
  networking.firewall.allowedTCPPorts = [ 5900 ];

  # receive joel-desktop-work's kernel log (netconsole) into this journal, timestamped per line
  networking.firewall.allowedUDPPorts = [ 6666 ];
  systemd.services.netconsole-receiver = {
    description = "netconsole kernel log from joel-desktop-work";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.socat}/bin/socat -u UDP-RECV:6666 STDOUT";
      DynamicUser = true;
      Restart = "always";
    };
  };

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
  # this stops devenv complaing every time we enter into a shell
  nix.settings.trusted-users = [
    "root"
    "claude"
  ];

  # Manage local test VMs without starting guests on boot.
  virtualisation.libvirtd = {
    enable = true;
    onBoot = "ignore";
    qemu.swtpm.enable = true;
  };
  virtualisation.spiceUSBRedirection.enable = true;
  programs.virt-manager.enable = true;

  environment.systemPackages = with pkgs; [
    (callPackage ../../pkgs/dictate { })
    cdrkit # Builds the cloud-init seed ISO used by local Packer images.
    kitty.terminfo
    qemu_kvm # Runs the local Packer image build with KVM acceleration.
    vagrant
    wtype # Wayland text input
    wayvnc # Wayland VNC server for remote check-ins
  ];

  # zed remote dev: zed looks for ~/.zed_server/zed-remote-server-stable-<version> and otherwise downloads
  # a prebuilt one that won't run on NixOS, so link the nixpkgs build. client must be the same nixpkgs zed-editor
  # https://zed.dev/docs/remote-development
  systemd.tmpfiles.rules = [
    "d /home/claude/.zed_server 0755 claude users -"
    "L+ /home/claude/.zed_server/zed-remote-server-stable-${pkgs.zed-editor.version}+stable - - - - ${pkgs.zed-editor.remote_server}/bin/zed-remote-server-stable-${pkgs.zed-editor.version}+stable"
  ];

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
