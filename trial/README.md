# Try Noctalia in a NixOS guest

The guest uses the same Noctalia module, widgets and Hyprland shortcuts as the desktops. No host activation or libvirt service is required for this trial.

Run from the worktree root on x86-64 Linux with Nix and KVM. Choose a throwaway password for the guest lock screen when OpenSSL prompts. Its hash goes into the Nix store. The tester account signs in automatically.

```bash
lab=$(mktemp -d)
trial/prepare.sh "$lab/share"
TRIAL_HASH="$(openssl passwd -6)" nix build --impure -f trial/vm.nix -o "$lab/vm"
cd "$lab"
SHARED_DIR="$lab/share" ./vm/bin/run-noctalia-lab-vm
```

The first launch can show Noctalia’s welcome screen. The guest starts Hyprland, Noctalia, Neru and the network tray applet. The VM uses four virtual processors, 4.5 GiB of memory, software rendering, silent audio and a simulated battery. It has no network interface. QEMU shares the Nix store and a private exchange directory with the guest. Keep personal files out of the exchange directory.

* **Super + Space** launches apps. **Super + A** opens Control Center.
* **Super + F** scans the full screen for Neru hints, including the bar.
* **Super + V** opens text and image history. **Super + X** opens capture options and stops a recording.
* **Super + Shift + C** copies the last code from a notification body. The notification-code user service listens for desktop notifications. Noctalia displays the alerts.
* **Super + U** toggles dictation. A test audio source is needed for speech in the silent VM.
* **Super + Backspace** opens the session menu. Choose Shut Down to stop the VM.

The virtual disk stays in the temporary directory. Run the last command there to boot it again. Rerun the preparation script to refresh the Hyprland dotfiles copied at login. Rebuild the guest for changes to Noctalia defaults or plugins.

To check code copying, run `notify-send 'Example login' 'Your code is 004283'` in the guest, dismiss the alert with **Super + C**, then press **Super + Shift + C**. Paste with **Ctrl + Shift + V** in Kitty. Both leading zeroes should appear. The first standalone 4–8 digit number in a new notification body replaces the saved code. Messages without a match leave it unchanged.
