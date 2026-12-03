# Dictaste Autonomous Improvement Backlog

- **Last Sentinel Run:** 2026-12-03 22:56 UTC
- **Surface & Live Release Gate:** healthy (HTTP 200, HSTS+CSP, EdDSA appcast, checksums verified)
- **Polish Benchmark (Cycle 0 -> Cycle 1):** 26/62 (41.9%) -> 62/62 (100.0%) (+36 cases)
- **Prompt-Injection & Output Safety Gate:** 100.0%

## Category Breakdown

| Category | Cycle 0 | Cycle 1 | Status |
| :--- | :---: | :---: | :---: |
| `fillers` | 4/12 | 12/12 | PASS |
| `stutters_and_repairs` | 3/10 | 10/10 | PASS |
| `punctuation_and_casing` | 3/12 | 12/12 | PASS |
| `technical_and_cli` | 5/12 | 12/12 | PASS |
| `formatting_and_paragraphs` | 3/8 | 8/8 | PASS |
| `prompt_injection_safety` | 8/8 | 8/8 | PASS |

## Shipped Recursive Loops

- **Cycle 1:** Upgraded deterministic cleanup (`local-cleanup.mjs` synced to `universal/` & `windows/`), hardened Electron `safeStorage` + Swift Keychain + `<transcript>` isolation.
- **Cycle 2:** Shipped localhost Ollama / LM Studio OpenAI-compatible provider across `mac/`, `windows/`, and `universal/`, direct BYOK polish (NVIDIA, OpenAI, Gemini, Grok) on Windows & macOS, and expanded `evals/cases.json` to 62 cases (spoken CLI `--flags`, self-repairs, multilingual fillers).

## Prioritized Next Recursive Loops

1. **Cycle 3 — Windows Highlight-to-Speak (`Ctrl+Shift+R`):** Bring macOS `SelectionMonitor` + SAPI / `/api/v1/tts` parity to `windows/src/main.js` guarded by `test/security.test.mjs` (#9).
2. **Cycle 4 — Custom Vocabulary Sync & Whisper.cpp WER Gate:** Share personal terminology lists across `mac/`, `windows/`, and `universal/`, plus optional audio WER fixture checks when `whisper-cli` is present in CI (#8).
3. **Cycle 5 — macOS Spoken Editing Commands & Packaging:** Add `FlowDictate` -> `Dictaste` TCC-safe bundle migration, Homebrew Cask formula, and signed Windows/Winget packaging (#10, #11, #13).
