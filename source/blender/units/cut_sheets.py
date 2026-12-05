"""Cuts ChatGPT sprite sheets into single game images.

Usage: python3 cut_sheets.py <sheet_dir> <art_dir> <preview_dir>
Each sheet lists its items in reading order (rows top to bottom, left to right). The background is removed
(real alpha, a white background, or a fake checkerboard), each item is found as one connected group,
trimmed, cleaned of halo and scaled down.
"""
import sys, os
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as ndi

SHEETS = {
    # file: (target folder in art/, max px, [ids in reading order])
    "sheet_yields.webp": ("icons/yields", 128, ["food_game", "food_plants", "production", "gold", "science", "faith", "culture", "../materials/flint"]),
    "sheet_materials.webp": ("icons/materials", 128, ["bone", "hide", "wood", "fiber", "ochre", "clay"]),
    "sheet_resources_1.png": ("icons/resources", 128, ["bison_range", "salmon_run", "shellfish", "berry_thicket", "wild_wheat", "timber"]),
    "sheet_units.png": ("icons/units", 128, ["hunter", "warrior", "scout", "clan", "commander", "archer", "horse", "siege", "boat"]),
    "sheet_resources_2.webp": ("icons/resources", 128, ["reed_bed", "flint_bed", "ochre_pit", "clay_bank", "obsidian", "copper"]),
    "sheet_resources_3.webp": ("icons/resources", 128, ["salt", "amber", "shells", "healing_herbs", "horse_pasture"]),
    "sheet_places_1.webp": ("sprites", 256, ["poi_grove", "poi_cave", "poi_quarry", "poi_spring"]),
    "sheet_places_2.webp": ("sprites", 256, ["poi_grain", "nw_great_falls", "nw_hot_springs", "nw_elder_oak"]),
    "sheet_curios.webp": ("sprites", 160, ["curio_berries", "curio_mushrooms", "curio_nest", "curio_honey"]),
    "sheet_structures_1.webp": ("structures", 256, ["fire_pit_1", "hide_tents_1", "travois_1", "tool_kit_1"]),
    "sheet_structures_2.webp": ("structures", 256, ["medicine_1", "drum_1", "nets_1", "blind_1"]),
    "sheet_structures_3.webp": ("structures", 256, ["drying_racks_1", "storage_pit_1", "knapping_1", "ancestor_stone_1"]),
    "sheet_structures_4.webp": ("structures", 256, ["watchtower_1", "palisade_1"]),
    "sheet_mountains_1.png": ("sprites", 384, ["mountain0", "mountain1", "mountain2", "mountain3", "mountain4", "mountain5"]),
    "sheet_mountains_2.png": ("sprites", 384, ["mountain_snow0", "mountain_snow1", "mountain_snow2", "mountain_dry0", "mountain_dry1", "mountain_dry2"]),
    "sheet_forests_1.png": ("sprites", 384, ["taiga0", "taiga1", "taiga2", "forest0", "forest1", "forest2"]),
    "sheet_forests_2.png": ("sprites", 384, ["jungle0", "jungle1", "jungle2", "jungle3", "jungle4", "jungle5"]),
    "sheet_hills_1.png": ("sprites", 384, ["hills0", "hills1", "hills2", "hills3", "hills4", "hills5"]),
    "sheet_hills_2.png": ("sprites", 384, ["hills_cold0", "hills_cold1", "hills_cold2", "hills_dry0", "hills_dry1", "hills_dry2"]),
}
# sheets whose objects end in a soft, fading edge that must be kept (mountains and hills fade out at the foot)
SOFT_EDGES = {"sheet_mountains_1.png", "sheet_mountains_2.png", "sheet_hills_1.png", "sheet_hills_2.png"}


def background_mask(rgb: np.ndarray) -> np.ndarray:
    """Pixels connected to the border that look like an empty background (white or light grey checkerboard)."""
    r, g, b = rgb[..., 0].astype(int), rgb[..., 1].astype(int), rgb[..., 2].astype(int)
    light = (np.minimum(np.minimum(r, g), b) > 200) & ((np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)) < 18)
    lab, _ = ndi.label(light)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    return np.isin(lab, list(border))


def object_mask(im: Image.Image):
    a = np.array(im.convert("RGBA"))
    alpha = a[..., 3]
    if alpha.min() < 250:  # real transparency: drop the faint halo around objects
        soft = alpha.astype(float) / 255.0
        hard = alpha >= 170
        hard = ndi.binary_opening(hard, iterations=2)
        hard = ndi.binary_fill_holes(hard)
    else:  # flat background baked in; also clear enclosed background (gaps inside racks and frames)
        rgb = a[..., :3].astype(int)
        bg = background_mask(a[..., :3])
        white = (rgb.min(axis=2) > 236) & ((rgb.max(axis=2) - rgb.min(axis=2)) < 12)
        lab, cnt = ndi.label(white)
        if cnt:
            sz = ndi.sum(white, lab, range(1, cnt + 1))
            bg |= np.isin(lab, [i + 1 for i, v in enumerate(sz) if v > 150])
        hard = ndi.binary_opening(~bg, iterations=2)
        soft = hard.astype(float)
    return a, hard, soft


def cut(path, n, grid=None, keep_soft=False):
    im = Image.open(path)
    a, hard, soft = object_mask(im)
    h, w = hard.shape
    if grid:  # known layout: one object per cell (used when objects touch through their halos)
        cols, rows_n = grid
        items = []
        for r in range(rows_n):
            for c in range(cols):
                if len(items) >= n:
                    break
                cell = np.zeros_like(hard)
                cy0, cy1 = r * h // rows_n, (r + 1) * h // rows_n
                cx0, cx1 = c * w // cols, (c + 1) * w // cols
                cell[cy0:cy1, cx0:cx1] = hard[cy0:cy1, cx0:cx1]
                lab, cnt = ndi.label(ndi.binary_dilation(cell, iterations=4))
                if cnt == 0:
                    continue
                sz = ndi.sum(cell, lab, range(1, cnt + 1))
                big = [i + 1 for i, v in enumerate(sz) if v > sz.max() * 0.15]
                m = cell & np.isin(lab, big)
                ys, xs = np.nonzero(m)
                items.append((ys.min(), ys.max(), xs.min(), xs.max(), m))
        return finish(a, soft, items, h, w, keep_soft)
    # merge pieces that belong to one object, then keep the n largest groups
    grouped, count = ndi.label(ndi.binary_dilation(hard, iterations=max(6, w // 120)))
    sizes = ndi.sum(hard, grouped, range(1, count + 1))
    keep = list(np.argsort(sizes)[::-1][:n] + 1)
    items = []
    for lab in keep:
        m = hard & (grouped == lab)
        ys, xs = np.nonzero(m)
        items.append((ys.min(), ys.max(), xs.min(), xs.max(), m))
    # reading order: rows by vertical centre, then left to right
    items.sort(key=lambda t: (t[0] + t[1]) / 2)
    rows, cur = [], [items[0]]
    for it in items[1:]:
        prev = cur[-1]
        if abs((it[0] + it[1]) / 2 - (prev[0] + prev[1]) / 2) < h * 0.2:
            cur.append(it)
        else:
            rows.append(cur)
            cur = [it]
    rows.append(cur)
    ordered = [it for row in rows for it in sorted(row, key=lambda t: t[2])]
    return finish(a, soft, ordered, h, w, keep_soft)


def finish(a, soft, ordered, h, w, keep_soft=False):
    out = []
    for y0, y1, x0, x1, m in ordered:
        if keep_soft:  # keep the whole soft fade around the object: grow its area well past the solid part
            m = ndi.binary_dilation(m, iterations=24) & (soft > 0.02)
            ys, xs = np.nonzero(m)
            y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
            pad = 2
            y0, y1, x0, x1 = max(0, y0 - pad), min(h, y1 + pad + 1), max(0, x0 - pad), min(w, x1 + pad + 1)
            crop = a[y0:y1, x0:x1].copy()
            al = soft[y0:y1, x0:x1] * m[y0:y1, x0:x1]
            # the fade was painted towards a white background: give the faint pixels the colour of
            # the solid ground next to them instead, so the foot doesn't glow white on the map
            solid = (al > 0.85).astype(float)
            rgb = crop[..., :3].astype(float)
            num = np.stack([ndi.gaussian_filter(rgb[..., k] * solid, 12) for k in range(3)], -1)
            den = ndi.gaussian_filter(solid, 12)[..., None]
            near = num / np.maximum(den, 1e-4)
            t = np.clip(1.0 - al / 0.85, 0, 1)[..., None]
            rgb = rgb * (1 - t) + near * t
            crop[..., :3] = np.clip(rgb, 0, 255).astype(np.uint8)
            crop[..., 3] = (al * 255).astype(np.uint8)
            crop[crop[..., 3] == 0, :3] = 0
            out.append(Image.fromarray(crop, "RGBA"))
            continue
        pad = 4
        y0, y1, x0, x1 = max(0, y0 - pad), min(h, y1 + pad + 1), max(0, x0 - pad), min(w, x1 + pad + 1)
        crop = a[y0:y1, x0:x1].copy()
        mm = Image.fromarray((m[y0:y1, x0:x1] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
        alpha = np.minimum(np.array(mm).astype(float) / 255.0, np.clip(soft[y0:y1, x0:x1] * 1.4, 0, 1))
        crop[..., 3] = (alpha * 255).astype(np.uint8)
        crop[crop[..., 3] == 0, :3] = 0
        out.append(Image.fromarray(crop, "RGBA"))
    return out


def fit(img, size):
    w, h = img.size
    s = size / max(w, h)
    img = img.resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(img, ((size - img.width) // 2, size - img.height if size > 140 else (size - img.height) // 2))
    return canvas


def cut_glyphs(path, cols, rows):
    """White symbols on black: brightness becomes alpha, each grid cell is cropped to its symbol."""
    im = Image.open(path).convert("L")
    a = np.asarray(im).astype(np.float32)
    alpha = np.clip((a - 40.0) / 175.0, 0, 1)
    H, W = alpha.shape
    out = []
    for r in range(rows):
        for c in range(cols):
            cell = alpha[r * H // rows:(r + 1) * H // rows, c * W // cols:(c + 1) * W // cols]
            ys, xs = np.nonzero(cell > 0.1)
            if len(xs) == 0:
                continue
            cell = cell[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
            rgba = np.zeros(cell.shape + (4,), np.uint8)
            rgba[..., :3] = 255
            rgba[..., 3] = (cell * 255).astype(np.uint8)
            out.append(Image.fromarray(rgba, "RGBA"))
    return out


def main(sheet_dir, art_dir, prev_dir):
    os.makedirs(prev_dir, exist_ok=True)
    report = []
    for f, (folder, size, ids) in SHEETS.items():
        p = os.path.join(sheet_dir, f)
        if not os.path.exists(p):
            report.append("missing " + f)
            continue
        if folder == "icons/units":
            pieces = cut_glyphs(p, 3, 3)
        else:
            pieces = cut(p, len(ids), keep_soft=f in SOFT_EDGES)
        if folder != "icons/units" and len(pieces) != len(ids) or any(min(x.size) < 40 for x in pieces) or f in ("sheet_curios.webp",):
            cols = 2 if len(ids) == 4 else (2 if len(ids) == 2 else 3)
            pieces = cut(p, len(ids), (cols, (len(ids) + cols - 1) // cols), keep_soft=f in SOFT_EDGES)
            report.append("%s: cut by grid" % f)
        if len(pieces) != len(ids):
            report.append("%s: found %d of %d" % (f, len(pieces), len(ids)))
        tiles = []
        for img, id_ in zip(pieces, ids):
            dst = os.path.normpath(os.path.join(art_dir, folder, id_ + ".png"))
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            out = fit(img, size if folder != "icons/units" else size - 16)
            if folder == "icons/units":  # a little room around the symbol
                pad = Image.new("RGBA", (size, size), (0, 0, 0, 0))
                pad.alpha_composite(out, (8, 8))
                out = pad
            out.save(dst, optimize=True)
            tiles.append(out)
            report.append(os.path.relpath(dst, art_dir))
        # contact sheet on a grass-green background for checking
        cs = Image.new("RGBA", (size * len(tiles), size), (88, 120, 60, 255))
        for i, t in enumerate(tiles):
            cs.alpha_composite(t, (i * size, 0))
        cs.convert("RGB").save(os.path.join(prev_dir, os.path.splitext(f)[0] + ".jpg"), quality=88)
    print("\n".join(report))


if __name__ == "__main__":
    main(*sys.argv[1:4])
