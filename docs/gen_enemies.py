# -*- coding: utf-8 -*-
"""gemtd-25d 敌人（enemies）模型生成 —— headless Blender

14 种敌人各一个专属造型，造型语义 = data/waves.json 里的能力（飞行 / 隐身 /
重甲 / 魔盾 / 狂暴 / 虫群 / 巨怪 / BOSS）。配色取自 waves.json 的 color。

约定
----
* 1 单位 = 1 格；底面贴地（y=0）、XY 居中（由 gemlib.export 统一处理）
* **正面朝 Blender -Y**（导出后 = Godot +Z），因为 main3d 用
  `rotation.y = atan2(dir.x, dir.y)` 让敌人面朝移动方向
* 飞行怪同样底面贴地建模，悬空高度由游戏侧 root.position.y 决定
* 眼睛/核心用发光材质，保证在暗棋盘上能读出「朝向」和「这是个怪」

用法：blender -b --python docs/gen_enemies.py
"""
import bpy, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from gemlib import *  # noqa

OUT = os.path.join(os.path.dirname(HERE), "models", "enemies")
os.makedirs(OUT, exist_ok=True)

# 敌人配色（与 data/waves.json 的 color 一致）
EC = {
    "grunt":    (0.55, 0.58, 0.62),
    "runner":   (0.95, 0.45, 0.15),
    "armored":  (0.40, 0.45, 0.50),
    "flyer":    (0.30, 0.75, 0.95),
    "stealth":  (0.50, 0.30, 0.55),
    "brute":    (0.80, 0.40, 0.20),
    "swarm":    (0.50, 0.70, 0.30),
    "shielder": (0.35, 0.40, 0.85),
    "imp":      (0.90, 0.25, 0.25),
    "ghost":    (0.60, 0.75, 0.90),
    "titan":    (0.45, 0.35, 0.30),
    "boss":     (0.85, 0.15, 0.15),
    "boss2":    (0.70, 0.20, 0.50),
    "boss3":    (0.90, 0.10, 0.10),
}

EYE = (1.0, 0.85, 0.25)
EYE_RED = (1.0, 0.25, 0.15)
BONE = (0.85, 0.80, 0.68)


# ============================================================
# 辅助
# ============================================================
def matset(key, estr=0.06, rough=0.55, metallic=0.1):
    """三色调身体材质：[暗, 中, 亮]"""
    c = EC[key]
    d, l = darken(c, 0.45), lighten(c, 0.35)
    return [
        pbr("MAT_%s_D" % key, d, metallic, rough + 0.10, d, estr * 0.4),
        pbr("MAT_%s_M" % key, c, metallic, rough,        c, estr),
        pbr("MAT_%s_L" % key, l, metallic, rough - 0.10, l, estr * 1.4),
    ]


def loftz(mb, prof, m=0, n=8, sx=1.0, sy=1.0, smooth=False, m_alt=None):
    """自下而上放样：prof = [(半径, 高度, y偏移)]"""
    rings = []
    for (r, z, dy) in prof:
        rings.append([mb.vert(p) for p in ring(r, z, n, 0.0, sx, sy, 0.0, dy)])
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(n):
            j = (i + 1) % n
            mm = m if (m_alt is None or (i + k) % 2 == 0) else m_alt
            mb.face([a[i], a[j], b[j], b[i]], mm, smooth)
    mb.face(list(reversed(rings[0])), m, smooth)
    mb.face(rings[-1], m, smooth)


def eyes(mb, m, z, fy, dx=0.06, r=0.03, sub=1):
    """一对发光眼，位于正面（Blender -Y）"""
    for s in (-1, 1):
        mb.prim('ico', m, loc=(s * dx, -fy, z), sub=sub, r=r)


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
# 14 种敌人
# ============================================================

# ---- 苦工：矿工头盔 + 头灯 + 背矿袋的小个子 ----
def _grunt():
    P = matset("grunt")
    eye = glow("MAT_Eye", EYE, 1.6)
    wood = stone("MAT_Sack", (0.36, 0.24, 0.13), 0.85)
    lamp = glow("MAT_Lamp", (1.0, 0.92, 0.55), 2.2)
    mb = MB("grunt", P + [eye, wood, lamp])
    for s in (-1, 1):
        mb.prim('cone', 0, loc=(s * 0.09, 0.0, 0.10), segs=6, r1=0.075, r2=0.06, h=0.20)
        mb.prim('cone', 0, loc=(s * 0.24, -0.02, 0.36), rot=(0.2, s * 0.25, 0),
                segs=6, r1=0.055, r2=0.045, h=0.26)
        mb.prim('cone', 0, loc=(s * 0.17, -0.02, 0.64), rot=(0, s * 1.2, 0),
                segs=5, r1=0.04, r2=0.0, h=0.10)
    loftz(mb, [(0.19, 0.18, 0.0), (0.21, 0.34, -0.01), (0.17, 0.50, -0.02)], 1, n=8, sy=0.85)
    mb.prim('sphere', 1, loc=(0, -0.03, 0.63), u=10, v=6, r=0.155)
    mb.prim('sphere', 2, loc=(0, -0.03, 0.70), u=10, v=5, r=0.168, scale=(1.0, 1.0, 0.55))
    mb.prim('cone', 2, loc=(0, -0.03, 0.70), segs=10, r1=0.205, r2=0.205, h=0.02)
    mb.prim('ico', 5, loc=(0, -0.20, 0.71), sub=1, r=0.036)
    mb.prim('ico', 4, loc=(0, 0.17, 0.42), sub=1, r=0.125, scale=(1.0, 0.8, 1.1))
    eyes(mb, 3, 0.63, 0.178, dx=0.06, r=0.03)
    return mb.build()


# ---- 疾行怪：前倾冲刺 + 背鳍 + 喙 ----
def _runner():
    P = matset("runner")
    eye = glow("MAT_Eye", EYE, 1.6)
    mb = MB("runner", P + [eye])
    for s in (-1, 1):
        mb.prim('cone', 0, loc=(s * 0.08, 0.03, 0.12), rot=(-0.5, 0, 0),
                segs=6, r1=0.06, r2=0.035, h=0.26)
        mb.prim('cone', 0, loc=(s * 0.19, 0.08, 0.42), rot=(-0.9, s * 0.2, 0),
                segs=5, r1=0.045, r2=0.02, h=0.24)
    loftz(mb, [(0.12, 0.20, 0.08), (0.19, 0.34, 0.02), (0.17, 0.48, -0.06), (0.11, 0.58, -0.12)],
          1, n=8, sy=1.25)
    mb.prim('sphere', 1, loc=(0, -0.20, 0.62), u=10, v=6, r=0.13, scale=(1.0, 1.25, 0.95))
    mb.prim('cone', 2, loc=(0, -0.34, 0.62), rot=(1.5708, 0, 0), segs=5, r1=0.05, r2=0.0, h=0.14)
    for i, (y, z, k) in enumerate([(0.10, 0.50, 1.0), (0.06, 0.36, 0.85), (0.12, 0.24, 0.7)]):
        mb.prim('cone', 2 if i == 0 else 1, loc=(0, y, z), rot=(-0.9, 0, 0),
                segs=4, r1=0.05 * k, r2=0.0, h=0.26 * k)
    eyes(mb, 3, 0.65, 0.33, dx=0.07, r=0.028)
    return mb.build()


# ---- 重甲怪：全身板甲 + 发光面甲缝 ----
def _armored():
    P = matset("armored", rough=0.40, metallic=0.75)
    eye = glow("MAT_Visor", (1.0, 0.45, 0.15), 1.9)
    mb = MB("armored", P + [eye])
    for s in (-1, 1):
        mb.prim('cube', 0, loc=(s * 0.11, 0.0, 0.13), scale=(0.13, 0.15, 0.26))
        mb.prim('cone', 2, loc=(s * 0.30, 0.0, 0.68), rot=(0, s * 0.5, 0),
                segs=6, r1=0.14, r2=0.05, h=0.16)
        mb.prim('cube', 0, loc=(s * 0.31, -0.02, 0.42), scale=(0.11, 0.12, 0.34))
    mb.prim('cube', 1, loc=(0, 0.0, 0.48), scale=(0.44, 0.30, 0.44))
    mb.prim('cube', 2, loc=(0, -0.16, 0.50), scale=(0.26, 0.05, 0.26))
    mb.prim('cube', 1, loc=(0, -0.01, 0.80), scale=(0.26, 0.26, 0.24))
    mb.prim('cone', 2, loc=(0, -0.01, 0.96), rot=(0, 0, 0.785), segs=4, r1=0.13, r2=0.0, h=0.12)
    mb.prim('cube', 3, loc=(0, -0.145, 0.80), scale=(0.18, 0.02, 0.045))
    return mb.build()


# ---- 飞行怪：后掠翼 + 尾羽 ----
def _flyer():
    P = matset("flyer")
    eye = glow("MAT_Eye", EYE, 1.6)
    mb = MB("flyer", P + [eye])
    mb.prim('sphere', 1, loc=(0, 0.02, 0.22), u=10, v=6, r=0.17, scale=(0.9, 1.5, 0.85))
    mb.prim('sphere', 1, loc=(0, -0.22, 0.30), u=10, v=6, r=0.125)
    mb.prim('cone', 2, loc=(0, -0.36, 0.29), rot=(1.5708, 0, 0), segs=5, r1=0.045, r2=0.0, h=0.12)
    for s in (-1, 1):
        mb.prim('cube', 2, loc=(s * 0.24, 0.05, 0.28), rot=(0.0, s * -0.35, s * 0.30),
                scale=(0.38, 0.22, 0.035))
        mb.prim('cone', 1, loc=(s * 0.44, 0.12, 0.36), rot=(-0.5, s * 1.2, 0),
                segs=4, r1=0.06, r2=0.0, h=0.20)
    mb.prim('cone', 0, loc=(0, 0.34, 0.20), rot=(-1.5708, 0, 0), segs=5, r1=0.08, r2=0.0, h=0.28)
    eyes(mb, 3, 0.33, 0.33, dx=0.06, r=0.026)
    return mb.build()


# ---- 隐身怪：兜帽斗篷 + 暗面 + 冷光眼 ----
def _stealth():
    P = matset("stealth")
    eye = glow("MAT_Eye", (0.75, 1.0, 0.95), 2.0)
    void = pbr("MAT_Void", (0.02, 0.01, 0.04), 0.0, 0.9)
    mb = MB("stealth", P + [eye, void])
    loftz(mb, [(0.27, 0.0, 0.02), (0.22, 0.30, 0.01), (0.16, 0.58, 0.0), (0.13, 0.70, -0.01)],
          0, n=8, sy=1.1)
    mb.prim('sphere', 1, loc=(0, -0.02, 0.80), u=10, v=6, r=0.18, scale=(1.0, 1.1, 1.0))
    mb.prim('cone', 1, loc=(0, 0.10, 0.92), rot=(-0.7, 0, 0), segs=5, r1=0.10, r2=0.0, h=0.20)
    mb.prim('sphere', 4, loc=(0, -0.12, 0.79), u=8, v=5, r=0.125, scale=(1.0, 0.7, 0.95))
    eyes(mb, 3, 0.80, 0.20, dx=0.055, r=0.028)
    for i in range(5):
        a = 2 * math.pi * i / 5 + 0.3
        mb.prim('cone', 0, loc=(0.24 * math.cos(a), 0.02 + 0.26 * math.sin(a), 0.06),
                rot=(math.pi, 0, 0), segs=4, r1=0.07, r2=0.0, h=0.10)
    for s in (-1, 1):
        mb.prim('cone', 0, loc=(s * 0.20, -0.08, 0.50), rot=(0.9, s * 0.3, 0),
                segs=5, r1=0.06, r2=0.03, h=0.20)
    return mb.build()


# ---- 狂暴怪：宽肩 + 骨角 + 红眼 ----
def _brute():
    P = matset("brute")
    eye = glow("MAT_Eye", EYE_RED, 2.0)
    bone = stone("MAT_Bone", BONE, 0.6)
    mb = MB("brute", P + [eye, bone])
    for s in (-1, 1):
        mb.prim('cone', 0, loc=(s * 0.13, 0.0, 0.14), segs=6, r1=0.11, r2=0.09, h=0.28)
        mb.prim('sphere', 2, loc=(s * 0.33, -0.03, 0.72), u=8, v=5, r=0.14)
        mb.prim('cone', 1, loc=(s * 0.40, -0.06, 0.50), rot=(0.15, s * 0.15, 0),
                segs=6, r1=0.085, r2=0.10, h=0.36)
        mb.prim('ico', 0, loc=(s * 0.43, -0.10, 0.30), sub=1, r=0.115)
        mb.prim('cone', 4, loc=(s * 0.16, -0.10, 0.92), rot=(0.5, s * 0.5, 0),
                segs=5, r1=0.05, r2=0.0, h=0.24)
    loftz(mb, [(0.20, 0.24, 0.0), (0.30, 0.50, -0.02), (0.33, 0.70, -0.04), (0.22, 0.84, -0.05)],
          1, n=8, sy=0.9)
    mb.prim('sphere', 1, loc=(0, -0.14, 0.82), u=10, v=6, r=0.15, scale=(1.05, 1.0, 0.9))
    mb.prim('cube', 0, loc=(0, -0.22, 0.73), scale=(0.20, 0.12, 0.08))
    eyes(mb, 3, 0.85, 0.275, dx=0.06, r=0.03)
    return mb.build()


# ---- 虫群：甲虫（鞘翅 + 六足 + 大颚） ----
def _swarm():
    P = matset("swarm")
    eye = glow("MAT_Eye", EYE_RED, 1.8)
    dark = stone("MAT_Shell", (0.10, 0.14, 0.06), 0.5)
    mb = MB("swarm", P + [eye, dark])
    mb.prim('sphere', 1, loc=(0, 0.04, 0.17), u=10, v=6, r=0.15, scale=(1.0, 1.35, 0.72))
    mb.prim('cube', 4, loc=(0, 0.04, 0.275), scale=(0.015, 0.34, 0.02))
    mb.prim('sphere', 0, loc=(0, -0.17, 0.15), u=8, v=5, r=0.095)
    for s in (-1, 1):
        mb.prim('cone', 4, loc=(s * 0.05, -0.27, 0.13), rot=(1.5708, 0, s * 0.35),
                segs=4, r1=0.03, r2=0.0, h=0.11)
        for y in (-0.08, 0.04, 0.16):
            mb.prim('cone', 4, loc=(s * 0.19, y, 0.08), rot=(0, s * -1.1, 0),
                    segs=4, r1=0.022, r2=0.012, h=0.20)
    eyes(mb, 3, 0.18, 0.245, dx=0.045, r=0.022)
    return mb.build()


# ---- 魔盾怪：长袍 + 正面大型发光魔法盾 ----
def _shielder():
    P = matset("shielder")
    eye = glow("MAT_Eye", (0.6, 0.9, 1.0), 2.0)
    shield = glow("MAT_Shield", (0.12, 0.38, 1.0), 0.7)
    rim = metal("MAT_Rim", (0.75, 0.80, 0.95), 0.15, 0.3)
    mb = MB("shielder", P + [eye, shield, rim])
    loftz(mb, [(0.24, 0.0, 0.0), (0.19, 0.34, 0.0), (0.16, 0.58, 0.0)], 1, n=8)
    mb.prim('sphere', 1, loc=(0, 0.0, 0.70), u=10, v=6, r=0.145)
    mb.prim('cone', 2, loc=(0, 0.04, 0.86), rot=(-0.35, 0, 0), segs=5, r1=0.10, r2=0.0, h=0.18)
    eyes(mb, 3, 0.71, 0.14, dx=0.055, r=0.026)
    mb.prim('cone', 4, loc=(0, -0.30, 0.42), rot=(1.5708, 0, 0), segs=10, r1=0.31, r2=0.31, h=0.035)
    mb.prim('cone', 5, loc=(0, -0.285, 0.42), rot=(1.5708, 0, 0), segs=10, r1=0.345, r2=0.345, h=0.02)
    mb.prim('ico', 2, loc=(0, -0.325, 0.42), sub=1, r=0.075, scale=(1.0, 0.5, 1.0))
    for s in (-1, 1):
        mb.prim('cone', 0, loc=(s * 0.17, -0.16, 0.46), rot=(1.1, s * 0.2, 0),
                segs=5, r1=0.055, r2=0.04, h=0.22)
    return mb.build()


# ---- 小恶魔：蝠翼 + 双角 + 倒刺尾 ----
def _imp():
    P = matset("imp")
    eye = glow("MAT_Eye", EYE, 2.0)
    dark = stone("MAT_Horn", (0.15, 0.08, 0.08), 0.5)
    mb = MB("imp", P + [eye, dark])
    mb.prim('sphere', 1, loc=(0, 0.0, 0.18), u=10, v=6, r=0.13, scale=(1.0, 0.95, 1.15))
    mb.prim('sphere', 1, loc=(0, -0.05, 0.38), u=10, v=6, r=0.125)
    for s in (-1, 1):
        mb.prim('cone', 4, loc=(s * 0.07, -0.04, 0.52), rot=(-0.15, s * 0.35, 0),
                segs=5, r1=0.035, r2=0.0, h=0.15)
        mb.prim('cube', 2, loc=(s * 0.24, 0.04, 0.30), rot=(0.15, s * -0.5, s * 0.35),
                scale=(0.34, 0.03, 0.24))
        mb.prim('cone', 2, loc=(s * 0.40, 0.06, 0.44), rot=(0, s * 0.9, 0),
                segs=4, r1=0.07, r2=0.0, h=0.16)
        mb.prim('cone', 0, loc=(s * 0.07, 0.0, 0.05), segs=5, r1=0.045, r2=0.03, h=0.12)
    mb.prim('cone', 0, loc=(0, 0.18, 0.16), rot=(-1.9, 0, 0), segs=5, r1=0.035, r2=0.012, h=0.26)
    mb.prim('cone', 2, loc=(0, 0.31, 0.10), rot=(-1.2, 0, 0), segs=4, r1=0.05, r2=0.0, h=0.10)
    eyes(mb, 3, 0.40, 0.165, dx=0.05, r=0.024)
    return mb.build()


# ---- 幽灵：半透明圆顶 + 拖尾 + 空洞脸 ----
def _ghost():
    P = matset("ghost", estr=0.30)
    eye = glow("MAT_Eye", (0.2, 0.9, 1.0), 2.2)
    void = pbr("MAT_Void", (0.02, 0.03, 0.06), 0.0, 0.9)
    mb = MB("ghost", P + [eye, void])
    loftz(mb, [(0.05, 0.0, 0.26), (0.11, 0.14, 0.16), (0.19, 0.34, 0.05),
               (0.22, 0.54, 0.0), (0.20, 0.72, 0.0)], 1, n=10, smooth=True)
    mb.prim('sphere', 1, loc=(0, 0.0, 0.78), u=12, v=7, r=0.21, smooth=True)
    mb.prim('sphere', 4, loc=(0, -0.15, 0.78), u=8, v=5, r=0.12, scale=(1.0, 0.6, 0.9))
    eyes(mb, 3, 0.80, 0.215, dx=0.065, r=0.032)
    mb.prim('sphere', 4, loc=(0, -0.20, 0.70), u=6, v=4, r=0.04, scale=(1.2, 0.6, 1.4))
    for s in (-1, 1):
        mb.prim('cone', 2, loc=(s * 0.24, -0.08, 0.58), rot=(1.0, s * 0.6, 0),
                segs=6, r1=0.065, r2=0.03, h=0.24)
    for i, (y, z) in enumerate([(0.28, 0.06), (0.36, 0.16)]):
        mb.prim('cone', 2, loc=(0, y, z), rot=(-1.2, 0, 0), segs=5,
                r1=0.06 - i * 0.015, r2=0.0, h=0.16)
    return mb.build()


# ---- 巨怪：岩石巨像 + 肩部晶簇 + 胸核 ----
def _titan():
    P = matset("titan", rough=0.80)
    eye = glow("MAT_Eye", (1.0, 0.55, 0.15), 2.2)
    core = glow("MAT_Core", (1.0, 0.45, 0.12), 1.8)
    rk = stone("MAT_Rock", (0.20, 0.17, 0.16), 0.9)
    mb = MB("titan", P + [eye, core, rk])
    for s in (-1, 1):
        mb.prim('cube', 0, loc=(s * 0.20, 0.0, 0.20), scale=(0.26, 0.30, 0.40))
        mb.prim('cube', 1, loc=(s * 0.20, -0.02, 0.44), scale=(0.30, 0.34, 0.10))
        mb.prim('ico', 5, loc=(s * 0.40, 0.0, 1.08), sub=1, r=0.18, scale=(1.1, 1.0, 0.8))
        crystal(mb, (5, 5, 5), r=0.09, h=0.22, tip=0.12, n=5,
                loc=(s * 0.42, 0.02, 1.14), rot=(0.1, s * 0.4, 0.0))
        mb.prim('cube', 0, loc=(s * 0.46, -0.04, 0.74), scale=(0.20, 0.26, 0.56))
        mb.prim('ico', 1, loc=(s * 0.48, -0.08, 0.40), sub=1, r=0.17)
    mb.prim('cube', 1, loc=(0, 0.0, 0.78), scale=(0.72, 0.50, 0.62))
    mb.prim('ico', 4, loc=(0, -0.26, 0.82), sub=1, r=0.12, scale=(1.0, 0.45, 1.0))
    mb.prim('cube', 1, loc=(0, -0.06, 1.22), scale=(0.30, 0.30, 0.26))
    mb.prim('cube', 0, loc=(0, -0.06, 1.37), scale=(0.34, 0.34, 0.06))
    eyes(mb, 3, 1.24, 0.215, dx=0.08, r=0.04)
    return mb.build()


# ---- 首领：王冠 + 披风 + 肩刺 + 胸宝石 ----
def _boss():
    P = matset("boss", rough=0.45, metallic=0.30)
    eye = glow("MAT_Eye", (1.0, 0.85, 0.3), 2.2)
    gold = metal("MAT_Gold", (0.95, 0.72, 0.15), 0.15, 0.3)
    gem = gem_palette("MAT_BossGem", (0.30, 0.00, 0.02), (0.85, 0.05, 0.10), (1.0, 0.40, 0.40), 0.6)
    mb = MB("boss", P + [eye, gold] + gem)
    for s in (-1, 1):
        mb.prim('cone', 0, loc=(s * 0.14, 0.0, 0.16), segs=6, r1=0.11, r2=0.09, h=0.32)
        mb.prim('cone', 2, loc=(s * 0.36, 0.0, 0.86), rot=(0, s * 0.7, 0),
                segs=5, r1=0.10, r2=0.0, h=0.26)
        mb.prim('sphere', 0, loc=(s * 0.33, 0.0, 0.76), u=8, v=5, r=0.13)
        mb.prim('cone', 0, loc=(s * 0.42, -0.04, 0.56), rot=(0.2, s * 0.2, 0),
                segs=6, r1=0.08, r2=0.07, h=0.36)
    loftz(mb, [(0.22, 0.28, 0.0), (0.30, 0.56, 0.0), (0.32, 0.78, 0.0), (0.20, 0.92, 0.0)],
          1, n=8, sy=0.85)
    mb.prim('ico', 5, loc=(0, -0.25, 0.70), sub=1, r=0.12, scale=(1.0, 0.45, 1.0))
    mb.prim('sphere', 1, loc=(0, -0.02, 1.06), u=10, v=6, r=0.17)
    band(mb, 4, r=0.165, t=0.035, n=12, z=1.16)
    for i in range(6):
        a = 2 * math.pi * i / 6
        mb.prim('cone', 4, loc=(0.165 * math.cos(a), 0.165 * math.sin(a), 1.25),
                segs=4, r1=0.035, r2=0.0, h=0.12)
    mb.prim('cube', 0, loc=(0, 0.20, 0.56), rot=(0.18, 0, 0), scale=(0.56, 0.04, 0.72))
    eyes(mb, 3, 1.08, 0.18, dx=0.065, r=0.032)
    return mb.build()


# ---- 首领卫士：板甲 + 塔盾 + 头顶光环 + 盔缨 ----
def _boss2():
    P = matset("boss2", rough=0.40, metallic=0.60)
    eye = glow("MAT_Visor", (1.0, 0.5, 0.9), 2.2)
    halo = glow("MAT_Halo", (1.0, 0.45, 0.85), 1.5)
    steel = metal("MAT_Steel", (0.72, 0.74, 0.82), 0.12, 0.3)
    mb = MB("boss2", P + [eye, halo, steel])
    for s in (-1, 1):
        mb.prim('cube', 0, loc=(s * 0.15, 0.0, 0.18), scale=(0.20, 0.24, 0.36))
        mb.prim('cone', 5, loc=(s * 0.36, 0.0, 0.96), rot=(0, s * 0.45, 0),
                segs=6, r1=0.16, r2=0.07, h=0.16)
        mb.prim('cube', 0, loc=(s * 0.40, -0.02, 0.64), scale=(0.14, 0.16, 0.44))
    mb.prim('cube', 1, loc=(0, 0.0, 0.68), scale=(0.60, 0.40, 0.60))
    mb.prim('cube', 5, loc=(0, -0.34, 0.56), scale=(0.52, 0.06, 0.86))
    mb.prim('cube', 2, loc=(0, -0.375, 0.56), scale=(0.38, 0.02, 0.66))
    mb.prim('ico', 3, loc=(0, -0.39, 0.62), sub=1, r=0.09, scale=(1.0, 0.4, 1.0))
    mb.prim('cube', 5, loc=(0, -0.01, 1.08), scale=(0.30, 0.30, 0.28))
    mb.prim('cone', 2, loc=(0, 0.02, 1.30), rot=(-0.5, 0, 0), segs=5, r1=0.09, r2=0.0, h=0.30)
    mb.prim('cube', 3, loc=(0, -0.165, 1.09), scale=(0.22, 0.02, 0.05))
    band(mb, 4, r=0.27, t=0.028, n=16, z=1.46)
    return mb.build()


# ---- 深渊领主：巨角 + 恶魔翼 + 焰冠 + 胸核 + 倒刺尾 ----
def _boss3():
    P = matset("boss3", rough=0.50, metallic=0.20)
    eye = glow("MAT_Eye", (1.0, 0.9, 0.3), 2.4)
    fire = glow("MAT_Fire", (1.0, 0.45, 0.08), 2.0)
    bone = stone("MAT_Bone", BONE, 0.55)
    dark = stone("MAT_Dark", (0.12, 0.05, 0.06), 0.6)
    mb = MB("boss3", P + [eye, fire, bone, dark])
    for s in (-1, 1):
        mb.prim('cone', 0, loc=(s * 0.17, 0.0, 0.20), segs=6, r1=0.13, r2=0.10, h=0.40)
        mb.prim('cone', 5, loc=(s * 0.20, -0.04, 1.30), rot=(0.25, s * 0.75, 0),
                segs=6, r1=0.075, r2=0.05, h=0.30)
        mb.prim('cone', 5, loc=(s * 0.36, -0.10, 1.52), rot=(0.55, s * 0.15, 0),
                segs=6, r1=0.05, r2=0.0, h=0.26)
        mb.prim('sphere', 2, loc=(s * 0.40, 0.0, 0.90), u=8, v=5, r=0.16)
        mb.prim('cone', 0, loc=(s * 0.50, -0.05, 0.66), rot=(0.2, s * 0.2, 0),
                segs=6, r1=0.09, r2=0.10, h=0.44)
        mb.prim('ico', 0, loc=(s * 0.54, -0.10, 0.40), sub=1, r=0.14)
        mb.prim('cube', 6, loc=(s * 0.44, 0.20, 1.04), rot=(0.1, s * -0.55, s * 0.25),
                scale=(0.46, 0.04, 0.40))
        mb.prim('cone', 6, loc=(s * 0.62, 0.22, 1.28), rot=(0, s * 0.8, 0),
                segs=4, r1=0.09, r2=0.0, h=0.26)
        mb.prim('cone', 6, loc=(s * 0.52, 0.24, 0.78), rot=(math.pi, s * 0.3, 0),
                segs=4, r1=0.08, r2=0.0, h=0.20)
    loftz(mb, [(0.26, 0.34, 0.0), (0.36, 0.64, 0.0), (0.38, 0.90, 0.0), (0.24, 1.06, 0.0)],
          1, n=8, sy=0.85)
    mb.prim('ico', 4, loc=(0, -0.30, 0.80), sub=1, r=0.14, scale=(1.0, 0.45, 1.0))
    mb.prim('sphere', 1, loc=(0, -0.03, 1.20), u=10, v=6, r=0.19, scale=(1.0, 1.05, 0.95))
    for i in range(5):
        a = 2 * math.pi * i / 5 + 0.3
        mb.prim('cone', 4, loc=(0.13 * math.cos(a), 0.13 * math.sin(a) - 0.03, 1.42),
                segs=4, r1=0.05, r2=0.0, h=0.20)
    mb.prim('cone', 0, loc=(0, 0.30, 0.42), rot=(-1.3, 0, 0), segs=6, r1=0.09, r2=0.03, h=0.50)
    mb.prim('cone', 4, loc=(0, 0.56, 0.52), rot=(-0.9, 0, 0), segs=4, r1=0.07, r2=0.0, h=0.18)
    eyes(mb, 3, 1.22, 0.22, dx=0.07, r=0.035)
    return mb.build()


# ============================================================
if __name__ == "__main__":
    one("grunt", _grunt)
    one("runner", _runner)
    one("armored", _armored)
    one("flyer", _flyer)
    one("stealth", _stealth)
    one("brute", _brute)
    one("swarm", _swarm)
    one("shielder", _shielder)
    one("imp", _imp)
    one("ghost", _ghost)
    one("titan", _titan, 1.05)
    one("boss", _boss, 1.12)
    one("boss2", _boss2, 1.12)
    one("boss3", _boss3, 1.10)
    print("ALL DONE")
