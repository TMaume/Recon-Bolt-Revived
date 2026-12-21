#!/usr/bin/env python3
"""Generate a clean, flat Recon Bolt template icon (1024x1024) for AI workflows."""

from __future__ import annotations

import argparse
import shutil
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageColor

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SVG = REPO_ROOT / "Resources" / "Icons" / "Transparent" / "Icon Transparent.svg"
DEFAULT_PNG = REPO_ROOT / "Resources" / "Icons" / "Transparent" / "Icon Transparent.png"
DEFAULT_OUTPUT = REPO_ROOT / "Resources" / "Icons" / "ReconBoltTemplate.png"


def load_symbol_alpha(size: int, svg_path: Path, png_path: Path) -> Image.Image:
    """Return an anti-aliased grayscale alpha mask of the Recon Bolt symbol."""
    rsvg = shutil.which("rsvg-convert")
    if rsvg and svg_path.is_file():
        with tempfile.NamedTemporaryFile(suffix=".png") as tmp:
            subprocess.run(
                [rsvg, "-w", str(size), "-h", str(size), str(svg_path), "-o", tmp.name],
                check=True,
            )
            with Image.open(tmp.name) as img:
                return img.convert("RGBA").getchannel("A")

    with Image.open(png_path) as img:
        rgba = img.convert("RGBA")
        if rgba.size != (size, size):
            rgba = rgba.resize((size, size), Image.Resampling.LANCZOS)
        return rgba.getchannel("A")


def scale_alpha_mask(alpha: Image.Image, scale: float) -> Image.Image:
    """Uniformly scale the symbol around the canvas center."""
    if abs(scale - 1.0) < 1e-6:
        return alpha
    size = alpha.width
    new_size = max(1, round(size * scale))
    resized = alpha.resize((new_size, new_size), Image.Resampling.LANCZOS)
    canvas = Image.new("L", (size, size), 0)
    offset = (size - new_size) // 2
    if new_size <= size:
        canvas.paste(resized, (offset, offset))
    else:
        crop_start = (new_size - size) // 2
        canvas.paste(resized.crop((crop_start, crop_start, crop_start + size, crop_start + size)), (0, 0))
    return canvas


def build_template(
    size: int,
    bg_hex: str,
    fg_hex: str,
    scale: float,
    transparent: bool,
    svg_path: Path,
    png_path: Path,
) -> Image.Image:
    alpha = scale_alpha_mask(load_symbol_alpha(size, svg_path, png_path), scale)
    fg_rgb = ImageColor.getrgb(fg_hex)[:3]

    if transparent:
        fg_layer = Image.new("RGBA", (size, size), (*fg_rgb, 255))
        fg_layer.putalpha(alpha)
        return fg_layer

    bg_rgb = ImageColor.getrgb(bg_hex)[:3]
    bg_arr = np.full((size, size, 3), bg_rgb, dtype=np.float32)
    fg_arr = np.full((size, size, 3), fg_rgb, dtype=np.float32)
    a = (np.asarray(alpha, dtype=np.float32) / 255.0)[..., None]

    # Exact linear-in-value composite over flat solid background (no alpha channel).
    out = np.clip(np.round(bg_arr * (1.0 - a) + fg_arr * a), 0, 255).astype(np.uint8)
    return Image.fromarray(out, mode="RGB")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-o", "--output", type=Path, default=DEFAULT_OUTPUT, help="Output PNG path")
    parser.add_argument("--size", type=int, default=1024, help="Square output dimension in px (default: 1024)")
    parser.add_argument("--bg", default="#111318", help="Solid flat background hex color (default: #111318)")
    parser.add_argument("--fg", default="#FFFFFF", help="Solid flat symbol hex color (default: #FFFFFF)")
    parser.add_argument("--scale", type=float, default=1.0, help="Symbol scale relative to official framing (default: 1.0)")
    parser.add_argument("--transparent", action="store_true", help="Output RGBA symbol on transparent background")
    parser.add_argument("--svg", type=Path, default=DEFAULT_SVG, help="Source SVG path")
    parser.add_argument("--png", type=Path, default=DEFAULT_PNG, help="Fallback source PNG path")
    args = parser.parse_args()

    img = build_template(
        size=args.size,
        bg_hex=args.bg,
        fg_hex=args.fg,
        scale=args.scale,
        transparent=args.transparent,
        svg_path=args.svg,
        png_path=args.png,
    )
    args.output.parent.mkdir(parents=True, exist_ok=True)
    img.save(args.output, format="PNG", optimize=True)
    print(f"Saved {args.output} ({img.width}x{img.height}, mode={img.mode})")


if __name__ == "__main__":
    main()
