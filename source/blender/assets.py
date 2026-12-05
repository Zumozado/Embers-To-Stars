# Seamless ground textures and decor sprites for From Embers to Stars.
import bpy, math, random, sys, json, os
exec(open("/home/claude/blender/tiles.py").read().split("# ---------------------------------------------------------------- tiles")[0])

OUT = "/home/claude/blender/assets/"
ONLY = [a for a in sys.argv[sys.argv.index("--") + 1:] if a not in ("textures", "sprites")] if "--" in sys.argv else []
os.makedirs(OUT + "terrain", exist_ok=True); os.makedirs(OUT + "sprites", exist_ok=True)
TEX_WORLD = 6.0       # world units covered by one texture (1 unit = 40 game px)
manifest = {}

def cam(sc, scale, res, tilt=0.0):
    sc.render.resolution_x = res; sc.render.resolution_y = res
    bpy.ops.object.camera_add(location=(0, -10 * math.sin(tilt), 10 * math.cos(tilt)), rotation=(tilt, 0, 0))
    c = bpy.context.object; c.data.type = 'ORTHO'; c.data.ortho_scale = scale; sc.camera = c

def zmat(name, low, high, snow_from, snow_to):
    """Rock that turns to snow higher up."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; n = nt.nodes; l = nt.links
    bsdf = n["Principled BSDF"]; bsdf.inputs["Roughness"].default_value = 0.85
    tc = n.new("ShaderNodeTexCoord"); sep = n.new("ShaderNodeSeparateXYZ"); l.new(tc.outputs["Object"], sep.inputs[0])
    noise = n.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value = 9; l.new(tc.outputs["Object"], noise.inputs["Vector"])
    add = n.new("ShaderNodeMath"); add.operation = 'MULTIPLY_ADD'; add.inputs[1].default_value = 0.12
    l.new(noise.outputs["Fac"], add.inputs[0]); l.new(sep.outputs["Z"], add.inputs[2])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = snow_from; ramp.color_ramp.elements[0].color = (*low, 1)
    ramp.color_ramp.elements[1].position = snow_to; ramp.color_ramp.elements[1].color = (*high, 1)
    mid = ramp.color_ramp.elements.new(snow_from * 0.5); mid.color = (low[0] * 0.75, low[1] * 0.75, low[2] * 0.75, 1)
    l.new(add.outputs[0], ramp.inputs["Fac"]); l.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    b = n.new("ShaderNodeBump"); b.inputs["Strength"].default_value = 0.5
    fine = n.new("ShaderNodeTexNoise"); fine.inputs["Scale"].default_value = 40; l.new(tc.outputs["Object"], fine.inputs["Vector"])
    l.new(fine.outputs["Fac"], b.inputs["Height"]); l.new(b.outputs["Normal"], bsdf.inputs["Normal"])
    return m

# ---------------------------------------------------------------- ground textures
def periodic_coords(nt, scale):
    """Returns (vector, w) sockets for 4D noise that tiles every TEX_WORLD units."""
    n = nt.nodes; l = nt.links
    tc = n.new("ShaderNodeTexCoord"); sep = n.new("ShaderNodeSeparateXYZ"); l.new(tc.outputs["Object"], sep.inputs[0])
    k = scale * TEX_WORLD / math.tau
    outs = []
    for axis in ("X", "Y"):
        mul = n.new("ShaderNodeMath"); mul.operation = 'MULTIPLY'; mul.inputs[1].default_value = math.tau / TEX_WORLD
        l.new(sep.outputs[axis], mul.inputs[0])
        for op in ("COSINE", "SINE"):
            f = n.new("ShaderNodeMath"); f.operation = op; l.new(mul.outputs[0], f.inputs[0])
            g = n.new("ShaderNodeMath"); g.operation = 'MULTIPLY'; g.inputs[1].default_value = k; l.new(f.outputs[0], g.inputs[0])
            outs.append(g.outputs[0])
    comb = n.new("ShaderNodeCombineXYZ")
    l.new(outs[0], comb.inputs[0]); l.new(outs[1], comb.inputs[1]); l.new(outs[2], comb.inputs[2])
    return comb.outputs[0], outs[3]


def make_periodic(m, scale):
    """Switch a material's colour noise to periodic 4D noise."""
    nt = m.node_tree
    for node in list(nt.nodes):
        if node.type == 'TEX_NOISE' and node.inputs["Scale"].default_value < 20:
            node.noise_dimensions = '4D'
            vec, w = periodic_coords(nt, node.inputs["Scale"].default_value)
            node.inputs["Scale"].default_value = 1.0
            nt.links.new(vec, node.inputs["Vector"]); nt.links.new(w, node.inputs["W"])


def add_snow(m, amount):
    """Mix soft, irregular snow patches into a ground material."""
    nt = m.node_tree; n = nt.nodes; l = nt.links
    bsdf = n["Principled BSDF"]
    src = bsdf.inputs["Base Color"].links[0].from_socket
    tc = n.new("ShaderNodeTexCoord")
    nz = n.new("ShaderNodeTexNoise"); nz.noise_dimensions = '4D'; nz.inputs["Scale"].default_value = 1.0; nz.inputs["Detail"].default_value = 8; nz.inputs["Roughness"].default_value = 0.65
    vec, w = periodic_coords(nt, 1.7)
    l.new(vec, nz.inputs["Vector"]); l.new(w, nz.inputs["W"])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 1.0 - amount; ramp.color_ramp.elements[1].position = 1.0 - amount + 0.12
    l.new(nz.outputs["Fac"], ramp.inputs["Fac"])
    mix = n.new("ShaderNodeMix"); mix.data_type = 'RGBA'
    mix.inputs[7].default_value = (0.84, 0.87, 0.88, 1)
    l.new(ramp.outputs["Color"], mix.inputs[0]); l.new(src, mix.inputs[6])
    l.new(mix.outputs[2], bsdf.inputs["Base Color"])


def texture(name, base, var, tuft_col, tufts, tuft_len=0.04, displace=0.0, dscale=1.0, extra=None, noise_scale=1.0, bump=0.3, snow=0.0):
    sc = reset(); sc.cycles.samples = 32
    cam(sc, TEX_WORLD, 1024)
    gm = mat(name, base, noise_scale=noise_scale, var=var, bump=bump)
    make_periodic(gm, noise_scale)
    if snow > 0:
        add_snow(gm, snow)
    g = ground(gm, size=TEX_WORLD + 0.6, displace=displace, dscale=dscale, subdiv=200)
    if tufts:
        grass_hair(g, count=tufts * 8, length=tuft_len, col=tuft_col)
    if extra:
        extra()
    sc.render.film_transparent = False
    sc.render.filepath = OUT + "terrain/%s_raw.png" % name
    bpy.ops.render.render(write_still=True)

def pebbles(n, col, seed, rmin=0.012, rmax=0.03):
    m = mat("peb%d" % seed, col, noise_scale=10, var=0.08)
    rnd = random.Random(seed)
    for i in range(n):
        x = rnd.uniform(-3.2, 3.2); y = rnd.uniform(-3.2, 3.2)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rnd.uniform(rmin, rmax), location=(x, y, 0.0))
        o = bpy.context.object; o.scale.z = 0.6; o.data.materials.append(m)

def flowers(n, seed):
    rnd = random.Random(seed)
    cols = [(0.95, 0.85, 0.3), (0.95, 0.95, 0.9), (0.7, 0.5, 0.9)]
    ms = [mat("fl%d_%d" % (seed, i), c, rough=0.6, var=0.0, bump=0) for i, c in enumerate(cols)]
    for i in range(n):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.01, location=(rnd.uniform(-3.2, 3.2), rnd.uniform(-3.2, 3.2), 0.03))
        bpy.context.object.data.materials.append(ms[i % 3])

def snow_patches():
    m = mat("snow", (0.93, 0.95, 0.97), rough=0.6, noise_scale=3, var=0.03, bump=0.1)
    rnd = random.Random(4)
    for i in range(55):
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=rnd.uniform(0.06, 0.2), depth=0.01, location=(rnd.uniform(-3.2, 3.2), rnd.uniform(-3.2, 3.2), 0.01))
        o = bpy.context.object; o.scale.y = rnd.uniform(0.5, 1.0); o.rotation_euler.z = rnd.random() * 3
        tex = bpy.data.textures.new("sp", 'CLOUDS'); tex.noise_scale = 0.05
        o.data.materials.append(m)

def sand_ripples():
    pass

_real_texture = texture
def texture(name, *a, **k):
    if ONLY and name not in ONLY:
        return
    _real_texture(name, *a, **k)

def all_textures():
    texture("grassland", (0.36, 0.56, 0.22), 0.11, (0.34, 0.56, 0.2), 3000, extra=lambda: flowers(120, 1), noise_scale=0.5)
    texture("plains", (0.68, 0.64, 0.36), 0.1, (0.78, 0.7, 0.4), 3500, tuft_len=0.05, noise_scale=0.5)
    texture("forest", (0.2, 0.3, 0.13), 0.07, (0.2, 0.38, 0.14), 1500, extra=lambda: pebbles(40, (0.35, 0.25, 0.15), 3), noise_scale=0.6)
    texture("hills", (0.48, 0.5, 0.28), 0.12, (0.44, 0.5, 0.25), 1800, displace=0.25, dscale=1.2, extra=lambda: pebbles(90, (0.45, 0.42, 0.38), 5), noise_scale=0.5)
    texture("desert", (0.84, 0.74, 0.5), 0.07, (0.6, 0.55, 0.3), 120, displace=0.12, dscale=0.8, extra=lambda: pebbles(60, (0.6, 0.5, 0.38), 6), noise_scale=0.4, bump=0.5)
    texture("tundra", (0.55, 0.6, 0.5), 0.1, (0.5, 0.56, 0.42), 1200, extra=lambda: pebbles(50, (0.45, 0.45, 0.45), 7), noise_scale=0.5, snow=0.45)
    texture("mountain", (0.42, 0.4, 0.38), 0.1, (0.4, 0.42, 0.32), 300, displace=0.2, dscale=0.6, extra=lambda: pebbles(150, (0.5, 0.48, 0.45), 8, 0.02, 0.05), noise_scale=0.8, bump=0.6)

# ---------------------------------------------------------------- decor sprites
def sprite(name, scale, res, build, tilt=0.0):
    sc = reset(); cam(sc, scale, res, tilt)
    bpy.ops.mesh.primitive_plane_add(size=scale * 3)
    bpy.context.object.is_shadow_catcher = True
    build()
    sc.render.filepath = OUT + "sprites/%s.png" % name
    bpy.ops.render.render(write_still=True)
    manifest[name] = {"size": scale * 40.0}

_real_sprite = sprite
def sprite(name, *a, **k):
    if ONLY and not any(name.startswith(o) for o in ONLY):
        manifest[name] = {"size": a[0] * 40.0}
        return
    _real_sprite(name, *a, **k)

def all_sprites():
    trunk = lambda: mat("trunk", (0.32, 0.2, 0.11), var=0.04)
    for i in range(3):
        rnd = random.Random(100 + i)
        def b(i=i, rnd=rnd):
            pine = mat("pine", (0.07 + rnd.uniform(0, 0.03), 0.24 + rnd.uniform(0, 0.06), 0.12), noise_scale=12, var=0.05)
            conifer(Vector((0, 0)), 1.25 + 0.15 * i, pine, trunk())
        sprite("conifer%d" % i, 0.8, 128, b)
    for i in range(3):
        rnd = random.Random(200 + i)
        def b(i=i, rnd=rnd):
            oak = mat("oak", (0.2 + rnd.uniform(0, 0.06), 0.4 + rnd.uniform(0, 0.08), 0.13), noise_scale=12, var=0.1)
            leafy(Vector((0, 0)), 1.2 + 0.15 * i, oak, trunk(), 300 + i)
        sprite("leafy%d" % i, 0.8, 128, b)
    for i in range(3):
        rnd = random.Random(400 + i)
        def b(i=i, rnd=rnd):
            m = zmat("hillside", (0.42, 0.33, 0.2), (0.33, 0.4, 0.18), 0.05, 0.22)
            r = 0.3 + 0.03 * i; h = 0.13 + 0.02 * i
            bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=r)
            o = bpy.context.object
            o.scale = (1.45, 0.75, h / r); o.rotation_euler.z = [0.4, -0.5, 0.15][i]
            tex = bpy.data.textures.new("mt", 'CLOUDS'); tex.noise_scale = 0.16; tex.noise_depth = 2
            mod = o.modifiers.new("d", 'DISPLACE'); mod.texture = tex; mod.strength = 0.06
            o.data.materials.append(m); bpy.ops.object.shade_smooth()
            rock = mat("hrock", (0.36, 0.34, 0.31), noise_scale=8, var=0.1, bump=0.6)
            rot = o.rotation_euler.z
            for j in range(2):
                a = rnd.random() * math.tau; d = rnd.uniform(0.3, 0.75)
                ex = math.cos(a) * d * r * 1.45; ey = math.sin(a) * d * r * 0.75
                z = h * math.sqrt(max(0.0, 1 - d * d)) * 0.95
                x = ex * math.cos(rot) - ey * math.sin(rot); y = ex * math.sin(rot) + ey * math.cos(rot)
                bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=rnd.uniform(0.018, 0.028), location=(x, y, z))
                bpy.context.object.scale.z = 0.7; bpy.context.object.data.materials.append(rock)
        sprite("mound%d" % i, 1.1, 192, b)
    for i in range(2):
        def b(i=i):
            m = zmat("rock", (0.36, 0.33, 0.3), (0.96, 0.97, 1.0), 0.16 + 0.04 * i, 0.24 + 0.04 * i)
            bpy.ops.mesh.primitive_cone_add(vertices=64, radius1=0.55, depth=1.15 + 0.1 * i, location=(0, 0, 0.0))
            bpy.context.object.location.z = (1.15 + 0.1 * i) / 2
            o = bpy.context.object
            bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.subdivide(number_cuts=24); bpy.ops.object.mode_set(mode='OBJECT')
            tex = bpy.data.textures.new("mtn", 'CLOUDS'); tex.noise_scale = 0.18 - 0.03 * i; tex.noise_depth = 3
            mod = o.modifiers.new("d", 'DISPLACE'); mod.texture = tex; mod.strength = 0.16
            o.data.materials.append(m); bpy.ops.object.shade_smooth()
        sprite("mountain%d" % i, 1.7, 256, b, tilt=math.radians(40))
    for i in range(2):
        def b(i=i):
            m = mat("rock", (0.45, 0.43, 0.4), noise_scale=8, var=0.1, bump=0.6)
            for j in range(3 + i):
                bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.06 - j * 0.01, location=(j * 0.06 - 0.06, (j % 2) * 0.05, 0.02))
                o = bpy.context.object; o.scale.z = 0.6; o.data.materials.append(m)
        sprite("rocks%d" % i, 0.4, 64, b)

which = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["textures", "sprites"]
if "textures" in which: all_textures()
if "sprites" in which:
    all_sprites()
    json.dump(manifest, open(OUT + "sprites/manifest.json", "w"), indent=1)
