# Contributing to Dictaste

Thanks for helping. Dictaste is a small project with a native macOS client, a Windows tray client, and a universal Web/PWA/iOS/Android client, all in one repository.

## Ground rules

- Be kind. See [CODE_OF_CONDUCT.md](./CODE_OF_CONDUCT.md).
- **Never commit secrets.** No API keys, license keys (`dt_live_…`), signing identities, Apple team IDs, `.env` files, or provisioning profiles. CI runs a secret scan and will fail the PR.
- Security issues go to a private advisory, not a public issue. See [SECURITY.md](./SECURITY.md).
- Keep PRs focused. One fix or feature per PR is much easier to review.

## Repository layout

| Path | Stack | How to check your change |
| --- | --- | --- |
| `mac/` | Swift, SwiftUI, XcodeGen | `cd mac && xcodegen generate && xcodebuild -scheme FlowDictate -configuration Debug build CODE_SIGNING_ALLOWED=NO` |
| `windows/` | Electron, Node 20+ | `cd windows && npm ci && npm test && npm run verify` |
| `universal/` | Vite, React, Capacitor, pnpm | `cd universal && pnpm install --frozen-lockfile && pnpm test && pnpm build` |
| `evals/` | Plain Node.js (no dependencies) | `node evals/polish-bench.mjs` |
| `scripts/` | Bash | `bash scripts/self-improve-loop.sh --local` |

## Workflow

1. Fork and branch from `main` (`fix/short-description` or `feat/short-description`).
2. Make your change and add or update tests next to it.
3. If you touch transcript cleanup or prompt construction, add a case to `evals/cases.json` and run `node evals/polish-bench.mjs`. The benchmark must not regress below the gate in `evals/baseline.json`.
4. Open a PR using the template. Fill in what you tested and on which OS.

## Good first contributions

Look for issues labelled `good first issue` or `help wanted`, or pick something from [ROADMAP.md](./ROADMAP.md). Adding a new golden case to `evals/cases.json` that the current cleanup gets wrong is a very welcome first PR, even without a fix.

## Commit style

Short imperative subject line (`Fix Keychain migration on first launch`), optional body explaining why. Conventional Commit prefixes (`fix:`, `feat:`, `docs:`) are welcome but not required.

## Licensing of contributions

Dictaste client code is dual-licensed under `MIT OR Apache-2.0`.

Unless you explicitly state otherwise, any contribution intentionally submitted for inclusion in this repository by you, as defined in the Apache-2.0 license, shall be dual licensed as above, without any additional terms or conditions. No CLA is required.

The Dictaste name, logo, and icons are not covered by the code license. See [TRADEMARK.md](./TRADEMARK.md). If you ship a modified fork, rebrand it.
