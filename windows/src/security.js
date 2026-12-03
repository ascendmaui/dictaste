/**
 * Security, configuration persistence, and deterministic local cleanup helpers
 * for Dictaste Windows. Pure CommonJS so they can be unit-tested cleanly without
 * an Electron display server.
 */
const fs = require("fs");

const CANONICAL_API_BASE = "https://dictaste.com";
const LEGACY_VERCEL_HOSTS = new Set(["dictaste.vercel.app"]);
const ALLOWED_MANAGED_API_HOSTS = new Set(["dictaste.com", "www.dictaste.com"]);
const ALLOWED_EXTERNAL_HOSTS = new Set([
  "dictaste.com",
  "www.dictaste.com",
  "github.com",
  "ascendmaui.github.io",
]);
const ALLOWED_STT_MODES = new Set(["webspeech", "openai", "whisper-cli"]);

const SECRET_PATTERNS = [
  [/Bearer\s+[A-Za-z0-9._~+/=-]{8,}/gi, "[REDACTED]"],
  [/\b(?:sk|rk|pk)-[A-Za-z0-9_-]{10,}\b/g, "[REDACTED]"],
  [/\bxai-[A-Za-z0-9_-]{10,}\b/g, "[REDACTED]"],
  [/\bnvapi-[A-Za-z0-9_-]{10,}\b/g, "[REDACTED]"],
  [/\bAIza[A-Za-z0-9_-]{16,}\b/g, "[REDACTED]"],
  [/\b(?:dt|fd)_(?:live|test|dev)_[A-Za-z0-9_-]{8,}\b/g, "[REDACTED]"],
  [/([?&](?:api_?)?key=)[^&\s]+/gi, "$1[REDACTED]"],
];

function validateApiBase(raw, { allowLocalhost = false } = {}) {
  const trimmed = String(raw || "").trim();
  if (!trimmed) return CANONICAL_API_BASE;

  let parsed;
  try {
    parsed = new URL(trimmed);
  } catch {
    return CANONICAL_API_BASE;
  }

  if (parsed.username || parsed.password || parsed.search || parsed.hash) {
    return CANONICAL_API_BASE;
  }

  const host = parsed.hostname.toLowerCase();
  const protocol = parsed.protocol.toLowerCase();

  if (LEGACY_VERCEL_HOSTS.has(host)) {
    return CANONICAL_API_BASE;
  }

  if (allowLocalhost && (host === "localhost" || host === "127.0.0.1")) {
    if (protocol === "http:" || protocol === "https:") {
      return parsed.origin;
    }
    return CANONICAL_API_BASE;
  }

  if (protocol === "https:" && ALLOWED_MANAGED_API_HOSTS.has(host)) {
    return parsed.origin;
  }

  return CANONICAL_API_BASE;
}

function validateExternalUrl(raw) {
  const trimmed = String(raw || "").trim();
  let parsed;
  try {
    parsed = new URL(trimmed);
  } catch {
    throw new Error("Blocked untrusted external URL");
  }

  if (
    parsed.protocol.toLowerCase() !== "https:" ||
    parsed.username ||
    parsed.password ||
    !ALLOWED_EXTERNAL_HOSTS.has(parsed.hostname.toLowerCase())
  ) {
    throw new Error("Blocked untrusted external URL");
  }

  return parsed.toString();
}

function defaultConfig() {
  return {
    apiBase: CANONICAL_API_BASE,
    licenseKey: "",
    polish: true,
    autoPaste: true,
    /** webspeech | openai | whisper-cli */
    sttMode: "webspeech",
    openAIKey: "",
    /** Absolute path to whisper.cpp `whisper-cli` or `main` binary (optional offline) */
    whisperBin: "",
    whisperModel: "",
  };
}

function sanitizeConfigInput(input, current = defaultConfig()) {
  const base = { ...defaultConfig(), ...(current || {}) };
  if (!input || typeof input !== "object" || Array.isArray(input)) {
    return base;
  }

  const next = { ...base };
  if (Object.prototype.hasOwnProperty.call(input, "apiBase")) {
    next.apiBase = validateApiBase(input.apiBase);
  }
  if (Object.prototype.hasOwnProperty.call(input, "licenseKey")) {
    next.licenseKey = String(input.licenseKey || "").trim().slice(0, 256);
  }
  if (Object.prototype.hasOwnProperty.call(input, "openAIKey")) {
    next.openAIKey = String(input.openAIKey || "").trim().slice(0, 256);
  }
  if (Object.prototype.hasOwnProperty.call(input, "polish")) {
    next.polish = Boolean(input.polish);
  }
  if (Object.prototype.hasOwnProperty.call(input, "autoPaste")) {
    next.autoPaste = Boolean(input.autoPaste);
  }
  if (Object.prototype.hasOwnProperty.call(input, "sttMode")) {
    const mode = String(input.sttMode || "").trim();
    next.sttMode = ALLOWED_STT_MODES.has(mode) ? mode : "webspeech";
  }
  if (Object.prototype.hasOwnProperty.call(input, "whisperBin")) {
    next.whisperBin = String(input.whisperBin || "").trim().slice(0, 512);
  }
  if (Object.prototype.hasOwnProperty.call(input, "whisperModel")) {
    next.whisperModel = String(input.whisperModel || "").trim().slice(0, 512);
  }

  return next;
}

function serializeConfigForDisk(cfg, safeStorageLike) {
  const clean = sanitizeConfigInput(cfg, defaultConfig());
  const canEncrypt = Boolean(safeStorageLike && safeStorageLike.isEncryptionAvailable && safeStorageLike.isEncryptionAvailable());
  const out = {
    apiBase: clean.apiBase,
    polish: clean.polish,
    autoPaste: clean.autoPaste,
    sttMode: clean.sttMode,
    whisperBin: clean.whisperBin,
    whisperModel: clean.whisperModel,
  };

  if (canEncrypt) {
    if (clean.licenseKey) {
      out.licenseKeyEncrypted = "enc:v1:" + safeStorageLike.encryptString(clean.licenseKey).toString("base64");
    }
    if (clean.openAIKey) {
      out.openAIKeyEncrypted = "enc:v1:" + safeStorageLike.encryptString(clean.openAIKey).toString("base64");
    }
  } else {
    // Fallback only if OS key storage is unavailable on headless systems.
    out.licenseKey = clean.licenseKey;
    out.openAIKey = clean.openAIKey;
  }

  return out;
}

function decryptSecretField(encValue, safeStorageLike) {
  if (typeof encValue !== "string" || !encValue.startsWith("enc:v1:")) return "";
  if (!safeStorageLike || !safeStorageLike.isEncryptionAvailable || !safeStorageLike.isEncryptionAvailable()) {
    return "";
  }
  try {
    const raw = encValue.slice("enc:v1:".length);
    return safeStorageLike.decryptString(Buffer.from(raw, "base64")).trim();
  } catch {
    return "";
  }
}

function deserializeConfigFromDisk(rawObj, safeStorageLike) {
  if (!rawObj || typeof rawObj !== "object" || Array.isArray(rawObj)) {
    return { config: defaultConfig(), needsMigration: false };
  }

  const canEncrypt = Boolean(safeStorageLike && safeStorageLike.isEncryptionAvailable && safeStorageLike.isEncryptionAvailable());
  let needsMigration = false;

  const rawApiBase = typeof rawObj.apiBase === "string" ? rawObj.apiBase.trim() : "";
  const normalizedApiBase = validateApiBase(rawApiBase);
  if (rawApiBase && rawApiBase !== normalizedApiBase) {
    needsMigration = true;
  }

  let licenseKey = decryptSecretField(rawObj.licenseKeyEncrypted, safeStorageLike);
  if (!licenseKey && typeof rawObj.licenseKey === "string" && rawObj.licenseKey.trim()) {
    licenseKey = rawObj.licenseKey.trim();
    if (canEncrypt) needsMigration = true;
  } else if (typeof rawObj.licenseKey === "string" && canEncrypt) {
    needsMigration = true;
  }

  let openAIKey = decryptSecretField(rawObj.openAIKeyEncrypted, safeStorageLike);
  if (!openAIKey && typeof rawObj.openAIKey === "string" && rawObj.openAIKey.trim()) {
    openAIKey = rawObj.openAIKey.trim();
    if (canEncrypt) needsMigration = true;
  } else if (typeof rawObj.openAIKey === "string" && canEncrypt) {
    needsMigration = true;
  }

  const config = sanitizeConfigInput(
    {
      apiBase: normalizedApiBase,
      licenseKey,
      openAIKey,
      polish: rawObj.polish,
      autoPaste: rawObj.autoPaste,
      sttMode: rawObj.sttMode,
      whisperBin: rawObj.whisperBin,
      whisperModel: rawObj.whisperModel,
    },
    defaultConfig()
  );

  return { config, needsMigration };
}

function validateWhisperCliInvocation(whisperBin, whisperModel, wavPath, fsMod = fs) {
  const bin = String(whisperBin || "").trim();
  if (!bin || bin.startsWith("-")) {
    throw new Error("whisper-cli binary path is invalid or not configured");
  }
  if (!fsMod.existsSync(bin) || !fsMod.statSync(bin).isFile()) {
    throw new Error("whisper-cli binary not found");
  }

  const model = String(whisperModel || "").trim();
  if (model) {
    if (model.startsWith("-")) {
      throw new Error("whisper model path cannot start with '-'");
    }
    if (!fsMod.existsSync(model) || !fsMod.statSync(model).isFile()) {
      throw new Error("whisper model file not found");
    }
  }

  const audio = String(wavPath || "").trim();
  if (!audio || audio.startsWith("-")) {
    throw new Error("Invalid temporary audio path");
  }

  const args = model ? ["-m", model, "-f", audio, "-nt", "-np"] : ["-f", audio, "-nt", "-np"];
  return { file: bin, args };
}

function redactSecrets(message) {
  let out = String(message || "");
  for (const [pattern, replacement] of SECRET_PATTERNS) {
    out = out.replace(pattern, replacement);
  }
  return out.slice(0, 280);
}

function localCleanup(text) {
  const source = String(text || "").replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, "");
  const rawParagraphs = source.replace(/\r\n?/g, "\n").split(/\n\s*\n+/);
  const cleanedParagraphs = [];

  for (const rawParagraph of rawParagraphs) {
    let p = rawParagraph.replace(/[\t\n]+/g, " ").trim();
    if (!p) continue;

    // Protect URLs and inline code spans before normalization.
    const tokens = [];
    const stash = (prefix, value) => {
      const idx = tokens.length;
      tokens.push(value);
      return `\uE000${prefix}_${idx}\uE001`;
    };

    p = p.replace(/`[^`]+`/g, (m) => stash("CODE", m));
    p = p.replace(/https?:\/\/[^\s)]+/gi, (m) => stash("URL", m));

    // Spoken single-token self-corrections (e.g., "Tuesday, scratch that, Wednesday").
    p = p.replace(/(^|\s)([A-Za-z0-9$€£%_.':/-]+),?\s+\bscratch that\b,?\s+/gi, "$1");
    p = p.replace(/(^|\s)([A-Za-z0-9$€£%_.':/-]+),\s*\bno wait\b,\s+/gi, "$1");

    // Filler words without leaving orphan commas or crushed ellipses.
    p = p.replace(/\u2026/g, "...");
    p = p.replace(/^(?:\s*\b(?:um+|uh+|erm+|ah+|hmm+)\b(?:\.\.\.|[,.])?)+(?=\s|$)/i, "");
    p = p.replace(/,\s*\b(?:um+|uh+|erm+|ah+|hmm+)\b(?=\s*\.\.\.)/gi, "");
    p = p.replace(/\b(?:um+|uh+|erm+|ah+|hmm+)\b(?:(?!\.\.)[,.])?\s*/gi, "");
    p = p.replace(/^you know,\s+/i, "");
    p = p.replace(/,\s*you know\s*,/gi, ", ");

    // Collapse accidental word stutters while preserving "had had" and "that that".
    p = p.replace(/\b([A-Za-z]+)(?:\s+\1\b)+/gi, (_full, word) =>
      /^(?:had|that)$/i.test(word) ? `${word} ${word}` : word
    );

    // Capitalize standalone lowercase pronoun "i" and contractions ("i'm", "i'll", "i've", "i'd").
    p = p.replace(/(?<![.\w-])i(?=(?:'(?:m|ll|ve|d)\b|\s|$|[,!?;.]))(?!\.(?:e|g)\b)/g, "I");

    // Clean punctuation spacing while preserving ellipses.
    p = p.replace(/\.\.\./g, "\uE000ELLIPSIS\uE001");
    p = p.replace(/\s+([,.;!?])/g, "$1");
    p = p.replace(/([,.;!?]){2,}/g, "$1");
    p = p.replace(/([,;])\s*([.!?])/g, "$2");
    p = p.replace(/,\s*,+/g, ",");
    p = p.replace(/\uE000ELLIPSIS\uE001/g, "...");

    p = p.replace(/\s{2,}/g, " ");
    p = p.replace(/^[,;:\s]+/, "").replace(/[,;]+\s*$/, "").trim();
    if (!p || !/[A-Za-z0-9]/.test(p)) continue;

    // Capitalize paragraph start and sentence starts (not after "...").
    p = p.replace(/^([a-z])/, (_, c) => c.toUpperCase());
    p = p.replace(/([.!?]\s+)([a-z])/g, (match, sep, c, offset, str) => {
      if (offset >= 2 && str.slice(offset - 2, offset + 1) === "...") {
        return match;
      }
      return sep + c.toUpperCase();
    });

    const endsWithProtectedUrlOrCode = /\uE000(?:URL|CODE)_\d+\uE001$/.test(p);

    // Restore protected tokens.
    p = p.replace(/\uE000(?:CODE|URL)_(\d+)\uE001/g, (_, idx) => tokens[Number(idx)]);

    if (!endsWithProtectedUrlOrCode && !/[.!?:;)\]"`']$/.test(p)) {
      p += ".";
    }
    cleanedParagraphs.push(p);
  }

  return cleanedParagraphs.join("\n\n");
}

module.exports = {
  CANONICAL_API_BASE,
  ALLOWED_MANAGED_API_HOSTS,
  ALLOWED_EXTERNAL_HOSTS,
  ALLOWED_STT_MODES,
  validateApiBase,
  validateExternalUrl,
  defaultConfig,
  sanitizeConfigInput,
  serializeConfigForDisk,
  deserializeConfigFromDisk,
  validateWhisperCliInvocation,
  redactSecrets,
  localCleanup,
};
