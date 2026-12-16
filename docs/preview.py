# -*- coding: utf-8 -*-
"""模型预览渲染：把 models/ 下的 .glb 摆成阵列，用接近游戏的相机角度渲染检查

用法：blender -b --python docs/preview.py -- <模式> [输出png]
  模式 gems   -> 6 颗宝石 + 3 款地砖
  模式 combos -> models/combos/*.glb 全家福
"""
import bpy, sys, os, math, glob

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
MODE = argv[0] if argv else "gems"
OUTPNG = argv[1] if len(argv) > 1 else os.path.join(ROOT, "docs", "preview_%s.png" % MODE)

# ---------- 清场 ----------
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)

# ---------- 渲染设置（Cycles CPU，稳定不依赖 GPU 上下文）----------
scn = bpy.context.scene
scn.render.engine = 'CYCLES'
scn.cycles.device = 'CPU'
scn.cycles.samples = 48
scn.cycles.use_denoising = False
scn.render.resolution_x = 1600
scn.render.resolution_y = 900
scn.render.film_transparent = False

world = bpy.data.worlds.new("W")
scn.world = world
world.use_nodes = True
bg = None
for n in world.node_tree.nodes:
    if n.type == 'BACKGROUND':
        bg = n
if bg is None:
    bg = world.node_tree.nodes.new('ShaderNodeBackground')
bg.inputs[0].default_value = (0.03, 0.04, 0.07, 1.0)
bg.inputs[1].default_value = 1.0

# ---------- 灯光：模拟游戏里的单一平行光 + 环境光 ----------
sun_d = bpy.data.lights.new("Sun", 'SUN')
sun_d.energy = 3.2
sun_d.angle = math.radians(3)
sun = bpy.data.objects.new("Sun", sun_d)
sun.rotation_euler = (math.radians(54), 0, math.radians(32))
scn.collection.objects.link(sun)

fill_d = bpy.data.lights.new("Fill", 'SUN')
fill_d.energy = 0.6
fill = bpy.data.objects.new("Fill", fill_d)
fill.rotation_euler = (math.radians(60), 0, math.radians(-140))
scn.collection.objects.link(fill)


def load_glb(path, loc):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    roots = [o for o in new if o.parent is None]
    for r in roots:
        r.location = (loc[0], loc[1], loc[2])
    return roots


def ground(size, z=0.0):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z))
    g = bpy.context.active_object
    m = bpy.data.materials.new("GroundMat")
    m.use_nodes = True
    b = [n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'][0]
    b.inputs["Base Color"].default_value = (0.34, 0.36, 0.42, 1)
    b.inputs["Roughness"].default_value = 0.85
    g.data.materials.append(m)
    return g


# ---------- 摆放 ----------
if MODE == "gems":
    names = ["ruby", "sapphire", "topaz", "emerald", "moonstone", "amethyst"]
    cols, pitch = 3, 1.15
    for i, n in enumerate(names):
        r, c = divmod(i, cols)
        load_glb(os.path.join(ROOT, "models", n + ".glb"), (c * pitch, -r * pitch, 0))
    for i, n in enumerate(["tile_a", "tile_b", "tile_c"]):
        load_glb(os.path.join(ROOT, "models", n + ".glb"), (i * pitch, 1.15, 0.12))
    ground(14)
    focus = (pitch, 0.0, 0.2)
    dist = 6.2
elif MODE == "enemies":
    names = ["grunt", "runner", "armored", "flyer", "stealth", "brute", "swarm",
             "shielder", "imp", "ghost", "titan", "boss", "boss2", "boss3"]
    cols, pitch = 5, 1.7
    for i, n in enumerate(names):
        r, c = divmod(i, cols)
        load_glb(os.path.join(ROOT, "models", "enemies", n + ".glb"), (c * pitch, -r * pitch, 0))
    ground(30)
    focus = (2 * pitch, -1.0 * pitch, 0.3)
    dist = 15.0
else:
    files = sorted(glob.glob(os.path.join(ROOT, "models", "combos", "*.glb")))
    cols, pitch = 9, 1.2
    for i, f in enumerate(files):
        r, c = divmod(i, cols)
        load_glb(f, (c * pitch, -r * pitch, 0))
    ground(24)
    focus = (4 * pitch, -1.5 * pitch, 0.2)
    dist = 11.0

# ---------- 相机：俯角 52°，与游戏一致 ----------
cam_d = bpy.data.cameras.new("Cam")
cam_d.lens = 50
cam_d.sensor_width = 36
cam = bpy.data.objects.new("Cam", cam_d)
scn.collection.objects.link(cam)
scn.camera = cam
pitch = math.radians(52)
cam.location = (focus[0], focus[1] - dist * math.cos(pitch), focus[2] + dist * math.sin(pitch))
# 朝向 focus
from mathutils import Vector
d = Vector(focus) - cam.location
cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()

scn.render.filepath = OUTPNG
bpy.ops.render.render(write_still=True)
print("PREVIEW", OUTPNG)
