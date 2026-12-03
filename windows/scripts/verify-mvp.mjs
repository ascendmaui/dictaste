#!/usr/bin/env node
/**
 * Static security and packaging sanity check for Dictaste Windows (no Electron required).
 */
import { readFileSync, existsSync } from "fs";
import { resolve, dirname } from "path";
import { fileURLToPath } from "url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const need = [
  "src/main.js",
  "src/security.js",
  "src/preload.js",
  "src/settings.html",
  "src/hud.html",
  "test/security.test.mjs",
  "package.json",
  "build/icon.ico",
  "build/icon.png",
];
let bad = 0;

function pass(m) {
  console.log("  ✓", m);
}
function fail(m) {
  console.log("  ✗", m);
  bad++;
}

console.log("\nDictaste Windows verify\n");

for (const f of need) {
  if (existsSync(resolve(root, f))) pass(f);
  else fail(`missing ${f}`);
}

const main = readFileSync(resolve(root, "src/main.js"), "utf8");
const security = readFileSync(resolve(root, "src/security.js"), "utf8");
const settingsHtml = readFileSync(resolve(root, "src/settings.html"), "utf8");
const hudHtml = readFileSync(resolve(root, "src/hud.html"), "utf8");
const pkg = JSON.parse(readFileSync(resolve(root, "package.json"), "utf8"));

if (pkg.productName === "Dictaste" || pkg.build?.productName === "Dictaste") pass("productName Dictaste");
else fail("productName not Dictaste");

if (pkg.build?.appId === "com.dictaste.windows") pass("appId com.dictaste.windows");
else fail("appId wrong");

if (pkg.build?.icon || pkg.build?.win?.icon) pass("package icon configured");
else fail("package icon not configured");

for (const s of [
  "Ctrl+Shift+Space",
  "CommandOrControl+Shift+Space",
  "transcribeOpenAI",
  "transcribeWhisperCli",
  "session-complete",
  "/api/v1/polish",
  "safeStorage",
  "sandbox: true",
  "nodeIntegration: false",
  "contextIsolation: true",
  "execFile",
]) {
  if (main.includes(s)) pass(`main.js has ${s}`);
  else fail(`main.js missing ${s}`);
}

if (security.includes("https://dictaste.com")) pass("security.js uses canonical https://dictaste.com");
else fail("security.js missing https://dictaste.com");

if (/\bexec\s*\(/.test(main)) fail("dangerous shell exec() call detected in main.js");
else pass("no shell exec() in main.js (execFile only)");

if (/dictaste\.vercel\.app/.test(main) || /dictaste\.vercel\.app/.test(settingsHtml)) {
  fail("stale dictaste.vercel.app reference in Windows source");
} else {
  pass("no stale dictaste.vercel.app in Windows UI/main");
}

if (hudHtml.includes("Content-Security-Policy") && settingsHtml.includes("Content-Security-Policy")) {
  pass("CSP meta tag present in HUD and Settings");
} else {
  fail("missing Content-Security-Policy meta tag");
}

if (/FlowDictate|flowdictate/.test(main)) fail("FlowDictate leak in main.js");
else pass("no FlowDictate in main.js");

if (/FlowDictate|flowdictate/.test(hudHtml)) fail("FlowDictate leak in hud.html");
else pass("no FlowDictate in hud.html");

console.log(`\n=== ${bad === 0 ? "OK" : "FAILED"} (${bad} issues) ===\n`);
process.exit(bad > 0 ? 1 : 0);
