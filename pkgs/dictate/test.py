"""Exercise the warm worker with the model's own English speech fixture."""

import base64
import json
import os
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

fixture = Path(os.environ["DICTATE_MODEL"]) / "test_wavs/0.wav"
with wave.open(str(fixture)) as audio:
    assert audio.getnchannels() == 1 and audio.getframerate() == 16000
    speech = np.frombuffer(audio.readframes(audio.getnframes()), dtype="<i2") / 32768


def recording(samples):
    frames = []
    for offset in range(0, len(samples), 512):
        chunk = samples[offset : offset + 512]
        frame = np.pad(chunk, (0, 512 - len(chunk))).astype("<f4")
        frames.append(base64.b64encode(frame) + b"\n")
    return b"".join(frames) + b"\n"


silence = np.zeros(16000)
long_speech = np.tile(np.concatenate([speech, silence]), 4)
output = subprocess.check_output(
    [sys.executable, "-I", sys.argv[1]],
    input=recording(speech) + recording(silence) + recording(long_speech),
    timeout=90,
)
first, quiet, last = [json.loads(line) for line in output.splitlines()]
assert "old portrait" in first.lower(), first
assert quiet == "", quiet
assert last.lower().count("old portrait") == 4, last
