# dictate

Local English dictation for Hyprland. From the dev-setup repository, build
with `nix build .#dictate` or install the package in a NixOS configuration
with `pkgs.callPackage ./pkgs/dictate { }`.

Bind `dictate toggle` to a key. Press once and wait for “Listening”, then
press again to copy the transcript to the clipboard and paste it into the
original window. If focus changes, the text stays on the clipboard without
being pasted. Hyprland sends the paste directly to the window so holding Super
cannot turn the transcript into desktop shortcuts. `dictate status`
prints Waybar JSON.

The first invocation keeps a local recognizer running for the session.
Only the recording window opens the default microphone. Electron requests
noise suppression, echo cancellation and automatic gain. Audio passes
through a pipe to sherpa-onnx, which splits speech at pauses with Silero
and transcribes it with NVIDIA Parakeet TDT 0.6B v2. No audio files are saved.

Nix downloads the [sherpa-onnx models](https://k2-fsa.github.io/sherpa/onnx/pretrained_models/offline-transducer/nemo-transducer-models.html).
The [Parakeet weights](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v2)
are licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
Run `nix build .#dictate.tests.recognition --no-link` to check a short clip,
silence and a longer recording without opening the microphone.
