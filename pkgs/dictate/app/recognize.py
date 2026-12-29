"""Decode microphone frames locally. A blank input line finishes an utterance."""

import base64
import json
import os
import sys
from pathlib import Path

import numpy as np
import sherpa_onnx

model = Path(os.environ["DICTATE_MODEL"])
recognizer = sherpa_onnx.OfflineRecognizer.from_transducer(
    encoder=str(model / "encoder.int8.onnx"),
    decoder=str(model / "decoder.int8.onnx"),
    joiner=str(model / "joiner.int8.onnx"),
    tokens=str(model / "tokens.txt"),
    model_type="nemo_transducer",
    num_threads=4,
)

# Decode at natural pauses so long recordings don't become one model input.
config = sherpa_onnx.VadModelConfig()
config.silero_vad.model = os.environ["DICTATE_VAD"]
config.silero_vad.max_speech_duration = 15
detector = sherpa_onnx.VoiceActivityDetector(config, buffer_size_in_seconds=30)
parts = []
for line in sys.stdin.buffer:
    if line == b"\n":
        detector.flush()
    else:
        samples = np.frombuffer(base64.b64decode(line), dtype="<f4")
        detector.accept_waveform(samples)

    while not detector.empty():
        stream = recognizer.create_stream()
        stream.accept_waveform(16000, detector.front.samples)
        detector.pop()
        recognizer.decode_stream(stream)
        parts.append(stream.result.text.strip())

    if line == b"\n":
        print(json.dumps(" ".join(parts).strip()), flush=True)
        parts.clear()
        detector.reset()
