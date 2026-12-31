# Shared tools without the workstation services, firewall or swap file.
{ pkgs, lib, inputs, pkgs-unstable, ... }:

let
  # Keep editor tools on Neovim’s private PATH.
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
    pkgs-unstable.codex
    pkgs-unstable.claude-code
    pkgs-unstable.opencode
    pkgs-unstable.postgres-language-server # connectionString argument only released recently
    pkgs-unstable.yazi # mediainfo plugin doesnt work with 25.05
    pkgs-unstable.zellij # v0.44.0 currently only available on unstable
    pkgs-unstable.gemini-cli # latest gemini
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
}
