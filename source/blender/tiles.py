# Sample hex tiles for From Embers to Stars, rendered with Cycles.
import bpy, math, random, sys
from mathutils import Vector

OUT = "/home/claude/blender/out/"
RES = 256
R = 1.0                      # hex corner radius in world units

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 48
    sc.cycles.use_denoising = True
    sc.render.resolution_x = RES
    sc.render.resolution_y = RES
    sc.render.film_transparent = True
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.exposure = -0.35
    sc.view_settings.look = 'None'
    w = bpy.data.worlds.new("w"); sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.75, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.28
    bpy.ops.object.light_add(type='SUN', location=(0, 0, 5))
    sun = bpy.context.object
    sun.data.energy = 4.2
    sun.data.color = (1.0, 0.95, 0.85)
    sun.data.angle = math.radians(8)
    # light from the upper left of the image, like the current art
    sun.rotation_euler = (math.radians(58), 0, math.radians(135))
    return sc

def top_camera(sc, tilt=0.0):
    bpy.ops.object.camera_add(location=(0, -10 * math.sin(tilt), 10 * math.cos(tilt)), rotation=(tilt, 0, 0))
    cam = bpy.context.object
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = 2 * R * RES / 240.0
    sc.camera = cam

def mat(name, base, rough=0.85, noise_scale=6.0, var=0.12, bump=0.25, spec=0.3):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; n = nt.nodes; l = nt.links
    bsdf = n["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Specular IOR Level"].default_value = spec
    tc = n.new("ShaderNodeTexCoord")
    noise = n.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value = noise_scale; noise.inputs["Detail"].default_value = 6
    l.new(tc.outputs["Object"], noise.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    c0 = [max(0, x - var) for x in base]; c1 = [min(1, x + var) for x in base]
    ramp.color_ramp.elements[0].color = (*c0, 1); ramp.color_ramp.elements[1].color = (*c1, 1)
    l.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    l.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    fine = n.new("ShaderNodeTexNoise"); fine.inputs["Scale"].default_value = noise_scale * 8
    l.new(tc.outputs["Object"], fine.inputs["Vector"])
    b = n.new("ShaderNodeBump"); b.inputs["Strength"].default_value = bump
    l.new(fine.outputs["Fac"], b.inputs["Height"]); l.new(b.outputs["Normal"], bsdf.inputs["Normal"])
    return m

def ground(m, size=3.0, displace=0.0, dscale=0.6, subdiv=80):
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=subdiv, y_subdivisions=subdiv, size=size)
    g = bpy.context.object
    g.data.materials.append(m)
    if displace > 0:
        tex = bpy.data.textures.new("d", 'CLOUDS'); tex.noise_scale = dscale; tex.noise_depth = 1
        mod = g.modifiers.new("disp", 'DISPLACE'); mod.texture = tex; mod.strength = displace; mod.mid_level = 0.3
    bpy.ops.object.shade_smooth()
    return g

_tuft_n = [0]
def grass_hair(g, count=4000, length=0.05, col=(0.3, 0.52, 0.18)):
    """Small grass tufts scattered over the ground (instanced, so cheap)."""
    _tuft_n[0] += 1
    m = mat("tuft%d" % _tuft_n[0], col, rough=0.9, noise_scale=2, var=0.12, bump=0)
    parts = []
    for i in range(4):
        a = i / 4 * math.tau
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.012, depth=length, location=(math.cos(a) * 0.01, math.sin(a) * 0.01, length / 2),
            rotation=(math.sin(a) * 0.4, -math.cos(a) * 0.4, 0))
        o = bpy.context.object; o.data.materials.append(m); parts.append(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    tuft = bpy.context.object
    tuft.location = (0, 0, -50)
    ps = g.modifiers.new("tufts", 'PARTICLE_SYSTEM').particle_system.settings
    ps.type = 'HAIR'; ps.count = count // 8; ps.hair_length = 1.0
    ps.render_type = 'OBJECT'; ps.instance_object = tuft
    ps.particle_size = 1.0; ps.size_random = 0.6
    ps.use_rotations = True; ps.rotation_mode = 'GLOB_Z'; ps.phase_factor_random = 2.0
    ps.use_advanced_hair = True

def scatter(n, rmax, mind, seed):
    rnd = random.Random(seed); pts = []
    tries = 0
    while len(pts) < n and tries < 5000:
        tries += 1
        a = rnd.random() * math.tau; r = math.sqrt(rnd.random()) * rmax
        p = Vector((math.cos(a) * r, math.sin(a) * r * 0.95))
        if all((p - q).length > mind for q in pts):
            pts.append(p)
    return pts

def conifer(p, s, m_leaf, m_trunk):
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.02 * s, depth=0.12 * s, location=(p.x, p.y, 0.06 * s))
    bpy.context.object.data.materials.append(m_trunk)
    for i, (rr, h, z) in enumerate([(0.13, 0.22, 0.17), (0.1, 0.18, 0.28), (0.065, 0.14, 0.37)]):
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=rr * s, depth=h * s, location=(p.x, p.y, z * s))
        o = bpy.context.object; o.data.materials.append(m_leaf); bpy.ops.object.shade_smooth()

def leafy(p, s, m_leaf, m_trunk, seed):
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.022 * s, depth=0.16 * s, location=(p.x, p.y, 0.08 * s))
    bpy.context.object.data.materials.append(m_trunk)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=0.12 * s, location=(p.x, p.y, 0.24 * s))
    o = bpy.context.object
    tex = bpy.data.textures.new("lf%d" % seed, 'CLOUDS'); tex.noise_scale = 0.08
    mod = o.modifiers.new("d", 'DISPLACE'); mod.texture = tex; mod.strength = 0.05 * s
    o.data.materials.append(m_leaf); bpy.ops.object.shade_smooth()

def render(name):
    bpy.context.scene.render.filepath = OUT + name + ".png"
    bpy.ops.render.render(write_still=True)

# ---------------------------------------------------------------- tiles
def grassland():
    sc = reset(); top_camera(sc)
    g = ground(mat("grass", (0.36, 0.56, 0.22), noise_scale=2.2, var=0.11, bump=0.35))
    grass_hair(g, count=6000, length=0.045, col=(0.34, 0.58, 0.2))
    m_flower = mat("fl", (0.95, 0.85, 0.3), rough=0.6, var=0.0, bump=0)
    for p in scatter(14, 0.75, 0.08, 3):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.012, location=(p.x, p.y, 0.03))
        bpy.context.object.data.materials.append(m_flower)
    render("grassland")

def forest():
    sc = reset(); top_camera(sc)
    g = ground(mat("fground", (0.24, 0.4, 0.16), noise_scale=4, var=0.06))
    grass_hair(g, count=2500, length=0.03, col=(0.22, 0.4, 0.15))
    trunk = mat("trunk", (0.32, 0.2, 0.11), var=0.04)
    pine = mat("pine", (0.08, 0.26, 0.13), noise_scale=12, var=0.05)
    oak = mat("oak", (0.22, 0.42, 0.14), noise_scale=12, var=0.1)
    rnd = random.Random(5)
    for i, p in enumerate(scatter(20, 0.74, 0.17, 11)):
        s = rnd.uniform(1.0, 1.45)
        if rnd.random() < 0.55:
            conifer(p, s, pine, trunk)
        else:
            leafy(p, s, oak, trunk, i)
    render("forest")

def hills():
    sc = reset(); top_camera(sc)
    m = mat("hill", (0.46, 0.5, 0.27), noise_scale=2.0, var=0.12, bump=0.25)
    g = ground(m, displace=0.15, dscale=0.9, subdiv=100)
    grass_hair(g, count=2000, length=0.03, col=(0.42, 0.5, 0.24))
    mound_m = mat("mound", (0.5, 0.5, 0.3), noise_scale=3.0, var=0.12, bump=0.3)
    for (x, y, r, h) in [(-0.3, 0.2, 0.42, 0.26), (0.32, 0.12, 0.36, 0.22), (0.0, -0.38, 0.4, 0.24)]:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=r, location=(x, y, 0))
        o = bpy.context.object; o.scale.z = h / r
        tex = bpy.data.textures.new("mt", 'CLOUDS'); tex.noise_scale = 0.25
        mod = o.modifiers.new("d", 'DISPLACE'); mod.texture = tex; mod.strength = 0.04
        o.data.materials.append(mound_m); bpy.ops.object.shade_smooth()
    rock = mat("rock", (0.42, 0.4, 0.37), noise_scale=10, var=0.1, bump=0.5)
    rnd = random.Random(2)
    for p in scatter(7, 0.7, 0.15, 21):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=rnd.uniform(0.03, 0.06), location=(p.x, p.y, 0.3))
        o = bpy.context.object; o.scale.z = 0.6; o.data.materials.append(rock)
    render("hills")

def water():
    sc = reset(); top_camera(sc)
    m = mat("water", (0.07, 0.2, 0.38), rough=0.18, noise_scale=3, var=0.04, bump=0.25, spec=0.7)
    ground(m)
    render("water")

def tent():
    sc = reset(); top_camera(sc, tilt=math.radians(35))
    hide = mat("hide", (0.55, 0.38, 0.22), noise_scale=14, var=0.1, bump=0.5)
    wood = mat("wood", (0.3, 0.2, 0.1), var=0.04)
    bpy.ops.mesh.primitive_cone_add(vertices=9, radius1=0.42, depth=0.62, location=(0, 0.1, 0.31))
    o = bpy.context.object; o.data.materials.append(hide)
    for i in range(5):
        a = i / 5 * math.tau
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.012, depth=0.32, location=(math.cos(a) * 0.04, 0.1 + math.sin(a) * 0.04, 0.68),
            rotation=(math.sin(a) * 0.35, -math.cos(a) * 0.35, 0))
        bpy.context.object.data.materials.append(wood)
    # door flap: a darker triangle
    door = mat("door", (0.12, 0.08, 0.05), var=0.0, bump=0)
    bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.12, depth=0.3, location=(0, -0.26, 0.13), rotation=(math.radians(-55), 0, 0))
    bpy.context.object.data.materials.append(door)
    # fire with stones
    stone = mat("stone", (0.36, 0.34, 0.32), var=0.08)
    for i in range(8):
        a = i / 8 * math.tau
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.035, location=(0.45 + math.cos(a) * 0.1, -0.45 + math.sin(a) * 0.1, 0.02))
        bpy.context.object.data.materials.append(stone)
    fm = bpy.data.materials.new("fire"); fm.use_nodes = True
    em = fm.node_tree.nodes.new("ShaderNodeEmission"); em.inputs[0].default_value = (1.0, 0.5, 0.12, 1); em.inputs[1].default_value = 12
    fm.node_tree.links.new(em.outputs[0], fm.node_tree.nodes["Material Output"].inputs[0])
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.06, depth=0.14, location=(0.45, -0.45, 0.07))
    bpy.context.object.data.materials.append(fm)
    bpy.ops.object.light_add(type='POINT', location=(0.45, -0.45, 0.15)); bpy.context.object.data.energy = 2.5; bpy.context.object.data.color = (1, 0.55, 0.2)
    render("tent")

import os; os.makedirs(OUT, exist_ok=True)
which = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["grassland", "forest", "hills", "water", "tent"]
for w in which:
    globals()[w]()
