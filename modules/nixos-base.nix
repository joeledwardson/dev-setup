# Base NixOS configuration shared by all hosts
{ pkgs, lib, inputs, pkgs-unstable, ... }:

let
  # some claude slop - bundling in neovim with all of trhe relevant packages together
  neovim-bundled = let
    languageServers = with pkgs-unstable; [
      nixd
      basedpyright
      ruff
      vtsls # typescript / javascript (bundles its own tsserver)
      svelte-language-server
      biome # repo-local node_modules/.bin/biome wins when present
      tailwindcss-language-server
      lua-language-server
      marksman
      postgres-language-server
      vscode-langservers-extracted # jsonls, cssls
      yaml-language-server
      bash-language-server
      just-lsp
      mdx-language-server
      atlas
      terraform-ls
      systemd-lsp
      gopls
      rust-analyzer
      ansible-language-server
    ];
    formatters = with pkgs-unstable; [
      stylua
      prettier # repo-local node_modules/.bin/prettier wins when present
      shfmt
      shellcheck
      sql-formatter
      nixfmt
      rustfmt
    ];
    debugAdapters = with pkgs-unstable; [
      vscode-js-debug # provides `js-debug`
    ];
    runtimeTools = with pkgs-unstable; [
      ripgrep
      fd
    ];
    treesitter = pkgs-unstable.vimPlugins.nvim-treesitter.withPlugins (parsers: with parsers; [
      bash
      css
      diff
      dockerfile
      go
      hcl
      html
      javascript
      json
      luadoc
      nix
      python
      regex
      rust
      scss
      sql
      svelte
      terraform
      toml
      tsx
      typescript
      yaml
    ]);
    neovim = pkgs-unstable.wrapNeovimUnstable pkgs-unstable.neovim-unwrapped {
      wrapRc = false;
      plugins = [
        pkgs-unstable.vimPlugins.blink-cmp
        (pkgs-unstable.vimPlugins.telescope-fzf-native-nvim.overrideAttrs {
          # telescope.nvim itself is managed by vim.pack.
          dependencies = [ ];
        })
        treesitter
      ];
    };
    toolPath = lib.makeBinPath (languageServers ++ formatters ++ debugAdapters ++ runtimeTools);
  in lib.hiPrio (pkgs-unstable.writeShellScriptBin "nvim" ''
    export PATH=${toolPath}:$PATH
    exec ${neovim}/bin/nvim "$@"
  '');
in {
  imports = [ ./ssh-client.nix ];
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

  # Keep Tailscale SSH off; hosts use OpenSSH and keys from secrets/user-keys.nix.
  services.tailscale = {
    # tailscale ssh off, openssh + keys in secrets/user-keys.nix instead
    # (explicit =false, prefs persist so dropping --ssh would leave it on)
    extraSetFlags = [ "--ssh=false" ];
  };

  # Enable swap (8GB universal size for all systems)
  swapDevices = [{
    device = "/var/lib/swapfile";
    size = 32 * 1024; # 32 GiB
  }];

  environment.systemPackages = with pkgs; [
    ### core terminal utilities
    git
    vim-full # use full vim so that clipboard is supported, nano also installed by default apparently
    wget
    nix-search-cli # helpful nix-search command
    pciutils # check pci utils
    curl
    unzip
    parted
    nettools # ifconfig, netstat etc
    keyd # allows calling keyd manually (useful for keyd monitor etc..)
    file # get file type
    dig # has nslookup
    busybox # has lsof, fuser, killall
    lsof # better than busybox one (otherwise even lsof -h help isnt available!)
    socat # socket utility
    sheldon # shell plugins
    openssl
    man-pages # otherwise dont have man 5 resolv.conf etc?
    audit # give auditctl
    tcpdump
    nmap
    httpie # nice terminal alternative to postman
    fastfetch # fancy temrinal output
    moor # better version of less (i hate stupid less keybindings no escape etc)
    gptfdisk # GPT disk management
    iw # wireless helper

    ### hardware tools
    lm_sensors # temperature monitoring
    libinput # input device management tool
    usbutils # usb utilities (like lsusb)
    lshw
    hwinfo
    dmidecode
    inxi # get CPU & storage stats

    ### audio
    alsa-utils

    ### nix specific tools
    nix-tree
    nix-du
    devenv
    nix-index
    nix-inspect
    nh # nh search is REALLY helpful to replace to replace https://search.nixos.org/packages
    pkgs-unstable.nixd # Nix LSP for Zed; its extension only finds servers on PATH
    inputs.agenix.packages.${pkgs.system}.default # agenix CLI

    ### disk management
    udiskie # for status bar disks
    ntfs3g # in case of running `ntfslabel` to re-label windows partition
    exfat # in case of running `exfatlabel` to re-label SD cards etc

    ### languages
    gcc
    uv
    go
    nodejs_22 # add nodejs global - useful for adhoc `npm -g install`
    lua
    glib # contains gio, useful for viewing all mounts (including SMB etc)
    # nice to have a global python installation for messing around
    (python3.withPackages (ps: [ ps.argcomplete ])) # argcomplete for gcalcli zsh completion

    ### Database tools
    ruby
    lazysql
    pgcli
    postgresql_17

    ### TUI style tools
    lazygit
    lazydocker
    graphviz # required for madge npm package
    tomato-c # pomodoro
    duf
    gdu # replacement for ncdu (file size interactive viewer)
    dust # another replacement for du
    tabiew # CSV terminal viewer (tw is program)
    caligula # TUI for disk imaging ISO burning to USB etc
    systemd-manager-tui
    process-compose

    ### CLI tools
    tldr
    bat
    gh
    gh-markdown-preview
    glab
    tmux
    dotbot # required for dotfiles configuration
    google-cloud-sdk
    bitwarden-cli
    eza
    gnumake # provides `make` command
    fd # alternative to find
    delta # fancy syntax highlighting and pager for git
    jq
    jo # json utility
    yq-go
    crudini # section-aware editor for INI/key=value files (remmina.pref etc)
    kbd # has showkey
    evtest # like showkey but can debug events from mouse and other inputs
    htop # easier to read than btop
    navi
    skopeo # useful for searching remote docker tags (required for video consumer)
    awscli2
    ssm-session-manager-plugin
    grafana-loki # has logcli
    ansible
    go-task # has taskfile
    zoxide
    git-wt

    ### video processing
    ffmpeg

    ### neovim 0.12, with its language servers and formatters bundled in (see
    ### neovim-bundled above). These four are also wanted on the shell PATH.
    neovim-bundled
    ripgrep
    ast-grep # `sg`, completions wired in zshrc
    shellcheck
    shfmt

    # diagrams
    mermaid-cli
    d2
    librsvg # provides rsvg-convert

    # other editors
    helix # lets try this out!

    ### yazi deps
    ouch
    rich-cli
    exiftool
    mediainfo
    poppler-utils # pdftoppm required

    # for gvfs
    wsdd # needed for samba

    # mtp shite
    libmtp
    mtpfs
    simple-mtpfs
    jmtpfs

    # work stuff
    grafana-alloy
    ansible-lint

    ### unstable packages
    pkgs-unstable.opencode
    pkgs-unstable.postgres-language-server # connectionString argument only released recently
    pkgs-unstable.yazi # mediainfo plugin doesnt work with 25.05
    pkgs-unstable.zellij # v0.44.0 currently only available on unstable
    pkgs-unstable.claude-code # pinned to nixpkgs master for latest version
    pkgs-unstable.gemini-cli # latest gemini
    pkgs-unstable.codex
    pkgs-unstable.pi-coding-agent # `pi` harness (earendil-works/pi), upstream of oh-my-pi
    pkgs-unstable.goose-cli # goose coding agent (LLM harness); plain `goose` is the pressly DB migration tool
    pkgs-unstable.fzf # tmax complaining it wants v0.73+
    pkgs-unstable.just # justfile

    # try llm again for quick access to gemini
    (pkgs-unstable.llm.withPlugins { llm-gemini = true; })

  ] ++ lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
    # agent session picker for tmux; upstream only ships an x86-64 Linux binary (not pi-box)
    (callPackage ../pkgs/ccmux.nix { })
  ];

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
