# Clipboard History

A native macOS clipboard manager built with SwiftUI that automatically tracks everything you copy — text and images — so you can access, search, and re-use your clipboard history at any time.

## Features

- **Auto-capture** — monitors your clipboard every 0.8s and saves new text or image entries automatically
- **Screenshot import** — watches a screenshots folder and imports new images as they appear
- **Search** — full-text search across all clipboard entries
- **Filter** — quickly switch between All, Text, and Image entries
- **Pin items** — pin important entries so they stay at the top and are never auto-deleted
- **Detail preview** — click any entry to preview the full text or image in a side panel
- **Copy back** — one click to push any historical item back to your clipboard
- **Context menu** — right-click any item to Copy, Pin/Unpin, or Delete
- **Configurable history size** — set a max between 10 and 500 items via the stepper in the toolbar
- **Persistent storage** — history is saved to disk as JSON and reloaded on launch
- **Duplicate detection** — identical content is never stored twice

## Requirements

- macOS 13 Ventura or later
- Xcode 15+

## Getting Started

1. Clone the repo and open `clipboardHistory.xcodeproj` in Xcode
2. Build and run (`Cmd + R`)
3. Grant clipboard access if prompted
4. Start copying — entries will appear in the sidebar automatically

## Project Structure

| File | Description |
|---|---|
| `clipboardHistoryApp.swift` | App entry point |
| `ContentView.swift` | Main UI — sidebar list, toolbar, detail panel |
| `ClipboardManager.swift` | Clipboard polling, screenshot monitoring, persistence |
| `ClipboardItem.swift` | Data model for clipboard entries |
