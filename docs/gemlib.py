# -*- coding: utf-8 -*-
"""gemtd-25d 模型构建共享库（Blender 5.x headless）

设计要点
--------
1. 刻面宝石用「三色调材质」按刻面族分配（暗/中/亮），把经典 Gem TD 那种
   "台面亮、冠部交错、腰棱暗、亭部深" 的对比直接烘进模型，不依赖引擎光照。
2. 全部走 bmesh，不依赖 bpy.ops 的上下文，headless 稳定。
3. 导出前统一：底面贴 z=0、XY 居中、变换已应用。
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix, Euler

# ============================================================
# 场景
# ============================================================
def fresh_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.lights, bpy.data.cameras, bpy.data.images):
        for x in list(coll):
            if x.users == 0:
                coll.remove(x)


# ============================================================
# 颜色与材质
# ============================================================
def lighten(c, t=0.4):
    return tuple(min(1.0, x + (1.0 - x) * t) for x in c)


def darken(c, t=0.4):
    return tuple(max(0.0, x * (1.0 - t)) for x in c)


def saturate(c, k=1.2):
    m = (c[0] + c[1] + c[2]) / 3.0
    return tuple(min(1.0, max(0.0, m + (x - m) * k)) for x in c)


def _principled(mat):
    for n in mat.node_tree.nodes:
        if n.type == 'BSDF_PRINCIPLED':
            return n
    return mat.node_tree.nodes.new('BSDF_PRINCIPLED')


def _set(bsdf, names, val):
    for nm in names:
        if nm in bsdf.inputs:
            bsdf.inputs[nm].default_value = val
            return True
    return False


def pbr(name, col, metallic=0.15, rough=0.15, emis=None, estr=0.0):
    """Principled BSDF → glTF PBR（Godot 直接读）"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = _principled(m)
    _set(b, ("Base Color",), (col[0], col[1], col[2], 1.0))
    _set(b, ("Metallic",), metallic)
    _set(b, ("Roughness",), rough)
    if emis is not None and estr > 0.0:
        _set(b, ("Emission Color", "Emission"), (emis[0], emis[1], emis[2], 1.0))
        _set(b, ("Emission Strength",), estr)
    return m


def gem_palette(name, dark, mid, light, estr=0.35, metallic=0.15):
    """三色调宝石材质组：返回 [暗, 中, 亮]"""
    return [
        pbr(name + "_D", dark,  metallic, 0.12, dark,  estr * 0.45),
        pbr(name + "_M", mid,   metallic, 0.09, mid,   estr * 1.0),
        pbr(name + "_L", light, metallic, 0.06, light, estr * 1.5),
    ]


def auto_palette(name, col, estr=0.35, dark_t=0.45, light_t=0.45, sat=1.15):
    """由配方色自动推三色调"""
    c = saturate(col, sat)
    return gem_palette(name, darken(c, dark_t), c, lighten(c, light_t), estr)


def metal(name, col, estr=0.12, rough=0.28):
    return pbr(name, col, metallic=0.9, rough=rough, emis=col, estr=estr)


def stone(name, col, rough=0.85):
    return pbr(name, col, metallic=0.0, rough=rough)


def glow(name, col, estr=1.4):
    return pbr(name, col, metallic=0.0, rough=0.3, emis=col, estr=estr)


# ============================================================
# 网格构建器
# ============================================================
class MB:
    """bmesh 包装：累积顶点/面，并按面分配材质索引"""

    def __init__(self, name, mats):
        self.name = name
        self.mats = list(mats)
        self.bm = bmesh.new()

    # ---- 基础 ----
    def mi(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def vert(self, p):
        return self.bm.verts.new(p)

    def face(self, vs, m=0, smooth=False):
        try:
            f = self.bm.faces.new(vs)
        except ValueError:
            return None
        f.material_index = m
        f.smooth = smooth
        return f

    # ---- 环与放样 ----
    def loft(self, ra, rb, m=0, m_alt=None, smooth=False, flip=False):
        """两圈等量点连成四边面带；m_alt 存在时按 i 奇偶交替材质"""
        n = len(ra)
        va = [self.vert(p) for p in ra]
        vb = [self.vert(p) for p in rb]
        for i in range(n):
            j = (i + 1) % n
            mm = m if (m_alt is None or i % 2 == 0) else m_alt
            q = [va[i], va[j], vb[j], vb[i]]
            if flip:
                q.reverse()
            self.face(q, mm, smooth)
        return va, vb

    def fan(self, ring_pts, apex, m=0, m_alt=None, smooth=False, flip=False):
        n = len(ring_pts)
        vr = [self.vert(p) for p in ring_pts]
        va = self.vert(apex)
        for i in range(n):
            j = (i + 1) % n
            mm = m if (m_alt is None or i % 2 == 0) else m_alt
            t = [vr[i], vr[j], va]
            if flip:
                t.reverse()
            self.face(t, mm, smooth)
        return vr, va

    def cap(self, ring_pts, m=0, smooth=False, flip=False):
        vs = [self.vert(p) for p in ring_pts]
        if flip:
            vs = list(reversed(vs))
        return self.face(vs, m, smooth)

    def tri(self, a, b, c, m=0, smooth=False):
        return self.face([self.vert(a), self.vert(b), self.vert(c)], m, smooth)

    def quad(self, a, b, c, d, m=0, smooth=False):
        return self.face([self.vert(a), self.vert(b), self.vert(c), self.vert(d)], m, smooth)

    # ---- 基本体 ----
    def prim(self, kind, m=0, smooth=False, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), **kw):
        M = (Matrix.Translation(loc) @ Euler(rot, 'XYZ').to_matrix().to_4x4()
             @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0)))
        if kind == 'cone':
            ret = bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False,
                                        segments=kw.get('segs', 8),
                                        radius1=kw.get('r1', 0.1), radius2=kw.get('r2', 0.0),
                                        depth=kw.get('h', 0.2), matrix=M)
        elif kind == 'cube':
            ret = bmesh.ops.create_cube(self.bm, size=kw.get('size', 1.0), matrix=M)
        elif kind == 'sphere':
            ret = bmesh.ops.create_uvsphere(self.bm, u_segments=kw.get('u', 14),
                                            v_segments=kw.get('v', 8),
                                            radius=kw.get('r', 0.1), matrix=M)
        elif kind == 'ico':
            ret = bmesh.ops.create_icosphere(self.bm, subdivisions=kw.get('sub', 1),
                                             radius=kw.get('r', 0.1), matrix=M)
        else:
            raise ValueError(kind)
        faces = set()
        for v in ret['verts']:
            for f in v.link_faces:
                faces.add(f)
        for f in faces:
            f.material_index = m
            f.smooth = smooth
        return ret['verts']

    # ---- 成品 ----
    def build(self):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts[:], dist=1e-5)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces[:])
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.collection.objects.link(ob)
        return ob


# ============================================================
# 几何辅助
# ============================================================
def ring(r, z, n, phase=0.0, sx=1.0, sy=1.0, cx=0.0, cy=0.0):
    """一圈 n 个点（逆时针）"""
    return [(cx + r * sx * math.cos(2 * math.pi * i / n + phase),
             cy + r * sy * math.sin(2 * math.pi * i / n + phase), z) for i in range(n)]


def oct_outline(w, h, c, z, cx=0.0, cy=0.0):
    """八边形（矩形切角，祖母绿切工轮廓），逆时针"""
    x, y = w / 2.0, h / 2.0
    pts = [(x - c, -y), (x, -y + c), (x, y - c), (x - c, y),
           (-x + c, y), (-x, y - c), (-x, -y + c), (-x + c, -y)]
    return [(px + cx, py + cy, z) for (px, py) in pts]


def square_ring(half, n, z):
    """正方形边界 4n 个点（逆时针，与 grid_top 的边界顺序一致）"""
    pts = []
    for i in range(n):
        pts.append((half, -half + 2 * half * i / n, z))
    for i in range(n):
        pts.append((half - 2 * half * i / n, half, z))
    for i in range(n):
        pts.append((-half, half - 2 * half * i / n, z))
    for i in range(n):
        pts.append((-half + 2 * half * i / n, -half, z))
    return pts


def xform(pts, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    M = (Matrix.Translation(loc) @ Euler(rot, 'XYZ').to_matrix().to_4x4()
         @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0)))
    return [tuple(M @ Vector(p)) for p in pts]


# ============================================================
# 宝石切工
# ============================================================
def brilliant(mb, mi, R=0.34, crown=0.20, girdle=0.035, pav=0.18, n=8,
              table=0.55, midr=0.80, midh=0.55, sx=1.0, sy=1.0, z0=0.0):
    """圆形明亮式切工（真实刻面拓扑）

    冠部：台面(n边) + 星刻面 + 风筝刻面 + 上腰刻面
    腰棱：n*2 棱带
    亭部：下腰刻面 + 亭部主刻面 + 底尖
    mi = (暗, 中, 亮) 材质索引
    """
    D, M, L = mi
    n2 = 2 * n
    zt = z0 + girdle + crown
    zm = z0 + girdle + crown * midh
    vT = [mb.vert(p) for p in ring(R * table, zt, n, 0.0, sx, sy)]
    vM = [mb.vert(p) for p in ring(R * midr, zm, n, math.pi / n, sx, sy)]
    vG = [mb.vert(p) for p in ring(R, z0 + girdle, n2, 0.0, sx, sy)]
    vB = [mb.vert(p) for p in ring(R, z0, n2, 0.0, sx, sy)]
    vP = [mb.vert(p) for p in ring(R * 0.48, z0 - pav * 0.45, n, 0.0, sx, sy)]
    apex = mb.vert((0.0, 0.0, z0 - pav))

    mb.face(vT, M)                                   # 台面（最大面积，用中间色保饱和）
    for i in range(n):
        j = (i + 1) % n
        mb.face([vT[i], vT[j], vM[i]], L)            # 星刻面（高光点缀）
        mb.face([vT[j], vM[j], vM[i]], M)            # 风筝刻面
    for i in range(n):
        j = (i + 1) % n
        a, b, c = 2 * i + 1, (2 * i + 2) % n2, (2 * i + 3) % n2
        mb.face([vM[i], vG[a], vG[b]], D)            # 上腰刻面（压暗勾边）
        mb.face([vM[i], vG[b], vM[j]], L if i % 2 == 0 else M)  # 冠部主刻面
    for k in range(n2):
        k2 = (k + 1) % n2
        mb.face([vG[k], vG[k2], vB[k2], vB[k]], D)   # 腰棱带
    for i in range(n):
        j = (i + 1) % n
        a, b, c = 2 * i, (2 * i + 1) % n2, (2 * i + 2) % n2
        mb.face([vB[a], vB[b], vP[i]], D)            # 下腰刻面
        mb.face([vB[b], vP[j], vP[i]], D)            # 亭部主刻面
    for i in range(n):
        j = (i + 1) % n
        mb.face([vP[i], vP[j], apex], D)             # 底尖
    return zt


def step_cut(mb, mi, w=0.52, h=0.38, c=0.10, z0=0.0, girdle=0.035,
             tiers=((1.0, 0.0), (0.86, 0.07), (0.70, 0.13), (0.52, 0.18)),
             pav=0.16, cx=0.0, cy=0.0):
    """祖母绿阶梯切工：同心八边形台阶"""
    D, M, L = mi
    rings = []
    for (s, dz) in tiers:
        rings.append([mb.vert(p) for p in oct_outline(w * s, h * s, c * s, z0 + girdle + dz, cx, cy)])
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(8):
            j = (i + 1) % 8
            mb.face([a[i], a[j], b[j], b[i]], M if k % 2 == 0 else D)
    mb.face(rings[-1], M)                            # 台面
    g = [mb.vert(p) for p in oct_outline(w, h, c, z0, cx, cy)]           # 腰棱下
    gt = [mb.vert(p) for p in oct_outline(w, h, c, z0 + girdle, cx, cy)]  # 腰棱上
    for i in range(8):
        j = (i + 1) % 8
        mb.face([gt[i], gt[j], g[j], g[i]], D)
    low = [mb.vert(p) for p in oct_outline(w * 0.62, h * 0.62, c * 0.62, z0 - pav * 0.55, cx, cy)]
    bot = [mb.vert(p) for p in oct_outline(w * 0.24, h * 0.24, c * 0.24, z0 - pav, cx, cy)]
    for i in range(8):
        j = (i + 1) % 8
        mb.face([g[i], g[j], low[j], low[i]], M if i % 2 == 0 else D)
        mb.face([low[i], low[j], bot[j], bot[i]], D)
    mb.face(list(reversed(bot)), D)
    return z0 + girdle + tiers[-1][1]


def cabochon(mb, mi, R=0.32, H=0.26, n=16, base_h=0.06, sx=1.0, sy=1.0, z0=0.0, steps=5):
    """弧面蛋面：底座环 + 平滑穹顶"""
    D, M, L = mi
    v0 = [mb.vert(p) for p in ring(R, z0, n, 0.0, sx, sy)]
    v1 = [mb.vert(p) for p in ring(R, z0 + base_h, n, 0.0, sx, sy)]
    for i in range(n):
        j = (i + 1) % n
        mb.face([v0[i], v0[j], v1[j], v1[i]], D)
    mb.face(list(reversed(v0)), D)
    prev = v1
    for s in range(1, steps):
        ang = (s / steps) * (math.pi / 2)
        r = R * math.cos(ang)
        z = z0 + base_h + H * math.sin(ang)
        cur = [mb.vert(p) for p in ring(r, z, n, 0.0, sx, sy)]
        for i in range(n):
            j = (i + 1) % n
            mb.face([prev[i], prev[j], cur[j], cur[i]], M, smooth=True)
        prev = cur
    apex = mb.vert((0.0, 0.0, z0 + base_h + H))
    for i in range(n):
        j = (i + 1) % n
        mb.face([prev[i], prev[j], apex], M, smooth=True)
    return z0 + base_h + H


def crystal(mb, mi, r=0.18, h=0.50, tip=0.16, n=6, taper=0.92,
            loc=(0, 0, 0), rot=(0, 0, 0), phase=0.0, scale=1.0):
    """六方柱晶 + 锥尖"""
    D, M, L = mi
    sc = (scale, scale, scale)
    b = xform(ring(r, 0.0, n, phase), loc, rot, sc)
    t = xform(ring(r * taper, h, n, phase), loc, rot, sc)
    vb = [mb.vert(p) for p in b]
    vt = [mb.vert(p) for p in t]
    for i in range(n):
        j = (i + 1) % n
        mb.face([vb[i], vb[j], vt[j], vt[i]], M if i % 2 == 0 else D)
    mb.face(list(reversed(vb)), D)
    Mx = (Matrix.Translation(loc) @ Euler(rot, 'XYZ').to_matrix().to_4x4()
          @ Matrix.Diagonal((sc[0], sc[1], sc[2], 1.0)))
    apex = mb.vert(tuple(Mx @ Vector((0.0, 0.0, h + tip))))
    for i in range(n):
        j = (i + 1) % n
        mb.face([vt[i], vt[j], apex], L if i % 2 == 0 else M)
    return h + tip


def shard(mb, mi, w=0.2, d=0.12, h=0.5, tip=0.2, loc=(0, 0, 0), rot=(0, 0, 0)):
    """不规则石片（黑曜石/碎石）：四棱锥台 + 斜尖"""
    D, M, L = mi
    base = [(-w / 2, -d / 2, 0), (w / 2, -d / 2, 0), (w / 2, d / 2, 0), (-w / 2, d / 2, 0)]
    mid = [(-w * 0.38, -d * 0.40, h), (w * 0.42, -d * 0.36, h * 0.96),
           (w * 0.36, d * 0.42, h * 1.02), (-w * 0.40, d * 0.38, h * 0.98)]
    ap = (w * 0.12, -d * 0.08, h + tip)
    vb = [mb.vert(p) for p in xform(base, loc, rot)]
    vm = [mb.vert(p) for p in xform(mid, loc, rot)]
    va = mb.vert(tuple(xform([ap], loc, rot)[0]))
    for i in range(4):
        j = (i + 1) % 4
        mb.face([vb[i], vb[j], vm[j], vm[i]], M if i % 2 == 0 else D)
        mb.face([vm[i], vm[j], va], L if i % 2 == 0 else M)
    mb.face(list(reversed(vb)), D)


# ============================================================
# 底座 / 镶嵌
# ============================================================
def plinth(mb, m=0, r=0.36, h=0.09, n=8, taper=0.86, z0=0.0, phase=None, sx=1.0, sy=1.0):
    """低矮石台/金属台"""
    if phase is None:
        phase = math.pi / n
    b = ring(r, z0, n, phase, sx, sy)
    t = ring(r * taper, z0 + h, n, phase, sx, sy)
    mb.loft(b, t, m)
    mb.cap(b, m, flip=True)
    mb.cap(t, m)
    return z0 + h


def band(mb, m=0, r=0.30, t=0.035, n=12, z=0.0, segs=6, sx=1.0, sy=1.0):
    """圆环（多边形截面）"""
    rings = []
    for k in range(segs):
        a = 2 * math.pi * k / segs
        rr = r + t * math.cos(a)
        zz = z + t * math.sin(a)
        rings.append([mb.vert(p) for p in ring(rr, zz, n, 0.0, sx, sy)])
    for k in range(segs):
        a, b = rings[k], rings[(k + 1) % segs]
        for i in range(n):
            j = (i + 1) % n
            mb.face([a[i], a[j], b[j], b[i]], m)


def prongs(mb, m=0, r=0.30, n=4, h=0.18, w=0.045, z0=0.0, phase=math.pi / 4,
           lean=0.12, sx=1.0, sy=1.0):
    """爪镶：n 根向外微倾的爪"""
    for i in range(n):
        a = 2 * math.pi * i / n + phase
        px, py = r * sx * math.cos(a), r * sy * math.sin(a)
        # 沿径向外倾
        tilt = Matrix.Rotation(a, 4, 'Z') @ Matrix.Rotation(lean, 4, 'Y')
        M = Matrix.Translation((px, py, z0 + h / 2)) @ tilt
        ret = bmesh.ops.create_cone(mb.bm, cap_ends=True, cap_tris=False, segments=5,
                                    radius1=w, radius2=w * 0.55, depth=h, matrix=M)
        for v in ret['verts']:
            for f in v.link_faces:
                f.material_index = m
                f.smooth = False


def star(mb, m=0, r1=0.30, r2=0.14, h=0.06, n=6, z0=0.0, cx=0.0, cy=0.0, rot=0.0):
    """扁平 n 角星"""
    lo, hi = [], []
    for i in range(2 * n):
        r = r1 if i % 2 == 0 else r2
        a = math.pi * i / n + rot
        x, y = cx + r * math.cos(a), cy + r * math.sin(a)
        lo.append(mb.vert((x, y, z0)))
        hi.append(mb.vert((x, y, z0 + h)))
    mb.face(list(reversed(lo)), m)
    mb.face(hi, m)
    for i in range(2 * n):
        j = (i + 1) % (2 * n)
        mb.face([lo[i], lo[j], hi[j], hi[i]], m)


def spike(mb, m=0, r=0.05, h=0.3, n=4, loc=(0, 0, 0), rot=(0, 0, 0)):
    """尖刺（底面在 loc，尖朝局部 +Z）"""
    mb.prim('cone', m, loc=loc, rot=rot, segs=n, r1=r, r2=0.0, h=h)


# ============================================================
# 导出
# ============================================================
def export(ob, path, verbose=True):
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    me = ob.data
    xs = [v.co.x for v in me.vertices]
    ys = [v.co.y for v in me.vertices]
    zs = [v.co.z for v in me.vertices]
    cx, cy, dz = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, min(zs)
    for v in me.vertices:
        v.co.x -= cx
        v.co.y -= cy
        v.co.z -= dz
    me.update()
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB',
                              use_selection=True, export_apply=True)
    if verbose:
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        w, d, h = max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)
        print("EXPORT %-34s tris=%-5d size=%.2fx%.2fx%.2f mats=%d" %
              (os.path.basename(path), tris, w, d, h, len(me.materials)))
    return path
