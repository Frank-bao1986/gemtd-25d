# -*- coding: utf-8 -*-
"""gemtd-25d 合成宝石（combos）模型生成 —— headless Blender

36 条配方各一个专属造型，造型语义 = 该配方的能力（见 data/combo_recipes.json）。
约定同主宝石：1 单位 = 1 格、底面贴地、XY 居中、主体高 <=0.9。

统一设计语言
------------
* 底座：暗色岩石台 / 金属台，交代「这是一座塔」
* 主体：刻面宝石（三色调材质）或晶簇
* 签名元素：把能力画成可读的几何（冰晶=冰冻、火焰=灼烧、闪电=链电……）
* 6 个战士共用「披甲 + 肩甲 + 头盔 + 签名元素」语言，主色区分种族

用法：blender -b --python docs/gen_combos.py
"""
import bpy, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from gemlib import *  # noqa

OUT = os.path.join(os.path.dirname(HERE), "models", "combos")
os.makedirs(OUT, exist_ok=True)

GOLD = (0.95, 0.72, 0.15)
SILVER = (0.86, 0.90, 0.96)
ROCK = (0.15, 0.14, 0.19)
ROCK_L = (0.25, 0.24, 0.31)
IRON = (0.30, 0.31, 0.36)

# 配方色（与 data/combo_recipes.json 的 color 一致）
C = {
 "silver": (0.80, 0.82, 0.88), "malachite": (0.20, 0.62, 0.30), "star_ruby": (0.95, 0.40, 0.30),
 "pink_diamond": (0.95, 0.55, 0.75), "lapis": (0.30, 0.40, 0.85), "peridot": (0.60, 0.75, 0.30),
 "warrior_b": (0.25, 0.50, 0.95), "warrior_r": (0.90, 0.25, 0.25), "warrior_y": (0.95, 0.80, 0.20),
 "warrior_e": (0.25, 0.80, 0.35), "warrior_d": (0.85, 0.85, 0.95), "warrior_p": (0.70, 0.35, 0.90),
 "silver_knight": (0.85, 0.87, 0.92), "great_malachite": (0.22, 0.68, 0.35), "volcano": (0.90, 0.35, 0.15),
 "great_pink_diamond": (0.95, 0.50, 0.70), "bloodstone": (0.75, 0.12, 0.15), "topaz_sapphire": (0.40, 0.50, 0.90),
 "sea_pearl": (0.75, 0.85, 0.95), "paraiba": (0.10, 0.85, 0.75), "chalcedony": (0.35, 0.75, 0.50),
 "obsidian": (0.25, 0.20, 0.35), "kohinoor": (0.95, 0.95, 1.00), "monkey_king": (0.55, 0.80, 0.35),
 "crown_prince": (0.90, 0.55, 0.20), "cullinan": (0.85, 0.90, 1.00), "adams_star": (0.90, 0.85, 0.55),
 "red_coral": (0.95, 0.30, 0.25), "north_sword_eye": (0.45, 0.65, 0.95), "world_tree": (0.30, 0.85, 0.45),
 "agate": (0.80, 0.50, 0.30), "dream_shrimp": (0.95, 0.45, 0.40), "burning_stone": (0.95, 0.45, 0.20),
 "alexandrite": (0.40, 0.60, 0.80), "philosophers_stone": (1.00, 0.80, 0.30), "gem_giant": (0.80, 0.50, 0.90),
}


def M_gold():
    return metal("MAT_Gold", GOLD)


def M_silver():
    return metal("MAT_Silver", SILVER)


def M_rock():
    return stone("MAT_Rock", ROCK)


def M_rockl():
    return stone("MAT_RockL", ROCK_L)


def M_iron():
    return metal("MAT_Iron", IRON, estr=0.05, rough=0.45)


def pal(cid, estr=0.20, dark_t=0.48, light_t=0.40, sat=1.25):
    return auto_palette("MAT_" + cid, C[cid], estr, dark_t, light_t, sat)


def one(cid, builder, scale=1.0):
    fresh_scene()
    ob = builder()
    if scale != 1.0:
        for v in ob.data.vertices:
            v.co.x *= scale
            v.co.y *= scale
            v.co.z *= scale
        ob.data.update()
    export(ob, os.path.join(OUT, cid + ".glb"))


# ============================================================
# 通用部件
# ============================================================
def rock_base(mb, m_rock, m_rockl, r=0.38, h=0.08):
    """不规则岩石基座 + 碎石"""
    plinth(mb, m_rock, r=r, h=h, n=7, taper=0.84)
    for i, (px, py, rr, hh) in enumerate([(0.24, 0.15, 0.10, 0.09), (-0.23, -0.17, 0.09, 0.08),
                                          (-0.06, 0.26, 0.07, 0.07)]):
        mb.prim('cone', m_rockl, loc=(px, py, h * 0.6), rot=(0.25 * (i - 1), 0.3, i * 1.3),
                segs=5, r1=rr, r2=rr * 0.55, h=hh)


def crown_ring(mb, m, r=0.20, h=0.09, n=5, spike_h=0.12, z0=0.0, band_t=0.03):
    """迷你王冠：环带 + n 根尖"""
    band(mb, m, r=r, t=band_t, n=14, z=z0 + band_t)
    for i in range(n):
        a = 2 * math.pi * i / n
        spike(mb, m, r=0.035, h=spike_h, n=4,
              loc=(r * math.cos(a), r * math.sin(a), z0 + band_t * 1.6),
              rot=(0, 0, a))


def flame(mb, m, r=0.10, h=0.30, loc=(0, 0, 0), n=6):
    """火苗：收腰再收尖"""
    pts = [(r, 0.0), (r * 0.92, h * 0.30), (r * 0.55, h * 0.62), (r * 0.22, h * 0.86)]
    prev = [mb.vert(p) for p in ring(pts[0][0], loc[2] + pts[0][1], n, 0, 1, 1, loc[0], loc[1])]
    mb.face(list(reversed(prev)), m)
    for (rr, zz) in pts[1:]:
        cur = [mb.vert(p) for p in ring(rr, loc[2] + zz, n, 0, 1, 1, loc[0], loc[1])]
        for i in range(n):
            j = (i + 1) % n
            mb.face([prev[i], prev[j], cur[j], cur[i]], m)
        prev = cur
    apex = mb.vert((loc[0], loc[1], loc[2] + h))
    for i in range(n):
        j = (i + 1) % n
        mb.face([prev[i], prev[j], apex], m)


def bolt(mb, m, w=0.09, t=0.035, segs=3, seg_h=0.16, loc=(0, 0, 0), lean=0.07):
    """之字形闪电"""
    z = loc[2]
    x = loc[0]
    for i in range(segs):
        s = 1 if i % 2 == 0 else -1
        mb.prim('cube', m, loc=(x + s * lean * 0.5, loc[1], z + seg_h / 2),
                rot=(0, s * 0.5, 0), scale=(w, t, seg_h))
        z += seg_h * 0.82
        x += s * lean


# ============================================================
# 一阶合成（6）
# ============================================================

# 白银守卫：银色圆钻 + 银盾环 + 四根守卫方碑（slow_hit）
def _silver():
    P = pal("silver", estr=0.16, sat=1.0)
    g = M_silver()
    mb = MB("silver", P + [g])
    z = plinth(mb, 3, r=0.34, h=0.09, n=8, taper=0.84)
    for i in range(4):
        a = math.pi / 2 * i + math.pi / 4
        mb.prim('cube', 3, loc=(0.33 * math.cos(a), 0.33 * math.sin(a), z + 0.10),
                rot=(0, 0, a), scale=(0.07, 0.12, 0.20))
    band(mb, 3, r=0.27, t=0.030, n=16, z=z + 0.02)
    brilliant(mb, (0, 1, 2), R=0.27, crown=0.20, girdle=0.035, pav=0.14, n=8, z0=z + 0.14)
    return mb.build()


# 孔雀石：同心条带弧面（split）
def _malachite():
    P = pal("malachite", estr=0.18)
    rk = M_rock()
    mb = MB("malachite", P + [rk])
    plinth(mb, 3, r=0.38, h=0.07, n=7, taper=0.85)
    prof = [(0.36, 0.07), (0.33, 0.13), (0.30, 0.15), (0.26, 0.22), (0.22, 0.24),
            (0.17, 0.31), (0.13, 0.33), (0.07, 0.39)]
    n = 16
    prev = [mb.vert(p) for p in ring(prof[0][0], prof[0][1], n)]
    mb.face(list(reversed(prev)), 0)
    for k, (r, z) in enumerate(prof[1:]):
        cur = [mb.vert(p) for p in ring(r, z, n)]
        mi = 1 if k % 2 == 0 else 2
        for i in range(n):
            j = (i + 1) % n
            mb.face([prev[i], prev[j], cur[j], cur[i]], mi)
        prev = cur
    apex = mb.vert((0, 0, 0.41))
    for i in range(n):
        j = (i + 1) % n
        mb.face([prev[i], prev[j], apex], 1)
    return mb.build()


# 星彩红宝石：蛋面 + 六芒星 + 灼烧火苗（burn_aura）
def _star_ruby():
    P = pal("star_ruby", estr=0.22)
    g = M_gold()
    mb = MB("star_ruby", P + [g])
    z = plinth(mb, 3, r=0.34, h=0.09, n=8, taper=0.82)
    band(mb, 3, r=0.31, t=0.032, n=16, z=z + 0.01)
    top = cabochon(mb, (0, 1, 2), R=0.31, H=0.26, n=16, base_h=0.06, z0=z)
    star(mb, 2, r1=0.26, r2=0.07, h=0.018, n=6, z0=top - 0.045)
    for i in range(6):
        a = math.pi / 3 * i + math.pi / 6
        flame(mb, 1, r=0.045, h=0.14, loc=(0.36 * math.cos(a), 0.36 * math.sin(a), z - 0.02))
    return mb.build()


# 粉红钻石：明亮式 + 暴击星芒（crit）
def _pink_diamond():
    P = pal("pink_diamond", estr=0.22)
    s = M_silver()
    mb = MB("pink_diamond", P + [s])
    z = plinth(mb, 3, r=0.30, h=0.10, n=8, taper=0.80)
    band(mb, 3, r=0.31, t=0.030, n=16, z=z - 0.01)
    prongs(mb, 3, r=0.32, n=4, h=0.20, w=0.045, z0=z - 0.03, lean=0.10)
    top = brilliant(mb, (0, 1, 2), R=0.33, crown=0.26, girdle=0.04, pav=0.16, n=8,
                   table=0.50, z0=z + 0.12)
    star(mb, 2, r1=0.15, r2=0.045, h=0.016, n=4, z0=top - 0.002, rot=math.pi / 4)
    return mb.build()


# 青金石：六棱牌 + 黄铁矿金斑 + 链电针（chain）
def _lapis():
    P = pal("lapis", estr=0.18)
    g = M_gold()
    rk = M_rock()
    mb = MB("lapis", P + [g, rk])
    plinth(mb, 4, r=0.38, h=0.07, n=7, taper=0.85)
    n = 6
    zb, zg, zt = 0.07, 0.34, 0.44
    vb = [mb.vert(p) for p in ring(0.35, zb, n, math.pi / 6)]
    vg = [mb.vert(p) for p in ring(0.35, zg, n, math.pi / 6)]
    vt = [mb.vert(p) for p in ring(0.22, zt, n, math.pi / 6)]
    mb.face(list(reversed(vb)), 0)
    for i in range(n):
        j = (i + 1) % n
        mb.face([vb[i], vb[j], vg[j], vg[i]], 1 if i % 2 == 0 else 0)
        mb.face([vg[i], vg[j], vt[j], vt[i]], 2 if i % 2 == 0 else 1)
    mb.face(vt, 1)
    for (px, py, r) in [(0.10, 0.07, 0.040), (-0.12, 0.03, 0.034), (0.01, -0.13, 0.036),
                        (-0.05, 0.13, 0.026), (0.14, -0.07, 0.024)]:
        mb.prim('ico', 3, loc=(px, py, zt + 0.005), sub=1, r=r)
    for i in range(3):
        a = 2 * math.pi * i / 3 + 0.4
        spike(mb, 3, r=0.035, h=0.18, n=4,
              loc=(0.37 * math.cos(a), 0.37 * math.sin(a), 0.16),
              rot=(0, 0.5, a))
    return mb.build()


# 橄榄石：长六方晶 + 双翼 + 真视之眼（see_all 对空）
def _peridot():
    P = pal("peridot", estr=0.20)
    rk = M_rock()
    mb = MB("peridot", P + [rk])
    plinth(mb, 3, r=0.36, h=0.07, n=7, taper=0.85)
    crystal(mb, (0, 1, 2), r=0.19, h=0.50, tip=0.18, n=6, loc=(0, 0, 0.06), phase=0.3)
    for s in (-1, 1):
        mb.prim('cone', 1, loc=(s * 0.27, 0, 0.36), rot=(0, s * 1.15, 0), segs=4,
                r1=0.10, r2=0.0, h=0.32)
        mb.prim('cone', 2, loc=(s * 0.24, 0, 0.26), rot=(0, s * 1.30, 0), segs=4,
                r1=0.08, r2=0.0, h=0.24)
    mb.prim('sphere', 3, loc=(0, -0.16, 0.30), u=10, v=6, r=0.075, scale=(1, 0.5, 1))
    return mb.build()


# ============================================================
# 六战士：统一「披甲 + 肩甲 + 头盔 + 签名元素」
# ============================================================
def _warrior(cid, sig):
    P = pal(cid, estr=0.22)
    g = M_gold()
    ir = M_iron()
    mb = MB(cid, P + [g, ir])
    z = plinth(mb, 4, r=0.36, h=0.08, n=8, taper=0.84)
    # 躯干用宝石主色（种族色一眼可辨），肩甲提亮，头盔用金属
    mb.prim('cone', 1, loc=(0, 0, z + 0.17), segs=8, r1=0.20, r2=0.13, h=0.34)
    for s in (-1, 1):
        mb.prim('cone', 2, loc=(s * 0.19, 0, z + 0.31), rot=(0, s * -0.5, 0), segs=6,
                r1=0.11, r2=0.05, h=0.13)
    mb.prim('sphere', 3, loc=(0, 0, z + 0.42), u=10, v=6, r=0.105, scale=(1, 1, 1.05))
    mb.prim('cone', 0, loc=(0, 0, z + 0.52), segs=6, r1=0.085, r2=0.0, h=0.16)
    mb.prim('ico', 2, loc=(0, 0, z + 0.60), sub=1, r=0.055)
    band(mb, 3, r=0.17, t=0.028, n=12, z=z + 0.13)

    if sig == "snow":      # 冰霜新星：环绕冰晶
        for i in range(6):
            a = math.pi / 3 * i
            spike(mb, 2, r=0.050, h=0.26, n=4,
                  loc=(0.30 * math.cos(a), 0.30 * math.sin(a), z + 0.02),
                  rot=(0.0, 0.45, a))
    elif sig == "flame":   # 烈焰爆裂：背后火柱
        flame(mb, 1, r=0.11, h=0.38, loc=(0, 0.14, z + 0.18))
        flame(mb, 2, r=0.07, h=0.26, loc=(0.15, 0.12, z + 0.14))
        flame(mb, 2, r=0.07, h=0.26, loc=(-0.15, 0.12, z + 0.14))
    elif sig == "bolt":    # 雷霆连锁：手持闪电
        bolt(mb, 3, w=0.075, t=0.032, segs=3, seg_h=0.15, loc=(0.27, -0.05, z + 0.16))
        mb.prim('cone', 4, loc=(0.27, -0.05, z + 0.10), segs=6, r1=0.03, r2=0.03, h=0.20)
    elif sig == "wall":    # 壁垒冲击：四面城墙
        for i in range(4):
            a = math.pi / 2 * i + math.pi / 4
            mb.prim('cube', 1, loc=(0.32 * math.cos(a), 0.32 * math.sin(a), z + 0.12),
                    rot=(0, 0, a), scale=(0.08, 0.22, 0.24))
    elif sig == "eye":     # 真视之光：头盔竖眼 + 光柱
        mb.prim('sphere', 4, loc=(0, -0.085, z + 0.44), u=10, v=6, r=0.062, scale=(1, 0.45, 1.3))
        mb.prim('sphere', 2, loc=(0, -0.105, z + 0.44), u=8, v=5, r=0.034, scale=(1, 0.5, 1.3))
        for i in range(4):
            a = math.pi / 2 * i + math.pi / 4
            spike(mb, 2, r=0.030, h=0.20, n=4,
                  loc=(0.30 * math.cos(a), 0.30 * math.sin(a), z + 0.02),
                  rot=(0, 0.35, a))
    elif sig == "mist":    # 毒雾：环绕毒泡
        for i, (px, py, pz, r) in enumerate([(0.26, 0.10, 0.22, 0.075), (-0.24, 0.14, 0.30, 0.060),
                                             (0.10, -0.28, 0.18, 0.055), (-0.16, -0.22, 0.34, 0.050),
                                             (0.22, -0.16, 0.42, 0.042)]):
            mb.prim('sphere', 1 if i % 2 == 0 else 2, loc=(px, py, z + pz), u=10, v=6, r=r)
    return mb.build()


# ============================================================
# 二阶合成
# ============================================================

# 白银骑士：骑士盔 + 盾 + 剑（cleave_slow）
def _silver_knight():
    P = pal("silver_knight", estr=0.14, sat=1.0)
    s = M_silver()
    g = M_gold()
    mb = MB("silver_knight", P + [s, g])
    z = plinth(mb, 3, r=0.36, h=0.08, n=8, taper=0.84)
    mb.prim('cone', 3, loc=(0, 0, z + 0.18), segs=8, r1=0.21, r2=0.14, h=0.36)
    for sgn in (-1, 1):
        mb.prim('cone', 3, loc=(sgn * 0.20, 0, z + 0.33), rot=(0, sgn * -0.5, 0), segs=6,
                r1=0.11, r2=0.05, h=0.13)
    mb.prim('cone', 3, loc=(0, 0, z + 0.46), segs=8, r1=0.115, r2=0.095, h=0.20)
    mb.prim('cone', 3, loc=(0, 0, z + 0.58), segs=8, r1=0.095, r2=0.0, h=0.08)
    mb.prim('cube', 4, loc=(0, -0.10, z + 0.47), scale=(0.14, 0.03, 0.035))
    mb.prim('cone', 4, loc=(0, 0, z + 0.64), segs=5, r1=0.045, r2=0.0, h=0.14)
    mb.prim('cone', 0, loc=(-0.27, -0.10, z + 0.24), rot=(math.pi / 2, 0, 0.5), segs=6,
            r1=0.17, r2=0.17, h=0.05)
    mb.prim('ico', 4, loc=(-0.29, -0.13, z + 0.24), sub=1, r=0.055)
    mb.prim('cube', 3, loc=(0.28, -0.04, z + 0.34), rot=(0, 0.18, 0), scale=(0.045, 0.018, 0.56))
    mb.prim('cube', 4, loc=(0.27, -0.04, z + 0.10), rot=(0, 0.18, 0), scale=(0.17, 0.035, 0.035))
    return mb.build()


# 巨大孔雀石：多层条带巨蛋面 + 五道分裂尖（split5）
def _great_malachite():
    P = pal("great_malachite", estr=0.20)
    g = M_gold()
    mb = MB("great_malachite", P + [g])
    z = plinth(mb, 3, r=0.40, h=0.08, n=8, taper=0.84)
    prof = [(0.38, z), (0.35, z + 0.07), (0.31, z + 0.09), (0.29, z + 0.17),
            (0.24, z + 0.19), (0.21, z + 0.27), (0.16, z + 0.29), (0.11, z + 0.36), (0.06, z + 0.38)]
    n = 16
    prev = [mb.vert(p) for p in ring(prof[0][0], prof[0][1], n)]
    mb.face(list(reversed(prev)), 0)
    for k, (r, zz) in enumerate(prof[1:]):
        cur = [mb.vert(p) for p in ring(r, zz, n)]
        mi = 1 if k % 2 == 0 else 2
        for i in range(n):
            j = (i + 1) % n
            mb.face([prev[i], prev[j], cur[j], cur[i]], mi)
        prev = cur
    apex = mb.vert((0, 0, z + 0.41))
    for i in range(n):
        j = (i + 1) % n
        mb.face([prev[i], prev[j], apex], 1)
    for i in range(5):
        a = 2 * math.pi * i / 5 + 0.3
        spike(mb, 3, r=0.050, h=0.24, n=4,
              loc=(0.34 * math.cos(a), 0.34 * math.sin(a), z + 0.02),
              rot=(0, 0.55, a))
    return mb.build()


# 火山：锥形山体 + 熔岩口 + 熔岩流（burn_aura_strong）
def _volcano():
    P = pal("volcano", estr=0.25)
    rk = M_rock()
    rk2 = M_rockl()
    lava = glow("MAT_Lava", (1.0, 0.42, 0.05), 1.6)
    lava2 = glow("MAT_LavaHot", (1.0, 0.80, 0.25), 2.2)
    mb = MB("volcano", P + [rk, rk2, lava, lava2])
    plinth(mb, 3, r=0.40, h=0.05, n=9, taper=0.92)
    n = 10
    prof = [(0.38, 0.05), (0.33, 0.16), (0.26, 0.30), (0.19, 0.44), (0.15, 0.50)]
    prev = [mb.vert(p) for p in ring(prof[0][0], prof[0][1], n)]
    mb.face(list(reversed(prev)), 3)
    for k, (r, zz) in enumerate(prof[1:]):
        cur = [mb.vert(p) for p in ring(r, zz, n)]
        for i in range(n):
            j = (i + 1) % n
            mb.face([prev[i], prev[j], cur[j], cur[i]], 3 if (i + k) % 2 == 0 else 4)
        prev = cur
    rim = prev
    inner = [mb.vert(p) for p in ring(0.11, 0.44, n)]
    for i in range(n):
        j = (i + 1) % n
        mb.face([rim[i], rim[j], inner[j], inner[i]], 3)
    mb.face(inner, 6)
    for a in (0.6, 2.4, 4.3):
        for k in range(3):
            rr = 0.30 - k * 0.07
            mb.prim('cube', 5, loc=(rr * math.cos(a), rr * math.sin(a), 0.22 + k * 0.10),
                    rot=(0, 0, a), scale=(0.09, 0.055, 0.13))
    flame(mb, 5, r=0.09, h=0.26, loc=(0.0, 0.0, 0.44))
    flame(mb, 6, r=0.05, h=0.18, loc=(0.05, 0.03, 0.46))
    return mb.build()


# 巨大粉红钻石：巨型明亮式 + 暴击星冠（cleave_crit）
def _great_pink_diamond():
    P = pal("great_pink_diamond", estr=0.24)
    g = M_gold()
    mb = MB("great_pink_diamond", P + [g])
    z = plinth(mb, 3, r=0.34, h=0.10, n=8, taper=0.80)
    band(mb, 3, r=0.36, t=0.034, n=16, z=z - 0.01)
    prongs(mb, 3, r=0.37, n=6, h=0.24, w=0.050, z0=z - 0.03, lean=0.10)
    top = brilliant(mb, (0, 1, 2), R=0.38, crown=0.32, girdle=0.045, pav=0.18, n=8,
                   table=0.46, z0=z + 0.15)
    crown_ring(mb, 3, r=0.15, h=0.06, n=6, spike_h=0.11, z0=top - 0.01, band_t=0.022)
    return mb.build()


# 血石：暗石 + 血红斑 + 血滴（bloodlust）
def _bloodstone():
    P = pal("bloodstone", estr=0.20)
    rk = M_rock()
    rk2 = M_rockl()
    blood = glow("MAT_Blood", (0.95, 0.05, 0.08), 1.2)
    mb = MB("bloodstone", P + [rk, rk2, blood])
    rock_base(mb, 3, 4, r=0.38, h=0.08)
    n = 6
    vb = [mb.vert(p) for p in ring(0.26, 0.08, n)]
    vm = [mb.vert(p) for p in ring(0.33, 0.32, n, math.pi / 6)]
    vt = [mb.vert(p) for p in ring(0.20, 0.58, n)]
    mb.face(list(reversed(vb)), 0)
    for i in range(n):
        j = (i + 1) % n
        mb.face([vb[i], vb[j], vm[j], vm[i]], 0 if i % 2 == 0 else 1)
        mb.face([vm[i], vm[j], vt[j], vt[i]], 1 if i % 2 == 0 else 2)
    mb.face(vt, 1)
    for (px, py, pz, r) in [(0.16, 0.12, 0.40, 0.055), (-0.18, 0.06, 0.36, 0.048),
                            (0.02, -0.20, 0.42, 0.050), (-0.08, 0.20, 0.50, 0.040),
                            (0.20, -0.10, 0.28, 0.042)]:
        mb.prim('ico', 5, loc=(px, py, pz), sub=1, r=r)
    for (px, py) in [(0.30, -0.18), (-0.30, 0.16), (0.10, 0.32)]:
        mb.prim('cone', 5, loc=(px, py, 0.10), segs=6, r1=0.050, r2=0.0, h=0.13)
        mb.prim('sphere', 5, loc=(px, py, 0.10), u=8, v=5, r=0.050)
    return mb.build()


# 黄玉蓝宝石：蓝芯金尖双色晶簇（freeze_chance）
def _topaz_sapphire():
    P = pal("topaz_sapphire", estr=0.22)
    T = auto_palette("MAT_topaz", (0.95, 0.62, 0.05), 0.22)
    rk = M_rock()
    rk2 = M_rockl()
    mb = MB("topaz_sapphire", P + T + [rk, rk2])
    rock_base(mb, 5, 6, r=0.38, h=0.07)
    crystal(mb, (0, 1, 2), r=0.20, h=0.46, tip=0.20, n=6, loc=(0, 0, 0.07), phase=0.3)
    crystal(mb, (3, 4, 5), r=0.13, h=0.30, tip=0.15, n=6,
            loc=(0.19, 0.09, 0.07), rot=(0.20, 0.32, 0.5), phase=0.8)
    crystal(mb, (3, 4, 5), r=0.12, h=0.26, tip=0.13, n=6,
            loc=(-0.18, -0.08, 0.07), rot=(-0.24, -0.28, 1.2), phase=0.2)
    crystal(mb, (0, 1, 2), r=0.09, h=0.18, tip=0.10, n=6,
            loc=(-0.04, 0.21, 0.07), rot=(0.38, -0.08, 2.0), phase=1.1)
    for i in range(6):
        a = math.pi / 3 * i + 0.5
        spike(mb, 2, r=0.035, h=0.16, n=4,
              loc=(0.36 * math.cos(a), 0.36 * math.sin(a), 0.10),
              rot=(0, 0.6, a))
    return mb.build()


# 深海珍珠：开口贝壳 + 珍珠 + 穿透针（pierce）
def _sea_pearl():
    P = pal("sea_pearl", estr=0.22, sat=1.0)
    g = M_gold()
    sh = stone("MAT_Shell", (0.30, 0.42, 0.58), rough=0.55)
    mb = MB("sea_pearl", P + [g, sh])
    z = plinth(mb, 3, r=0.34, h=0.07, n=8, taper=0.86)
    mb.prim('cone', 4, loc=(0, 0, z + 0.05), segs=10, r1=0.30, r2=0.24, h=0.10)
    mb.prim('cone', 4, loc=(0, 0.18, z + 0.24), rot=(-0.95, 0, 0), segs=10,
            r1=0.30, r2=0.24, h=0.08)
    mb.prim('sphere', 1, loc=(0, -0.02, z + 0.24), u=14, v=9, r=0.165)
    mb.prim('sphere', 2, loc=(-0.05, -0.08, z + 0.31), u=8, v=5, r=0.045)
    for i in range(3):
        a = math.pi / 3 * i * 2 + 0.4
        spike(mb, 3, r=0.030, h=0.26, n=4,
              loc=(0.22 * math.cos(a), -0.02 + 0.22 * math.sin(a), z + 0.24),
              rot=(0.5, 0.0, a))
    return mb.build()


# 帕拉伊巴碧玺：长柱晶 + 毒液滴（poison_splash）
def _paraiba():
    P = pal("paraiba", estr=0.24)
    rk = M_rock()
    rk2 = M_rockl()
    mb = MB("paraiba", P + [rk, rk2])
    rock_base(mb, 3, 4, r=0.38, h=0.07)
    crystal(mb, (0, 1, 2), r=0.17, h=0.56, tip=0.16, n=6, loc=(0, 0, 0.06), phase=0.4)
    crystal(mb, (0, 1, 2), r=0.11, h=0.30, tip=0.12, n=6,
            loc=(0.17, -0.08, 0.06), rot=(-0.18, 0.36, 0.3), phase=0.9)
    crystal(mb, (0, 1, 2), r=0.10, h=0.24, tip=0.11, n=6,
            loc=(-0.16, 0.10, 0.06), rot=(0.24, -0.30, 1.5), phase=0.1)
    for (px, py, pz, r) in [(0.28, 0.16, 0.20, 0.055), (-0.26, -0.18, 0.26, 0.048),
                            (0.06, -0.30, 0.16, 0.042), (-0.10, 0.30, 0.34, 0.038)]:
        mb.prim('sphere', 2, loc=(px, py, pz), u=8, v=5, r=r)
        mb.prim('cone', 2, loc=(px, py, pz + r * 0.9), segs=6, r1=r * 0.8, r2=0.0, h=r * 1.5)
    return mb.build()


# 玉髓：葡萄状集合体（aura_boost）
def _chalcedony():
    P = pal("chalcedony", estr=0.22)
    rk = M_rock()
    mb = MB("chalcedony", P + [rk])
    plinth(mb, 3, r=0.36, h=0.06, n=7, taper=0.86)
    blobs = [(0.00, 0.00, 0.26, 0.17), (0.19, 0.06, 0.20, 0.13), (-0.18, 0.08, 0.20, 0.13),
             (0.05, -0.20, 0.18, 0.12), (-0.06, 0.21, 0.19, 0.12), (0.22, -0.14, 0.14, 0.10),
             (-0.22, -0.14, 0.14, 0.10), (0.10, 0.20, 0.32, 0.10), (-0.12, -0.02, 0.36, 0.10),
             (0.02, 0.04, 0.42, 0.10)]
    for i, (px, py, pz, r) in enumerate(blobs):
        mb.prim('sphere', 1 if i % 2 == 0 else 2, loc=(px, py, pz), u=10, v=6, r=r)
    band(mb, 2, r=0.36, t=0.022, n=18, z=0.10)
    return mb.build()


# 黑曜石：锋利石片簇（pure）
def _obsidian():
    P = pal("obsidian", estr=0.10, sat=1.1)
    rk = M_rock()
    mb = MB("obsidian", P + [rk])
    plinth(mb, 3, r=0.38, h=0.06, n=7, taper=0.88)
    shard(mb, (0, 1, 2), w=0.30, d=0.20, h=0.46, tip=0.22, loc=(0, 0, 0.05), rot=(0.05, 0.04, 0.3))
    shard(mb, (0, 1, 2), w=0.20, d=0.14, h=0.30, tip=0.16, loc=(0.20, 0.10, 0.05), rot=(0.18, 0.30, 0.9))
    shard(mb, (0, 1, 2), w=0.18, d=0.13, h=0.24, tip=0.14, loc=(-0.19, -0.08, 0.05), rot=(-0.22, -0.26, 2.0))
    shard(mb, (0, 1, 2), w=0.13, d=0.10, h=0.16, tip=0.10, loc=(-0.04, 0.22, 0.05), rot=(0.34, -0.10, 1.2))
    mb.prim('ico', 2, loc=(0.04, -0.10, 0.50), sub=1, r=0.045)
    return mb.build()


# ============================================================
# 三阶 / 终极
# ============================================================

# koh-i-noor：巨型白钻 + 王冠（cleave_crit）
def _kohinoor():
    P = pal("kohinoor", estr=0.16, sat=1.0)
    g = M_gold()
    mb = MB("kohinoor", P + [g])
    z = plinth(mb, 3, r=0.36, h=0.10, n=8, taper=0.80)
    band(mb, 3, r=0.38, t=0.036, n=16, z=z - 0.01)
    prongs(mb, 3, r=0.39, n=8, h=0.22, w=0.042, z0=z - 0.03, lean=0.10)
    top = brilliant(mb, (0, 1, 2), R=0.40, crown=0.34, girdle=0.05, pav=0.18, n=8,
                   table=0.44, z0=z + 0.15)
    crown_ring(mb, 3, r=0.17, h=0.07, n=8, spike_h=0.13, z0=top - 0.01, band_t=0.024)
    return mb.build()


# 美猴王宝石：翠玉 + 金箍 + 如意金箍棒（split5）
def _monkey_king():
    P = pal("monkey_king", estr=0.22)
    g = M_gold()
    rk = M_rock()
    mb = MB("monkey_king", P + [g, rk])
    z = plinth(mb, 4, r=0.38, h=0.07, n=7, taper=0.86)
    brilliant(mb, (0, 1, 2), R=0.30, crown=0.24, girdle=0.04, pav=0.14, n=8,
              sx=1.0, sy=0.86, z0=z + 0.14)
    band(mb, 3, r=0.20, t=0.030, n=14, z=z + 0.36, sx=1.0, sy=0.9)
    mb.prim('cone', 3, loc=(0.26, -0.10, z + 0.30), rot=(0.0, 0.32, 0.0), segs=8,
            r1=0.030, r2=0.030, h=0.62)
    mb.prim('cone', 3, loc=(0.36, -0.10, z + 0.60), rot=(0.0, 0.32, 0.0), segs=8,
            r1=0.042, r2=0.042, h=0.07)
    mb.prim('cone', 3, loc=(0.17, -0.10, z + 0.02), rot=(0.0, 0.32, 0.0), segs=8,
            r1=0.042, r2=0.042, h=0.07)
    for i in range(5):
        a = 2 * math.pi * i / 5 + 0.8
        spike(mb, 2, r=0.045, h=0.22, n=4,
              loc=(0.33 * math.cos(a), 0.33 * math.sin(a), z + 0.02),
              rot=(0, 0.6, a))
    return mb.build()


# 王储：橙色宝石 + 王储冠 + 血滴（cleave_blood）
def _crown_prince():
    P = pal("crown_prince", estr=0.24)
    g = M_gold()
    blood = glow("MAT_Blood", (0.95, 0.05, 0.08), 1.2)
    mb = MB("crown_prince", P + [g, blood])
    z = plinth(mb, 3, r=0.34, h=0.09, n=8, taper=0.82)
    band(mb, 3, r=0.32, t=0.032, n=16, z=z)
    top = brilliant(mb, (0, 1, 2), R=0.31, crown=0.24, girdle=0.04, pav=0.14, n=8, z0=z + 0.12)
    crown_ring(mb, 3, r=0.19, h=0.08, n=5, spike_h=0.16, z0=top - 0.015, band_t=0.030)
    for i in range(5):
        a = 2 * math.pi * i / 5
        mb.prim('ico', 2, loc=(0.19 * math.cos(a), 0.19 * math.sin(a), top + 0.10), sub=1, r=0.034)
    for (px, py) in [(0.30, -0.20), (-0.30, 0.18)]:
        mb.prim('cone', 4, loc=(px, py, 0.10), segs=6, r1=0.048, r2=0.0, h=0.13)
        mb.prim('sphere', 4, loc=(px, py, 0.10), u=8, v=5, r=0.048)
    return mb.build()


# 库利南钻石：巨型白钻 + 星芒（crit30）
def _cullinan():
    P = pal("cullinan", estr=0.16, sat=1.0)
    s = M_silver()
    mb = MB("cullinan", P + [s])
    z = plinth(mb, 3, r=0.36, h=0.10, n=8, taper=0.80)
    band(mb, 3, r=0.38, t=0.034, n=16, z=z - 0.01)
    prongs(mb, 3, r=0.39, n=8, h=0.20, w=0.040, z0=z - 0.03, lean=0.10)
    top = brilliant(mb, (0, 1, 2), R=0.40, crown=0.36, girdle=0.05, pav=0.18, n=8,
                   table=0.42, z0=z + 0.15)
    star(mb, 2, r1=0.24, r2=0.06, h=0.020, n=8, z0=top - 0.004)
    return mb.build()


# 亚当之星：八角星形宝石（pure）
def _adams_star():
    P = pal("adams_star", estr=0.24)
    g = M_gold()
    mb = MB("adams_star", P + [g])
    z = plinth(mb, 3, r=0.34, h=0.08, n=8, taper=0.84)
    n = 8
    r1, r2 = 0.42, 0.19
    zc, zt, zb = z + 0.26, z + 0.46, z + 0.10
    lo, mid, hi = [], [], []
    for i in range(2 * n):
        r = r1 if i % 2 == 0 else r2
        a = math.pi * i / n
        lo.append(mb.vert((r * math.cos(a), r * math.sin(a), zc - 0.05)))
        mid.append(mb.vert((r * math.cos(a), r * math.sin(a), zc + 0.05)))
        hi.append(mb.vert((r * 0.55 * math.cos(a), r * 0.55 * math.sin(a), zt)))
    apex_t = mb.vert((0, 0, zt + 0.03))
    apex_b = mb.vert((0, 0, zb))
    for i in range(2 * n):
        j = (i + 1) % (2 * n)
        mb.face([lo[i], lo[j], mid[j], mid[i]], 1 if i % 2 == 0 else 0)
        mb.face([mid[i], mid[j], hi[j], hi[i]], 2 if i % 2 == 0 else 1)
        mb.face([hi[i], hi[j], apex_t], 1 if i % 2 == 0 else 2)
        mb.face([lo[j], lo[i], apex_b], 0)
    return mb.build()


# 红珊瑚：分叉珊瑚（pierce_blood）
def _red_coral():
    P = pal("red_coral", estr=0.22)
    rk = M_rock()
    rk2 = M_rockl()
    blood = glow("MAT_Blood", (0.95, 0.05, 0.08), 1.2)
    mb = MB("red_coral", P + [rk, rk2, blood])
    rock_base(mb, 3, 4, r=0.36, h=0.07)

    def branch(base, direction, length, r, depth):
        d = Vector(direction).normalized()
        tip = Vector(base) + d * length
        segs = 6
        up = Vector((0, 0, 1))
        side = d.cross(up)
        if side.length < 1e-4:
            side = Vector((1, 0, 0))
        side.normalize()
        side2 = d.cross(side).normalized()
        rb, rt = [], []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            off = side * math.cos(a) + side2 * math.sin(a)
            rb.append(tuple(Vector(base) + off * r))
            rt.append(tuple(tip + off * r * 0.62))
        vb = [mb.vert(p) for p in rb]
        vt = [mb.vert(p) for p in rt]
        mi = 1 if depth % 2 == 0 else 2
        for i in range(segs):
            j = (i + 1) % segs
            mb.face([vb[i], vb[j], vt[j], vt[i]], mi)
        mb.face(list(reversed(vb)), 0)
        mb.face(vt, 2)
        if depth <= 0:
            return
        for k in (-1, 1):
            nd = (d + side * (0.55 * k) + up * 0.25).normalized()
            branch(tuple(tip), tuple(nd), length * 0.72, r * 0.62, depth - 1)

    branch((0, 0, 0.06), (0, 0, 1), 0.24, 0.075, 2)
    branch((0.12, -0.06, 0.06), (0.5, -0.2, 1), 0.16, 0.050, 1)
    branch((-0.12, 0.08, 0.06), (-0.5, 0.3, 1), 0.16, 0.050, 1)
    for (px, py) in [(0.30, 0.14), (-0.28, -0.20)]:
        mb.prim('cone', 5, loc=(px, py, 0.09), segs=6, r1=0.045, r2=0.0, h=0.12)
        mb.prim('sphere', 5, loc=(px, py, 0.09), u=8, v=5, r=0.045)
    return mb.build()


# 北地剑眼：蓝宝石眼 + 贯穿剑（freeze_blood）
def _north_sword_eye():
    P = pal("north_sword_eye", estr=0.22)
    s = M_silver()
    blood = glow("MAT_Blood", (0.95, 0.05, 0.08), 1.2)
    dark = stone("MAT_Dark", (0.06, 0.07, 0.12))
    mb = MB("north_sword_eye", P + [s, blood, dark])
    z = plinth(mb, 3, r=0.34, h=0.08, n=8, taper=0.84)
    band(mb, 3, r=0.22, t=0.040, n=16, z=z + 0.32, sx=1.0, sy=0.55)
    mb.prim('sphere', 0, loc=(0, 0, z + 0.32), u=12, v=8, r=0.20, scale=(1.0, 0.50, 1.0))
    mb.prim('sphere', 5, loc=(0, -0.09, z + 0.32), u=10, v=6, r=0.10, scale=(1.0, 0.55, 1.25))
    mb.prim('sphere', 2, loc=(0, -0.12, z + 0.32), u=8, v=5, r=0.045, scale=(1.0, 0.6, 1.25))
    mb.prim('cube', 3, loc=(0, 0.02, z + 0.42), scale=(0.055, 0.020, 0.78))
    mb.prim('cube', 3, loc=(0, 0.02, z + 0.16), scale=(0.24, 0.040, 0.040))
    mb.prim('cone', 3, loc=(0, 0.02, z + 0.84), segs=4, r1=0.040, r2=0.0, h=0.10)
    mb.prim('sphere', 4, loc=(0, 0.02, z + 0.10), u=8, v=5, r=0.040)
    for i in range(4):
        a = math.pi / 2 * i + math.pi / 4
        spike(mb, 2, r=0.045, h=0.22, n=4,
              loc=(0.32 * math.cos(a), 0.32 * math.sin(a), z + 0.02),
              rot=(0, 0.5, a))
    return mb.build()


# 世界树翡翠：树干 + 宝石树冠（aura_haste）
def _world_tree():
    P = pal("world_tree", estr=0.22)
    trunk = stone("MAT_Trunk", (0.30, 0.20, 0.12), rough=0.8)
    trunk2 = stone("MAT_TrunkL", (0.42, 0.30, 0.18), rough=0.8)
    g = M_gold()
    mb = MB("world_tree", P + [trunk, trunk2, g])
    plinth(mb, 5, r=0.38, h=0.06, n=8, taper=0.88)
    n = 7
    prof = [(0.13, 0.05), (0.09, 0.20), (0.075, 0.36), (0.09, 0.46)]
    prev = [mb.vert(p) for p in ring(prof[0][0], prof[0][1], n)]
    mb.face(list(reversed(prev)), 3)
    for k, (r, zz) in enumerate(prof[1:]):
        cur = [mb.vert(p) for p in ring(r, zz, n, math.pi / n * k)]
        for i in range(n):
            j = (i + 1) % n
            mb.face([prev[i], prev[j], cur[j], cur[i]], 3 if (i + k) % 2 == 0 else 4)
        prev = cur
    mb.face(prev, 3)
    for (px, py, pz, r) in [(0.00, 0.00, 0.66, 0.24), (0.19, 0.06, 0.56, 0.15),
                            (-0.18, 0.08, 0.56, 0.15), (0.04, -0.19, 0.55, 0.14),
                            (-0.05, 0.19, 0.58, 0.14), (0.15, -0.14, 0.72, 0.12),
                            (-0.14, -0.12, 0.72, 0.12), (0.00, 0.02, 0.84, 0.13)]:
        mb.prim('ico', 1 if r > 0.14 else 2, loc=(px, py, pz), sub=1, r=r)
    band(mb, 2, r=0.36, t=0.020, n=18, z=0.12)
    band(mb, 2, r=0.28, t=0.016, n=16, z=0.30)
    return mb.build()


# ============================================================
# 隐藏 / 特殊
# ============================================================

# 玛瑙：同心条带切片（random_proc）
def _agate():
    P = pal("agate", estr=0.20)
    rk = M_rock()
    mb = MB("agate", P + [rk])
    plinth(mb, 3, r=0.36, h=0.07, n=7, taper=0.86)
    n = 18
    bands = [(0.36, 0.09), (0.31, 0.13), (0.26, 0.17), (0.21, 0.21), (0.16, 0.25),
             (0.11, 0.29), (0.06, 0.32)]
    prev = [mb.vert(p) for p in ring(bands[0][0], bands[0][1], n)]
    mb.face(list(reversed(prev)), 0)
    order = [0, 2, 1, 2, 1, 2]
    for k, (r, zz) in enumerate(bands[1:]):
        cur = [mb.vert(p) for p in ring(r, zz, n)]
        for i in range(n):
            j = (i + 1) % n
            mb.face([prev[i], prev[j], cur[j], cur[i]], order[k % len(order)])
        prev = cur
    apex = mb.vert((0, 0, 0.34))
    for i in range(n):
        j = (i + 1) % n
        mb.face([prev[i], prev[j], apex], 2)
    return mb.build()


# 梦幻虾王：卷曲分节虾身（devour）
def _dream_shrimp():
    P = pal("dream_shrimp", estr=0.22)
    g = M_gold()
    eye = stone("MAT_Eye", (0.10, 0.04, 0.14), rough=0.3)
    mb = MB("dream_shrimp", P + [g, eye])
    plinth(mb, 3, r=0.36, h=0.06, n=8, taper=0.88)
    segs = 7
    for i in range(segs):
        t = i / (segs - 1)
        ang = -0.5 + t * 2.0
        cx = -0.26 + t * 0.50
        cz = 0.20 + 0.14 * math.sin(t * math.pi)
        r = 0.150 * (1.0 - 0.55 * t) + 0.03
        mb.prim('sphere', 1 if i % 2 == 0 else 2, loc=(cx, 0.0, cz), u=10, v=6, r=r,
                scale=(1.0, 1.0, 0.92), rot=(0, -ang * 0.4, 0))
    for k in (-1, 0, 1):
        mb.prim('cone', 2, loc=(0.30, k * 0.06, 0.22), rot=(0, 1.9, k * 0.5), segs=4,
                r1=0.050, r2=0.0, h=0.16)
    mb.prim('sphere', 1, loc=(-0.30, 0.0, 0.26), u=12, v=8, r=0.17, scale=(1.15, 1.0, 0.95))
    for s in (-1, 1):
        mb.prim('sphere', 4, loc=(-0.38, s * 0.10, 0.33), u=8, v=5, r=0.042)
        mb.prim('cone', 3, loc=(-0.44, s * 0.07, 0.32), rot=(0, -1.1, s * 0.35), segs=4,
                r1=0.016, r2=0.004, h=0.26)
    for i in range(4):
        for s in (-1, 1):
            mb.prim('cone', 3, loc=(-0.30 + i * 0.07, s * 0.14, 0.13), rot=(s * 0.7, 0, 0),
                    segs=4, r1=0.018, r2=0.006, h=0.14)
    return mb.build()


# 燃烧石：暗岩 + 熔岩裂纹 + 火焰（burn_aura_strong）
def _burning_stone():
    P = pal("burning_stone", estr=0.24)
    rk = M_rock()
    rk2 = M_rockl()
    lava = glow("MAT_Lava", (1.0, 0.42, 0.05), 1.6)
    lava2 = glow("MAT_LavaHot", (1.0, 0.80, 0.25), 2.2)
    mb = MB("burning_stone", P + [rk, rk2, lava, lava2])
    plinth(mb, 3, r=0.38, h=0.06, n=7, taper=0.88)
    n = 7
    vb = [mb.vert(p) for p in ring(0.30, 0.06, n)]
    vm = [mb.vert(p) for p in ring(0.36, 0.26, n, math.pi / n)]
    vt = [mb.vert(p) for p in ring(0.22, 0.46, n)]
    mb.face(list(reversed(vb)), 3)
    for i in range(n):
        j = (i + 1) % n
        mb.face([vb[i], vb[j], vm[j], vm[i]], 3 if i % 2 == 0 else 4)
        mb.face([vm[i], vm[j], vt[j], vt[i]], 4 if i % 2 == 0 else 3)
    mb.face(vt, 3)
    for i in range(5):
        a = 2 * math.pi * i / 5 + 0.2
        for k in range(3):
            rr = 0.34 - k * 0.09
            mb.prim('cube', 5 if k % 2 == 0 else 6,
                    loc=(rr * math.cos(a), rr * math.sin(a), 0.14 + k * 0.13),
                    rot=(0, 0, a), scale=(0.10, 0.045, 0.12))
    flame(mb, 5, r=0.12, h=0.36, loc=(0, 0, 0.44))
    flame(mb, 6, r=0.07, h=0.26, loc=(0.09, 0.05, 0.46))
    flame(mb, 6, r=0.06, h=0.22, loc=(-0.08, -0.05, 0.46))
    return mb.build()


# 变石：双色（蓝绿/紫红）变色宝石（execute）
def _alexandrite():
    P = pal("alexandrite", estr=0.24)
    Q = auto_palette("MAT_alex2", (0.72, 0.16, 0.52), 0.24)
    s = M_silver()
    mb = MB("alexandrite", P + Q + [s])
    z = plinth(mb, 6, r=0.34, h=0.09, n=8, taper=0.82)
    band(mb, 6, r=0.32, t=0.030, n=16, z=z)
    n = 8
    vg = [mb.vert(p) for p in ring(0.33, z + 0.30, n)]
    vh = [mb.vert(p) for p in ring(0.33, z + 0.34, n)]
    vt = [mb.vert(p) for p in ring(0.17, z + 0.50, n)]
    vb = [mb.vert(p) for p in ring(0.17, z + 0.16, n)]
    apex = mb.vert((0, 0, z + 0.10))
    for i in range(n):
        j = (i + 1) % n
        mb.face([vg[i], vg[j], vh[j], vh[i]], 0)
        mb.face([vh[i], vh[j], vt[j], vt[i]], 2 if i % 2 == 0 else 4)
        mb.face([vg[j], vg[i], vb[i], vb[j]], 3 if i % 2 == 0 else 5)
        mb.face([vb[j], vb[i], apex], 3)
    mb.face(vt, 1)
    star(mb, 5, r1=0.14, r2=0.04, h=0.016, n=4, z0=z + 0.50)
    return mb.build()


# 贤者之石：红金双色 + 炼金六芒星阵
def _philosophers_stone():
    P = auto_palette("MAT_philo", (0.88, 0.10, 0.14), 0.26)
    G = auto_palette("MAT_philoGold", (1.0, 0.78, 0.22), 0.26)
    g = M_gold()
    rk = M_rock()
    mb = MB("philosophers_stone", P + G + [g, rk])
    plinth(mb, 6, r=0.40, h=0.06, n=8, taper=0.90)
    band(mb, 5, r=0.36, t=0.022, n=18, z=0.09)
    star(mb, 4, r1=0.33, r2=0.17, h=0.020, n=3, z0=0.07)
    star(mb, 4, r1=0.33, r2=0.17, h=0.022, n=3, z0=0.072, rot=math.pi / 3)
    n = 6
    zc = 0.42
    vr = [mb.vert(p) for p in ring(0.25, zc, n, math.pi / 6)]
    vt = mb.vert((0, 0, zc + 0.30))
    vb = mb.vert((0, 0, zc - 0.26))
    for i in range(n):
        j = (i + 1) % n
        mb.face([vr[i], vr[j], vt], 2 if i % 2 == 0 else 1)
        mb.face([vr[j], vr[i], vb], 0 if i % 2 == 0 else 1)
    band(mb, 5, r=0.26, t=0.024, n=14, z=zc)
    for i in range(3):
        a = 2 * math.pi * i / 3
        mb.prim('ico', 4, loc=(0.33 * math.cos(a), 0.33 * math.sin(a), 0.20), sub=1, r=0.055)
    return mb.build()


# 宝石巨人：多宝石拼成的石巨人（stomp）
def _gem_giant():
    P = pal("gem_giant", estr=0.20)
    Q = auto_palette("MAT_giant2", (0.35, 0.62, 0.95), 0.20)
    R = auto_palette("MAT_giant3", (0.95, 0.72, 0.22), 0.20)
    rk = M_rock()
    rk2 = M_rockl()
    mb = MB("gem_giant", P + Q + R + [rk, rk2])
    rock_base(mb, 6, 7, r=0.42, h=0.06)
    for s in (-1, 1):
        mb.prim('cone', 7, loc=(s * 0.13, 0, 0.18), segs=6, r1=0.11, r2=0.09, h=0.24)
        mb.prim('cube', 6, loc=(s * 0.14, -0.03, 0.08), scale=(0.17, 0.22, 0.08))
    mb.prim('cone', 0, loc=(0, 0, 0.46), segs=8, r1=0.19, r2=0.26, h=0.34)
    mb.prim('ico', 3, loc=(0, -0.14, 0.48), sub=1, r=0.085)
    for s in (-1, 1):
        mb.prim('ico', 4, loc=(s * 0.29, 0, 0.60), sub=1, r=0.115)
        mb.prim('cone', 6, loc=(s * 0.34, 0, 0.40), rot=(0, s * 0.12, 0), segs=6,
                r1=0.075, r2=0.065, h=0.28)
        mb.prim('ico', 1, loc=(s * 0.37, -0.02, 0.24), sub=1, r=0.095)
    mb.prim('ico', 2, loc=(0, 0, 0.76), sub=1, r=0.125)
    mb.prim('ico', 5, loc=(0.045, -0.10, 0.78), sub=1, r=0.030)
    mb.prim('ico', 5, loc=(-0.045, -0.10, 0.78), sub=1, r=0.030)
    for i, (px, pz, r) in enumerate([(0.10, 0.72, 0.06), (-0.10, 0.70, 0.055), (0.0, 0.86, 0.05)]):
        spike(mb, 3, r=r, h=0.18, n=4, loc=(px, 0.10, pz), rot=(-0.5, 0, 0))
    return mb.build()


# ============================================================
if __name__ == "__main__":
    one("silver", _silver)
    one("malachite", _malachite)
    one("star_ruby", _star_ruby)
    one("pink_diamond", _pink_diamond)
    one("lapis", _lapis)
    one("peridot", _peridot)
    one("warrior_b", lambda: _warrior("warrior_b", "snow"))
    one("warrior_r", lambda: _warrior("warrior_r", "flame"))
    one("warrior_y", lambda: _warrior("warrior_y", "bolt"))
    one("warrior_e", lambda: _warrior("warrior_e", "wall"))
    one("warrior_d", lambda: _warrior("warrior_d", "eye"))
    one("warrior_p", lambda: _warrior("warrior_p", "mist"))
    one("silver_knight", _silver_knight)
    one("great_malachite", _great_malachite)
    one("volcano", _volcano)
    one("great_pink_diamond", _great_pink_diamond)
    one("bloodstone", _bloodstone)
    one("topaz_sapphire", _topaz_sapphire)
    one("sea_pearl", _sea_pearl)
    one("paraiba", _paraiba)
    one("chalcedony", _chalcedony)
    one("obsidian", _obsidian)
    one("kohinoor", _kohinoor)
    one("monkey_king", _monkey_king)
    one("crown_prince", _crown_prince)
    one("cullinan", _cullinan)
    one("adams_star", _adams_star)
    one("red_coral", _red_coral)
    one("north_sword_eye", _north_sword_eye)
    one("world_tree", _world_tree)
    one("agate", _agate)
    one("dream_shrimp", _dream_shrimp)
    one("burning_stone", _burning_stone)
    one("alexandrite", _alexandrite)
    one("philosophers_stone", _philosophers_stone)
    one("gem_giant", _gem_giant)
    print("ALL DONE")
