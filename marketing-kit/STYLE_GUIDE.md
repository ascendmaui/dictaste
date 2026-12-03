# Dictaste style guide

Use this with the files in `marketing-kit/`. Color and type values below are taken from `docs/index.html`, unless a row says otherwise.

## Color

| Token | Value | Where it is used in `docs/index.html` |
| --- | --- | --- |
| Background | `#0A0A0B` | `body` background |
| Text | `#FFFFFF` | `body` color |
| Muted text | `#A1A1A6` | `p`, secondary button |
| Meta | `#6B6B70` | `.meta` |
| Lime | `#C8F542` | `.pill` text, `.btn` background, `footer a` |
| Lime pill fill | `rgba(200, 245, 66, 0.10)` | `.pill` background |
| Lime pill border | `rgba(200, 245, 66, 0.35)` | `.pill` border |
| Surface | `#141416` | `.card` background |
| Border | `#2A2A2E` | `.card` border, secondary button border |
| Ink on lime | `#0A0A0B` | `.btn` text |

Primary buttons are lime `#C8F542` with `#0A0A0B` text, weight 650, radius 10px. Secondary buttons use `#141416` surface with a `#2A2A2E` border.

The published app icon uses a sampled palette:

| Part | Sampled value |
| --- | --- |
| Tile | `#0B141B` |
| Ring | `#85E42F` |
| Inner mark | `#FFFFFF` |

`logo/logo-mark.svg` uses those sampled colors. UI chrome in the banners (eyebrows, buttons, pills) uses `#C8F542` from `docs/index.html`.

The Windows client in `ascendmaui/dictaste` (`windows/src/settings.html`) repeats `#0A0A0B`, `#FFFFFF`, `#A1A1A6`, `#C8F542`, `#2A2A2E`, and `#141416`, and also sets `--magenta: #FF2D95`. Magenta is not used in this kit.

## Type

From `docs/index.html`:

| Role | Stack |
| --- | --- |
| UI | `ui-sans-serif, system-ui, -apple-system, sans-serif` |
| Meta / code | `ui-monospace, SFMono-Regular, Menlo, monospace` |

| Setting | Value | Where |
| --- | --- | --- |
| Wordmark weight | 650 | `.logo span` |
| Wordmark tracking | `-0.02em` | `.logo span` |
| Heading tracking | `-0.03em` | `h1` |
| Pill weight | 600 | `.pill` |
| Button weight | 650 | `.btn` |
| Body line height | 1.55 | `.card p` |
| Pill size | 12px | `.pill` |
| Meta size | 12px | `.meta` |

Radii: logo image 9px on a 32px icon, cards 16px, buttons 10px, pills 999px.

Kit SVG text uses `Inter`, then the `docs/index.html` system stack, so a machine without Inter resolves cleanly to the system sans.

## Logo

- `logo/logo-mark.svg` is a trace of the icon published at `https://dictaste.com/brand/icon.png`: dark rounded tile, lime ring, white inner mark. Corners outside the tile are transparent.
- `logo/logo-mark.png` is 1024×1024, with the same transparent corners.
- `logo/logo-wordmark.svg` and `logo/logo-wordmark.png` place the mark beside the word **Dictaste** in white on `#0A0A0B`. The word uses weight 650 and `-0.02em` tracking.
- Do not recolor the ring to `#C8F542`. That lime is the UI accent. The ring color is the sampled icon green.
- Do not set the wordmark in a serif, and do not add a second tagline inside the wordmark file.

## Voice

Tagline, used as written: **Speak it. Ship it.**

Describe the product as open-source system-wide AI dictation and highlight-to-speak for Mac and Windows (with a Universal Web/PWA/Mobile client in `universal/`). The live site is `https://dictaste.com`.

Distribution facts:

- Primary download: notarized Mac DMG v0.1.6 (Apple Silicon, Intel, and Universal).
- Windows (`0.1.92`) is a portable preview, unsigned. SmartScreen may warn.

Pricing, written this way:

- Free
- Pro $4/mo or $32/yr
- Pro Plus $8/mo or $64/yr
- Developer tier: free forever with a GitHub star on `ascendmaui/dictaste` and the developer’s own API key
- Affiliates: 30%

Support is GitHub Issues on `ascendmaui/dictaste` only. Do not publish a support email. Do not use `support@dictaste.com`.
