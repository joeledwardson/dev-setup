# Disposable NixOS guest. No host activation, NIC, or forwarded ports.
let
  repo = builtins.getFlake (toString ../.);
  system = "x86_64-linux";
  unstable = repo.inputs.nixpkgs-unstable.legacyPackages.${system};
  passwordHash = builtins.getEnv "TRIAL_HASH";
  guest = repo.inputs.nixpkgs.lib.nixosSystem {
    inherit system;
    modules = [
      ({ lib, pkgs, ... }: {
        networking.hostName = "noctalia-lab";
        system.stateVersion = "26.05";
        boot.loader.grub.enable = false;
        boot.kernelModules = [ "virtio_gpu" "uinput" "test_power" ];
        hardware.graphics.enable = true;
        virtualisation.vmVariant.virtualisation = {
          cores = 4;
          memorySize = 4608;
          diskSize = 6144;
          qemu.networkingOptions = lib.mkForce [ "-nic none" ];
          qemu.options = [
            "-vga none" "-device virtio-vga,xres=1440,yres=900"
            "-audiodev none,id=silent"
            "-device intel-hda" "-device hda-duplex,audiodev=silent"
          ];
        };
        users.users.tester = {
          isNormalUser = true;
          uid = 1000;
          initialHashedPassword = passwordHash;
          extraGroups = [ "video" "input" "ydotool" ];
        };
        programs.hyprland.enable = true;
        programs.ydotool.enable = true;
        services.udev.extraRules = ''
          KERNEL=="uinput", GROUP="ydotool", MODE="0660", OPTIONS+="static_node=uinput"
        '';
        networking.networkmanager.enable = true;
        programs.dconf.enable = true;
        security.rtkit.enable = true;
        services.pipewire = {
          enable = true;
          pulse.enable = true;
          alsa.enable = true;
        };
        services.upower.enable = true;
        # Feed the existing shortcut from notification bodies without running SwayNC.
        systemd.user.services.notification-code = {
          description = "Remember the latest verification code for Super+Shift+C";
          wantedBy = [ "default.target" ];
          unitConfig.ConditionUser = "tester";
          serviceConfig = {
            Restart = "on-failure";
            UMask = "0077";
          };
          path = [ pkgs.systemd pkgs.jq pkgs.gnugrep pkgs.coreutils ];
          script = ''
            set -o pipefail
            busctl --user --json=short monitor \
              --match="type='method_call',path='/org/freedesktop/Notifications',interface='org.freedesktop.Notifications',member='Notify'" |
              jq --unbuffered --raw-output0 '.payload.data[4] | strings' |
              while IFS= read -r -d "" body; do
                SWAYNC_BODY="$body" ${pkgs.bash}/bin/bash ${../configs/swaync/stash-code.sh}
              done
          '';
        };
        services.greetd = {
          enable = true;
          settings.default_session = {
            user = "tester";
            command = toString (pkgs.writeShellScript "start-desktop" ''
              export LIBGL_ALWAYS_SOFTWARE=1
              export AQ_NO_MODIFIERS=1
              export XDG_CONFIG_HOME="$HOME/.config"
              mkdir -p "$XDG_CONFIG_HOME"
              cp -rT /tmp/shared/config "$XDG_CONFIG_HOME"
              chmod -R u+w "$XDG_CONFIG_HOME"
              exec ${pkgs.hyprland}/bin/start-hyprland > "$HOME/compositor.log" 2>&1
            '');
          };
        };
        fonts.packages = with pkgs; [ nerd-fonts.space-mono noto-fonts noto-fonts-color-emoji ];
        environment.systemPackages = with pkgs; [
          unstable.noctalia repo.packages.${system}.dictate repo.inputs.neru.packages.${system}.default
          kitty fuzzel jq socat libnotify grim slurp hyprshot wf-recorder wl-clipboard
          playerctl wireplumber pulseaudio alsa-utils brightnessctl wtype yazi
          pavucontrol htop procps xdg-utils ripgrep networkmanagerapplet
          espeak-ng
        ];
      })
    ];
  };
in
assert passwordHash != "";
guest.config.system.build.vm
