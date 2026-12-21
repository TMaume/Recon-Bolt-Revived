#!/usr/bin/env python3
"""Generate a Recon Bolt app icon in the touching-rings Pride style with French cockade colors."""

from __future__ import annotations

import argparse
import shutil
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageColor, ImageFilter

REPO_ROOT = Path(__file__).resolve().parent.parent
SVG_SOURCE = REPO_ROOT / "Resources" / "Icons" / "Transparent" / "Icon Transparent.svg"
PRIDE_ALPHA_SOURCE = REPO_ROOT / "Resources" / "Icons" / "Transparent" / "Pride Icon Transparent.png"
DEFAULT_OUTPUT = REPO_ROOT / "Resources" / "Icons" / "FranceIcon.png"

# Exact geometry measured from Pride Icon Transparent.png (1024x1024)
CENTER = 512.0
OUTER_RADIUS = 400.0
INNER_RADIUS = 240.0

# French cockade colors (outer -> inner): Red, White, Blue
RING_RED = "#EF4135"
RING_WHITE = "#FFFFFF"
RING_BLUE = "#0055A4"
ARROW_BLUE = "#0055A4"
DEFAULT_BG = "#0B1020"


def render_svg_arrow_alpha(size: int) -> np.ndarray | None:
    """Render only the vector arrow path from Icon Transparent.svg for crisp anti-aliased edges."""
    rsvg = shutil.which("rsvg-convert")
    if not rsvg or not SVG_SOURCE.is_file():
        return None
    svg_text = SVG_SOURCE.read_text(encoding="utf-8")
    # Keep only the final <g> block (the arrow path) inside the Symbol group.
    marker = "rgb(237,2,77)"
    if marker not in svg_text:
        return None
    start_g = svg_text.rfind("<g transform=", 0, svg_text.index(marker))
    end_g = svg_text.index("</g>", svg_text.index(marker)) + len("</g>")
    arrow_group = svg_text[start_g:end_g]
    arrow_svg = (
        '<svg width="100%" height="100%" viewBox="0 0 1024 1024" version="1.1" '
        'xmlns="http://www.w3.org/2000/svg" '
        'style="fill-rule:evenodd;clip-rule:evenodd;stroke-linejoin:round;stroke-miterlimit:2;">'
        '<g id="Symbol" transform="matrix(0.857143,0,0,0.857143,73.1429,73.1429)">'
        f"{arrow_group}"
        "</g></svg>"
    )
    with tempfile.NamedTemporaryFile(suffix=".svg", mode="w", encoding="utf-8") as svg_tmp, \
         tempfile.NamedTemporaryFile(suffix=".png") as png_tmp:
        svg_tmp.write(arrow_svg)
        svg_tmp.flush()
        subprocess.run(
            [rsvg, "-w", str(size), "-h", str(size), svg_tmp.name, "-o", png_tmp.name],
            check=True,
        )
        with Image.open(png_tmp.name) as img:
            return np.asarray(img.convert("RGBA").getchannel("A"), dtype=np.float32) / 255.0


def split_pride_mask(size: int = 1024) -> tuple[np.ndarray, np.ndarray]:
    """Return clean (ring_alpha, arrow_alpha) masks with zero color fringing or seams."""
    with Image.open(PRIDE_ALPHA_SOURCE) as img:
        rgba = img.convert("RGBA")
        if rgba.size != (size, size):
            rgba = rgba.resize((size, size), Image.Resampling.LANCZOS)
        arr = np.asarray(rgba, dtype=np.float32)

    alpha = arr[:, :, 3] / 255.0
    rgb = arr[:, :, :3]

    # Prefer exact vector arrow alpha from the SVG; fall back to dilated color mask if unavailable.
    arrow_alpha = render_svg_arrow_alpha(size)
    if arrow_alpha is None:
        is_arrow_core = (rgb[:, :, 2] > 150) & (rgb[:, :, 0] > 60) & (rgb[:, :, 1] < 80)
        arrow_alpha = np.where(is_arrow_core, alpha, 0.0)

    # Dilate the arrow mask slightly so anti-aliased arrow edge pixels are NEVER classified as ring pixels.
    arrow_u8 = np.clip(np.round((arrow_alpha > 0.01).astype(np.float32) * 255.0), 0, 255).astype(np.uint8)
    halo_size = max(3, round(9 * (size / 1024.0)) | 1)  # odd kernel size
    arrow_halo = np.asarray(Image.fromarray(arrow_u8, mode="L").filter(ImageFilter.MaxFilter(halo_size))) > 0

    # Exact analytic annulus alpha (eliminates faint seams between the 5 original Pride rings).
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    dist = np.hypot(xx - (size / 2.0), yy - (size / 2.0))
    scale = size / 1024.0
    r_in = INNER_RADIUS * scale
    r_out = OUTER_RADIUS * scale

    outer_aa = np.clip((r_out - dist) + 0.5, 0.0, 1.0)
    inner_aa = np.clip((dist - r_in) + 0.5, 0.0, 1.0)
    analytic_ring = outer_aa * inner_aa

    # Remove arrow + its anti-aliased halo before extracting the diagonal notch cutout.
    raw_ring = np.where(arrow_halo, 0.0, alpha)

    # Remove sub-pixel seams between the 5 original Pride bands (1px hairlines surrounded by solid 1.0).
    padded = np.pad(raw_ring, 2, mode="edge")
    is_seam = (raw_ring > 0.5) & (raw_ring < 0.999)
    neighbor_ok = (
        (padded[0:-4, 2:-2] > 0.98) & (padded[4:, 2:-2] > 0.98)
    ) | (
        (padded[2:-2, 0:-4] > 0.98) & (padded[2:-2, 4:] > 0.98)
    )
    cleaned_raw = np.where(is_seam & neighbor_ok, 1.0, raw_ring)

    # Keep notch cutout only close to the arrow shaft diagonal in the upper-right quadrant.
    in_notch_region = (xx > size * 0.52) & (yy < size * 0.48)
    diag_dist = np.abs((xx + yy) - size)
    in_shaft_band = (diag_dist <= 95.0 * scale) & in_notch_region
    near_notch = np.where(in_shaft_band, cleaned_raw, 1.0)
    ring_alpha = np.where(in_shaft_band, np.minimum(analytic_ring, near_notch), analytic_ring)
    ring_alpha = np.where(arrow_halo, 0.0, ring_alpha)

    return ring_alpha, arrow_alpha


def build_cocarde_icon(
    size: int = 1024,
    bg_hex: str = DEFAULT_BG,
    arrow_hex: str = ARROW_BLUE,
    red_hex: str = RING_RED,
    white_hex: str = RING_WHITE,
    blue_hex: str = RING_BLUE,
    transparent: bool = False,
) -> Image.Image:
    ring_alpha, arrow_alpha = split_pride_mask(size)

    scale = size / 1024.0
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    dist = np.hypot(xx - (size / 2.0), yy - (size / 2.0))

    r_out = OUTER_RADIUS * scale
    r_in = INNER_RADIUS * scale
    band = (r_out - r_in) / 3.0
    r_mid1 = r_in + band          # Blue -> White boundary
    r_mid2 = r_in + 2.0 * band    # White -> Red boundary

    c_blue = np.asarray(ImageColor.getrgb(blue_hex)[:3], dtype=np.float32)
    c_white = np.asarray(ImageColor.getrgb(white_hex)[:3], dtype=np.float32)
    c_red = np.asarray(ImageColor.getrgb(red_hex)[:3], dtype=np.float32)
    c_arrow = np.asarray(ImageColor.getrgb(arrow_hex)[:3], dtype=np.float32)

    # Anti-aliased transitions between touching concentric rings (1px feather).
    t_blue_white = np.clip((dist - r_mid1) + 0.5, 0.0, 1.0)[..., None]
    t_white_red = np.clip((dist - r_mid2) + 0.5, 0.0, 1.0)[..., None]

    ring_rgb = c_blue * (1.0 - t_blue_white) + c_white * t_blue_white
    ring_rgb = ring_rgb * (1.0 - t_white_red) + c_red * t_white_red

    ra = ring_alpha[..., None]
    aa = arrow_alpha[..., None]

    if transparent:
        out_alpha = np.clip(ring_alpha + arrow_alpha, 0.0, 1.0)
        denom = np.maximum(out_alpha[..., None], 1e-6)
        out_rgb = (ring_rgb * ra + c_arrow * aa) / denom
        out_rgb = np.clip(np.round(out_rgb), 0, 255).astype(np.uint8)
        out_a = np.clip(np.round(out_alpha * 255.0), 0, 255).astype(np.uint8)
        rgba = np.dstack([out_rgb, out_a])
        return Image.fromarray(rgba, mode="RGBA")

    bg_rgb = np.asarray(ImageColor.getrgb(bg_hex)[:3], dtype=np.float32)
    canvas = np.broadcast_to(bg_rgb, (size, size, 3)).copy()
    canvas = canvas * (1.0 - ra) + ring_rgb * ra
    canvas = canvas * (1.0 - aa) + c_arrow * aa
    return Image.fromarray(np.clip(np.round(canvas), 0, 255).astype(np.uint8), mode="RGB")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-o", "--output", type=Path, default=DEFAULT_OUTPUT, help="Output PNG path")
    parser.add_argument("--size", type=int, default=1024, help="Square size in pixels (default: 1024)")
    parser.add_argument("--bg", default=DEFAULT_BG, help="Background hex color (default: #0B1020)")
    parser.add_argument("--arrow", default=ARROW_BLUE, help="Arrow/bolt hex color (default: #0055A4)")
    parser.add_argument("--red", default=RING_RED, help="Outer ring hex color (default: #EF4135)")
    parser.add_argument("--white", default=RING_WHITE, help="Middle ring hex color (default: #FFFFFF)")
    parser.add_argument("--blue", default=RING_BLUE, help="Inner ring hex color (default: #0055A4)")
    parser.add_argument("--transparent", action="store_true", help="Export RGBA on transparent background")
    args = parser.parse_args()

    img = build_cocarde_icon(
        size=args.size,
        bg_hex=args.bg,
        arrow_hex=args.arrow,
        red_hex=args.red,
        white_hex=args.white,
        blue_hex=args.blue,
        transparent=args.transparent,
    )
    args.output.parent.mkdir(parents=True, exist_ok=True)
    img.save(args.output, format="PNG", optimize=True)
    print(f"Saved {args.output} ({img.width}x{img.height}, mode={img.mode})")


if __name__ == "__main__":
    main()
