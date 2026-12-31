{
  description = "NixOS configuration of joel";

  inputs = {
    nixflix = {
      url = "github:kiriwalawren/nixflix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Keep degen-home on the cached Vulkan build until unstable packages shaderc offline.
    nixpkgs-ollama.url = "github:NixOS/nixpkgs/0e38b80e89954d74990f056730ca713b6d95cdd6";
    # Update on dev-box. Only the module directory should enter the store, never the face photos.
    face-stream.url = "path:/home/claude/facial-recognition/nix";
    # Pin tracked collector code from dev-box and keep local snapshots out of the store.
    register-snapshots = {
      url = "git+file:///home/claude/politician-trading-research";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixarr.url = "github:rasmus-kirk/nixarr";
    agenix.url = "github:ryantm/agenix";
    # Vimium-style keyboard navigation for the whole desktop
    neru = {
      url = "github:y3owk1n/neru";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # live tree of pending systemd units on the boot console (https://codeberg.org/wvhulle/bootvine)
    bootvine = {
      url = "git+https://codeberg.org/wvhulle/bootvine";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # inputs are resolved to flakes.
  outputs = inputs@{ nixpkgs, nixpkgs-unstable, nixflix, ... }:
    let
      x86System = "x86_64-linux";
      archSystem = "aarch64-linux";
      mkPkgs = sys:
        import nixpkgs-unstable {
          system = sys;
          config = {
            allowUnfree = true;
            # this is required for stremio (some nixos nonsense IDK)
            permittedInsecurePackages = [ "qtwebengine-5.15.19" "olm-3.2.16" ];
          };
        };
      commonGroups = [
        "networkmanager" # give user access to network manager (see https://wiki.nixos.org/wiki/NetworkManager)
        "wheel" # give access to sudo commands, not sure if required tbh (see https://unix.stackexchange.com/questions/152442/what-is-the-significance-of-the-wheel-group)
        "video" # legacy? not sure if needed for capture devices (https://wiki.archlinux.org/title/Users_and_groups#Pre-systemd_groups)
        "plugdev" # this is required (I think) for udiskie
        "docker" # non root access to docker
        "ydotool" # access the ydotoold socket to inject synthetic input (Wayland automation)
        "netbird-wt0" # netbird daemon socket access for the tray UI. NB: this group only exists on the host running the netbird client; other hosts log a harmless "unknown group" warning on activation and skip it.
      ];
      mkArgs = sys: {
        pkgs-unstable = mkPkgs sys;
        inherit inputs commonGroups;
        # Other hosts need dev-box's SSH details without loading its local inputs.
        sshHostConfigs.dev-box = import ./hosts/dev-box/identity.nix;
      };
    in {
      packages.${x86System}.dictate = nixpkgs.legacyPackages.${x86System}.callPackage ./pkgs/dictate { };

      nixosConfigurations = {
        # =======================================
        # work devices: NetBird + office LAN (nixos-work.nix), no Tailscale
        # =======================================
        # desktop work PC
        "joel-desktop-work" = nixpkgs.lib.nixosSystem {
          system = x86System;
          specialArgs = mkArgs x86System;
          modules = [
            inputs.agenix.nixosModules.default
            inputs.bootvine.nixosModules.default
            ./modules/nixos-base.nix
            ./modules/nixos-core-desktop.nix
            ./modules/nixos-extended-desktop.nix
            ./modules/nixos-dictation.nix
            ./hosts/joel-desktop-work/configuration.nix
            (import ./modules/nixos-netbird.nix { tray = true; })
            ./modules/nixos-work.nix
          ];
        };

        # work laptop
        "joel-degen-laptop" = nixpkgs.lib.nixosSystem {
          system = x86System;
          specialArgs = mkArgs x86System;
          modules = [
            inputs.agenix.nixosModules.default
            inputs.bootvine.nixosModules.default
            ./modules/nixos-base.nix
            ./modules/nixos-core-desktop.nix
            ./modules/nixos-extended-desktop.nix
            ./modules/nixos-dictation.nix
            ./hosts/joel-degen-laptop/configuration.nix
            (import ./modules/nixos-netbird.nix { tray = true; })
            ./modules/nixos-work.nix
            # laptop keyboard
            (import ./modules/nixos-keyd.nix {
              keyboardIds = [ "0001:0001:09650417" ];
            })
          ];
        };

        # work-from-home mini PC
        "joel-wfh-rdp" = nixpkgs.lib.nixosSystem {
          system = x86System;
          specialArgs = mkArgs x86System;
          modules = [
            inputs.agenix.nixosModules.default
            inputs.bootvine.nixosModules.default
            ./modules/nixos-base.nix
            ./modules/nixos-core-desktop.nix
            ./modules/nixos-extended-desktop.nix
            ./modules/nixos-dictation.nix
            ./hosts/joel-wfh-rdp/configuration.nix
            (import ./modules/nixos-netbird.nix { tray = true; })
            ./modules/nixos-work.nix
          ];
        };

        # worker207 — work-only sandbox box with a desktop
        "worker207" = nixpkgs.lib.nixosSystem {
          system = x86System;
          specialArgs = mkArgs x86System;
          modules = [
            inputs.agenix.nixosModules.default
            ./modules/nixos-base.nix
            ./modules/nixos-core-desktop.nix
            ./modules/nixos-extended-desktop.nix
            ./modules/nixos-sandbox.nix
            ./hosts/worker207/configuration.nix
            (import ./modules/nixos-netbird.nix { tray = true; })
            ./modules/nixos-work.nix
          ];
        };

        # =======================================
        # personal devices: Tailscale
        # =======================================
        # Surface Pro 7, Intel i5-1035G4, 8 GB
        "surface-pro" = nixpkgs.lib.nixosSystem {
          system = x86System;
          specialArgs = mkArgs x86System;
          modules = [
            inputs.agenix.nixosModules.default
            inputs.nixos-hardware.nixosModules.microsoft-surface-pro-intel
            ./modules/nixos-base-packages.nix
            ./modules/nixos-core-desktop.nix
            ./modules/nixos-extended-desktop.nix
            ./hosts/surface-pro/configuration.nix
            (import ./modules/nixos-tailscale.nix { tray = true; operator = "jollof"; })
          ];
        };

        # desktop home PC
        "jollof-home" = nixpkgs.lib.nixosSystem {
          system = x86System;
          specialArgs = mkArgs x86System;
          modules = [
            inputs.agenix.nixosModules.default
            inputs.bootvine.nixosModules.default
            ./modules/nixos-beszel-agent.nix
            ./modules/nixos-base.nix
            ./modules/nixos-core-desktop.nix
            ./modules/nixos-extended-desktop.nix
            ./modules/nixos-dictation.nix
            ./hosts/jollof-home/configuration.nix
            (import ./modules/nixos-tailscale.nix { tray = true; operator = "jollof"; })
          ];
        };

        # personal laptop
        "degen-home" = nixpkgs.lib.nixosSystem {
          system = x86System;
          specialArgs = mkArgs x86System;
          modules = [
            inputs.agenix.nixosModules.default
            inputs.bootvine.nixosModules.default
            ./modules/nixos-beszel-agent.nix
            ./modules/nixos-base.nix
            ./modules/nixos-core-desktop.nix
            ./modules/nixos-extended-desktop.nix
            ./hosts/degen-home/configuration.nix
            (import ./modules/nixos-tailscale.nix { tray = true; operator = "jollof"; })
            # laptop keyboard
            (import ./modules/nixos-keyd.nix {
              # Built-in keyboard uses the Keychron shortcuts on Right Alt.
              keychronLayoutIds = [ "0001:0001:09b4e68d" ];
              # Home external keyboard from Tim's bedroom
              keyboardIds = [ "1c4f:0002:3c76615e" ];
            })
          ];
        };

        # dev box — home dev workspace, sandbox with a desktop (replaced pi-box)
        "dev-box" = nixpkgs.lib.nixosSystem {
          system = x86System;
          specialArgs = mkArgs x86System;
          modules = [
            inputs.agenix.nixosModules.default
            inputs.bootvine.nixosModules.default
            ./modules/nixos-beszel-agent.nix
            ./modules/nixos-base.nix
            ./modules/nixos-core-desktop.nix
            ./modules/nixos-extended-desktop.nix
            ./modules/nixos-sandbox.nix
            ./hosts/dev-box/configuration.nix
            (import ./modules/nixos-tailscale.nix { tray = true; operator = "claude"; })
          ];
        };

        # streaming box — headless permanent services
        "streaming-server" = nixpkgs.lib.nixosSystem {
          system = x86System;
          specialArgs = mkArgs x86System;
          modules = [
            nixflix.nixosModules.default
            inputs.agenix.nixosModules.default
            ./modules/nixos-beszel-agent.nix
            ./modules/nixos-base.nix
            ./modules/nixos-sandbox.nix
            ./hosts/streaming-server/configuration.nix
            (import ./modules/nixos-tailscale.nix { operator = "claude"; })
          ];
        };

        # =======================================
        # other
        # =======================================
        # live installer ISO — build with:
        "installer" = nixpkgs.lib.nixosSystem {
          system = x86System;
          specialArgs = mkArgs x86System;
          modules = [ ./hosts/installer ];
        };

      };

      darwinConfigurations = {
        # M1 Mac mini — macOS host for the iMessage bridge. on the office LAN, but
        # keeps its own Tailscale (hosts/joels-mac-mini/darwin.nix) and no NetBird
        "joels-mac-mini" = inputs.nix-darwin.lib.darwinSystem {
          specialArgs = mkArgs "aarch64-darwin";
          modules = [
            inputs.agenix.darwinModules.default
            ./modules/darwin-beszel-agent.nix
            ./modules/nixos-sandbox.nix
            ./hosts/joels-mac-mini/darwin.nix
          ];
        };
      };

    };

}
