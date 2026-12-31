# Workstation defaults, including the shared tools.
{ pkgs, lib, ... }:
{
  imports = [ ./nixos-base-packages.nix ./ssh-client.nix ./port-dash.nix ];
  # Enable Magic SysRq keys for emergency recovery (Alt+SysRq+R/S/B etc).
  # Required for TTY/keyboard recovery when the compositor hard-hangs.
  boot.kernel.sysctl."kernel.sysrq" = 1;

  # for windows support (USBs etc)
  boot.supportedFilesystems = [ "ntfs" ];

  # use networkmanager with resolved for DNS resolution
  networking.networkmanager = {
    enable = true;
    plugins = with pkgs; [ networkmanager-openvpn ];
    dns = "systemd-resolved";
  };

  services.resolved = {
    enable = true;
    settings = {
      Resolve = {
        Domains = [ "~." ];
        FallbackDns = [ "1.1.1.1" "1.0.0.1" ]; # Cloudflare
      };
    };
  };

  # always have mullvad in case i need it 
  services.mullvad-vpn.enable = true;

  # auto detection of timezone
  services.automatic-timezoned.enable = true;

  # Select internationalisation properties.
  i18n.defaultLocale = "en_GB.UTF-8";

  # creates magic symlinks in /bin so that shebangs like #!/bin/bash dont break on nixos
  services.envfs.enable = true;

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_GB.UTF-8";
    LC_IDENTIFICATION = "en_GB.UTF-8";
    LC_MEASUREMENT = "en_GB.UTF-8";
    LC_MONETARY = "en_GB.UTF-8";
    LC_NAME = "en_GB.UTF-8";
    LC_NUMERIC = "en_GB.UTF-8";
    LC_PAPER = "en_GB.UTF-8";
    LC_TELEPHONE = "en_GB.UTF-8";
    LC_TIME = "en_GB.UTF-8";
  };

  # Configure console keymap
  console.keyMap = "uk";

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # enable libinput (so can run commands like libinput list-devices)
  services.libinput.enable = true;

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # udisks service is required for udiskie to run properly in hyprland tray
  services.udisks2.enable = true;

  # Enable swap (8GB universal size for all systems)
  swapDevices = [{
    device = "/var/lib/swapfile";
    size = 32 * 1024; # 32 GiB
  }];

  # enable docker
  virtualisation.docker.enable = true;

  # this is needed for stuff like markdown-preview extension in neovim with random binaries
  programs.nix-ld.enable = true;
  programs.direnv = { enable = true; };

  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = pkgs.pinentry-curses;
  };

  networking.firewall = {
    enable = true;
    allowedTCPPortRanges = [
      {
        from = 3000;
        to = 3099;
      } # nodejs apps
      {
        from = 8000;
        to = 9999;
      } # other application ports
    ];
    allowedTCPPorts = [
      # SSH
      22
      # http
      80
      # https
      443
    ];
  };

  programs.zsh = {
    enable = true;
    # link zsh to system profile completions (_systemctl, _journalctl etc)
    enableCompletion = true;
    # ...but our own zshrc runs compinit, so skip the one in /etc/zshrc.
    enableGlobalCompInit = false;
  };

  # set default shell to zsh
  users.defaultUserShell = pkgs.zsh;

  environment.variables = {
    # LETS GOOOOOO - time to embrace the gigachad and use nvim
    EDITOR = "nvim";
  };

  environment.sessionVariables = {
    # use XDG base directory spec
    XDG_CACHE_HOME = "$HOME/.cache";
    XDG_CONFIG_HOME = "$HOME/.config";
    XDG_DATA_HOME = "$HOME/.local/share";
    XDG_STATE_HOME = "$HOME/.local/state";
    PATH = [
      "$HOME/.npm-global/bin" # add npm global to path for global nodejs installation
      "$HOME/go/bin" # for globally installed golang packages
    ];
    # disable some weird setting from .net, otherwise marksman fails complaining about icu?
    DOTNET_SYSTEM_GLOBALIZATION_INVARIANT = "1";
    # moor pager (less replacement with sane defaults)
    PAGER = "moor";
    # moor args are configured via the MOOR env variable (see docs..)
    MOOR = "--statusbar=bold --no-clear-on-exit";
    # allow moor to be used in systemctl and journalctl calls (see journalctl manual)
    SYSTEMD_PAGERSECURE = "1";
  };

  # Put ~/.local/bin on PATH so the xdg-open shim shadows the system one.
  environment.localBinInPath = true;

  # Disable password-based SSH logins by default, including PAM prompts.
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = lib.mkDefault false;
      KbdInteractiveAuthentication = lib.mkDefault false;
    };
  };

  # enable flakes and nix command
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # D-Bus is required for many Wayland applications (and probably good to have it in general tbh...)
  services.dbus.enable = true;

  # =======================================
  # System version
  # =======================================
  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It's perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.05"; # Did you read the comment?

}
