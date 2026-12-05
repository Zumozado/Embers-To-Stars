import json, sys, os
from PIL import Image
unit, out = sys.argv[1], sys.argv[2]
meta = json.load(open(os.path.join(out, unit + ".json")))
pass
for anim, a in meta["anims"].items():
    tiles = a.pop("tiles", None)
    if tiles is None: continue
    F = a["frame"]
    rows = max(t[0] for t in tiles) + 1; cols = max(t[1] for t in tiles) + 1
    sheet = Image.new("RGBA", (F * cols, F * rows), (0, 0, 0, 0))
    for di, fi, p in tiles:
        sheet.paste(Image.open(p).convert("RGBA"), (fi * F, di * F))
    sheet.save(os.path.join(out, "%s_%s.png" % (unit, anim)), optimize=True)
json.dump(meta, open(os.path.join(out, unit + ".json"), "w"), indent=1)
print(json.dumps(meta))
