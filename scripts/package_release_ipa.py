#!/usr/bin/env python3
"""Build and package stripped, DEFLATE-compressed Recon Bolt release .ipa files.

Runs `xtool dev build`, archives unstripped Mach-O binaries separately for crash
symbolication, strips local symbols (`llvm-strip -x`), excludes unused runtime
assets kept in Git, and compresses `Payload/Recon_Bolt.app` with ZIP DEFLATE-9.
"""

from __future__ import annotations

import argparse
import plistlib
import shutil
import stat
import subprocess
import sys
import tarfile
import tempfile
import zipfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent

# Assets kept in the Git repository for historical/future use, but unused at runtime.
STAGING_EXCLUDED_RELPATHS = (
    Path("BundledAssets/app icons/AppIconRadarEmerald.png"),
)


def detect_version() -> str:
    plist_path = REPO_ROOT / "Config/xtool-Info.plist"
    with plist_path.open("rb") as f:
        data = plistlib.load(f)
    short_version = data.get("CFBundleShortVersionString", "dev")
    return f"v{short_version}" if not str(short_version).startswith("v") else str(short_version)


def strip_extensions_block(xtool_yml_text: str) -> str:
    lines = xtool_yml_text.splitlines(keepends=True)
    out: list[str] = []
    for line in lines:
        if line.startswith("extensions:"):
            break
        out.append(line)
    return "".join(out)


def find_strip_tool() -> str:
    for candidate in ("llvm-strip", "strip"):
        path = shutil.which(candidate)
        if path:
            return path
    raise RuntimeError("Neither `llvm-strip` nor `strip` was found in PATH.")


def run_xtool_build(configuration: str) -> None:
    cmd = ["xtool", "dev", "build", "--configuration", configuration]
    print(f"==> Running: {' '.join(cmd)}", flush=True)
    subprocess.run(cmd, cwd=REPO_ROOT, check=True)


def archive_symbols(binaries: list[Path], app_dir: Path, archive_path: Path) -> None:
    archive_path.parent.mkdir(parents=True, exist_ok=True)
    with tarfile.open(archive_path, "w:gz") as tar:
        for binary in binaries:
            arcname = binary.relative_to(app_dir).as_posix()
            tar.add(binary, arcname=arcname)


def strip_binary(strip_tool: str, binary: Path) -> tuple[int, int]:
    before = binary.stat().st_size
    subprocess.run([strip_tool, "-x", str(binary)], check=True)
    after = binary.stat().st_size
    return before, after


def zip_payload(payload_root: Path, ipa_path: Path) -> tuple[int, int]:
    ipa_path.parent.mkdir(parents=True, exist_ok=True)
    if ipa_path.exists():
        ipa_path.unlink()

    uncompressed_total = 0
    with zipfile.ZipFile(
        ipa_path,
        mode="w",
        compression=zipfile.ZIP_DEFLATED,
        compresslevel=9,
    ) as zf:
        for path in sorted(payload_root.rglob("*")):
            arcname = path.relative_to(payload_root.parent).as_posix()
            st = path.lstat()
            if stat.S_ISLNK(st.st_mode):
                info = zipfile.ZipInfo(arcname)
                info.create_system = 3
                info.external_attr = (stat.S_IFLNK | 0o777) << 16
                zf.writestr(info, path.readlink())
            elif path.is_dir():
                info = zipfile.ZipInfo(arcname + "/")
                info.create_system = 3
                info.external_attr = (stat.S_IFDIR | stat.S_IMODE(st.st_mode)) << 16
                zf.writestr(info, b"")
            else:
                info = zipfile.ZipInfo(arcname)
                info.create_system = 3
                info.external_attr = (stat.S_IFREG | stat.S_IMODE(st.st_mode)) << 16
                info.compress_type = zipfile.ZIP_DEFLATED
                data = path.read_bytes()
                uncompressed_total += len(data)
                zf.writestr(info, data)

    return uncompressed_total, ipa_path.stat().st_size


def package_variant(
    variant: str,
    version: str,
    configuration: str,
    output_dir: Path,
    symbols_dir: Path,
    do_strip: bool,
    skip_build: bool,
) -> Path:
    xtool_yml = REPO_ROOT / "xtool.yml"
    widgets_yml = REPO_ROOT / "Config/xtool.widgets.yml"
    original_xtool_yml = xtool_yml.read_text(encoding="utf-8")

    label = "Widgets" if variant == "widgets" else "NoWidgets"
    ipa_path = output_dir / f"Recon_Bolt-{version}-{label}.ipa"
    symbols_path = symbols_dir / f"Recon_Bolt-{version}-{label}-symbols.tar.gz"

    try:
        if not skip_build:
            widgets_text = widgets_yml.read_text(encoding="utf-8")
            if variant == "widgets":
                xtool_yml.write_text(widgets_text, encoding="utf-8")
            else:
                xtool_yml.write_text(strip_extensions_block(widgets_text), encoding="utf-8")
            run_xtool_build(configuration)
    finally:
        xtool_yml.write_text(original_xtool_yml, encoding="utf-8")

    built_app = REPO_ROOT / "xtool/Recon_Bolt.app"
    if not built_app.is_dir():
        raise FileNotFoundError(f"Expected built app at {built_app}")

    strip_tool = find_strip_tool() if do_strip else None

    with tempfile.TemporaryDirectory(prefix=f"recon_bolt_{variant}_") as tmp:
        payload_dir = Path(tmp) / "Payload"
        staged_app = payload_dir / "Recon_Bolt.app"
        shutil.copytree(built_app, staged_app, symlinks=True)

        # Ensure NoWidgets variant has no PlugIns directory even if reused from an older build.
        if variant == "nowidgets":
            plugins_dir = staged_app / "PlugIns"
            if plugins_dir.exists():
                shutil.rmtree(plugins_dir)
        else:
            # Merge Widgets/*.lproj/*.strings (Widgets.strings, InfoPlist.strings) into
            # Recon_Bolt_Widgets.appex/<locale>.lproj alongside Shared/Strings tables.
            appex_dir = staged_app / "PlugIns/Recon_Bolt_Widgets.appex"
            widgets_src_dir = REPO_ROOT / "Widgets"
            if appex_dir.is_dir() and widgets_src_dir.is_dir():
                for lproj_dir in sorted(widgets_src_dir.glob("*.lproj")):
                    if lproj_dir.name == "Base.lproj":
                        continue
                    dest_lproj = appex_dir / lproj_dir.name
                    dest_lproj.mkdir(parents=True, exist_ok=True)
                    for strings_file in lproj_dir.glob("*.strings"):
                        shutil.copy2(strings_file, dest_lproj / strings_file.name)

        # Remove git-preserved assets that are unused at runtime.
        for rel in STAGING_EXCLUDED_RELPATHS:
            target = staged_app / rel
            if target.exists():
                target.unlink()

        binaries = [staged_app / "Recon_Bolt"]
        widget_bin = staged_app / "PlugIns/Recon_Bolt_Widgets.appex/Recon_Bolt_Widgets"
        if widget_bin.is_file():
            binaries.append(widget_bin)

        archive_symbols(binaries, staged_app, symbols_path)
        print(f"    Saved unstripped symbols -> {symbols_path.relative_to(REPO_ROOT)}")

        if strip_tool:
            for binary in binaries:
                before, after = strip_binary(strip_tool, binary)
                rel = binary.relative_to(staged_app).as_posix()
                print(
                    f"    Stripped {rel}: {before:,} B -> {after:,} B "
                    f"(-{(before - after) / 1024 / 1024:.2f} MiB)"
                )

        uncomp, comp = zip_payload(payload_dir, ipa_path)
        print(
            f"==> Built {ipa_path.relative_to(REPO_ROOT)}: "
            f"{comp:,} B ({comp / 1024 / 1024:.2f} MiB) compressed / "
            f"{uncomp:,} B ({uncomp / 1024 / 1024:.2f} MiB) uncompressed"
        )

    return ipa_path


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--variant",
        choices=("widgets", "nowidgets", "both"),
        default="both",
        help="Which IPA variant(s) to build (default: both).",
    )
    parser.add_argument(
        "--version",
        default=None,
        help="Version tag for output filenames (default: from Config/xtool-Info.plist).",
    )
    parser.add_argument(
        "--configuration",
        choices=("release", "debug"),
        default="release",
        help="SwiftPM/xtool build configuration (default: release).",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=REPO_ROOT / "xtool",
        help="Directory for output .ipa files (default: xtool/).",
    )
    parser.add_argument(
        "--symbols-dir",
        type=Path,
        default=REPO_ROOT / "xtool/symbols",
        help="Directory for unstripped symbol archives (default: xtool/symbols/).",
    )
    parser.add_argument(
        "--no-strip",
        action="store_true",
        help="Skip llvm-strip -x (not recommended for release).",
    )
    parser.add_argument(
        "--skip-build",
        action="store_true",
        help="Package existing xtool/Recon_Bolt.app without running xtool dev build.",
    )
    return parser.parse_args(argv)


def main(argv: list[str]) -> int:
    args = parse_args(argv)
    version = args.version or detect_version()
    variants = ["widgets", "nowidgets"] if args.variant == "both" else [args.variant]

    for variant in variants:
        package_variant(
            variant=variant,
            version=version,
            configuration=args.configuration,
            output_dir=args.output_dir,
            symbols_dir=args.symbols_dir,
            do_strip=not args.no_strip,
            skip_build=args.skip_build,
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
