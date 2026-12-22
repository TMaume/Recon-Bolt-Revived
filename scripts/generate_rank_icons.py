#!/usr/bin/env python3
"""Generate subtle, cohesive Recon Bolt app icons for each Valorant rank."""

from __future__ import annotations

import math
import shutil
import subprocess
import tempfile
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image, ImageColor, ImageDraw, ImageFilter

REPO_ROOT = Path(__file__).resolve().parent.parent
SVG_SOURCE = REPO_ROOT / "Resources" / "Icons" / "Transparent" / "Icon Transparent.svg"
PNG_FALLBACK = REPO_ROOT / "Resources" / "Icons" / "Transparent" / "Icon Transparent.png"
OUTPUT_DIR = REPO_ROOT / "Resources" / "Icons" / "Ranks"


@dataclass(frozen=True)
class RankStyle:
    key: str
    label: str
    bg_center: str
    bg_edge: str
    sym_top: str
    sym_mid: str
    sym_bottom: str
    accent: str
    motif: str
    halo_strength: float = 0.14
    light_bg: bool = False


RANKS: list[RankStyle] = [
    RankStyle(
        key="Iron",
        label="Iron",
        bg_center="#26282B",
        bg_edge="#101113",
        sym_top="#B7BCC2",
        sym_mid="#7F858D",
        sym_bottom="#565B62",
        accent="#9CA3AF",
        motif="ticks",
        halo_strength=0.06,
    ),
    RankStyle(
        key="Bronze",
        label="Bronze",
        bg_center="#2E2017",
        bg_edge="#120D0A",
        sym_top="#E0A87A",
        sym_mid="#B57545",
        sym_bottom="#7D4A26",
        accent="#C88754",
        motif="single_ring",
        halo_strength=0.10,
    ),
    RankStyle(
        key="Silver",
        label="Silver",
        bg_center="#38414C",
        bg_edge="#1B2129",
        sym_top="#F3F6FA",
        sym_mid="#C2CCD6",
        sym_bottom="#8895A3",
        accent="#DCE4EC",
        motif="crosshair",
        halo_strength=0.11,
    ),
    RankStyle(
        key="Gold",
        label="Gold",
        bg_center="#30250E",
        bg_edge="#120E06",
        sym_top="#FFE599",
        sym_mid="#E8B946",
        sym_bottom="#AE7D18",
        accent="#F2C85B",
        motif="gold_pips",
        halo_strength=0.14,
    ),
    RankStyle(
        key="Platinum",
        label="Platinum",
        bg_center="#0F2D33",
        bg_edge="#081317",
        sym_top="#B8F7FA",
        sym_mid="#58CBD1",
        sym_bottom="#258F99",
        accent="#7AE7EC",
        motif="corner_brackets",
        halo_strength=0.15,
    ),
    RankStyle(
        key="Diamond",
        label="Diamond",
        bg_center="#2A183D",
        bg_edge="#100818",
        sym_top="#F2C9FF",
        sym_mid="#C178EB",
        sym_bottom="#7C3AB8",
        accent="#E0A3FF",
        motif="diamond_frame",
        halo_strength=0.16,
    ),
    RankStyle(
        key="Ascendant",
        label="Ascendant",
        bg_center="#0D3024",
        bg_edge="#06140F",
        sym_top="#B4FFE0",
        sym_mid="#3ECF8E",
        sym_bottom="#17875B",
        accent="#6EF0B4",
        motif="chevrons",
        halo_strength=0.16,
    ),
    RankStyle(
        key="Immortal",
        label="Immortal",
        bg_center="#38111F",
        bg_edge="#14060B",
        sym_top="#FF9BB8",
        sym_mid="#E03A64",
        sym_bottom="#961B3A",
        accent="#FF6B93",
        motif="segmented_arc",
        halo_strength=0.17,
    ),
    RankStyle(
        key="Radiant",
        label="Radiant",
        bg_center="#FFFDF8",
        bg_edge="#EFE8D8",
        sym_top="#F5DA82",
        sym_mid="#C89328",
        sym_bottom="#8C6010",
        accent="#B8861E",
        motif="sunburst",
        halo_strength=0.10,
        light_bg=True,
    ),
]


def hex_rgb(value: str) -> np.ndarray:
    return np.asarray(ImageColor.getrgb(value)[:3], dtype=np.float32)


def load_symbol_alpha(size: int) -> np.ndarray:
    rsvg = shutil.which("rsvg-convert")
    if rsvg and SVG_SOURCE.is_file():
        with tempfile.NamedTemporaryFile(suffix=".png") as tmp:
            subprocess.run(
                [rsvg, "-w", str(size), "-h", str(size), str(SVG_SOURCE), "-o", tmp.name],
                check=True,
            )
            with Image.open(tmp.name) as img:
                return np.asarray(img.convert("RGBA").getchannel("A"), dtype=np.float32) / 255.0

    with Image.open(PNG_FALLBACK) as img:
        rgba = img.convert("RGBA")
        if rgba.size != (size, size):
            rgba = rgba.resize((size, size), Image.Resampling.LANCZOS)
        return np.asarray(rgba.getchannel("A"), dtype=np.float32) / 255.0


def build_background(size: int, style: RankStyle) -> Image.Image:
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    cx = cy = size / 2.0
    norm_r = np.hypot(xx - cx, yy - cy) / (size * 0.72)
    t = np.clip(norm_r, 0.0, 1.0) ** 1.25
    t = t[..., None]

    c_center = hex_rgb(style.bg_center)
    c_edge = hex_rgb(style.bg_edge)
    arr = c_center * (1.0 - t) + c_edge * t

    # Very subtle top-left directional warmth/lift for depth without feeling flashy.
    tl = np.clip(1.0 - np.hypot(xx - size * 0.25, yy - size * 0.20) / (size * 0.85), 0.0, 1.0)
    lift = 4.0 if style.light_bg else 8.0
    arr = arr + (tl[..., None] ** 2) * lift

    # Faint dithering to prevent gradient banding on 8-bit PNGs.
    rng = np.random.default_rng(hash(style.key) & 0xFFFFFFFF)
    arr += rng.uniform(-0.45, 0.45, size=arr.shape).astype(np.float32)
    return Image.fromarray(np.clip(np.round(arr), 0, 255).astype(np.uint8), mode="RGB")


def draw_motif(size: int, style: RankStyle) -> Image.Image:
    """Draw subtle low-opacity geometric accents unique to each rank."""
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    c = (*ImageColor.getrgb(style.accent)[:3],)
    cx = cy = size / 2.0
    s = size / 1024.0

    def line(p1: tuple[float, float], p2: tuple[float, float], alpha: int, width: float) -> None:
        draw.line([p1, p2], fill=(*c, alpha), width=max(1, round(width * s)))

    if style.motif == "ticks":
        # Minimal industrial corner marks for Iron.
        m = 74 * s
        ln = 34 * s
        for sx in (-1, 1):
            for sy in (-1, 1):
                x0 = cx + sx * (size / 2 - m)
                y0 = cy + sy * (size / 2 - m)
                line((x0, y0), (x0 - sx * ln, y0), 34, 3)
                line((x0, y0), (x0, y0 - sy * ln), 34, 3)

    elif style.motif == "single_ring":
        # Subtle warm hairline circle framing the bolt.
        r = 438 * s
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(*c, 34), width=max(1, round(2.5 * s)))
        line((cx, cy - 456 * s), (cx, cy - 420 * s), 48, 3)
        line((cx, cy + 420 * s), (cx, cy + 456 * s), 48, 3)

    elif style.motif == "crosshair":
        # Crisp cardinal crosshair ticks for Silver.
        r1, r2 = 420 * s, 462 * s
        for angle_deg in (0, 90, 180, 270):
            rad = math.radians(angle_deg)
            line(
                (cx + math.cos(rad) * r1, cy + math.sin(rad) * r1),
                (cx + math.cos(rad) * r2, cy + math.sin(rad) * r2),
                44,
                3,
            )
        r_ring = 442 * s
        draw.ellipse([cx - r_ring, cy - r_ring, cx + r_ring, cy + r_ring], outline=(*c, 22), width=max(1, round(2 * s)))

    elif style.motif == "gold_pips":
        # Fine hairline ring + subtle cardinal diamond pips for Gold.
        r = 438 * s
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(*c, 38), width=max(1, round(2.5 * s)))
        d = 9 * s
        for angle_deg in (0, 90, 180, 270):
            rad = math.radians(angle_deg)
            px = cx + math.cos(rad) * r
            py = cy + math.sin(rad) * r
            draw.polygon([(px, py - d), (px + d, py), (px, py + d), (px - d, py)], fill=(*c, 68))

    elif style.motif == "corner_brackets":
        # Tactical 45° corner ticks + outer ring for Platinum.
        r1, r2 = 432 * s, 468 * s
        for angle_deg in (45, 135, 225, 315):
            rad = math.radians(angle_deg)
            line(
                (cx + math.cos(rad) * r1, cy + math.sin(rad) * r1),
                (cx + math.cos(rad) * r2, cy + math.sin(rad) * r2),
                50,
                3.5,
            )
        r = 448 * s
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(*c, 26), width=max(1, round(2 * s)))

    elif style.motif == "diamond_frame":
        # Refined rotated square wireframe + crisp cardinal facet pips behind the bolt for Diamond.
        r = 434 * s
        pts = [(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)]
        draw.polygon(pts, outline=(*c, 92), width=max(1, round(3.0 * s)))
        r2 = 454 * s
        draw.ellipse([cx - r2, cy - r2, cx + r2, cy + r2], outline=(*c, 42), width=max(1, round(2.0 * s)))
        d = 9 * s
        for px, py in pts:
            draw.polygon([(px, py - d), (px + d, py), (px, py + d), (px - d, py)], fill=(*c, 128))

    elif style.motif == "chevrons":
        # Clean upward/downward subtle chevrons for Ascendant.
        w = 42 * s
        h = 18 * s
        for y_off, direction in [(-444 * s, -1), (444 * s, 1)]:
            py = cy + y_off
            line((cx - w, py - direction * h), (cx, py), 56, 3.5)
            line((cx, py), (cx + w, py - direction * h), 56, 3.5)
        r = 438 * s
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(*c, 24), width=max(1, round(2 * s)))

    elif style.motif == "segmented_arc":
        # Sharp broken tactical arcs for Immortal.
        r = 440 * s
        bbox = [cx - r, cy - r, cx + r, cy + r]
        for start in (25, 115, 205, 295):
            draw.arc(bbox, start=start, end=start + 46, fill=(*c, 48), width=max(1, round(3.5 * s)))

    elif style.motif == "sunburst":
        # Refined ceremonial sunburst rays + double hairline gold rings for Radiant.
        r1, r2 = 426 * s, 468 * s
        for i in range(16):
            angle_deg = i * 22.5
            rad = math.radians(angle_deg)
            is_major = i % 2 == 0
            length_boost = 12 * s if is_major else 0
            alpha = 72 if is_major else 36
            line(
                (cx + math.cos(rad) * r1, cy + math.sin(rad) * r1),
                (cx + math.cos(rad) * (r2 + length_boost), cy + math.sin(rad) * (r2 + length_boost)),
                alpha,
                2.5 if is_major else 1.8,
            )
        r_inner = 414 * s
        r_outer = 424 * s
        draw.ellipse([cx - r_inner, cy - r_inner, cx + r_inner, cy + r_inner], outline=(*c, 52), width=max(1, round(2 * s)))
        draw.ellipse([cx - r_outer, cy - r_outer, cx + r_outer, cy + r_outer], outline=(*c, 28), width=max(1, round(1.5 * s)))
        # Tiny diamond cardinal crests for a prestigious finish.
        d = 7 * s
        for angle_deg in (0, 90, 180, 270):
            rad = math.radians(angle_deg)
            px = cx + math.cos(rad) * 419 * s
            py = cy + math.sin(rad) * 419 * s
            draw.polygon([(px, py - d), (px + d, py), (px, py + d), (px - d, py)], fill=(*c, 115))

    return layer


def build_symbol_gradient(size: int, style: RankStyle) -> np.ndarray:
    """Clean 3-stop diagonal gradient (top-left -> bottom-right) for the Recon Bolt symbol."""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    t = np.clip((xx + yy) / (2.0 * size) * 1.15 - 0.075, 0.0, 1.0)
    c_top = hex_rgb(style.sym_top)
    c_mid = hex_rgb(style.sym_mid)
    c_bot = hex_rgb(style.sym_bottom)

    low = (np.clip(t * 2.0, 0.0, 1.0))[..., None]
    high = (np.clip((t - 0.5) * 2.0, 0.0, 1.0))[..., None]
    top_to_mid = c_top * (1.0 - low) + c_mid * low
    mid_to_bot = c_mid * (1.0 - high) + c_bot * high
    return np.where((t < 0.5)[..., None], top_to_mid, mid_to_bot)


def render_rank_icon(size: int, style: RankStyle, sym_alpha: np.ndarray) -> Image.Image:
    base = build_background(size, style).convert("RGBA")

    # Very soft ambient halo behind the symbol (restrained, not neon).
    halo_u8 = np.clip(np.round(sym_alpha * 255.0 * style.halo_strength), 0, 255).astype(np.uint8)
    halo_img = Image.fromarray(halo_u8, mode="L").filter(ImageFilter.GaussianBlur(radius=size * 0.022))
    halo_layer = Image.new("RGBA", (size, size), (*ImageColor.getrgb(style.accent)[:3], 255))
    halo_layer.putalpha(halo_img)
    base = Image.alpha_composite(base, halo_layer)

    # Subtle drop shadow for gentle separation (warm embossed shadow on light Radiant backdrop).
    shadow_opacity = 0.22 if style.light_bg else 0.35
    shadow_rgb = (92, 62, 12, 255) if style.light_bg else (0, 0, 0, 255)
    shadow_u8 = np.clip(np.round(sym_alpha * 255.0 * shadow_opacity), 0, 255).astype(np.uint8)
    shadow_mask = Image.fromarray(shadow_u8, mode="L").filter(ImageFilter.GaussianBlur(radius=size * 0.014))
    shadow_shifted = Image.new("L", (size, size), 0)
    shift = max(1, round(size * 0.008))
    shadow_shifted.paste(shadow_mask, (0, shift))
    shadow_layer = Image.new("RGBA", (size, size), shadow_rgb)
    shadow_layer.putalpha(shadow_shifted)
    base = Image.alpha_composite(base, shadow_layer)

    # Composite crisp vector symbol with subtle metallic gradient.
    sym_rgb = np.clip(np.round(build_symbol_gradient(size, style)), 0, 255).astype(np.uint8)
    sym_a = np.clip(np.round(sym_alpha * 255.0), 0, 255).astype(np.uint8)
    sym_layer = Image.fromarray(np.dstack([sym_rgb, sym_a]), mode="RGBA")
    base = Image.alpha_composite(base, sym_layer)

    return base.convert("RGB")


def build_preview_grid(icons: list[tuple[RankStyle, Image.Image]], tile_size: int = 340, pad: int = 24) -> Image.Image:
    cols = 3
    rows = math.ceil(len(icons) / cols)
    grid_w = cols * tile_size + (cols + 1) * pad
    grid_h = rows * tile_size + (rows + 1) * pad
    canvas = Image.new("RGB", (grid_w, grid_h), (10, 11, 14))
    for idx, (_style, img) in enumerate(icons):
        r, c = divmod(idx, cols)
        tile = img.resize((tile_size, tile_size), Image.Resampling.LANCZOS)
        # Round corners subtly in preview only to mimic iOS squircle framing.
        mask = Image.new("L", (tile_size, tile_size), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, tile_size - 1, tile_size - 1], radius=round(tile_size * 0.22), fill=255)
        x = pad + c * (tile_size + pad)
        y = pad + r * (tile_size + pad)
        canvas.paste(tile, (x, y), mask)
    return canvas


def main() -> None:
    size = 1024
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    sym_alpha = load_symbol_alpha(size)

    rendered: list[tuple[RankStyle, Image.Image]] = []
    for style in RANKS:
        icon = render_rank_icon(size, style, sym_alpha)
        out_path = OUTPUT_DIR / f"AppIconRank{style.key}.png"
        icon.save(out_path, format="PNG", optimize=True)
        rendered.append((style, icon))
        print(f"Saved {out_path.name}")

    preview_path = OUTPUT_DIR / "preview_grid.png"
    build_preview_grid(rendered).save(preview_path, format="PNG", optimize=True)
    print(f"Saved {preview_path.name}")


if __name__ == "__main__":
    main()
