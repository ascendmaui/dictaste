# Repository layout

**Option B:** open desktop clients + private SaaS.

| Path | Purpose |
|------|---------|
| `mac/` | Native macOS Swift app (XcodeGen → `xcodegen generate`) |
| `windows/` | Electron Windows tray MVP |
| `docs/` | Install + developer setup |
| `scripts/` | Clone/install helpers |
| `.github/` | Issue templates |
| `LICENSE` / `NOTICE` | Dual MIT OR Apache-2.0 + TRADEMARK.md |

## Not in this repository

| Content | Where |
|---------|--------|
| Next.js website + Stripe/Clerk APIs | **Private** `ascendmaui/dictaste-web (private SaaS backend)` |
| Production secrets | Vercel / never git |

## Free Developer unlock

Stars on **this** repo (`ascendmaui/dictaste`) are checked by the hosted site.
