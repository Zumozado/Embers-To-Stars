# Renders an animated unit (Mixamo FBX per animation) to sprite sheets for From Embers to Stars.
# Usage: python3 -I render_unit.py <unit_id> <fbx_dir> <out_dir> [anim ...] [test]
#   fbx_dir: source/mixamo/<unit_id>/ with <unit_id>_<anim>.fbx (Mixamo, "In Place" for walks and runs)
#   Then: python3 assemble.py <unit_id> <out_dir> (builds the sheets) and portrait.py for the card picture.
# Sheets: one PNG per animation, rows = 6 hex directions (E, SE, SW, W, NW, NE), columns = frames.
import bpy, math, sys, json, os
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
UNIT, SRC, OUT = args[:3]
TEST = "test" in args[3:]
ONLY = [a for a in args[3:] if a != "test"]
FRAME = 128                     # px per frame
ORTHO = 2.6                     # world units covered by one frame
TILT = math.radians(40)         # same tilt as the mountain sprites
DIRS = [("E", 0), ("SE", 60), ("SW", 120), ("W", 180), ("NW", 240), ("NE", 300)]  # screen angle, y down
# Per unit set: animations (frames to sample, loop[, world size, frame px]) and the figure's height in metres.
UNITS = {
    "hunter": {"height": None, "anims": {
        "idle": (12, True), "run": (12, True), "attack": (16, False),
        "death": (16, False, 4.8, 236),  # falls far back: wider view, same px per metre
    }},
    "clan_woman": {"height": 1.62, "anims": {"idle": (12, True), "walk": (12, True)}},
    "clan_man": {"height": 1.72, "anims": {"idle": (12, True), "walk": (12, True)}},
    "clan_elder": {"height": 1.64, "anims": {"idle": (12, True), "walk": (12, True)}},
    "clan_child": {"height": 1.2, "anims": {"idle": (12, True), "walk": (12, True)}},
}
CFG = UNITS[UNIT]
ANIMS = {k: ("%s_%s.fbx" % (UNIT, k),) + v for k, v in CFG["anims"].items()}
SRC_FPS = 30.0
os.makedirs(OUT, exist_ok=True)


def reset():
    """Same light and colour settings as source/blender/tiles.py, so units match the map art."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.render.film_transparent = True
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.exposure = 0.0
    sc.view_settings.look = 'None'
    w = bpy.data.worlds.new("w"); sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.75, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    bpy.ops.object.light_add(type='SUN', location=(0, 0, 5))
    sun = bpy.context.object
    sun.data.energy = 4.8
    sun.data.color = (1.0, 0.95, 0.85)
    sun.data.angle = math.radians(8)
    sun.rotation_euler = (math.radians(58), 0, math.radians(135))  # light from the upper left
    return sc


def load(fbx):
    bpy.ops.import_scene.fbx(filepath=os.path.join(SRC, fbx))
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    root = bpy.data.objects.new("Root", None)
    bpy.context.scene.collection.objects.link(root)
    arm.parent = root
    for m in bpy.data.materials:  # FBX materials come in glossy; the hunter is skin, hide and fur
        if m.use_nodes and "Principled BSDF" in m.node_tree.nodes:
            b = m.node_tree.nodes["Principled BSDF"]
            b.inputs["Roughness"].default_value = 0.8
            b.inputs["Metallic"].default_value = 0.0
    act = bpy.data.actions[0]
    if CFG["height"]:  # scale the figure to its height (Mixamo keeps the uploaded model's size)
        bpy.context.view_layer.update()
        mesh = [o for o in bpy.data.objects if o.type == 'MESH']
        top = max((o.matrix_world @ Vector(c)).z for o in mesh for c in o.bound_box)
        root.scale = (CFG["height"] / top,) * 3
    return root, act


def setup_camera(sc, ortho=ORTHO, frame=FRAME, target_z=0.75):
    sc.render.resolution_x = frame; sc.render.resolution_y = frame
    c = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(c)
    c.data.type = 'ORTHO'; c.data.ortho_scale = ortho
    c.location = Vector((0, 0, target_z)) + 10 * Vector((0, -math.sin(TILT), math.cos(TILT)))
    c.rotation_euler = (TILT, 0, 0)
    sc.camera = c
    bpy.ops.mesh.primitive_plane_add(size=6)
    bpy.context.object.is_shadow_catcher = True
    return c


def sample_frames(act, n, loop):
    a, b = act.frame_range
    if loop:  # the last frame repeats the first in Mixamo loops
        return [a + (b - a) * i / n for i in range(n)]
    return [a + (b - a) * i / (n - 1) for i in range(n)]


meta_path = os.path.join(OUT, "%s.json" % UNIT)
meta = json.load(open(meta_path)) if ONLY and os.path.exists(meta_path) else {}
meta.update({"frame": FRAME, "world": ORTHO, "directions": [d for d, _ in DIRS]})
meta.setdefault("anims", {})
for anim, spec in ANIMS.items():
    if ONLY and anim not in ONLY:
        continue
    fbx, n, loop = spec[:3]
    ortho, frame = (spec[3], spec[4]) if len(spec) > 3 else (ORTHO, FRAME)
    sc = reset()
    root, act = load(fbx)
    cam = setup_camera(sc, ortho, frame)
    frames = sample_frames(act, n, loop)
    if TEST:
        frames = frames[:1]
    dur = (act.frame_range[1] - act.frame_range[0]) / SRC_FPS
    tiles = []
    for di, (dname, ang) in enumerate(DIRS if not TEST else DIRS[:2]):
        root.rotation_euler = (0, 0, math.radians(90 - ang))  # model faces -Y (towards the camera)
        for fi, f in enumerate(frames):
            sc.frame_set(int(f), subframe=f - int(f))
            p = "/tmp/frames/%s_%s_%s_%02d.png" % (UNIT, anim, dname, fi)
            sc.render.filepath = p
            bpy.ops.render.render(write_still=True)
            tiles.append((di, fi, p))
    anchor = world_to_camera_view(sc, cam, Vector((0, 0, 0)))
    # frame size in px, world units per frame and the feet position in the frame (0-1, y down)
    meta["anims"][anim] = {"frames": len(frames), "fps": round(len(frames) / dur, 2), "loop": loop,
                           "frame": frame, "world": ortho, "anchor": [round(anchor.x, 4), round(1 - anchor.y, 4)]}
    meta["anims"][anim]["tiles"] = [[di, fi, p] for di, fi, p in tiles]
    print("SHEET", anim, len(frames))

with open(meta_path, "w") as fh:
    json.dump(meta, fh, indent=1)
print("META", meta)
