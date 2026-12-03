# Dictaste for Windows

Electron system-tray client — global hotkey (`Ctrl+Shift+Space`) dictation, local/cloud STT, AI polish, and auto-paste.

- **Canonical repo:** https://github.com/ascendmaui/dictaste
- **Product site:** https://dictaste.com
- **Security:** `contextIsolation: true`, `nodeIntegration: false`, `sandbox: true`, `safeStorage` OS-backed key encryption, strict CSP, and `execFile` subprocess invocation.

```bash
npm ci
npm test           # node --test security & unit suite
npm run verify     # static security & packaging sanity check
npm start
npm run pack:zip   # portable x64 zip
```

Dual-licensed under **MIT OR Apache-2.0** — see [../LICENSE-MIT](../LICENSE-MIT) and [../LICENSE-APACHE](../LICENSE-APACHE).
