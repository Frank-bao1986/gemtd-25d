# -*- coding: utf-8 -*-
"""gemtd-25d 基础模型生成（headless Blender）

产出：models/{ruby,sapphire,topaz,emerald,moonstone,amethyst}.glb + tile_a/b/c.glb
约定（models/README.txt）：1 单位 = 1 格；模型原点放在格子中心、底面贴地；
      宝石塔整体不超过 1.5 单位高；地砖顶面放 z=0、向下厚 0.12。
造型参考 docs/refs/ 的经典 Gem TD：刻面对比强烈、色彩饱和、镶嵌底座。

用法：blender -b --python docs/gen_models.py
"""
import bpy, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from gemlib import *  # noqa

OUT = os.path.join(os.path.dirname(HERE), "models")

# ------------------------------------------------------------
# 配色：三色调（暗 / 中 / 亮）。中间色与 data/gems.json 的 color 同色相，
#       暗部压深、亮部提亮，保证刻面在引擎的单一平行光下仍有明确对比。
# ------------------------------------------------------------
PAL = {
    "ruby":      ((0.25, 0.00, 0.02), (0.62, 0.02, 0.06), (0.95, 0.16, 0.20)),
    "sapphire":  ((0.00, 0.04, 0.33), (0.04, 0.18, 0.75), (0.22, 0.48, 1.00)),
    "topaz":     ((0.45, 0.17, 0.00), (0.88, 0.48, 0.02), (1.00, 0.72, 0.18)),
    "emerald":   ((0.00, 0.20, 0.07), (0.02, 0.52, 0.17), (0.18, 0.82, 0.36)),
    "moonstone": ((0.36, 0.46, 0.68), (0.68, 0.78, 0.98), (0.94, 0.97, 1.00)),
    "amethyst":  ((0.16, 0.02, 0.32), (0.45, 0.10, 0.78), (0.72, 0.38, 1.00)),
}

GOLD = (0.95, 0.72, 0.15)
SILVER = (0.86, 0.90, 0.96)
ROCK = (0.16, 0.15, 0.20)
ROCK_L = (0.26, 0.25, 0.32)


def pal(cid, estr=0.18):
    d, m, l = PAL[cid]
    return gem_palette("MAT_" + cid, d, m, l, estr)


def one(name, builder, scale=1.0):
    fresh_scene()
    ob = builder()
    if scale != 1.0:
        for v in ob.data.vertices:
            v.co.x *= scale
            v.co.y *= scale
            v.co.z *= scale
        ob.data.update()
    export(ob, os.path.join(OUT, name + ".glb"))


# ============================================================
# 6 颗宝石
# ============================================================

# ---- 红宝石：圆形明亮式切工 + 黄金四爪镶嵌 ----
def _ruby():
    P = pal("ruby")
    g = metal("MAT_Gold", GOLD)
    mb = MB("ruby", P + [g])
    z = plinth(mb, 3, r=0.30, h=0.10, n=8, taper=0.80)
    band(mb, 3, r=0.31, t=0.035, n=16, z=z - 0.02)
    prongs(mb, 3, r=0.325, n=4, h=0.22, w=0.05, z0=z - 0.04, lean=0.10)
    brilliant(mb, (0, 1, 2), R=0.34, crown=0.24, girdle=0.04, pav=0.17, n=8, z0=z + 0.12)
    return mb.build()


# ---- 蓝宝石：垫形（椭圆）明亮式 + 白金镶嵌 ----
def _sapphire():
    P = pal("sapphire")
    s = metal("MAT_Silver", SILVER)
    mb = MB("sapphire", P + [s])
    z = plinth(mb, 3, r=0.30, h=0.10, n=8, taper=0.80, sx=1.12, sy=0.92)
    band(mb, 3, r=0.31, t=0.032, n=16, z=z - 0.02, sx=1.12, sy=0.92)
    prongs(mb, 3, r=0.325, n=4, h=0.22, w=0.048, z0=z - 0.04, lean=0.10, sx=1.12, sy=0.92)
    brilliant(mb, (0, 1, 2), R=0.33, crown=0.23, girdle=0.04, pav=0.17, n=8,
              sx=1.14, sy=0.92, z0=z + 0.12)
    return mb.build()


# ---- 黄玉：六方柱晶簇 + 岩石基座 ----
def _topaz():
    P = pal("topaz")
    rk = stone("MAT_Rock", ROCK)
    rk2 = stone("MAT_RockL", ROCK_L)
    mb = MB("topaz", P + [rk, rk2])
    plinth(mb, 3, r=0.37, h=0.09, n=7, taper=0.84)
    mb.prim('cone', 4, loc=(0.20, -0.16, 0.05), rot=(0.3, 0.2, 0.6), segs=5, r1=0.10, r2=0.06, h=0.10)
    mb.prim('cone', 4, loc=(-0.22, 0.12, 0.05), rot=(-0.2, 0.3, 1.9), segs=5, r1=0.09, r2=0.05, h=0.09)
    crystal(mb, (0, 1, 2), r=0.20, h=0.50, tip=0.20, n=6, loc=(0.0, 0.0, 0.06), phase=0.2)
    crystal(mb, (0, 1, 2), r=0.13, h=0.30, tip=0.14, n=6,
            loc=(0.17, 0.10, 0.07), rot=(0.22, 0.30, 0.4), phase=0.7)
    crystal(mb, (0, 1, 2), r=0.11, h=0.22, tip=0.12, n=6,
            loc=(-0.16, -0.11, 0.07), rot=(-0.28, -0.22, 1.1), phase=1.3)
    crystal(mb, (0, 1, 2), r=0.08, h=0.15, tip=0.09, n=6,
            loc=(-0.06, 0.20, 0.07), rot=(0.40, -0.10, 2.0), phase=0.3)
    return mb.build()


# ---- 翡翠：祖母绿阶梯切工 + 黄金包角镶嵌 ----
def _emerald():
    P = pal("emerald")
    g = metal("MAT_Gold", GOLD)
    mb = MB("emerald", P + [g])
    z = plinth(mb, 3, r=0.32, h=0.10, n=8, taper=0.80, sx=1.18, sy=0.90)
    band(mb, 3, r=0.33, t=0.030, n=16, z=z - 0.02, sx=1.16, sy=0.88)
    prongs(mb, 3, r=0.34, n=4, h=0.22, w=0.05, z0=z - 0.04, lean=0.08,
           phase=math.pi / 4, sx=1.16, sy=0.88)
    step_cut(mb, (0, 1, 2), w=0.58, h=0.42, c=0.11, z0=z + 0.12, girdle=0.04,
             tiers=((1.0, 0.0), (0.84, 0.07), (0.68, 0.13), (0.50, 0.18)), pav=0.17)
    return mb.build()


# ---- 月光石：弧面蛋面 + 银质包边 + 星芒 ----
def _moonstone():
    P = pal("moonstone", estr=0.45)
    s = metal("MAT_Silver", SILVER)
    mb = MB("moonstone", P + [s])
    z = plinth(mb, 3, r=0.36, h=0.08, n=12, taper=0.88)
    band(mb, 3, r=0.335, t=0.040, n=18, z=z + 0.01)
    cabochon(mb, (0, 1, 2), R=0.32, H=0.28, n=18, base_h=0.07, z0=z)
    # 蛋面上的六芒星（星彩效应）
    star(mb, 2, r1=0.20, r2=0.05, h=0.015, n=6, z0=z + 0.07 + 0.262)
    return mb.build()


# ---- 紫水晶：多晶簇 + 岩石基座 ----
def _amethyst():
    P = pal("amethyst")
    rk = stone("MAT_Rock", ROCK)
    rk2 = stone("MAT_RockL", ROCK_L)
    mb = MB("amethyst", P + [rk, rk2])
    plinth(mb, 3, r=0.38, h=0.08, n=7, taper=0.84)
    mb.prim('cone', 4, loc=(0.22, 0.14, 0.04), rot=(-0.3, 0.2, 0.9), segs=5, r1=0.10, r2=0.06, h=0.09)
    mb.prim('cone', 4, loc=(-0.20, -0.18, 0.04), rot=(0.2, -0.3, 2.4), segs=5, r1=0.09, r2=0.05, h=0.09)
    crystal(mb, (0, 1, 2), r=0.19, h=0.52, tip=0.20, n=6, loc=(0.02, -0.02, 0.05), phase=0.5)
    crystal(mb, (0, 1, 2), r=0.14, h=0.36, tip=0.16, n=6,
            loc=(0.18, 0.06, 0.05), rot=(0.20, 0.34, 0.3), phase=0.9)
    crystal(mb, (0, 1, 2), r=0.12, h=0.28, tip=0.14, n=6,
            loc=(-0.17, 0.08, 0.05), rot=(0.12, -0.36, 1.4), phase=0.2)
    crystal(mb, (0, 1, 2), r=0.10, h=0.20, tip=0.11, n=6,
            loc=(-0.05, -0.19, 0.05), rot=(-0.38, -0.06, 2.2), phase=1.1)
    crystal(mb, (0, 1, 2), r=0.08, h=0.14, tip=0.08, n=6,
            loc=(0.10, -0.18, 0.05), rot=(-0.30, 0.26, 0.6), phase=0.4)
    return mb.build()


# ============================================================
# 地砖（顶面 z=0，向下厚 0.12，0.92 × 0.92）
# 注意：游戏侧只取地砖的「几何」，颜色由引擎统一染成近白 + 染色覆盖层，
#       所以这里只做几何变化（倒角 / 磨损 / 裂缝 / 内嵌边框）。
# ============================================================
TILE_T = 0.12
TILE_H = 0.46   # 半边长 0.92/2


def _tile(name, chamfer=0.02, wear=0.0, crack=None, panel=False, chip=None, n=6):
    mat = stone("MAT_TileStone", (0.9, 0.9, 0.9), rough=0.9)
    mb = MB(name, [mat])
    a = TILE_H - chamfer
    top = [[None] * (n + 1) for _ in range(n + 1)]
    for ix in range(n + 1):
        for iy in range(n + 1):
            x = -a + 2 * a * ix / n
            y = -a + 2 * a * iy / n
            z = 0.0
            # 中心磨损下沉
            if wear > 0.0:
                d = math.hypot(x, y) / a
                if d < 0.75:
                    z -= wear * (1.0 - (d / 0.75) ** 2)
            # 裂缝：沿一条线段压出 V 形沟
            if crack is not None:
                (x0, y0), (x1, y1), depth, width = crack
                dx, dy = x1 - x0, y1 - y0
                L = math.hypot(dx, dy)
                t = max(0.0, min(1.0, ((x - x0) * dx + (y - y0) * dy) / (L * L)))
                dist = math.hypot(x - (x0 + t * dx), y - (y0 + t * dy))
                if dist < width:
                    z -= depth * (1.0 - dist / width)
            top[ix][iy] = mb.vert((x, y, z))
    # 顶面网格
    for ix in range(n):
        for iy in range(n):
            mb.face([top[ix][iy], top[ix + 1][iy], top[ix + 1][iy + 1], top[ix][iy + 1]], 0)
    # 顶面边界（逆时针，与 square_ring 同序）
    bnd = []
    for iy in range(n):
        bnd.append(top[n][iy])
    for ix in range(n, 0, -1):
        bnd.append(top[ix][n])
    for iy in range(n, 0, -1):
        bnd.append(top[0][iy])
    for ix in range(n):
        bnd.append(top[ix][0])
    # 倒角环 + 侧壁 + 底环
    r_mid = [mb.vert(p) for p in square_ring(TILE_H, n, -chamfer)]
    r_bot = [mb.vert(p) for p in square_ring(TILE_H, n, -TILE_T)]
    for i in range(4 * n):
        j = (i + 1) % (4 * n)
        mb.face([r_mid[i], r_mid[j], bnd[j], bnd[i]], 0)
        mb.face([r_bot[i], r_bot[j], r_mid[j], r_mid[i]], 0)
    mb.face(list(reversed(r_bot)), 0)
    # 内嵌边框：顶面外圈压一圈浅槽
    if panel:
        pass  # 边框由 chamfer 变体承担，避免顶面网格被破坏
    ob = mb.build()
    return ob


# ============================================================
if __name__ == "__main__":
    # scale：让宝石撑满格子（等级环半径 0.5~0.56，宝石半径控制在 0.45 以内、高 <=0.9）
    one("ruby", _ruby, 1.22)
    one("sapphire", _sapphire, 1.12)
    one("topaz", _topaz, 1.10)
    one("emerald", _emerald, 1.02)
    one("moonstone", _moonstone, 1.14)
    one("amethyst", _amethyst, 1.08)

    # 地砖三款：倒角大小 / 中心磨损 / 裂缝方向各不相同
    fresh_scene()
    export(_tile("tile_a", chamfer=0.030, wear=0.018), os.path.join(OUT, "tile_a.glb"))
    fresh_scene()
    export(_tile("tile_b", chamfer=0.036, wear=0.024,
                 crack=((-0.32, -0.36), (0.28, 0.38), 0.034, 0.095)), os.path.join(OUT, "tile_b.glb"))
    fresh_scene()
    export(_tile("tile_c", chamfer=0.024, wear=0.012,
                 crack=((0.36, -0.30), (-0.22, 0.12), 0.028, 0.085)), os.path.join(OUT, "tile_c.glb"))
    print("ALL DONE")
