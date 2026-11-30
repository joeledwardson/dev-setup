# Neru: Vimium-style keyboard navigation for the whole desktop.
# https://github.com/y3owk1n/neru
#
# Runs the Neru daemon as a systemd user service (anchored on
# graphical-session.target, which uwsm activates) and puts the prebuilt binary
# on PATH.
#
# Neru needs the `input` group to grab keyboards via its evdev proxy. Without
# it, Neru falls back to "overlay keyboard focus" on Wayland, which is flaky:
# the second key of a multi-key hint label never completes. The group is added
# per-host in hosts/*/configuration.nix (worker207 and joel-desktop-work).
#
# Modes are bound as Hyprland SUPER chords (configs/hypr/hyprland.lua) rather
# than Neru's own evdev `[hotkeys]`, so a chord fires even when no mode is open.
#
# Neru also writes /dev/uinput for its scroll wheel and key proxy. That comes
# for free from the existing ydotool udev rule + `ydotool` group (see
# nixos-core-desktop.nix): both tools only need to write /dev/uinput, which is
# a multiplexing device, so they coexist without conflict.
#
# Config is the standard dotfiles file configs/neru/config.toml, symlinked to
# ~/.config/neru/config.toml by install.conf.yaml. `config` is blanked below so
# the module emits no --config and `neru launch` reads that file directly.

{ pkgs, inputs, ... }:
{
  imports = [ inputs.neru.nixosModules.default ];

  services.neru = {
    enable = true;
    # Prebuilt release binary, already patchelf'd + wrapped for Nix (runtime
    # libs and TESSDATA_PREFIX resolve inside the store).
    package = inputs.neru.packages.${pkgs.stdenv.hostPlatform.system}.default;
    # Empty on purpose: the module bakes whatever `config`/`settings`/
    # `configFile` it is given into the store and passes it as --config, which
    # would freeze the dotfiles file at build time. Leaving it empty makes the
    # module emit no --config, so `neru launch` reads ~/.config/neru/config.toml
    # (the install.conf.yaml symlink) and `neru config reload` works live.
    config = "";
  };
}
