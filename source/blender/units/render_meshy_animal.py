# Rigs a static Meshy animal (GLB, no rig) with a simple four-legged skeleton, animates idle/walk/death
# by code and renders the same sprite sheets as render_animal.py.
# Usage: python3 -I render_meshy_animal.py <animal_id> <glb> <out_dir> [test] [blend=<path>]
#   Then: python3 assemble.py animal_<id> <out_dir>.
# The model must face -Y with its feet at the bottom (how Meshy exports a side view facing right).
# Positions in ANIMALS are in the GLB's own coordinates (metres, centred on the origin). Measure them from a
# side render when adding a new animal.
import bpy, math, sys, json, os
from mathutils import Vector, Quaternion, Matrix
from bpy_extras.object_utils import world_to_camera_view

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
AID, GLB, OUT = args[:3]
TEST = "test" in args[3:]
BLEND = next((a[6:] for a in args[3:] if a.startswith("blend=")), "")
SET = "animal_" + AID
TILT = math.radians(40)
DIRS = [("E", 0), ("SE", 60), ("SW", 120), ("W", 180), ("NW", 240), ("NE", 300)]
PX_PER_M = 128 / 2.6            # same scale as the hunter
FPS = 24.0
N = 12                          # frames per animation in the sheet

ANIMALS = {
    "bison": {
        "height": 1.9, "world": 4.0, "stride": 22, "knee": 42, "speed": 1.0,
        "legs": {"front": (-0.15, -0.18), "hind": (0.77, -0.12)},        # (y, z where the leg leaves the body)
        "spine": [("hips", (0.70, 0.10)), ("chest", (0.15, 0.25)), ("neck", (-0.40, 0.25)),
                  ("head", (-0.62, 0.30)), ("nose", (-0.95, 0.10))],
        "tail": [(0.86, 0.22), (0.92, -0.02), (0.95, -0.30)],
        "trunk": None,
    },
    "mammoth": {
        "height": 3.2, "world": 5.6, "stride": 15, "knee": 26, "speed": 0.75,
        "legs": {"front": (-0.02, -0.12), "hind": (0.75, -0.18)},
        "spine": [("hips", (0.70, 0.05)), ("chest", (0.10, 0.30)), ("neck", (-0.25, 0.32)),
                  ("head", (-0.45, 0.38)), ("nose", (-0.62, 0.15))],
        "tail": [(0.88, 0.12), (0.91, -0.05), (0.93, -0.22)],
        "trunk": [(-0.62, 0.05), (-0.62, -0.15), (-0.60, -0.35), (-0.56, -0.56)],   # hangs from the face
    },
}
C = ANIMALS[AID]
HEIGHT, WORLD = C["height"], C["world"]
FRAME = int(round(WORLD * PX_PER_M))
os.makedirs(OUT, exist_ok=True)
os.makedirs("/tmp/frames", exist_ok=True)


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.render.film_transparent = True
    sc.view_settings.view_transform = 'Standard'
    sc.render.fps = int(FPS)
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


def load_mesh():
    bpy.ops.import_scene.gltf(filepath=GLB)
    mesh = next(o for o in bpy.data.objects if o.type == 'MESH')
    bpy.context.view_layer.objects.active = mesh
    for o in bpy.data.objects:
        o.select_set(o == mesh)
    mesh.parent = None
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for m in bpy.data.materials:   # matte fur, no metal or gloss from the generated maps
        if not (m.use_nodes and "Principled BSDF" in m.node_tree.nodes):
            continue
        nt = m.node_tree
        b = nt.nodes["Principled BSDF"]
        for name, val in (("Roughness", 0.9), ("Metallic", 0.0)):
            for l in list(b.inputs[name].links):
                nt.links.remove(l)
            b.inputs[name].default_value = val
        if "Specular IOR Level" in b.inputs:
            b.inputs["Specular IOR Level"].default_value = 0.2
    return mesh


def legs_from_mesh(verts, zmin):
    """Finds the four leg columns: centre (x, y), radius, top and knee height."""
    legs = {}
    for end, (ly, ltop) in C["legs"].items():
        for side, sgn in (("L", 1), ("R", -1)):
            pts = [v for v in verts if v.z < ltop - 0.05 and abs(v.y - ly) < 0.18 and v.x * sgn > 0.015]
            cx = sum(v.x for v in pts) / len(pts)
            cy = sum(v.y for v in pts) / len(pts)
            d = sorted(math.hypot(v.x - cx, v.y - cy) for v in pts)
            r = d[int(len(d) * 0.9)]
            legs[end[0].upper() + side] = {"x": cx, "y": cy, "r": r, "top": ltop, "knee": zmin + (ltop - zmin) * 0.45,
                                           "end": end}
    return legs


def build(mesh):
    verts = [v.co.copy() for v in mesh.data.vertices]
    zmin = min(v.z for v in verts)
    xmax = max(v.x for v in verts)
    legs = legs_from_mesh(verts, zmin)
    sp = dict(C["spine"])

    arm_data = bpy.data.armatures.new("rig")
    arm = bpy.data.objects.new("rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones

    def bone(name, h, t, parent=None):
        b = eb.new(name)
        b.head, b.tail = Vector(h), Vector(t)
        b.roll = 0
        if parent:
            b.parent = eb[parent]
        return b

    def p3(yz, x=0.0):
        return (x, yz[0], yz[1])

    bone("root", (xmax, 0, zmin), (xmax, 0, zmin + 0.2))                    # the death roll pivots on the flank
    bone("hips", p3(sp["hips"]), p3(sp["chest"]), "root")
    bone("chest", p3(sp["chest"]), p3(sp["neck"]), "hips")
    bone("neck", p3(sp["neck"]), p3(sp["head"]), "chest")
    bone("head", p3(sp["head"]), p3(sp["nose"]), "neck")
    tail = C["tail"]
    for i in range(len(tail) - 1):
        bone("tail%d" % i, p3(tail[i]), p3(tail[i + 1]), "hips" if i == 0 else "tail%d" % (i - 1))
    if C["trunk"]:
        tr = C["trunk"]
        for i in range(len(tr) - 1):
            bone("trunk%d" % i, p3(tr[i]), p3(tr[i + 1]), "head" if i == 0 else "trunk%d" % (i - 1))
    for n, L in legs.items():
        par = "chest" if L["end"] == "front" else "hips"
        bone(n + "_up", (L["x"], L["y"], L["top"] + 0.1), (L["x"], L["y"], L["knee"]), par)
        bone(n + "_low", (L["x"], L["y"], L["knee"]), (L["x"], L["y"], zmin), n + "_up")
    bpy.ops.object.mode_set(mode='OBJECT')

    # Weights by geometry: legs below the belly, tail and trunk by their own region, the rest along the spine.
    groups = {b.name: mesh.vertex_groups.new(name=b.name) for b in arm_data.bones}
    chain = [("hips", sp["hips"][0]), ("chest", sp["chest"][0]), ("neck", sp["neck"][0]), ("head", sp["head"][0])]
    chain.sort(key=lambda c: -c[1])   # from tail end (high y) to the head (low y)
    for i, v in enumerate(verts):
        w = {}
        rest = 1.0
        # legs
        best, bd = None, 9.0
        for n, L in legs.items():
            d = math.hypot(v.x - L["x"], v.y - L["y"]) / L["r"]
            if d < bd:
                best, bd = n, d
        if best and bd < 1.7:
            L = legs[best]
            wl = smooth(L["top"] + 0.06, L["top"] - 0.08, v.z) * smooth(1.7, 1.2, bd)
            if wl > 0:
                low = smooth(L["knee"] + 0.05, L["knee"] - 0.05, v.z)
                w[best + "_up"] = wl * (1 - low)
                w[best + "_low"] = wl * low
                rest -= wl
        # tail
        if rest > 0 and v.y > tail[0][0] - 0.02 and v.z < tail[0][1]:
            wt = smooth(tail[0][0] - 0.02, tail[0][0] + 0.03, v.y) * rest
            k = 0 if v.z > (tail[0][1] + tail[-1][1]) * 0.5 + 0.05 else 1
            w["tail%d" % min(k, len(tail) - 2)] = wt
            rest -= wt
        # trunk
        if rest > 0 and C["trunk"]:
            tr = C["trunk"]
            if tr[-1][0] - 0.1 < v.y < tr[0][0] + 0.12 and abs(v.x) < 0.075 and v.z < tr[0][1] + 0.02:
                wt = smooth(tr[0][1] + 0.02, tr[0][1] - 0.08, v.z) * rest
                k = 0
                for j in range(len(tr) - 1):
                    if v.z < tr[j][1]:
                        k = j
                w["trunk%d" % k] = w.get("trunk%d" % k, 0) + wt
                rest -= wt
        # spine
        if rest > 0:
            y = v.y
            if y >= chain[0][1]:
                w[chain[0][0]] = w.get(chain[0][0], 0) + rest
            elif y <= chain[-1][1]:
                w[chain[-1][0]] = w.get(chain[-1][0], 0) + rest
            else:
                for j in range(len(chain) - 1):
                    a, b = chain[j], chain[j + 1]
                    if b[1] <= y <= a[1]:
                        t = (a[1] - y) / (a[1] - b[1])
                        w[a[0]] = w.get(a[0], 0) + rest * (1 - t)
                        w[b[0]] = w.get(b[0], 0) + rest * t
                        break
        for n, val in w.items():
            if val > 0.001:
                groups[n].add([i], val, 'ADD')
    mesh.parent = arm
    mod = mesh.modifiers.new("rig", 'ARMATURE')
    mod.object = arm

    root = bpy.data.objects.new("Root", None)
    bpy.context.scene.collection.objects.link(root)
    arm.parent = root
    s = HEIGHT / (max(v.z for v in verts) - zmin)
    mid = (C["legs"]["front"][0] + C["legs"]["hind"][0]) * 0.5
    root.scale = (s,) * 3
    root.location = (0, -mid * s, -zmin * s)
    return root, arm, legs, max(v.z for v in verts) - zmin


def rot_world(pb, axis, deg):
    """Pose rotation for a turn of deg degrees about a world axis (rest pose), in the bone's own space."""
    r = pb.bone.matrix_local.to_quaternion()
    q = Quaternion(Vector(axis), math.radians(deg))
    return r.inverted() @ q @ r


def key(arm, frame, poses):
    """poses: bone -> list of (axis, degrees); also '<bone>_x' / '<bone>_z' for small moves (armature axes)."""
    for pb in arm.pose.bones:
        q = Quaternion()
        for axis, deg in poses.get(pb.name, []):
            q = rot_world(pb, axis, deg) @ q
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = q
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        lz = poses.get(pb.name + "_z", 0.0)
        lx = poses.get(pb.name + "_x", 0.0)
        pb.location = pb.bone.matrix_local.to_quaternion().inverted() @ Vector((lx, 0, lz))
        pb.keyframe_insert("location", frame=frame)


X, Y = (1, 0, 0), (0, 1, 0)


def tail_and_trunk(p, P, amp=1.0):
    s = math.sin(2 * math.pi * p)
    P["tail0"] = [(Y, 8 * s * amp)]
    P["tail1"] = [(Y, 12 * math.sin(2 * math.pi * p - 0.8) * amp)]
    if C["trunk"]:
        P["trunk0"] = [(X, 3 * s * amp), (Y, 4 * math.cos(2 * math.pi * p) * amp)]
        P["trunk1"] = [(X, 5 * math.sin(2 * math.pi * p - 0.6) * amp), (Y, 5 * math.cos(2 * math.pi * p - 0.6) * amp)]
        P["trunk2"] = [(X, 8 * math.sin(2 * math.pi * p - 1.2) * amp), (Y, 6 * math.cos(2 * math.pi * p - 1.2) * amp)]


def make_actions(arm, legs, body_h):
    arm.animation_data_create()
    acts = {}
    # Walk: four-beat gait, left hind -> left front -> right hind -> right front.
    off = {"HL": 0.0, "FL": 0.25, "HR": 0.5, "FR": 0.75}
    length = int(round(FPS * 1.1 / C["speed"]))
    act = bpy.data.actions.new("rig|Walk"); arm.animation_data.action = act
    for f in range(length + 1):
        p = f / length
        P = {}
        for n in legs:
            th = 2 * math.pi * (p + off[n])
            P[n + "_up"] = [(X, -C["stride"] * math.sin(th))]
            P[n + "_low"] = [(X, C["knee"] * max(0.0, math.cos(th)) ** 1.5)]
        P["hips_z"] = 0.012 * math.cos(4 * math.pi * p)
        P["neck"] = [(X, 3 * math.sin(4 * math.pi * p))]
        tail_and_trunk(p, P, 0.7)
        key(arm, f, P)
    acts["Walk"] = act
    # Idle: slow breath, lowers the head a little and lifts it again, tail flicks.
    length = int(FPS * 3)
    act = bpy.data.actions.new("rig|Idle"); arm.animation_data.action = act
    for f in range(length + 1):
        p = f / length
        P = {"neck": [(X, 7 * (0.5 - 0.5 * math.cos(2 * math.pi * p)))],
             "head": [(X, 3 * math.sin(2 * math.pi * p))],
             "chest_z": 0.006 * math.sin(4 * math.pi * p)}
        tail_and_trunk(p, P, 1.0)
        key(arm, f, P)
    acts["Idle"] = act
    # Death: front legs buckle, then the body rolls over onto its flank and the head drops.
    length = int(FPS * 1.6)
    act = bpy.data.actions.new("rig|Death"); arm.animation_data.action = act
    for f in range(length + 1):
        p = f / length
        buck = smooth(0.0, 0.35, p)
        roll = smooth(0.2, 0.8, p)
        settle = math.sin(math.pi * smooth(0.8, 1.0, p)) * 4
        P = {"root": [(Y, 88 * roll - settle)],
             "root_x": -0.6 * body_h * roll,      # keeps the fallen body centred on its hex
             "neck": [(X, 25 * smooth(0.3, 1.0, p))],
             "head": [(X, 10 * smooth(0.5, 1.0, p))],
             "hips_z": -0.08 * buck * (1 - roll)}
        for n, L in legs.items():
            if L["end"] == "front":
                P[n + "_up"] = [(X, -25 * buck * (1 - roll) - 10 * roll)]
                P[n + "_low"] = [(X, 70 * buck * (1 - roll) + 25 * roll)]
            else:
                P[n + "_up"] = [(X, 10 * roll)]
                P[n + "_low"] = [(X, 15 * roll)]
        P["tail0"] = [(Y, 20 * roll)]
        key(arm, f, P)
    acts["Death"] = act
    for a in acts.values():
        for fc in (a.fcurves if hasattr(a, "fcurves") else []):
            for kp in fc.keyframe_points:
                kp.interpolation = 'LINEAR'
    return acts


def setup_camera(sc):
    sc.render.resolution_x = FRAME; sc.render.resolution_y = FRAME
    c = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(c)
    c.data.type = 'ORTHO'; c.data.ortho_scale = WORLD
    tz = HEIGHT * 0.4
    c.location = Vector((0, 0, tz)) + 10 * Vector((0, -math.sin(TILT), math.cos(TILT)))
    c.rotation_euler = (TILT, 0, 0)
    sc.camera = c
    bpy.ops.mesh.primitive_plane_add(size=12)
    bpy.context.object.is_shadow_catcher = True
    return c


sc = scene()
mesh = load_mesh()
root, arm, legs, body_h = build(mesh)
acts = make_actions(arm, legs, body_h)
cam = setup_camera(sc)
if BLEND:
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)

ANIMS = {"idle": ("Idle", True), "walk": ("Walk", True), "death": ("Death", False)}
meta = {"frame": FRAME, "world": WORLD, "directions": [d for d, _ in DIRS], "anims": {}}
for anim, (action, loop) in ANIMS.items():
    act = acts[action]
    arm.animation_data.action = act
    if hasattr(arm.animation_data, "action_slot") and getattr(act, "slots", None):
        arm.animation_data.action_slot = act.slots[0]
    a0, a1 = act.frame_range
    frames = [a0 + (a1 - a0) * i / N for i in range(N)] if loop else [a0 + (a1 - a0) * i / (N - 1) for i in range(N)]
    if TEST:
        frames = [frames[0], frames[N // 3], frames[-1]]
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
    meta["anims"][anim] = {"frames": len(frames), "fps": round(len(frames) / ((a1 - a0) / FPS), 2), "loop": loop,
                           "frame": FRAME, "world": WORLD, "anchor": [round(anchor.x, 4), round(1 - anchor.y, 4)],
                           "tiles": tiles}
    print("SHEET", anim, len(frames))
json.dump(meta, open(os.path.join(OUT, SET + ".json"), "w"), indent=1)
