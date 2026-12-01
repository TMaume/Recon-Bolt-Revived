<div align="center">

<img src="Resources/GitHub/Banner.png" alt="Recon Bolt Revived" width="100%" />

<br />
<br />

[![Latest Release](https://img.shields.io/github/v/release/TMaume/Recon-Bolt-Revived?style=for-the-badge&color=F0054F&label=Release)](https://github.com/TMaume/Recon-Bolt-Revived/releases/latest)
[![Platform](https://img.shields.io/badge/Platform-iOS%2016.0%2B-0A0D12?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/TMaume/Recon-Bolt-Revived)
[![Swift](https://img.shields.io/badge/Swift-5.9%20%E2%80%A2%20SwiftUI-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![Build Tool](https://img.shields.io/badge/Build-xtool%20%2F%20SwiftPM-1F2937?style=for-the-badge)](https://github.com/xtool-org/xtool)

[Features](#features) • [Installation](#installation) • [Screenshots](#screenshots) • [Build from Source](#build-from-source) • [Background & Revival](#background--revival) • [Credits](#credits--thanks)

</div>

---

## Features

Recon Bolt Revived brings desktop-grade Valorant telemetry and lobby control to your iPhone in a unified **Tactical Editorial** interface across five core tabs (`Career`, `Live`, `Store`, `Hub`, `Settings`):

| Area | Capabilities |
| :--- | :--- |
| **Career & Match Telemetry** | Competitive RR progression, rank impact cards, full match scoreboards with lobby rank & ACS% badges, 2D round maps, kill timelines, redesigned **Duel History** (hit zones, range, shield badges), **Ranked & MMR Analysis**, **Map Ranks**, and **Group Performance** analytics. |
| **Live Match & Agent Select** | Real-time party & pregame/in-game tracking, server ping selection, custom game configuration, remote **Agent Pick/Lock** from your phone, and a confirmed **Dodge Match** action. |
| **Store, Wishlist & Loadout** | Daily Store & **Night Market** showcase with local refresh notifications & diagnostics, **Wishlist** & UTC-deduplicated **Shop History**, Weapon Loadout grid, Gun Customizer, and Loadout/Favorites **Presets**. |
| **Hub Encyclopedia & Archives** | Artwork-first **Agents** (with styled ability markup), **Maps**, and **Weapons** browser, Lineups, Contract Pass & Archive, Season Goals, Progress Timelines, and Player Settings Snapshots. |
| **Multi-Account & Backups** | Seamless multi-account switching with a unified **Account Overview**, encrypted `.rbbackup` export/import, and the **Overhaul** app icon suite (**Stealth Crimson** default + **Obsidian Crimson**, **Crimson Telemetry**, **Revived**, and **OG**). |

> [!NOTE]
> **Security & Privacy:** Authentication uses Riot's official web login page directly inside an isolated `WKWebView`, supporting 2FA app switching and automatic cookie-based token refresh. Your Riot credentials are never handled in plaintext or sent anywhere outside Riot's servers.

> [!IMPORTANT]
> **Widgets & Free Developer Accounts:** Since I do not have a paid Apple Developer account, I have not been able to test whether Home Screen widgets still function, and they will not work under a free Apple ID (App Groups and app extensions require a paid Apple Developer membership).

---

## Installation

Pre-built `.ipa` packages are published on the [**Releases**](https://github.com/TMaume/Recon-Bolt-Revived/releases/latest) page.

1. Download **`Recon_Bolt.ipa`** from the [latest release (`v2.4`)](https://github.com/TMaume/Recon-Bolt-Revived/releases/latest).
2. Sideload the `.ipa` onto your iPhone/iPad using your preferred tool:
   - **Windows / macOS:** [Sideloadly](https://sideloadly.io/)
   - **Linux:** [iloader](https://github.com/nab138/iloader) or `xtool install --usb Recon_Bolt.ipa`
3. Trust the developer certificate on iOS under **Settings → General → VPN & Device Management**.

> [!NOTE]
> On iOS 16+, you also need **Developer Mode** enabled to launch sideloaded apps: go to **Settings → Privacy & Security → Developer Mode**, toggle it on, and restart your iPhone if prompted.

---

## Screenshots

<p align="center">
  <img src="Resources/GitHub/Screenshots/v2.4/career.png" alt="Career & Match History" width="19%" />
  <img src="Resources/GitHub/Screenshots/v2.4/match-summary.png" alt="Match Summary & RR Impact" width="19%" />
  <img src="Resources/GitHub/Screenshots/v2.4/duels.png" alt="Duel Matrix" width="19%" />
  <img src="Resources/GitHub/Screenshots/v2.4/store.png" alt="Daily Store & Bundle" width="19%" />
  <img src="Resources/GitHub/Screenshots/v2.4/loadout.png" alt="Weapon Loadout" width="19%" />
</p>

<p align="center">
  <img src="Resources/GitHub/Screenshots/v2.4/missions.png" alt="Daily & Weekly Missions" width="19%" />
  <img src="Resources/GitHub/Screenshots/v2.4/hub.png" alt="Hub Bento Grid" width="19%" />
  <img src="Resources/GitHub/Screenshots/v2.4/weapons.png" alt="Weapons Encyclopedia" width="19%" />
  <img src="Resources/GitHub/Screenshots/v2.4/statistics.png" alt="Statistics & MMR Analysis" width="19%" />
  <img src="Resources/GitHub/Screenshots/v2.4/settings.png" alt="Settings & Customization" width="19%" />
</p>

<p align="center">
  <sub><strong>Row 1:</strong> Career · Match Summary · Duel Matrix · Store · Loadout &nbsp;|&nbsp; <strong>Row 2:</strong> Missions · Hub · Weapons · Statistics · Settings</sub>
</p>

### Overhaul App Icon Suite (v2.4)

<p align="center">
  <img src="Shared/BundledAssets/app%20icons/AppIconStealthCrimson.png" alt="Stealth Crimson (Default)" width="110" />
  &nbsp;&nbsp;
  <img src="Shared/BundledAssets/app%20icons/AppIconObsidianCrimson.png" alt="Obsidian Crimson" width="110" />
  &nbsp;&nbsp;
  <img src="Shared/BundledAssets/app%20icons/AppIconCrimsonTelemetry.png" alt="Crimson Telemetry" width="110" />
  &nbsp;&nbsp;
  <img src="Shared/BundledAssets/app%20icons/AppIconRevived.png" alt="Revived" width="110" />
</p>

<p align="center">
  <sub><strong>Stealth Crimson</strong> (Default) · <strong>Obsidian Crimson</strong> · <strong>Crimson Telemetry</strong> · <strong>Revived</strong></sub>
</p>

<details>
<summary>Legacy Screenshots (pre-v2.4 UI Overhaul)</summary>

(Some of this data is mocked, some is real—*can you tell which is which?*)

<p align="center">
  <img width="49%" src="Resources/GitHub/Screenshots/Light/profile.png" />
  <img width="49%" src="Resources/GitHub/Screenshots/Dark/profile.png" />
</p>

<p align="center">
  <img width="49%" src="Resources/GitHub/Screenshots/Light/agent%20select.png" />
  <img width="49%" src="Resources/GitHub/Screenshots/Dark/agent%20select.png" />
</p>

<p align="center">
  <img width="49%" src="Resources/GitHub/Screenshots/Light/store.png" />
  <img width="49%" src="Resources/GitHub/Screenshots/Dark/store.png" />
</p>

<p align="center">
  <img width="49%" src="Resources/GitHub/Screenshots/Light/missions.png" />
  <img width="49%" src="Resources/GitHub/Screenshots/Dark/missions.png" />
</p>

<p align="center">
  <img width="49%" src="Resources/GitHub/Screenshots/Light/loadout.png" />
  <img width="49%" src="Resources/GitHub/Screenshots/Dark/loadout.png" />
</p>

<p align="center">
  <img width="49%" src="Resources/GitHub/Screenshots/Light/skin.png" />
  <img width="49%" src="Resources/GitHub/Screenshots/Dark/skin.png" />
</p>

<p align="center">
  <img width="49%" src="Resources/GitHub/Screenshots/Light/agent%20info.png" />
  <img width="49%" src="Resources/GitHub/Screenshots/Dark/agent%20info.png" />
</p>

<p align="center">
  <img width="49%" src="Resources/GitHub/Screenshots/Light/round%20kills.png" />
  <img width="49%" src="Resources/GitHub/Screenshots/Dark/round%20kills.png" />
</p>

<p align="center">
  <img width="49%" src="Resources/GitHub/Screenshots/Light/round%20details.png" />
  <img width="49%" src="Resources/GitHub/Screenshots/Dark/round%20details.png" />
</p>

<p align="center">
  <img width="49%" src="Resources/GitHub/Screenshots/Light/stats.png" />
  <img width="49%" src="Resources/GitHub/Screenshots/Dark/stats.png" />
</p>

</details>

---

## Build from Source

Recon Bolt Revived can be built on **Linux** via [`xtool`](https://github.com/xtool-org/xtool) (SwiftPM) or opened on **macOS** in Xcode (`Recon Bolt.xcodeproj`).

### Linux (`xtool`)

1. Clone the repository alongside [`ValorantAPI-Revived`](https://github.com/TMaume/ValorantAPI-Revived) (referenced at `../ValorantAPI-Revived` in `Package.swift`).
2. Build and deploy via USB:

```bash
# Debug app bundle
xtool dev build

# Release IPA package (outputs xtool/Recon_Bolt.ipa)
xtool dev build --configuration release --ipa

# Install onto a connected iOS device
xtool install --usb xtool/Recon_Bolt.ipa
```

---

## Background & Revival

**Recon Bolt** was originally created in **October 2022** by **[Julian Dunskus (juliand665)](https://juliand665.com/)** as a way to inspect hidden competitive RR changes, quickly growing into one of the most complete open-source Valorant companions on iOS.

Unfortunately, active development was forced to stop in **2024** after Riot Games issued legal takedown threats—even though Riot had reviewed and approved the app two years earlier. Left unmaintained, Riot's ongoing changes to authentication, client headers, and game APIs throughout 2024 gradually broke the app until users could no longer connect.

**[`Recon-Bolt-Revived`](https://github.com/TMaume/Recon-Bolt-Revived)** & **[`ValorantAPI-Revived`](https://github.com/TMaume/ValorantAPI-Revived)** bring the project back online and modernize it from top to bottom:

- **Restored Connectivity & Riot Auth:** Persistent `WKWebView` OAuth login with 2FA app-switching support, automatic session refresh, and updated Riot & asset endpoints.
- **Full Tactical Editorial UI Overhaul (`v2.4`):** Ground-up redesign across all five tabs (`Career`, `Live`, `Store`, `Hub`, `Settings`), including adaptive light/dark card surfaces, custom accent theming, the **Overhaul** app icon suite (**Stealth Crimson** default), and formatted Riot ability descriptions.
- **Expanded Analytics & Telemetry:** Added Ranked & MMR Analysis, Map Ranks, Group Performance, Session Recaps, Duel History breakdowns, Agent Mastery, Accolades, Season Goals, Lineups, and Progress Timelines.
- **Live Lobby, Store & Loadout Upgrades:** Redesigned Party & Custom Game controls, remote Agent Select with Dodge confirmation, Store & Night Market notifications, Wishlist & Shop History tracking, Loadout/Favorites Presets, and Pro features unlocked by default.
- **Multi-Account, Backups & Performance:** Unified Account Overview, encrypted `.rbbackup` export/import, major async caching & storage optimizations, and `xtool` SwiftPM packaging for iOS 16+ sideloading.

---

## Credits & Thanks

- **Original Creator:** **[Julian Dunskus (juliand665)](https://juliand665.com/)** ([GitHub](https://github.com/juliand665)) — creator of the original Recon Bolt and `ValorantAPI`.
- **Revived Maintainer:** **[TMaume (dt.l21)](https://guns.lol/dt.l21)** — revival, API fixes, analytics, UI overhaul, and `xtool` packaging.

This project would also not have been possible without the prior work and documentation from the community:

- **[RumbleMike/ValorantStreamOverlay](https://github.com/RumbleMike/ValorantStreamOverlay)** — initial inspiration showing what was possible with local/client APIs.
- **[RumbleMike/ValorantClientAPI](https://github.com/RumbleMike/ValorantClientAPI)** — community documentation and reference for Valorant client endpoints.
- **[colinhartigan/valclient.py](https://github.com/colinhartigan/valclient.py)** — filled in endpoint gaps and request structures.
- **[techchrism/valorant-api-docs](https://github.com/techchrism/valorant-api-docs)** ([valapidocs.techchrism.me](https://valapidocs.techchrism.me)) — comprehensive API documentation.
- **[Valorant-API.com](https://valorant-api.com)** — invaluable asset API hosting the game's images, icons, and metadata.

---

## Why not Android?

The vast majority of Recon Bolt is UI code written natively in Swift and Apple's SwiftUI framework. Building and maintaining an app of this scope in another UI stack would not have been feasible, especially for an OS not used as a daily driver.
