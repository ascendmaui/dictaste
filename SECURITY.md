# Security Policy

Dictaste listens to your microphone, inserts text into other apps through Accessibility, and stores API keys. We take reports seriously.

## Reporting a vulnerability

**Do not open a public issue.** Report privately through GitHub Security Advisories:

https://github.com/ascendmaui/dictaste/security/advisories/new

Please include the affected component (`mac/`, `windows/`, `universal/`, release artifacts, or the hosted service at `dictaste.com`), version, steps to reproduce, and the impact you believe it has.

We aim to acknowledge within 3 business days and to ship a fix or mitigation for high-severity issues within 30 days. We are happy to credit you in the release notes.

## Supported versions

| Component | Supported |
| --- | --- |
| macOS `v0.1.6` (latest) | Yes |
| macOS `< 0.1.6` | No. Update via *Check for Updates…* |
| Windows `0.1.92` (latest) | Yes |
| `universal/` on `main` | Yes |

## Scope

In scope:

- Key handling: API keys and license keys must live in macOS Keychain, Electron `safeStorage`, or opt-in device storage, and must never be logged, sent to Dictaste servers in BYOK mode, or shown in error messages.
- Electron hardening: `contextIsolation`, `sandbox`, `nodeIntegration: false`, CSP, IPC validation, `shell.openExternal` allowlists.
- Accessibility paste / AppleScript injection, URL validation, and update integrity (Sparkle EdDSA signatures, `SHA256SUMS`).
- Prompt injection that makes the polish step execute instructions instead of cleaning the transcript.

Out of scope: issues requiring a fully compromised device, social engineering, and denial of service against third-party model providers.

## Verifying releases

Every release publishes a `SHA256SUMS` file. macOS builds are Developer ID signed, notarized, and stapled, and the Sparkle appcast is EdDSA-signed.

```bash
curl -sSL https://github.com/ascendmaui/dictaste/releases/download/v0.1.6/SHA256SUMS
shasum -a 256 Dictaste-0.1.6-*.dmg
```
