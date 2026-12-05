from PIL import Image, ImageChops
import numpy as np, glob, os
for p in glob.glob("assets/terrain/*_raw.png"):
    im = np.asarray(Image.open(p).convert("RGB")).astype(np.float32)
    h, w, _ = im.shape
    shifted = np.roll(np.roll(im, h // 2, 0), w // 2, 1)
    y = np.abs(np.linspace(-1, 1, h))[:, None]
    x = np.abs(np.linspace(-1, 1, w))[None, :]
    edge = np.maximum(x, y)          # 0 at centre, 1 at the edges
    m = np.clip((edge - 0.86) / 0.13, 0, 1)[..., None]
    m = m * m * (3 - 2 * m)
    out = im  # textures are rendered with periodic noise, so they already tile
    img = Image.fromarray(out.clip(0, 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS)
    img.save(p.replace("_raw", ""))
    print(p, img.getpixel((10, 10)))
# contact sheet
names = ["grassland", "plains", "forest", "hills", "desert", "tundra", "mountain"]
sheet = Image.new("RGB", (7 * 260, 520), (16, 14, 12))
for i, n in enumerate(names):
    t = Image.open("assets/terrain/%s.png" % n)
    tiled = Image.new("RGB", (512, 512)); tiled.paste(t.resize((256, 256)), (0, 0)); tiled.paste(t.resize((256, 256)), (256, 0)); tiled.paste(t.resize((256, 256)), (0, 256)); tiled.paste(t.resize((256, 256)), (256, 256))
    sheet.paste(tiled.resize((256, 256)), (i * 260, 0))
sp = sorted(glob.glob("assets/sprites/*.png"))
x = 0
for p in sp:
    s = Image.open(p).convert("RGBA"); s.thumbnail((180, 180))
    bg = Image.new("RGBA", s.size, (90, 140, 60, 255)); bg.alpha_composite(s)
    sheet.paste(bg.convert("RGB"), (x, 280)); x += s.size[0] + 8
sheet.save("assets/sheet.png")
