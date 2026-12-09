<div align="center">

<img src="Resources/GitHub/Banner.png" alt="Recon Bolt Revived" width="100%" />

<br />
<br />

<a href="https://github.com/TMaume/Recon-Bolt-Revived/releases/latest"><img src="Resources/GitHub/Badges/release.png" alt="Release v2.5.1" height="32" /></a>
&nbsp;
<a href="https://github.com/TMaume/Recon-Bolt-Revived"><img src="Resources/GitHub/Badges/platform.png" alt="Platform iOS 16.0+" height="32" /></a>
&nbsp;
<a href="https://swift.org"><img src="Resources/GitHub/Badges/swift.png" alt="Swift 5.9 SwiftUI" height="32" /></a>
&nbsp;
<a href="https://github.com/xtool-org/xtool"><img src="Resources/GitHub/Badges/build.png" alt="Build xtool / SwiftPM" height="32" /></a>

[Features](#features) • [Installation](#installation) • [Screenshots](#screenshots) • [Build from Source](#build-from-source) • [Background & Revival](#background--revival) • [Credits](#credits--thanks)

</div>

---

## Features

Recon Bolt Revived brings desktop-grade Valorant stats, interactive widgets, and lobby control to your iPhone across five core tabs (`Career`, `Live`, `Store`, `Hub`, `Settings`):

| Area | Capabilities |
| :--- | :--- |
| **Career & Match Stats** | Competitive RR progression, rank impact cards, full match scoreboards with lobby rank & ACS% badges, 2D round maps, kill & damage breakdowns, tabbed **Win Rate** and **K/D** views, grouped **Hit Distribution**, **Ranked & MMR Analysis**, **Map Ranks**, and **Group Performance** analytics. |
| **Widgets & Lock Screen** | **6 new interactive Home & Lock Screen widgets** with iOS 18 accented rendering, offline snapshots, deep links, and custom **Sync Widget Accent** color theming. |
| **Live Match & Agent Select** | Real-time party & pregame/in-game tracking, server ping selection, custom game configuration, **Live Loadout Inspector**, remote **Agent Pick/Lock** from your phone, and a confirmed **Dodge Match** action. |
| **Store, Wishlist & Loadout** | Daily Store & **Night Market** showcase with local refresh notifications, **Shop History Calendar**, **Wishlist**, Weapon Loadout grid, Gun Customizer, and Loadout/Favorites **Presets**. |
| **Hub, Crosshairs & Archives** | **Profile Studio** custom card builder, **Crosshair Studio** with a **12k+ VCRDB database** & real map previews, **Player Settings Inspector**, artwork-first **Agents**, **Maps**, **Weapons**, Lineups, Contract Pass & Archive, Season Goals, and Progress Timelines. |
| **Multi-Account & Backups** | Seamless multi-account switching with an across-accounts **Account Overview**, encrypted `.rbbackup` export/import (weekly/monthly split archives, multi-file batch restore & 1.5 GiB limit), and **Blueprint** (**Blueprint Blue** default, **Blueprint Dark**) + **Overhaul** app icon suites. |

> [!NOTE]
> **Security & Privacy:** Authentication uses Riot's official web login page directly inside an isolated `WKWebView`, supporting 2FA app switching and automatic cookie-based token refresh. Your Riot credentials are never handled in plaintext or sent anywhere outside Riot's servers.

> [!WARNING]
> **Two `.ipa` Builds Available (`Widgets` vs `NoWidgets`):**
> - **`Recon_Bolt-v2.5.1-Widgets.ipa`** *(2 App IDs)* — Includes the main app + Home & Lock Screen Widgets extension. Works with paid Apple Developer accounts, TrollStore, and **AltStore / SideStore / iloader** on free Apple IDs (supports `ALTAppGroups` remapping) if you have 2 App IDs available.
> - **`Recon_Bolt-v2.5.1-NoWidgets.ipa`** *(1 App ID)* — Main app only without the Widgets extension. Recommended if you want to save App IDs on a free Apple ID (10-App-ID weekly limit) or if you sideload with a tool that doesn't remap App Groups on free accounts.

---

## Installation

Pre-built `.ipa` packages are published on the [**Releases**](https://github.com/TMaume/Recon-Bolt-Revived/releases/latest) page.

1. Download **`Recon_Bolt-v2.5.1-Widgets.ipa`** (2 App IDs) or **`Recon_Bolt-v2.5.1-NoWidgets.ipa`** (1 App ID) from the [latest release (`v2.5.1`)](https://github.com/TMaume/Recon-Bolt-Revived/releases/latest).
2. Sideload the `.ipa` onto your iPhone/iPad using your preferred tool:
   - **Windows / macOS:** [Sideloadly](https://sideloadly.io/) or AltStore / SideStore
   - **Linux:** [iloader](https://github.com/nab138/iloader) or `xtool install --usb <file>.ipa`
3. Trust the developer certificate on iOS under **Settings → General → VPN & Device Management**.

> [!NOTE]
> On iOS 16+, you also need **Developer Mode** enabled to launch sideloaded apps: go to **Settings → Privacy & Security → Developer Mode**, toggle it on, and restart your iPhone if prompted.

### SideStore / AltStore Source

Add Recon Bolt Revived directly as a source in **SideStore** or **AltStore** for one-tap installs and updates:

<p>
  <a href="sidestore://source?url=https://raw.githubusercontent.com/TMaume/Recon-Bolt-Revived/main/source.json"><img src="Resources/GitHub/Badges/sidestore.png" alt="Add Source to SideStore" height="32" /></a>
  &nbsp;
  <a href="altstore://source?url=https://raw.githubusercontent.com/TMaume/Recon-Bolt-Revived/main/source.json"><img src="Resources/GitHub/Badges/altstore.png" alt="Add Source to AltStore" height="32" /></a>
</p>

Or copy the source URL manually:

```text
https://raw.githubusercontent.com/TMaume/Recon-Bolt-Revived/main/source.json
```

<details>
<summary>FAQ &amp; Troubleshooting</summary>

<br />

**Which `.ipa` should I pick on a free Apple ID?**
> Free Apple IDs are limited to **10 App IDs per week** and **3 active apps**. Pick **`Recon_Bolt-v2.5.1-NoWidgets.ipa`** (**1 App ID**) to save App IDs, or **`Recon_Bolt-v2.5.1-Widgets.ipa`** (**2 App IDs**: main app + widget extension) if you have enough App IDs and want Home &amp; Lock Screen Widgets.

**Do Home &amp; Lock Screen Widgets sync on a free Apple ID?**
> Yes, when sideloading with **AltStore**, **SideStore**, or **iloader** — they remap App Groups via `ALTAppGroups`, which Recon Bolt Revived supports. If you use a sideloading method that doesn't remap App Groups on free Apple IDs, widget syncing requires a paid Apple Developer membership or TrollStore.

**How do I update without losing my Shop History, Wishlist, or Settings?**
> Sideload the new `.ipa` using the **same bundle ID &amp; Apple ID** without uninstalling the old version first. You can also export an encrypted `.rbbackup` file in **Settings → Backups** beforehand for extra safety.

</details>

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

### Blueprint & Overhaul App Icons (v2.4 – v2.5)

<p align="center">
  <img src="Shared/BundledAssets/app%20icons/AppIconBlueprintBlue.png" alt="Blueprint Blue (Default)" width="110" />
  &nbsp;&nbsp;
  <img src="Shared/BundledAssets/app%20icons/AppIconBlueprintDark.png" alt="Blueprint Dark" width="110" />
  &nbsp;&nbsp;
  <img src="Shared/BundledAssets/app%20icons/AppIconStealthCrimson.png" alt="Stealth Crimson" width="110" />
  &nbsp;&nbsp;
  <img src="Shared/BundledAssets/app%20icons/AppIconObsidianCrimson.png" alt="Obsidian Crimson" width="110" />
  &nbsp;&nbsp;
  <img src="Shared/BundledAssets/app%20icons/AppIconCrimsonStats.png" alt="Crimson Stats" width="110" />
  &nbsp;&nbsp;
  <img src="Shared/BundledAssets/app%20icons/AppIconRevived.png" alt="Revived" width="110" />
</p>

<p align="center">
  <sub><strong>Blueprint Blue</strong> (Default) · <strong>Blueprint Dark</strong> · <strong>Stealth Crimson</strong> · <strong>Obsidian Crimson</strong> · <strong>Crimson Stats</strong> · <strong>Revived</strong></sub>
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

Recon Bolt Revived can be built on **Linux** via [`xtool`](https://github.com/xtool-org/xtool) (SwiftPM) or opened on **macOS** in Xcode (`Recon Bolt.xcodeproj`). See [`CONTRIBUTING.md`](CONTRIBUTING.md) for contributor guidelines and conventions.

### Linux (`xtool`)

1. Clone the repository alongside [`ValorantAPI-Revived`](https://github.com/TMaume/ValorantAPI-Revived) (referenced at `../ValorantAPI-Revived` in `Package.swift`).
2. Build and deploy via USB:

```bash
# Debug app bundle
xtool dev build

# Release IPA package (outputs xtool/Recon_Bolt.ipa)
# Note: xtool.yml / Config/xtool.widgets.yml includes the Widgets extension (2 App IDs).
# To build the 1-App-ID app-only IPA, remove the `extensions:` block in xtool.yml before building.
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
- **Full UI Overhaul (`v2.4` – `v2.5`):** Ground-up redesign across all five tabs (`Career`, `Live`, `Store`, `Hub`, `Settings`), including adaptive light/dark card surfaces, custom accent theming, the **Blueprint** & **Overhaul** app icon suites (**Blueprint Blue** default), and formatted Riot ability descriptions.
- **Profile Studio, Backups & Share Card Upgrades (`v2.5.1`):** Added the **Profile Studio** custom card builder in Hub (5 layouts, 7 themes, custom badges, agent portraits, skins, and 9:16 Story export), redesigned Loadout & Profile share cards with a default accent glow toggle, upgraded `.rbbackup` (1.5 GiB import limit, weekly/monthly split export, multi-file batch import, Profile Studio cards & saved crosshairs), fixed Lock Screen Battle Pass & Missions widget countdowns & Blueprint icons, and added the official Discord link in Settings.
- **Widgets, Crosshair Studio & Expanded Stats (`v2.5`):** Added 6 new interactive Home & Lock Screen widgets, Crosshair Studio with a 12k+ VCRDB database & Player Settings Inspector, tabbed Win Rate & K/D stats, round damage breakdowns, Shop History Calendar, Live Loadout Inspector, and dual 1-ID / 2-ID `.ipa` builds.
- **Expanded Analytics & Stats:** Added Ranked & MMR Analysis, Map Ranks, Group Performance, Session Recaps, Duel History breakdowns, Agent Mastery, Accolades, Season Goals, Lineups, and Progress Timelines.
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
