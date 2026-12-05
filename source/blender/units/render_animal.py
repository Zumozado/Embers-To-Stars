# Renders a Quaternius animal (one FBX with all its animations) to sprite sheets, like render_unit.py.
# Usage: python3 -I render_animal.py <animal_id> <fbx_dir> <out_dir> [test]
#   Then: python3 assemble.py <set> <out_dir>. The set is called animal_<id> (art/units/animal_<id>_<anim>.png).
import bpy, math, sys, json, os
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
AID, SRC, OUT = args[:3]
TEST = "test" in args[3:]
SET = "animal_" + AID
TILT = math.radians(40)
DIRS = [("E", 0), ("SE", 60), ("SW", 120), ("W", 180), ("NW", 240), ("NE", 300)]
PX_PER_M = 128 / 2.6            # same scale as the hunter
# file, height in metres (top of the model), world size of a frame, animations: name -> (action, frames, loop)
ANIMALS = {
    "deer": ("Deer.fbx", 1.55, 3.2, {"idle": ("Idle", 12, True), "walk": ("Walk", 12, True), "death": ("Death", 12, False)}),
    "stag": ("Stag.fbx", 1.95, 3.2, {"idle": ("Idle", 12, True), "walk": ("Walk", 12, True), "death": ("Death", 12, False)}),
    "horse": ("Horse.fbx", 1.85, 3.6, {"idle": ("Idle", 12, True), "walk": ("Walk", 12, True), "death": ("Death", 12, False)}),
    "wolf": ("Wolf.fbx", 0.85, 2.4, {"idle": ("Idle", 12, True), "walk": ("Walk", 12, True), "death": ("Death", 12, False)}),
}
FILE, HEIGHT, WORLD, ANIMS = ANIMALS[AID]
FRAME = int(round(WORLD * PX_PER_M))
SRC_FPS = 24.0
os.makedirs(OUT, exist_ok=True)
os.makedirs("/tmp/frames", exist_ok=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.render.film_transparent = True
    sc.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new("w"); sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.75, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    bpy.ops.object.light_add(type='SUN', location=(0, 0, 5))
    sun = bpy.context.object
    sun.data.energy = 4.8
    sun.data.color = (1.0, 0.95, 0.85)
    sun.data.angle = math.radians(8)
    sun.rotation_euler = (math.radians(58), 0, math.radians(135))
    return sc


def load():
    bpy.ops.import_scene.fbx(filepath=os.path.join(SRC, FILE))
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    root = bpy.data.objects.new("Root", None)
    bpy.context.scene.collection.objects.link(root)
    arm.parent = root
    for m in bpy.data.materials:  # matte, like fur and hide; slightly muted, closer to the painted map
        if m.use_nodes and "Principled BSDF" in m.node_tree.nodes:
            b = m.node_tree.nodes["Principled BSDF"]
            b.inputs["Roughness"].default_value = 0.9
            b.inputs["Metallic"].default_value = 0.0
            b.inputs["Alpha"].default_value = 1.0  # the FBX export leaves alpha at 0 (invisible)
            if "Specular IOR Level" in b.inputs:
                b.inputs["Specular IOR Level"].default_value = 0.2
            c = b.inputs["Base Color"].default_value
            g = (c[0] + c[1] + c[2]) / 3.0
            b.inputs["Base Color"].default_value = (c[0] * 0.85 + g * 0.15, c[1] * 0.85 + g * 0.15, c[2] * 0.85 + g * 0.15, 1)
    bpy.context.view_layer.update()
    mesh = [o for o in bpy.data.objects if o.type == 'MESH']
    pts = [o.matrix_world @ Vector(c) for o in mesh for c in o.bound_box]
    top = max(p.z for p in pts)
    root.scale = (HEIGHT / top,) * 3
    return root, arm


def setup_camera(sc):
    sc.render.resolution_x = FRAME; sc.render.resolution_y = FRAME
    c = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(c)
    c.data.type = 'ORTHO'; c.data.ortho_scale = WORLD
    tz = HEIGHT * 0.4
    c.location = Vector((0, 0, tz)) + 10 * Vector((0, -math.sin(TILT), math.cos(TILT)))
    c.rotation_euler = (TILT, 0, 0)
    sc.camera = c
    bpy.ops.mesh.primitive_plane_add(size=8)
    bpy.context.object.is_shadow_catcher = True
    return c


meta = {"frame": FRAME, "world": WORLD, "directions": [d for d, _ in DIRS], "anims": {}}
for anim, (action, n, loop) in ANIMS.items():
    sc = reset()
    root, arm = load()
    cam = setup_camera(sc)
    act = next(a for a in bpy.data.actions if a.name.endswith("|" + action))
    if arm.animation_data is None:
        arm.animation_data_create()
    arm.animation_data.action = act
    if hasattr(arm.animation_data, "action_slot") and act.slots:
        arm.animation_data.action_slot = act.slots[0]
    a0, a1 = act.frame_range
    frames = [a0 + (a1 - a0) * i / n for i in range(n)] if loop else [a0 + (a1 - a0) * i / (n - 1) for i in range(n)]
    if TEST:
        frames = frames[:1]
    tiles = []
    for di, (dname, ang) in enumerate(DIRS if not TEST else DIRS[:3]):
        root.rotation_euler = (0, 0, math.radians(90 - ang))  # the model faces -Y (towards the camera)
        for fi, f in enumerate(frames):
            sc.frame_set(int(f), subframe=f - int(f))
            p = "/tmp/frames/%s_%s_%s_%02d.png" % (SET, anim, dname, fi)
            sc.render.filepath = p
            bpy.ops.render.render(write_still=True)
            tiles.append([di, fi, p])
    anchor = world_to_camera_view(sc, cam, Vector((0, 0, 0)))
    meta["anims"][anim] = {"frames": len(frames), "fps": round(len(frames) / ((a1 - a0) / SRC_FPS), 2), "loop": loop,
                           "frame": FRAME, "world": WORLD, "anchor": [round(anchor.x, 4), round(1 - anchor.y, 4)], "tiles": tiles}
    print("SHEET", anim, len(frames))
json.dump(meta, open(os.path.join(OUT, SET + ".json"), "w"), indent=1)
