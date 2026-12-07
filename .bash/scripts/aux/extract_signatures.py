#!/usr/bin/env python3
"""
Extract transparent PNG signatures from a photographed signature sheet and
append them into the sibling `../signatures/` folder.

Usage:
    ./extract_signatures.py path/to/sheet.jpg
    ./extract_signatures.py path/to/sheet.jpg --replace
    ./extract_signatures.py path/to/sheet.jpg --out-dir /custom/dir --preview /tmp/preview.png
"""

import argparse
import os
import re
import subprocess
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage


INK_RGB = (18, 22, 28)  # Rich natural dark pen ink (prevents gray fringe on transparent edges)


def next_signature_index(out_dir: Path) -> int:
    """Return max existing sig_NN.png number + 1 (or 1 if folder is empty)."""
    pat = re.compile(r"^sig_(\d+)\.png$")
    highest = 0
    if out_dir.exists():
        for entry in out_dir.iterdir():
            m = pat.match(entry.name)
            if m:
                highest = max(highest, int(m.group(1)))
    return highest + 1


def group_row(comps, max_gap: int):
    comps = sorted(comps, key=lambda c: c["x0"])
    groups = []
    for c in comps:
        merged = False
        for g in groups:
            gx0 = min(x["x0"] for x in g)
            gx1 = max(x["x1"] for x in g)
            overlap = min(gx1, c["x1"]) - max(gx0, c["x0"])
            if overlap >= -max_gap:
                g.append(c)
                merged = True
                break
        if not merged:
            groups.append([c])

    changed = True
    while changed:
        changed = False
        groups.sort(key=lambda g: min(x["x0"] for x in g))
        for i in range(len(groups) - 1):
            gx1 = max(x["x1"] for x in groups[i])
            nx0 = min(x["x0"] for x in groups[i + 1])
            if nx0 - gx1 <= max_gap:
                groups[i].extend(groups[i + 1])
                del groups[i + 1]
                changed = True
                break
    return groups


def render_contact_sheet(png_paths, out_path: Path):
    if not png_paths:
        return
    cols = 4
    rows_cs = (len(png_paths) + cols - 1) // cols
    cell_w, cell_h = 360, 180
    cs_w, cs_h = cols * cell_w, rows_cs * cell_h

    yy, xx = np.mgrid[0:cs_h, 0:cs_w]
    checker = (((xx // 12) + (yy // 12)) % 2 == 0)
    bg_cs = np.where(
        checker[:, :, None],
        np.array([250, 250, 252], dtype=np.uint8),
        np.array([234, 236, 240], dtype=np.uint8),
    )
    cs_img = Image.fromarray(bg_cs, mode="RGB").convert("RGBA")
    cs_draw = ImageDraw.Draw(cs_img)

    for i, p in enumerate(png_paths):
        r = i // cols
        c = i % cols
        ox, oy = c * cell_w, r * cell_h
        s_im = Image.open(p).convert("RGBA")
        cs_draw.rectangle([ox, oy, ox + cell_w - 1, oy + cell_h - 1], outline=(200, 205, 215, 255), width=1)
        cs_draw.text((ox + 8, oy + 6), f"{p.name} ({s_im.width}x{s_im.height})", fill=(80, 90, 110, 255))
        scale = min((cell_w - 30) / s_im.width, (cell_h - 40) / s_im.height, 1.0)
        if scale < 1.0:
            s_im = s_im.resize((int(s_im.width * scale), int(s_im.height * scale)), Image.Resampling.LANCZOS)
        px = ox + (cell_w - s_im.width) // 2
        py = oy + 24 + (cell_h - 28 - s_im.height) // 2
        cs_img.alpha_composite(s_im, (px, py))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    cs_img.convert("RGB").save(out_path)


def extract_sheet(src_path: Path, out_dir: Path, replace: bool, upscale: int, max_gap: int, preview_path):
    out_dir.mkdir(parents=True, exist_ok=True)

    if replace:
        for fn in out_dir.glob("sig_*.png"):
            fn.unlink()
        start_num = 1
    else:
        start_num = next_signature_index(out_dir)

    img = Image.open(src_path).convert("L")
    arr = np.array(img, dtype=np.float32)
    H, W = arr.shape
    print(f"Loaded {src_path} ({W}x{H})")

    # Smooth local illumination flattening (removes uneven paper lighting & shadows)
    ds = max(1, min(4, min(W, H) // 200))
    small = np.array(img.resize((W // ds, H // ds), Image.Resampling.BILINEAR), dtype=np.float32)
    win = max(15, (min(small.shape) // 7) | 1)
    bg_small = ndimage.percentile_filter(small, percentile=88, size=win)
    bg_small = ndimage.gaussian_filter(bg_small, sigma=max(3.0, win / 4.5))
    bg = np.array(Image.fromarray(bg_small).resize((W, H), Image.Resampling.BICUBIC), dtype=np.float32)

    flat = np.clip(arr / np.maximum(bg, 10.0), 0.0, 1.0)

    # Hysteresis ink mask
    strong = flat < 0.74
    weak = flat < 0.85
    lbl_w, n_w = ndimage.label(weak, structure=np.ones((3, 3)))
    has_strong = ndimage.maximum(strong, lbl_w, range(1, n_w + 1)) if n_w > 0 else []
    sizes_w = ndimage.sum(weak, lbl_w, range(1, n_w + 1)) if n_w > 0 else []

    border_mask = np.zeros_like(weak)
    border_mask[6:H - 6, 6:W - 6] = True

    ink = np.zeros_like(weak)
    for cid in range(1, n_w + 1):
        if has_strong[cid - 1] and sizes_w[cid - 1] >= 8:
            ink[lbl_w == cid] = True
    ink &= border_mask

    labeled, ncomp = ndimage.label(ink, structure=np.ones((3, 3)))
    sizes = ndimage.sum(ink, labeled, range(1, ncomp + 1)) if ncomp > 0 else []
    slices = ndimage.find_objects(labeled)

    components = []
    for i, (sl, sz) in enumerate(zip(slices, sizes), start=1):
        if sz < 10:
            continue
        ys, xs = sl
        components.append({
            "id": i,
            "x0": int(xs.start),
            "y0": int(ys.start),
            "x1": int(xs.stop),
            "y1": int(ys.stop),
            "cx": 0.5 * (xs.start + xs.stop),
            "cy": 0.5 * (ys.start + ys.stop),
            "area": int(sz),
        })

    if not components:
        raise RuntimeError("No signatures detected in image.")

    # Detect rows via horizontal projection
    row_proj = ink.sum(axis=1)
    in_row = row_proj > 3
    row_spans = []
    start = None
    for y, val in enumerate(in_row):
        if val and start is None:
            start = y
        elif not val and start is not None:
            if y - start > 10:
                row_spans.append((start, y))
            start = None
    if start is not None and H - start > 10:
        row_spans.append((start, H))

    merged_rows = []
    for y0, y1 in row_spans:
        if merged_rows and y0 - merged_rows[-1][1] < 15:
            merged_rows[-1] = (merged_rows[-1][0], y1)
        else:
            merged_rows.append((y0, y1))

    row_comps = [[] for _ in merged_rows]
    for c in components:
        best_r = min(
            range(len(merged_rows)),
            key=lambda r: max(0, merged_rows[r][0] - c["cy"], c["cy"] - merged_rows[r][1]),
        )
        row_comps[best_r].append(c)

    pad = 6
    sig_num = start_num - 1
    added = []

    for r_idx, comps in enumerate(row_comps):
        groups = group_row(comps, max_gap=max_gap)
        print(f"Row {r_idx + 1}: {len(groups)} signature(s)")
        for g in groups:
            sig_num += 1
            x0 = min(c["x0"] for c in g)
            y0 = min(c["y0"] for c in g)
            x1 = max(c["x1"] for c in g)
            y1 = max(c["y1"] for c in g)

            cx0 = max(0, x0 - pad)
            cy0 = max(0, y0 - pad)
            cx1 = min(W, x1 + pad)
            cy1 = min(H, y1 + pad)

            crop_flat = flat[cy0:cy1, cx0:cx1]
            crop_ink = ink[cy0:cy1, cx0:cx1]

            lbl_c, nc = ndimage.label(crop_ink, structure=np.ones((3, 3)))
            tx0, ty0 = x0 - cx0, y0 - cy0
            tx1, ty1 = x1 - cx0, y1 - cy0
            keep = np.zeros_like(crop_ink)
            for cid in range(1, nc + 1):
                ys, xs = np.where(lbl_c == cid)
                if len(xs) < 6:
                    continue
                in_box = (xs >= tx0 - 1) & (xs <= tx1) & (ys >= ty0 - 1) & (ys <= ty1)
                if in_box.mean() > 0.5:
                    keep[lbl_c == cid] = True

            keep_dil = ndimage.binary_dilation(keep, iterations=3)
            clean_flat = np.where(keep_dil, crop_flat, 1.0)

            ch, cw = clean_flat.shape
            up_w, up_h = cw * upscale, ch * upscale
            up_flat = np.array(
                Image.fromarray((clean_flat * 255.0).astype(np.uint8)).resize((up_w, up_h), Image.Resampling.BICUBIC),
                dtype=np.float32,
            ) / 255.0

            alpha = np.clip((0.89 - up_flat) / (0.89 - 0.50), 0.0, 1.0)
            alpha = np.power(alpha, 0.85)
            alpha = np.where(alpha < 0.04, 0.0, alpha)

            rgba = np.zeros((up_h, up_w, 4), dtype=np.uint8)
            rgba[:, :, 0] = INK_RGB[0]
            rgba[:, :, 1] = INK_RGB[1]
            rgba[:, :, 2] = INK_RGB[2]
            rgba[:, :, 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)

            nz = np.where(rgba[:, :, 3] > 0)
            if len(nz[0]) > 0:
                ny0, ny1 = int(nz[0].min()), int(nz[0].max()) + 1
                nx0, nx1 = int(nz[1].min()), int(nz[1].max()) + 1
                trimmed = rgba[ny0:ny1, nx0:nx1]
                out_rgba = np.zeros((trimmed.shape[0] + 20, trimmed.shape[1] + 20, 4), dtype=np.uint8)
                out_rgba[10:10 + trimmed.shape[0], 10:10 + trimmed.shape[1]] = trimmed
            else:
                out_rgba = rgba

            out_path = out_dir / f"sig_{sig_num:02d}.png"
            Image.fromarray(out_rgba, mode="RGBA").save(out_path, optimize=True)
            added.append(out_path)
            print(f"  saved {out_path.name} ({out_rgba.shape[1]}x{out_rgba.shape[0]})")

    if preview_path is not None:
        render_contact_sheet(added, preview_path)
        print(f"Preview contact sheet saved to {preview_path}")

    print(f"Done: added {len(added)} signature(s) to {out_dir} (now sig_{start_num:02d}..sig_{sig_num:02d})")


def main():
    script_dir = Path(__file__).resolve().parent
    default_out = script_dir.parent / "signatures"

    parser = argparse.ArgumentParser(
        description="Remove background, segment a signature sheet, and append transparent PNGs to ../signatures/."
    )
    parser.add_argument("image", type=Path, help="Path to photo/scan of signature sheet")
    parser.add_argument("--out-dir", type=Path, default=default_out, help=f"Output folder (default: {default_out})")
    parser.add_argument("--replace", action="store_true", help="Clear existing sig_*.png files instead of appending")
    parser.add_argument("--upscale", type=int, default=3, help="Upscale factor for smooth edges (default: 3)")
    parser.add_argument("--min-gap", type=int, default=10, help="Horizontal merge gap in px within a signature (default: 10)")
    parser.add_argument("--preview", type=Path, default=Path("/tmp/signatures_preview.png"), help="Contact sheet path (default: /tmp/signatures_preview.png)")
    parser.add_argument("--no-preview", action="store_true", help="Skip generating preview contact sheet")
    parser.add_argument("--encrypt", action="store_true", help="Automatically re-encrypt signatures.tar.gz.gpg via ../signature_insert --encrypt")

    args = parser.parse_args()
    preview = None if args.no_preview else args.preview
    extract_sheet(args.image, args.out_dir, args.replace, args.upscale, args.min_gap, preview)

    if args.encrypt:
        sig_insert = script_dir.parent / "signature_insert"
        subprocess.run([str(sig_insert), "--encrypt"], check=True)
    else:
        print("Tip: run `signature_insert --encrypt` to update signatures.tar.gz.gpg for git.")


if __name__ == "__main__":
    main()
