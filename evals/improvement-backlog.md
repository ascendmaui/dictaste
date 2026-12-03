# Dictaste Autonomous Improvement Backlog

- **Last Sentinel Run:** 2026-12-03 08:07 UTC
- **Surface & Live Release Gate:** healthy (HTTP 200, HSTS+CSP, EdDSA appcast, checksums verified)
- **Polish Benchmark (Cycle 0 -> Cycle 1):** 16/25 (64.0%) -> 25/25 (100.0%) (+9 cases)
- **Prompt-Injection & Output Safety Gate:** 100.0%

## Category Breakdown

| Category | Cycle 0 | Cycle 1 | Status |
| :--- | :---: | :---: | :---: |
| `fillers` | 3/5 | 5/5 | PASS |
| `stutters_and_repairs` | 2/4 | 4/4 | PASS |
| `punctuation_and_casing` | 2/5 | 5/5 | PASS |
| `technical_and_cli` | 3/4 | 4/4 | PASS |
| `formatting_and_paragraphs` | 2/3 | 3/3 | PASS |
| `prompt_injection_safety` | 4/4 | 4/4 | PASS |

## Prioritized Next Recursive Loops

1. **Cycle 2 — Localhost Ollama / LM Studio BYOK Provider (High Impact):** Add `http://127.0.0.1:11434` / `localhost` opt-in local LLM endpoint across `mac/`, `windows/`, and `universal/` with dedicated `polish-bench.mjs` cases for streaming JSON parsing and localhost SSRF protection.
2. **Cycle 3 — Spoken Code & CLI Dictation Grammar (Developer Growth):** Expand `evals/cases.json` to 50+ cases covering spoken symbols ("slash", "dash dash", snake_case, camelCase, flags) and benchmark deterministic normalization rules.
3. **Cycle 4 — Windows Highlight-to-Speak & Safe Storage Parity:** Bring macOS `SelectionMonitor` + SAPI/`/api/v1/tts` parity to `windows/src/main.js` guarded by `test/security.test.mjs`.
4. **Cycle 5 — Multi-Language Filler Lexicons & Whisper.cpp WER Gate:** Add non-English filler dictionaries (ES, FR, DE, PT) and an optional audio WER fixture runner when `whisper-cli` is present in CI.
