## What does this change?

<!-- One or two sentences. Link the issue: Fixes #123 -->

## Which part of Dictaste?

- [ ] `mac/` (Swift)
- [ ] `windows/` (Electron)
- [ ] `universal/` (Web / PWA / iOS / Android)
- [ ] `evals/` or `scripts/`
- [ ] Docs / marketing-kit / repo config

## How did you test it?

<!-- Commands you ran and the OS / version. e.g. "npm test on Windows 11", "xcodebuild on macOS 15.2", "pnpm test && pnpm build". -->

- [ ] `node evals/polish-bench.mjs` passes (required if you touched cleanup or prompt code)

## Checklist

- [ ] No secrets, API keys, license keys, signing identities, or personal paths in the diff
- [ ] Keys are only stored in Keychain / `safeStorage` / opt-in device storage, and never logged
- [ ] New external URLs use `https://` and canonical domains (`dictaste.com`, `github.com/ascendmaui/dictaste`)
- [ ] I agree my contribution is licensed under `MIT OR Apache-2.0`
