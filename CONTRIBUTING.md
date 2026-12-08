# Contributing to Recon Bolt Revived

Thanks for your interest in contributing!

## Prerequisites

- **Linux (`xtool`)**: [xtool](https://github.com/xtool-org/xtool) with Swift 5.9+ and iOS SDK configured.
- **macOS (`Xcode`)**: Xcode 15+ (minimum deployment target: **iOS 16.0**).
- **Dependency**: [`ValorantAPI-Revived`](https://github.com/TMaume/ValorantAPI-Revived) cloned alongside this repository (`../ValorantAPI-Revived`, as referenced in `Package.swift`).

```bash
git clone https://github.com/TMaume/Recon-Bolt-Revived.git
git clone https://github.com/TMaume/ValorantAPI-Revived.git
cd Recon-Bolt-Revived
```

## Building

```bash
# Debug build
xtool dev build

# Release IPA (2 App IDs, with Widgets)
xtool dev build --configuration release --ipa
```

> **Note:** To build the **1-App-ID** (`NoWidgets`) IPA for free Apple ID testing, temporarily remove the `extensions:` block in `xtool.yml` before running `xtool dev build --configuration release --ipa`.

## Project Conventions

- Follow the terminology, SwiftUI (`iOS 16.0+` / `FloatLiteralType = CGFloat`), and release-card rules documented in [`AGENTS.md`](AGENTS.md).
- Verify changes build cleanly with `xtool dev build` before opening a Pull Request.
