const { ipcRenderer } = require("electron");

async function record() {
  const stream = await navigator.mediaDevices.getUserMedia({
    audio: {
      channelCount: 1,
      noiseSuppression: true,
      echoCancellation: true,
      autoGainControl: true,
    },
  });
  const context = new AudioContext({ sampleRate: 16000 });
  const source = context.createMediaStreamSource(stream);
  // Silero takes 512 mono samples per frame at 16 kHz.
  const processor = context.createScriptProcessor(512, 1, 1);
  processor.onaudioprocess = ({ inputBuffer }) => {
    ipcRenderer.send("samples", inputBuffer.getChannelData(0));
  };
  source.connect(processor);
  processor.connect(context.destination);
  await context.resume();
  ipcRenderer.send("recording");
}

record().catch((error) => ipcRenderer.send("mic-error", error.message));
