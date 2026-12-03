# Install Dictaste on Windows

## Preview zip

1. Download from [Releases](https://github.com/ascendmaui/dictaste/releases) or [dictaste.com/download](https://dictaste.com/download).
2. Unzip → run **Dictaste.exe** (SmartScreen may warn — unsigned).
3. Tray icon → Settings → paste license.

## From source

```bash
git clone https://github.com/ascendmaui/dictaste.git
cd dictaste/windows
npm install
npm start
```

Pack portable zip: `npm run pack:zip` (requires electron-builder).

## License + BYO key

Same as Mac: star this repo → [developer setup](https://dictaste.com/developers/setup) → paste license + your LLM key in Settings.
