#!/usr/bin/env bash
set -euo pipefail

# Dictaste 4-stage recursive self-improvement sentinel loop.
# Usage:
#   bash scripts/self-improve-loop.sh --local
#   bash scripts/self-improve-loop.sh --live

MODE="${1:---local}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

echo "================================================================="
echo " Dictaste Recursive Self-Improvement Sentinel ($MODE)"
echo " Repo root: $REPO_ROOT"
echo "================================================================="

# ── Stage 1: Surface & Release Integrity ───────────────────────────────────────
echo ""
echo "[Stage 1] Checking monorepo layout & release surfaces..."
REQUIRED_PATHS=(
  "LICENSE-MIT"
  "LICENSE-APACHE"
  "TRADEMARK.md"
  "SECURITY.md"
  "README.md"
  "CONTRIBUTING.md"
  "ROADMAP.md"
  "mac"
  "windows"
  "universal"
  "evals/cases.json"
  "evals/polish-bench.mjs"
  "evals/local-cleanup.mjs"
)
MISSING=0
for p in "${REQUIRED_PATHS[@]}"; do
  if [ -e "$p" ]; then
    echo "  ✓ $p"
  else
    echo "  ✗ MISSING: $p"
    MISSING=$((MISSING + 1))
  fi
done
if [ "$MISSING" -gt 0 ]; then
  echo "Stage 1 failed ($MISSING missing paths)."
  exit 1
fi

LIVE_STATUS="skipped (--local mode)"
if [ "$MODE" = "--live" ]; then
  echo "  Checking live dictaste.com & GitHub Release endpoints..."
  HEADERS="$(curl -sSI https://dictaste.com || true)"
  if ! printf '%s' "$HEADERS" | grep -qiE '^HTTP/.* 200'; then
    echo "  ✗ https://dictaste.com did not return HTTP 200"
    exit 1
  fi
  echo "  ✓ https://dictaste.com HTTP 200"
  if printf '%s' "$HEADERS" | grep -qi 'strict-transport-security:'; then
    echo "  ✓ HSTS header present"
  else
    echo "  ✗ Missing HSTS header on https://dictaste.com"
    exit 1
  fi
  if printf '%s' "$HEADERS" | grep -qi 'content-security-policy:'; then
    echo "  ✓ CSP header present"
  else
    echo "  ✗ Missing CSP header on https://dictaste.com"
    exit 1
  fi

  APPCAST="$(curl -sSL https://github.com/ascendmaui/dictaste/releases/download/v0.1.6/appcast.xml || true)"
  if printf '%s' "$APPCAST" | grep -q 'sparkle:edSignature='; then
    echo "  ✓ v0.1.6 appcast.xml contains Sparkle EdDSA signature"
  else
    echo "  ✗ v0.1.6 appcast.xml missing Sparkle EdDSA signature"
    exit 1
  fi

  MAC_SUMS="$(curl -sSL https://github.com/ascendmaui/dictaste/releases/download/v0.1.6/SHA256SUMS || true)"
  WIN_SUMS="$(curl -sSL https://github.com/ascendmaui/dictaste/releases/download/win-0.1.92/SHA256SUMS || true)"
  if printf '%s' "$MAC_SUMS" | grep -q '21dff8736b67fec39c96b09d3c4b2b01b5f2d4a43e3672583cd1a3dd170715b6' && \
     printf '%s' "$WIN_SUMS" | grep -q 'cce6a05bd9fe6132aff4c7b7bcf33bc54cefe863ab8cc2da40bc009e45d4795a'; then
    echo "  ✓ Live v0.1.6 & win-0.1.92 SHA256SUMS match README.md"
  else
    echo "  ✗ Live SHA256SUMS checksum mismatch vs README.md"
    exit 1
  fi
  LIVE_STATUS="healthy (HTTP 200, HSTS+CSP, EdDSA appcast, checksums verified)"
fi

# ── Stage 2: Security & Secret Hygiene Gate ────────────────────────────────────
echo ""
echo "[Stage 2] Running secret & anti-pattern hygiene scan..."
HYGIENE_HITS=0

# Scan for real secret prefixes, raw Vercel IDs, personal emails, or shell exec() in Electron main.
# Note: exclude test files and redaction definitions where dummy prefixes are intentionally tested.
SCAN_OUTPUT="$(python3 - << 'PY'
import os, re, sys

patterns = [
    ("OpenAI/Stripe live key", re.compile(r"\bsk-(?:proj|live)-[A-Za-z0-9_-]{16,}")),
    ("NVIDIA live key", re.compile(r"\bnvapi-[A-Za-z0-9_-]{16,}")),
    ("xAI live key", re.compile(r"\bxai-[A-Za-z0-9_-]{16,}")),
    ("Google AI key", re.compile(r"\bAIza[0-9A-Za-z_-]{20,}")),
    ("Dictaste live token", re.compile(r"\b(?:dt|fd)_live_[A-Za-z0-9_-]{12,}")),
    ("Raw Vercel ID", re.compile(r"\b(?:prj|team|dpl)_[A-Za-z0-9]{12,}")),
    ("Personal Gmail leak", re.compile(r"(?:johnmatveyev|simpsonvilleai)@gmail\.com", re.I)),
]

ignore_dirs = {".git", "node_modules", "dist", "build", ".venv"}
ignore_files = {"latest-scorecard.json"}
hits = []

for root, dirs, files in os.walk("."):
    dirs[:] = [d for d in dirs if d not in ignore_dirs]
    for fn in files:
        if fn in ignore_files or fn.endswith((".png", ".ico", ".icns", ".dmg", ".zip", ".svg")):
            continue
        if ".test." in fn or "security.test" in fn:
            continue
        path = os.path.join(root, fn)
        try:
            with open(path, "r", encoding="utf-8", errors="ignore") as f:
                for lineno, line in enumerate(f, 1):
                    for label, pat in patterns:
                        if pat.search(line):
                            # Allow benign dummy placeholder text in docs if explicitly marked
                            if "example" in line.lower() or "dummy" in line.lower() or "should-not-leak" in line.lower():
                                continue
                            hits.append(f"{path}:{lineno}: {label}")
        except OSError:
            pass

win_main = os.path.join("windows", "src", "main.js")
if os.path.exists(win_main):
    with open(win_main, "r", encoding="utf-8") as f:
        src = f.read()
    if re.search(r"\bexec\s*\(", src):
        hits.append(f"{win_main}: unsafe child_process.exec() found")
    if "nodeIntegration: true" in src:
        hits.append(f"{win_main}: nodeIntegration: true found")

for h in hits:
    print("  ✗", h)
sys.exit(1 if hits else 0)
PY
)" || HYGIENE_HITS=1

if [ -n "$SCAN_OUTPUT" ]; then
  printf '%s\n' "$SCAN_OUTPUT"
fi
if [ "$HYGIENE_HITS" -ne 0 ]; then
  echo "Stage 2 failed: security/OPSEC hygiene violation detected."
  exit 1
fi
echo "  ✓ Zero leaked keys, Vercel IDs, personal emails, or unsafe Electron exec()/nodeIntegration"

# ── Stage 3: Quality & Regression Eval Gate ────────────────────────────────────
echo ""
echo "[Stage 3] Running polish evals & client verification suites..."
node evals/polish-bench.mjs

if [ -d "windows/test" ]; then
  node --test windows/test/*.test.mjs
fi
if [ -f "windows/scripts/verify-mvp.mjs" ]; then
  node windows/scripts/verify-mvp.mjs
fi
if [ -d "universal/node_modules" ] && command -v pnpm >/dev/null 2>&1; then
  pnpm --dir universal test
else
  echo "  ℹ Skipping pnpm --dir universal test (universal/node_modules not installed in this checkout)"
fi

# ── Stage 4: Recursive Improvement Backlog Synthesis ──────────────────────────
echo ""
echo "[Stage 4] Synthesizing evals/improvement-backlog.md..."
LIVE_STATUS="$LIVE_STATUS" python3 - << 'PY'
import json, os
from datetime import datetime, timezone

with open("evals/latest-scorecard.json", "r", encoding="utf-8") as f:
    sc = json.load(f)

c0 = sc["cycle0"]
c1 = sc["cycle1"]
now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
live_status = os.environ.get("LIVE_STATUS", "unknown")

lines = [
    "# Dictaste Autonomous Improvement Backlog",
    "",
    f"- **Last Sentinel Run:** {now}",
    f"- **Surface & Live Release Gate:** {live_status}",
    f"- **Polish Benchmark (Cycle 0 -> Cycle 1):** {c0['passed']}/{sc['totalCases']} ({c0['passRate']*100:.1f}%) -> {c1['passed']}/{sc['totalCases']} ({c1['passRate']*100:.1f}%) (+{c1['deltaPassCount']} cases)",
    f"- **Prompt-Injection & Output Safety Gate:** {sc['safetyPassRate']*100:.1f}%",
    "",
    "## Category Breakdown",
    "",
    "| Category | Cycle 0 | Cycle 1 | Status |",
    "| :--- | :---: | :---: | :---: |",
]

for cat, stats in sc["categories"].items():
    ok = "PASS" if stats["cycle1Rate"] >= 1.0 else "IMPROVE"
    lines.append(f"| `{cat}` | {stats['cycle0Passed']}/{stats['total']} | {stats['cycle1Passed']}/{stats['total']} | {ok} |")

lines.extend([
    "",
    "## Shipped Recursive Loops",
    "",
    "- **Cycle 1:** Upgraded deterministic cleanup (`local-cleanup.mjs` synced to `universal/` & `windows/`), hardened Electron `safeStorage` + Swift Keychain + `<transcript>` isolation.",
    "- **Cycle 2:** Shipped localhost Ollama / LM Studio OpenAI-compatible provider across `mac/`, `windows/`, and `universal/`, direct BYOK polish (NVIDIA, OpenAI, Gemini, Grok) on Windows & macOS, and expanded `evals/cases.json` to 62 cases (spoken CLI `--flags`, self-repairs, multilingual fillers).",
    "",
    "## Prioritized Next Recursive Loops",
    "",
    "1. **Cycle 3 — Windows Highlight-to-Speak (`Ctrl+Shift+R`):** Bring macOS `SelectionMonitor` + SAPI / `/api/v1/tts` parity to `windows/src/main.js` guarded by `test/security.test.mjs` (#9).",
    "2. **Cycle 4 — Custom Vocabulary Sync & Whisper.cpp WER Gate:** Share personal terminology lists across `mac/`, `windows/`, and `universal/`, plus optional audio WER fixture checks when `whisper-cli` is present in CI (#8).",
    "3. **Cycle 5 — macOS Spoken Editing Commands & Packaging:** Add `FlowDictate` -> `Dictaste` TCC-safe bundle migration, Homebrew Cask formula, and signed Windows/Winget packaging (#10, #11, #13).",
    "",
])

with open("evals/improvement-backlog.md", "w", encoding="utf-8") as f:
    f.write("\n".join(lines))
PY

echo "  ✓ Updated evals/latest-scorecard.json and evals/improvement-backlog.md"
echo ""
echo "=== Sentinel complete ==="
