import bpy, math, sys, os
from mathutils import Vector
# Usage: python3 -I portrait.py <unit_id> <fbx_dir> <out_dir>  -> <out_dir>/<unit_id>_portrait.png
_args = sys.argv[1:4]
sys.argv = ["x"] + _args
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "render_unit.py")).read().split("meta_path =")[0])
sc = reset(); root, act = load("%s_idle.fbx" % UNIT)
sc.frame_set(1); bpy.context.view_layer.update()
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
head = arm.matrix_world @ arm.pose.bones["mixamorig:Head"].head
neck = arm.matrix_world @ arm.pose.bones["mixamorig:Neck"].head
target = head * 0.6 + neck * 0.4 + Vector((0, 0, 0.0))
sc.render.resolution_x = sc.render.resolution_y = 192
c = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(c); sc.camera = c
c.data.lens = 85
d = Vector((0.55, -1.0, 0.12)).normalized()  # three-quarter front, slightly from above
c.location = target + d * 1.75
c.rotation_euler = (target - c.location).to_track_quat('-Z', 'Y').to_euler()
sun = next(o for o in bpy.data.objects if o.type == 'LIGHT'); sun.rotation_euler = (math.radians(55), 0, math.radians(-35))
bpy.ops.object.light_add(type='AREA', location=target + Vector((-0.8, 0.6, 0.4)))
rim = bpy.context.object; rim.data.energy = 60; rim.data.size = 1.0; rim.data.color = (1.0, 0.8, 0.55)
rim.rotation_euler = (target - rim.location).to_track_quat('-Z', 'Y').to_euler()
sc.cycles.samples = 64
sc.render.filepath = os.path.join(OUT, "%s_portrait.png" % UNIT)
bpy.ops.render.render(write_still=True)
