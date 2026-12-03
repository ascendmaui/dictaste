# Roadmap

Rough priorities, not promises. Items marked **help wanted** are good places to contribute. Open an issue before starting anything large.

## Recently Completed (Cycle 2)

- **Local / OpenAI-compatible localhost preset** (Ollama `http://127.0.0.1:11434/v1`, LM Studio `http://127.0.0.1:1234/v1`) across `mac/`, `windows/`, and `universal/` with strict loopback-only URL validation.
- **Full BYOK LLM parity on Windows & macOS**: direct **NVIDIA NIM**, **OpenAI**, **Google Gemini**, and **xAI Grok** dictation polish (plus OS `safeStorage` / Keychain protection).
- **62-case polish & safety benchmark (`evals/`)**: spoken `--flags`, `actually wait` / `sorry i meant` repairs, multilingual fillers (`euh`, `ähm`, `ehm`), and hardened `<transcript>` breakout sanitization synced across all clients.

## Now (next 1–2 releases)

- **Signed Windows installer.** Code-sign the NSIS installer and zip so SmartScreen stops warning. Publish via Winget. *(help wanted: Winget manifest)*
- **Homebrew Cask** for `dictaste` pointing at the notarized Universal DMG. *(help wanted)*
- **Rename internal `FlowDictate` target and `com.johnmatveyev.*` bundle id** to `com.dictaste.*` with a TCC-safe migration path.

## Next

- **Offline speech on Windows** via whisper.cpp.
- **Custom vocabulary** (names, product terms, code identifiers) applied in local cleanup and passed to providers.
- **Per-app tone profiles** (terse in Terminal, friendly in Slack, formal in Mail).
- **Windows global highlight-to-speak** parity with macOS auto-read on selection.
- **Spoken commands**: "new line", "new paragraph", "bullet point", "scratch that".

## Later

- **Linux client** (Wayland and X11 global hotkey MVP). *(help wanted)*
- **iOS keyboard extension and Android IME** built on `universal/`.
- **Self-hostable team server** for shared vocabularies and managed keys. If published, it would ship under AGPLv3 or BUSL-1.1; see `docs/LICENSING_STRATEGY.md` in the scaffolding notes.

## Quality bar

The polish benchmark (`node evals/polish-bench.mjs`) gates CI. The weekly `self-improve-sentinel` workflow writes `evals/improvement-backlog.md`; the top items there feed this roadmap.
