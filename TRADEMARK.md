# Dictaste Trademark & Brand Policy

Dictaste's client source code in `ascendmaui/dictaste` is open source under the dual **`MIT OR Apache-2.0`** license (`LICENSE-MIT` and `LICENSE-APACHE`).

Open-source copyright and patent licenses grant you broad freedom to inspect, modify, build, and redistribute the **source code**, but they **do not** grant any license to use the **Dictaste** trademarks, logos, app icons, or trade dress (see `LICENSE-APACHE`, Section 6). This policy explains how you may refer to Dictaste and what requires prior written permission, following established open-source norms (similar to Mozilla Firefox, Rust, and Tauri).

---

## 1. Protected Marks ("Dictaste Marks")

The following are protected trademarks and brand assets reserved by the Dictaste project owner:

- The wordmark **"Dictaste"** and tagline **"Speak it. Ship it."** when used as a software product or service name
- The Dictaste **lime-ring logo mark**, wordmark artwork (`marketing-kit/logo/*`), and application icons (`AppIcon.icns`, `icon.ico`, PWA/mobile icons)
- Official application bundle and package identifiers (`com.dictaste.*`, `app.dictaste.*`)
- The domain **`dictaste.com`** and official social/GitHub handles (`ascendmaui/dictaste`)

---

## 2. Permitted Uses (No Permission Needed)

You are welcome to do the following without asking permission:

1. **Build for Personal or Internal Use:** Clone `ascendmaui/dictaste` and compile `mac/`, `windows/`, or `universal/` unmodified for your own personal or internal company workstations.
2. **Package Unmodified Official Source for Package Managers:** Distribute unmodified builds from tagged official releases in community package repositories (such as Homebrew, Nixpkgs, Arch AUR, or Winget), provided you clearly point to `https://github.com/ascendmaui/dictaste` as upstream and do not alter security defaults or inject telemetry/keys.
3. **Truthful Nominative Reference:** State truthfully in documentation, blog posts, benchmarks, videos, or forks that your project is *"forked from Dictaste"*, *"compatible with Dictaste"*, or *"based on the open-source Dictaste client"*, as long as you do not imply official endorsement or sponsorship.
4. **Community Advocacy & Press:** Use the press assets in `marketing-kit/` strictly to write about, review, or link to the official Dictaste project (`https://dictaste.com`).

---

## 3. Uses Requiring Rebranding or Written Permission

You **may not** do any of the following without prior written permission from the Dictaste project owner:

1. **Distribute Modified Forks Under the "Dictaste" Name or Icon:**
   - If you publish a modified fork, binary installer (`.dmg`, `.exe`, `.zip`, `.ipa`, `.apk`), browser extension, or mobile app to the public or any app store (Apple App Store, Mac App Store, Google Play, Microsoft Store), you **must**:
     - Choose a distinct product name that does not include `"Dictaste"` or confusingly similar variations;
     - Replace the Dictaste logo mark and application icons with your own original artwork;
     - Change all bundle/application identifiers away from `com.dictaste.*`.
2. **Offer a Hosted Service Under the Dictaste Brand:**
   - You may not market or operate a commercial or hosted dictation, transcription, AI-polish, or text-to-speech service using the **Dictaste** name or logos.
3. **Imply Official Endorsement:**
   - Do not use Dictaste Marks in domain names, company names, GitHub organization names, or social media handles in a way that suggests your fork, plugin, or service is an official Dictaste release.

---

## 4. Questions

If you are maintaining a Linux/BSD/macOS/Windows package or have a question about brand usage, open a GitHub Discussion or Issue at <https://github.com/ascendmaui/dictaste/issues>.
