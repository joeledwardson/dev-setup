{
  lib,
  writeShellApplication,
  fetchurl,
  runCommand,
  python3,
  electron,
  hyprland,
  libnotify,
  wireplumber,
  wl-clipboard,
}:
let
  python = python3.withPackages (packages: [
    packages.numpy
    packages.sherpa-onnx
  ]);
  releases = "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models";
  archive = fetchurl {
    url = "${releases}/sherpa-onnx-nemo-parakeet-tdt-0.6b-v2-int8.tar.bz2";
    hash = "sha256-MhOOV2tPB0FVuzxR86fCQsdBlItfzixuZwz79DzNR3U=";
  };
  model = runCommand "parakeet-tdt-0.6b-v2-int8" { } ''
    mkdir "$out"
    tar -xjf ${archive} --strip-components=1 -C "$out"
  '';
  vad = fetchurl {
    url = "${releases}/silero_vad.onnx";
    hash = "sha256-niRJ4Qh0ltjUyrqQfyPgvT942R+lUkebucI6wJy7H9Y=";
  };
in
writeShellApplication {
  name = "dictate";
  runtimeInputs = [
    hyprland
    libnotify
    wireplumber
    wl-clipboard
  ];
  runtimeEnv = {
    DICTATE_PYTHON = "${python}/bin/python3";
    DICTATE_MODEL = "${model}";
    DICTATE_VAD = "${vad}";
  };
  passthru.tests.recognition = runCommand "dictate-recognition" {
    DICTATE_MODEL = model;
    DICTATE_VAD = vad;
  } ''
    ${python}/bin/python3 -I ${./test.py} ${./app/recognize.py}
    touch "$out"
  '';
  text = ''
    case "''${1:-}" in
      toggle) exec ${lib.getExe electron} --ozone-platform=wayland ${./app}/main.cjs ;;
      status)
        marker="$XDG_RUNTIME_DIR/dictate/recording"
        if [[ -s "$marker" ]] && kill -0 "$(<"$marker")" 2>/dev/null; then
          echo '{"text":"󰍬","class":"active","tooltip":"Recording"}'
        else
          echo '{"text":"󰍭","class":"inactive","tooltip":"Ready"}'
        fi
        ;;
      *) echo "Usage: dictate toggle|status" >&2; exit 2 ;;
    esac
  '';
  meta = {
    description = "Local English dictation for Hyprland with Parakeet v2";
    platforms = lib.platforms.linux;
    mainProgram = "dictate";
  };
}
