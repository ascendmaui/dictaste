# Install Dictaste on macOS

## Preview DMG

1. Download arm64 or Intel DMG from [Releases](https://github.com/ascendmaui/dictaste/releases) or [dictaste.com/download](https://dictaste.com/download).
2. Open the DMG → drag **Dictaste** to Applications.
3. First launch: right-click → **Open** (signed and Apple-notarized DMG (v0.1.6)).
4. Grant **Microphone**, **Accessibility**, and **Speech Recognition**.

## Build from source

```bash
git clone https://github.com/ascendmaui/dictaste.git
cd dictaste/mac
brew install xcodegen
xcodegen generate
chmod +x scripts/install_local.sh
./scripts/install_local.sh
```

Installed as **Dictaste.app**. Internal Xcode target may still say `FlowDictate`; product name is Dictaste.

## License + BYO key

1. ★ Star [this repo](https://github.com/ascendmaui/dictaste)
2. [Developer setup](https://dictaste.com/developers/setup) → copy `dt_live_…`
3. Menu bar → Account → paste license + your OpenAI-compatible API key
