const { app, BrowserWindow, ipcMain } = require("electron");
const { execFileSync, spawn } = require("node:child_process");
const { mkdirSync, rmSync, writeFileSync } = require("node:fs");
const path = require("node:path");
const { createInterface } = require("node:readline");

const profile = path.join(process.env.XDG_RUNTIME_DIR, "dictate");
const marker = path.join(profile, "recording");
mkdirSync(profile, { recursive: true, mode: 0o700 });
app.setPath("userData", profile);
app.disableHardwareAcceleration();

let worker;
let recorder;
let target;
let transcribing = false;
let notification;
let timeout;

function notify(message, duration = 2500) {
  const args = ["-e", "-p", "-t", String(duration)];
  if (notification) args.push("-r", notification);
  notification = execFileSync("notify-send", [...args, "Dictation", message]).toString().trim();
}

function fail(error) {
  try {
    notify(error.message);
  } finally {
    app.exit(1);
  }
}

function activeWindow() {
  return JSON.parse(execFileSync("hyprctl", ["-j", "activewindow"]));
}

function insert(line) {
  clearTimeout(timeout);
  transcribing = false;
  const text = JSON.parse(line);
  if (!text) return notify("No speech detected.");
  // Virtual keyboard events combine with a held Super key and trigger global
  // bindings. Deliver one paste directly to the original window instead.
  execFileSync("wl-copy", [], { input: text, stdio: ["pipe", "ignore", "ignore"] });
  const current = activeWindow();
  if (!/^0x[0-9a-f]+$/i.test(target) || current.address !== target) {
    return notify("Window changed. Copied to clipboard.");
  }
  const terminal = /^(kitty|foot|footclient|Alacritty|com\.mitchellh\.ghostty|org\.wezfurlong\.wezterm)$/i;
  const mods = terminal.test(current.class) ? "CTRL SHIFT" : "CTRL";
  const paste = `hl.dsp.send_shortcut({mods='${mods}',key='v',window='address:${target}'})`;
  const result = execFileSync("hyprctl", ["dispatch", paste], { encoding: "utf8" });
  if (result.trim() !== "ok") return notify("Couldn't paste. Copied to clipboard.");
  notify("Done", 600);
}

function toggle() {
  if (transcribing) return;
  if (recorder) {
    clearTimeout(timeout);
    recorder.destroy();
    recorder = null;
    rmSync(marker, { force: true });
    transcribing = true;
    notify("Transcribing…", 0);
    worker.stdin.write("\n");
    timeout = setTimeout(() => fail(new Error("Transcription timed out.")), 30000);
    return;
  }

  const volume = execFileSync("wpctl", ["get-volume", "@DEFAULT_AUDIO_SOURCE@"]);
  if (volume.includes("[MUTED]")) return notify("Unmute the microphone in sound settings.");
  target = activeWindow().address;
  recorder = new BrowserWindow({
    show: false,
    webPreferences: { preload: path.join(__dirname, "microphone.cjs"), backgroundThrottling: false },
  });
  timeout = setTimeout(() => fail(new Error("Microphone failed to start.")), 10000);
  recorder.webContents.once("render-process-gone", () => fail(new Error("Microphone capture stopped.")));
  recorder.loadFile(path.join(__dirname, "microphone.html")).catch(fail);
}

function start() {
  worker = spawn(process.env.DICTATE_PYTHON, ["-I", path.join(__dirname, "recognize.py")], {
    stdio: ["pipe", "pipe", "inherit"],
  });
  worker.on("error", fail);
  worker.stdin.on("error", fail);
  worker.on("exit", () => fail(new Error("Speech recognizer stopped.")));
  createInterface({ input: worker.stdout }).on("line", insert);

  ipcMain.on("mic-error", (_, message) => fail(new Error(message)));
  ipcMain.on("recording", (event) => {
    if (event.sender !== recorder?.webContents) return;
    clearTimeout(timeout);
    writeFileSync(marker, String(process.pid));
    notify("Listening… Super+U to finish", 0);
  });
  ipcMain.on("samples", (event, samples) => {
    if (event.sender === recorder?.webContents) {
      worker.stdin.write(Buffer.from(samples.buffer).toString("base64") + "\n");
    }
  });
  toggle();
}

if (app.requestSingleInstanceLock()) {
  // Keep the model warm across toggles. Only the hidden recorder owns the mic.
  process.on("uncaughtException", fail);
  app.on("window-all-closed", () => {});
  app.on("will-quit", () => rmSync(marker, { force: true }));
  app.on("second-instance", toggle);
  app.whenReady().then(start).catch(fail);
} else {
  app.quit();
}
