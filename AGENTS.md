# Recon Bolt Revived — Project Rules

## App Terminology & Copy
- **Always use `Stats` — never `Telemetry` / `telemetry`**: Use `Stats` everywhere in UI copy, release cards, asset/icon names, `README.md`, and code identifiers (for example `Crimson Stats` / `AppIconCrimsonStats`, `Match Stats`, `Optimization Stats`).
- **Always use `Notifications` — never `Alerts`**: Refer to Store and Night Market alerts as `Notifications` (for example `Store & Night Market Notifications`).
- **Use `UI Overhaul`** for UI redesign items instead of generic labels like `Tactical Editorial UI`.
- **Keep copy user-facing**: Avoid internal/technical jargon in user-visible lists or release highlights (no `Rich-Text`, `Dark Cards`, `SwiftUI Native`, etc.).

## GitHub Release Share Card Rules
Files: `Shared/Model/ReleaseCardModel.swift` and `Shared/Views/Settings/ReleaseShareCardView.swift`.

1. **Modular Catalog Structure**:
   - To publish a new release (`v2.5`, etc.), prepend a new `AppReleaseCard` entry to `AppReleaseCatalog.releases` using existing `ReleaseCardModule.Kind` blocks (`.metrics`, `.beforeAfter`, `.highlights`, `.fixes`, `.imageShowcase`, `.pills`, `.callout`) without modifying the shared card shell.
2. **Release-Specific Content Only**:
   - Every metric, highlight, fix, and pill must reflect changes introduced in that specific release. Never include evergreen app traits (such as `iOS 16+`, `SwiftUI Native`, or `Open-Source .ipa`) inside release modules.
3. **Copy Length & Tag Discipline**:
   - Keep `tagline` concise (at most ~98 characters) so it fits cleanly on 2 lines in Instagram Story mode without ellipsis truncation.
   - Keep `valorantTags` to 3–4 short tags so they fit on a single row in Instagram Story mode.
4. **Fixed Instagram Story `9:16` Geometry & Safe Zones**:
   - Exported Story dimensions must remain identical across every release: `360 × 640 pt` at `3.0x` scale (`1080 × 1920 px`, `9:16`).
   - Respect Instagram safe zones strictly: `76 pt` (`228 px`) top, `80 pt` (`240 px`) bottom, `10 pt` (`30 px`) horizontal sides.
   - `TacticalCornerBracket` (`8 × 8 pt`) stays anchored strictly at the safe-zone inner boundary (`top: 76`, `bottom: 80`, `horizontal: 10`), and all Story content (`storyBody`) stays inset `+10 pt` inside the brackets (`top: 86`, `bottom: 90`, `horizontal: 20`). Zero elements or brackets may protrude into any safe zone.
   - The `Preview IG Safe Zones` overlay is preview-only and must never appear in exported snapshots.
   - Preserve the `ViewThatFits(in: .vertical)` density cascade (`.storyRegular`, `.storyCompact`, `.storyDense`, `.storyUltraDense`) with `.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)` outside `ViewThatFits`.
5. **List & Metric Alignment**:
   - Highlight category badge pills (`UI`, `NEW`, `PERF`, `FIX`, `API`, `UPD`) must use fixed uniform `density.badgeWidth` so all highlight titles align on a single vertical column.
   - When `density.showHighlightDetails` is `false` (single-line Story rows), vertically center the icon tile, badge pill, and title on the same midline (`HStack(alignment: .center)`).
   - Keep `.minimumScaleFactor(0.65)` on `metricCell` values so multi-word metric values (such as `Store + NM`) fit without truncation.

## Build & SwiftUI Conventions
- **Global `typealias FloatLiteralType = CGFloat`** in `Shared/Helpers/SwiftUI+Helpers.swift`: Always wrap float literals passed to `Double` parameters or stored in `Double` properties with `Double(...)` (such as `.opacity(Double(...))`, `.lineSpacing(Double(...))`, `.degrees(Double(...))`, `HorizontalFillCapsuleShape(fraction:)`).
- **Minimum deployment target is iOS 16.0** (`Package.swift`): Use single-parameter `.onChange(of:) { newValue in }` and avoid iOS 17+ APIs.
- **Synchronous `ImageRenderer` snapshots**: `ReleaseShareCardCanvas` must render synchronously using preloaded `UIImage` values only (never async image views) so live previews and `@3x` exports match.
- **Verification**: Run `xtool dev build` after changes and verify zero errors and zero new warnings in modified files.

## Release IPA Packaging
- **Always use `scripts/package_release_ipa.py`** to produce release `.ipa` files — do not ship raw `xtool dev build` outputs directly:
  ```bash
  python3 scripts/package_release_ipa.py                    # builds both Widgets & NoWidgets
  python3 scripts/package_release_ipa.py --variant widgets  # or --variant nowidgets
  ```
- **Useful flags**: `--version vX.Y` (defaults to `Config/xtool-Info.plist`), `--configuration release|debug` (default `release`), `--output-dir`, `--symbols-dir`, `--skip-build`, `--no-strip` (avoid for releases).
- **What the script does automatically**:
  1. Generates `xtool.yml` from `Config/xtool.widgets.yml` (stripping the `extensions:` block for `NoWidgets`), runs `xtool dev build --configuration release`, and restores `xtool.yml`.
  2. Removes `PlugIns/` for `NoWidgets` and excludes unused runtime assets (`STAGING_EXCLUDED_RELPATHS`, e.g., `BundledAssets/app icons/AppIconRadarEmerald.png`).
  3. Archives unstripped Mach-O binaries (`Recon_Bolt` and `Recon_Bolt_Widgets`) to `xtool/symbols/Recon_Bolt-<version>-{Widgets,NoWidgets}-symbols.tar.gz` for crash symbolication.
  4. Strips local symbols with `llvm-strip -x` (fallback: `strip -x`).
  5. Compresses `Payload/Recon_Bolt.app` with ZIP DEFLATE-9 into `xtool/Recon_Bolt-<version>-{Widgets,NoWidgets}.ipa`.
- **Size-reduction guardrails already in place**:
  - Keep `-Xlinker -dead_strip` on executable/extension linker settings in `Package.swift`.
  - Keep `BundledAssets` deduplicated from the Widgets extension (`xtool.yml` / `Config/xtool.widgets.yml`).
  - Optimize/resize any newly added bundled PNGs before committing.
