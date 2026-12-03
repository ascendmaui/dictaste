# Roadmap

Rough priorities, not promises. Items marked **help wanted** are good places to contribute. Open an issue before starting anything large.

## Now (next 1–2 releases)

- **Signed Windows installer.** Code-sign the NSIS installer and zip so SmartScreen stops warning. Publish via Winget. *(help wanted: Winget manifest)*
- **Homebrew Cask** for `dictaste` pointing at the notarized Universal DMG. *(help wanted)*
- **Local / OpenAI-compatible endpoint preset** (Ollama, LM Studio, llama.cpp server) for fully offline polish. *(help wanted)*
- **Better local cleanup.** Keep improving `evals/local-cleanup.mjs` against `evals/cases.json`, then port the rules to Swift and the Windows client so offline mode matches across platforms.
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
