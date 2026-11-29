# Blurt

**A lightweight, native macOS menu bar text expander with inline fuzzy-search suggestions.**

Blurt lives quietly in your macOS menu bar (no Dock icon) and expands saved snippets in any text field as you type. Type your trigger prefix (`/` by default), filter snippets in real time with fuzzy search right beside your caret, and press `Tab` to expand.

## Features

- **Inline Fuzzy Suggestions** — Typing the trigger prefix opens a native suggestion panel positioned beside your caret (automatically flipping above or below to stay onscreen) powered by fuzzy matching.
- **Works Everywhere** — Expands snippets in any macOS text field using a system event tap and Accessibility insertion.
- **Near-Zero Idle Overhead** — Event-driven (`CGEvent` tap, no polling), flat-array snippet matching with no unnecessary caches, and UI windows/panels that only mount while visible.
- **Native macOS Experience** — Built with SwiftUI and AppKit using standard macOS controls, system typography, and automatic light/dark appearance.
- **Snippet Management & Backup** — Create, edit, and delete snippets; import/export your library as JSON; or reset to the bundled default set at any time.
- **Global Shortcuts** — Quickly open Snippets (`⌃⌥S`) or toggle Blurt on/off (`⌃⌥B`), customizable in Settings.
- **Launch at Login** — Optional automatic startup when you log in.

## Requirements

- macOS 14.0 (Sonoma) or later
- Swift 5.10+ (to build from source)

## Build & Install

Run the build script to compile a release build, generate the app icon, assemble and ad-hoc sign `Blurt.app`, install it to `/Applications/Blurt.app`, and launch it:

```bash
swift scripts/build-app.swift
```

To run the unit tests:

```bash
swift test
```

## Permissions

On first launch, Blurt will prompt for two macOS system permissions:

1. **Input Monitoring** — Watches keystrokes through a session event tap to detect your trigger prefix.
2. **Accessibility** — Locates the text caret for positioning the suggestion panel and inserts expanded snippet text.

## Configuration & Defaults

Open **Settings** from the menu bar icon (or press `⌃⌥S` for Snippets) to customize Blurt across its **General**, **Advanced**, **Snippets**, and **Backup** panes.

| Setting | Default |
| --- | --- |
| Enabled | On |
| Trigger prefix | `/` |
| Expansion key | `Tab` |
| Inline suggestions | On |
| Max suggestions shown | `8` |
| Character limit per snippet | `5000` |
| Open Snippets shortcut | `⌃⌥S` |
| Toggle Blurt shortcut | `⌃⌥B` |
| Launch at login | Off |

### Import / Export Format

Snippets can be imported from and exported to JSON using the following schema (triggers are stored without the leading prefix):

```json
{
  "snippets": [
    {
      "trigger": "eng",
      "body": "Translate to English"
    }
  ]
}
```

## Architecture

Blurt is organized into three layers under `Sources/`:

- **`Logic/`** — Pure Swift snippet models, fuzzy matching, typing state machine, suggestion placement, and JSON codec (no AppKit or persistence dependencies).
- **`Services/`** — Event tap (`ExpansionController`), caret positioning (`CaretLocator`), text insertion (`TextInserter`), `SnippetStore`, `AppSettings`, and macOS permission helpers.
- **`Views/`** — Menu bar item, floating suggestion panel, snippet editor, and settings panes.
- **`Resources/`** — `AppIcon.svg` and `default-snippets.json` (used to seed first launch and snippet resets).

## Dependencies

- [Defaults](https://github.com/sindresorhus/Defaults) — Persistence for snippets and settings
- [LaunchAtLogin-Modern](https://github.com/sindresorhus/LaunchAtLogin-Modern) — Login item management
- [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) — Global keyboard shortcuts
- [Settings](https://github.com/sindresorhus/Settings) — Native macOS preferences window
- [Fuse](https://github.com/krisk/fuse-swift) — Fuzzy trigger matching
