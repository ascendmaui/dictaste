/**
 * Dictaste Windows Client
 * - Tray app + lime brand icon
 * - Global shortcut Ctrl+Shift+Space starts/stops mic capture
 * - Web Speech / OpenAI Whisper / local whisper.cpp STT in always-on-top HUD
 * - Auto polish via /api/v1/polish or BYOK LLM (NVIDIA / OpenAI / Gemini / Grok / Ollama) + localCleanup fallback
 * - Hardened BrowserWindows, OS safeStorage key encryption, and execFile subprocesses
 */
const {
  app,
  Tray,
  Menu,
  nativeImage,
  globalShortcut,
  clipboard,
  BrowserWindow,
  ipcMain,
  shell,
  Notification,
  safeStorage,
} = require("electron");
const path = require("path");
const fs = require("fs");
const http = require("http");
const https = require("https");
const crypto = require("crypto");
const { execFile } = require("child_process");
const {
  CANONICAL_API_BASE,
  defaultConfig,
  validateApiBase,
  validateExternalUrl,
  sanitizeConfigInput,
  serializeConfigForDisk,
  deserializeConfigFromDisk,
  hasAnyPolishCredential,
  resolvePolishPlan,
  extractPolishedText,
  validateWhisperCliInvocation,
  redactSecrets,
  localCleanup,
} = require("./security");

const CONFIG_PATH = path.join(app.getPath("userData"), "config.json");
const DEFAULT_API = CANONICAL_API_BASE;
const MAX_HTTP_RESPONSE_BYTES = 1_048_576;
const MAX_AUDIO_BASE64_CHARS = 34_000_000;
const REQUEST_TIMEOUT_MS = 25_000;
const WHISPER_TIMEOUT_MS = 60_000;

function loadConfig() {
  try {
    const rawObj = JSON.parse(fs.readFileSync(CONFIG_PATH, "utf8"));
    const { config, needsMigration } = deserializeConfigFromDisk(rawObj, safeStorage);
    if (needsMigration) {
      saveConfig(config);
    }
    return config;
  } catch {
    return defaultConfig();
  }
}

function saveConfig(nextCfg) {
  const clean = sanitizeConfigInput(nextCfg, defaultConfig());
  fs.mkdirSync(path.dirname(CONFIG_PATH), { recursive: true, mode: 0o700 });
  const diskPayload = serializeConfigForDisk(clean, safeStorage);
  fs.writeFileSync(CONFIG_PATH, JSON.stringify(diskPayload, null, 2), { mode: 0o600 });
  return clean;
}

/** 16×16 lime “D” tray icon (PNG buffer, no assets needed). */
function makeTrayIcon() {
  const png = Buffer.from(
    "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAMElEQVQ4T2NkYGD4z0ABYBzVMKoB" +
      "BgP+MzAw/GdG5jMyMqJLgDQjCyBrGHUDhtMNAABmQQf9vQZ0dwAAAABJRU5ErkJggg==",
    "base64"
  );
  let img = nativeImage.createFromBuffer(png);
  if (img.isEmpty()) {
    img = nativeImage.createEmpty();
  }
  return img.resize({ width: 16, height: 16 });
}

let tray = null;
let settingsWin = null;
let hudWin = null;
let listening = false;
let cfg = null;

function requestJson(url, { method = "GET", headers = {}, body, allowLoopbackHttp = false } = {}) {
  return new Promise((resolve, reject) => {
    let parsed;
    try {
      parsed = new URL(url);
    } catch {
      reject(new Error("Invalid request URL"));
      return;
    }
    const host = parsed.hostname.toLowerCase();
    const isLoopback = host === "localhost" || host === "127.0.0.1" || host === "[::1]" || host === "::1";
    const isHttps = parsed.protocol === "https:";
    const isPermittedLocalHttp = allowLoopbackHttp && isLoopback && parsed.protocol === "http:";
    if (!isHttps && !isPermittedLocalHttp) {
      reject(new Error("Only HTTPS endpoints are permitted"));
      return;
    }

    const transport = parsed.protocol === "http:" ? http : https;
    const defaultPort = parsed.protocol === "http:" ? 80 : 443;
    const payload = body === undefined ? null : typeof body === "string" ? body : JSON.stringify(body);
    const req = transport.request(
      {
        hostname: parsed.hostname,
        path: parsed.pathname + parsed.search,
        port: parsed.port || defaultPort,
        method,
        headers: {
          "Content-Type": "application/json",
          ...(payload ? { "Content-Length": Buffer.byteLength(payload, "utf8") } : {}),
          ...headers,
        },
      },
      (res) => {
        const chunks = [];
        let totalBytes = 0;
        let aborted = false;

        res.on("data", (chunk) => {
          totalBytes += chunk.length;
          if (totalBytes > MAX_HTTP_RESPONSE_BYTES) {
            aborted = true;
            req.destroy(new Error("Response exceeded size limit"));
            return;
          }
          chunks.push(chunk);
        });

        res.on("end", () => {
          if (aborted) return;
          const data = Buffer.concat(chunks).toString("utf8");
          try {
            resolve({ status: res.statusCode, json: JSON.parse(data || "{}") });
          } catch {
            resolve({ status: res.statusCode, json: { raw: data } });
          }
        });
      }
    );

    req.setTimeout(REQUEST_TIMEOUT_MS, () => {
      req.destroy(new Error("Request timed out"));
    });
    req.on("error", (err) => reject(new Error(redactSecrets(err.message || err))));
    if (payload) req.write(payload);
    req.end();
  });
}

async function polishText(text) {
  const source = String(text || "");
  if (!cfg.polish || !source.trim()) return source;
  // Build ordered managed/BYOK/localhost-Ollama request steps; keep /api/v1/polish reference explicit.
  const plan = resolvePolishPlan(source, cfg, DEFAULT_API);
  for (const step of plan) {
    try {
      const targetUrl =
        step.provider === "managed"
          ? `${validateApiBase(cfg.apiBase || DEFAULT_API)}/api/v1/polish`
          : step.url;
      const { status, json } = await requestJson(targetUrl, {
        method: "POST",
        headers: step.headers,
        body: step.body,
        allowLoopbackHttp: Boolean(step.allowLoopbackHttp),
      });
      if (status >= 200 && status < 300) {
        const polished = extractPolishedText(step.provider, json, source);
        if (polished) return polished;
      }
    } catch {
      /* fall through to next configured provider or deterministic local cleanup */
    }
  }
  return localCleanup(source);
}

/**
 * W1 STT: OpenAI Whisper API (BYO key) from webm/wav base64 payload.
 */
function transcribeOpenAI(base64, mime = "audio/webm") {
  return new Promise((resolve, reject) => {
    if (!cfg.openAIKey) {
      reject(new Error("OpenAI key missing for Whisper STT"));
      return;
    }
    if (typeof base64 !== "string" || base64.length > MAX_AUDIO_BASE64_CHARS) {
      reject(new Error("Audio payload exceeds maximum allowed size"));
      return;
    }

    const buf = Buffer.from(base64, "base64");
    const boundary = "----DictasteBoundary" + crypto.randomUUID();
    const safeMime = typeof mime === "string" && mime.startsWith("audio/") ? mime : "audio/webm";
    const ext = safeMime.includes("wav") ? "wav" : safeMime.includes("mp4") ? "mp4" : "webm";
    const preamble =
      `--${boundary}\r\n` +
      `Content-Disposition: form-data; name="model"\r\n\r\nwhisper-1\r\n` +
      `--${boundary}\r\n` +
      `Content-Disposition: form-data; name="file"; filename="dictation.${ext}"\r\n` +
      `Content-Type: ${safeMime}\r\n\r\n`;
    const closing = `\r\n--${boundary}--\r\n`;
    const body = Buffer.concat([
      Buffer.from(preamble, "utf8"),
      buf,
      Buffer.from(closing, "utf8"),
    ]);

    const req = https.request(
      {
        hostname: "api.openai.com",
        path: "/v1/audio/transcriptions",
        method: "POST",
        headers: {
          Authorization: `Bearer ${cfg.openAIKey}`,
          "Content-Type": `multipart/form-data; boundary=${boundary}`,
          "Content-Length": body.length,
        },
      },
      (res) => {
        const chunks = [];
        let totalBytes = 0;
        let aborted = false;

        res.on("data", (chunk) => {
          totalBytes += chunk.length;
          if (totalBytes > MAX_HTTP_RESPONSE_BYTES) {
            aborted = true;
            req.destroy(new Error("Whisper response exceeded size limit"));
            return;
          }
          chunks.push(chunk);
        });

        res.on("end", () => {
          if (aborted) return;
          const data = Buffer.concat(chunks).toString("utf8");
          try {
            const json = JSON.parse(data || "{}");
            if (res.statusCode === 200 && json.text) {
              resolve(json.text);
            } else {
              reject(new Error(redactSecrets(json.error?.message || `Whisper HTTP ${res.statusCode}`)));
            }
          } catch (e) {
            reject(new Error(redactSecrets(e.message || e)));
          }
        });
      }
    );

    req.setTimeout(WHISPER_TIMEOUT_MS, () => {
      req.destroy(new Error("Whisper request timed out"));
    });
    req.on("error", (err) => reject(new Error(redactSecrets(err.message || err))));
    req.write(body);
    req.end();
  });
}

/**
 * W1 offline: spawn whisper.cpp via execFile (no shell interpolation).
 * Expects 16kHz wav/audio path.
 */
function transcribeWhisperCli(wavPath) {
  return new Promise((resolve, reject) => {
    let invocation;
    try {
      invocation = validateWhisperCliInvocation(cfg.whisperBin, cfg.whisperModel, wavPath, fs);
    } catch (err) {
      reject(err);
      return;
    }

    execFile(
      invocation.file,
      invocation.args,
      { timeout: 120_000, maxBuffer: 8 * 1024 * 1024, windowsHide: true },
      (err, stdout, stderr) => {
        if (err) {
          reject(new Error(redactSecrets(stderr || err.message)));
          return;
        }
        const text = String(stdout || "")
          .split("\n")
          .map((l) => l.replace(/^\[[^\]]+\]\s*/, "").trim())
          .filter(Boolean)
          .join(" ")
          .trim();
        resolve(text);
      }
    );
  });
}

function pasteText(text) {
  if (!text) return;
  const prev = clipboard.readText();
  clipboard.writeText(text);
  // Windows: SendKeys Ctrl+V into focused window without invoking cmd.exe shell.
  execFile(
    "powershell.exe",
    [
      "-NoProfile",
      "-NonInteractive",
      "-Command",
      "Add-Type -AssemblyName System.Windows.Forms; Start-Sleep -Milliseconds 80; [System.Windows.Forms.SendKeys]::SendWait('^v')",
    ],
    { timeout: 5000, windowsHide: true },
    () => {
      setTimeout(() => clipboard.writeText(prev), 500);
    }
  );
}

function notify(body) {
  try {
    if (Notification.isSupported()) {
      new Notification({ title: "Dictaste", body: redactSecrets(body) }).show();
    }
  } catch {
    /* ignore */
  }
}

function setTrayLabel() {
  if (!tray) return;
  tray.setToolTip(
    listening
      ? "Dictaste — listening (Ctrl+Shift+Space to stop)"
      : "Dictaste — ready (Ctrl+Shift+Space)"
  );
}

function broadcastStatus(extra = {}) {
  const payload = { listening, ...extra };
  if (settingsWin && !settingsWin.isDestroyed()) {
    settingsWin.webContents.send("status", payload);
  }
  if (hudWin && !hudWin.isDestroyed()) {
    hudWin.webContents.send("status", payload);
  }
}

function hardenedWebPreferences() {
  return {
    preload: path.join(__dirname, "preload.js"),
    contextIsolation: true,
    nodeIntegration: false,
    sandbox: true,
    webSecurity: true,
    allowRunningInsecureContent: false,
  };
}

function lockNavigation(win) {
  win.webContents.setWindowOpenHandler(() => ({ action: "deny" }));
  win.webContents.on("will-navigate", (event) => {
    event.preventDefault();
  });
}

function ensureHud() {
  if (hudWin && !hudWin.isDestroyed()) return hudWin;
  hudWin = new BrowserWindow({
    width: 360,
    height: 120,
    frame: false,
    transparent: true,
    alwaysOnTop: true,
    resizable: false,
    skipTaskbar: true,
    show: false,
    backgroundColor: "#00000000",
    webPreferences: hardenedWebPreferences(),
  });
  lockNavigation(hudWin);
  hudWin.loadFile(path.join(__dirname, "hud.html"));
  hudWin.on("closed", () => {
    hudWin = null;
  });
  return hudWin;
}

function showHud() {
  const w = ensureHud();
  w.showInactive();
  w.setAlwaysOnTop(true, "screen-saver");
}

function hideHud() {
  if (hudWin && !hudWin.isDestroyed()) hudWin.hide();
}

async function startListening() {
  if (listening) return;
  listening = true;
  setTrayLabel();
  showHud();
  broadcastStatus({ phase: "listening" });
  if (hudWin && !hudWin.isDestroyed()) {
    hudWin.webContents.send("dictate-control", {
      action: "start",
      sttMode: cfg.sttMode || "webspeech",
    });
  }
  if (!hasAnyPolishCredential(cfg)) {
    openSettings();
  }
}

async function stopListening() {
  if (!listening) return;
  listening = false;
  setTrayLabel();
  broadcastStatus({ phase: "stopping" });
  if (hudWin && !hudWin.isDestroyed()) {
    hudWin.webContents.send("dictate-control", { action: "stop" });
  }
}

function toggleListen() {
  if (listening) stopListening();
  else startListening();
}

function openSettings() {
  if (settingsWin && !settingsWin.isDestroyed()) {
    settingsWin.focus();
    return;
  }
  settingsWin = new BrowserWindow({
    width: 480,
    height: 720,
    title: "Dictaste",
    backgroundColor: "#0A0A0B",
    webPreferences: hardenedWebPreferences(),
  });
  lockNavigation(settingsWin);
  settingsWin.loadFile(path.join(__dirname, "settings.html"));
  settingsWin.on("closed", () => {
    settingsWin = null;
  });
}

function createTray() {
  const img = makeTrayIcon();
  tray = new Tray(img);
  const menu = Menu.buildFromTemplate([
    { label: "Dictaste", enabled: false },
    { type: "separator" },
    {
      label: "Toggle dictation (Ctrl+Shift+Space)",
      click: () => toggleListen(),
    },
    { label: "Settings…", click: () => openSettings() },
    {
      label: "Open dashboard",
      click: () => {
        const base = validateApiBase(cfg.apiBase || DEFAULT_API);
        shell.openExternal(validateExternalUrl(`${base}/dashboard`));
      },
    },
    {
      label: "Download / releases",
      click: () => {
        const base = validateApiBase(cfg.apiBase || DEFAULT_API);
        shell.openExternal(validateExternalUrl(`${base}/download`));
      },
    },
    { type: "separator" },
    { label: "Quit Dictaste", click: () => app.quit() },
  ]);
  tray.setContextMenu(menu);
  setTrayLabel();
  tray.on("click", () => openSettings());
}

app.whenReady().then(() => {
  cfg = loadConfig();
  createTray();
  ensureHud();
  globalShortcut.register("CommandOrControl+Shift+Space", () => toggleListen());

  ipcMain.handle("get-config", () => cfg);
  ipcMain.handle("save-config", (_e, next) => {
    cfg = saveConfig(sanitizeConfigInput(next, cfg));
    return cfg;
  });
  ipcMain.handle("polish-and-paste", async (_e, text) => {
    const polished = await polishText(String(text || ""));
    if (cfg.autoPaste !== false) pasteText(polished);
    return polished;
  });
  ipcMain.handle("open-external", (_e, url) => {
    const safeUrl = validateExternalUrl(url);
    return shell.openExternal(safeUrl);
  });
  ipcMain.handle("set-listening", (_e, on) => {
    if (on) startListening();
    else stopListening();
    return listening;
  });

  /** HUD finished a session with transcript and/or audio — STT + polish + paste */
  ipcMain.handle("session-complete", async (_e, payload = {}) => {
    listening = false;
    setTrayLabel();
    hideHud();
    const safePayload = payload && typeof payload === "object" ? payload : {};
    let raw = String(safePayload.text || "").trim();
    const mode = cfg.sttMode || "webspeech";

    // Prefer audio STT when mode is openai / whisper-cli and audio present
    if (!raw && typeof safePayload.audioBase64 === "string" && safePayload.audioBase64.length > 0) {
      if (safePayload.audioBase64.length > MAX_AUDIO_BASE64_CHARS) {
        const msg = "Audio recording exceeded maximum allowed size.";
        notify(msg);
        broadcastStatus({ phase: "idle", last: "", error: msg });
        return { polished: "", error: msg };
      }

      broadcastStatus({ phase: "transcribing" });
      try {
        const mime = typeof safePayload.mime === "string" ? safePayload.mime : "audio/webm";
        if (mode === "openai") {
          raw = await transcribeOpenAI(safePayload.audioBase64, mime);
        } else if (mode === "whisper-cli") {
          const ext = mime.includes("wav") ? "wav" : "webm";
          const tmp = path.join(app.getPath("temp"), `dictaste-${crypto.randomUUID()}.${ext}`);
          fs.writeFileSync(tmp, Buffer.from(safePayload.audioBase64, "base64"), { mode: 0o600 });
          try {
            raw = await transcribeWhisperCli(tmp);
          } finally {
            try {
              fs.unlinkSync(tmp);
            } catch {
              /* ignore */
            }
          }
        }
      } catch (e) {
        const safeErr = redactSecrets(e && e.message ? e.message : String(e));
        notify(`STT failed: ${safeErr}`);
        broadcastStatus({ phase: "idle", last: "", error: safeErr });
        return { polished: "", error: safeErr };
      }
    }

    raw = String(raw || "").trim();
    if (!raw) {
      broadcastStatus({ phase: "idle", last: "" });
      return { polished: "" };
    }
    broadcastStatus({ phase: "polishing", last: raw });
    const polished = await polishText(raw);
    if (cfg.autoPaste !== false) pasteText(polished);
    broadcastStatus({ phase: "idle", last: polished });
    notify(polished.length > 80 ? polished.slice(0, 77) + "…" : polished);
    return { polished };
  });

  if (!hasAnyPolishCredential(cfg)) {
    setTimeout(() => openSettings(), 400);
  }
});

app.on("will-quit", () => {
  globalShortcut.unregisterAll();
});

app.on("window-all-closed", (e) => {
  e.preventDefault?.();
});
