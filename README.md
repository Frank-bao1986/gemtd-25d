# 宝石 TD 2.5D · 幽晶矿谷

一款中文 2.5D 迷宫塔防游戏，使用 Godot 4.3 开发。每波放置五颗宝石，保留一座塔，利用剩余石块延长地面路线。通过相邻合并、战士晋升和 36 条祭坛配方，守住 60 波进攻。

![第 46 波攻击特效，使用游戏内预设测试阵容](docs/screens/Combat.png)

新版以手绘风格的林地为战场，强调宝石的切面、铠甲的轮廓和法术的颜色。红宝石抛出火弧，青金石的电弧会在敌人间跳跃，月光石划出弯曲的星芒。滚轮拉近可以看清分叉、碎冰与命中火星。布阵时石路会随障碍物改道，开战后网格变淡。

[棋盘](docs/screens/Board.png) · [全套模型](art/atlas.png) · [怪物图鉴](docs/screens/Bestiary.png) · [进阶配方](docs/screens/Recipes.png)

## 运行游戏

用编辑器导入本目录的 `project.godot`，等待 GLB、声音和字体导入完成，按 F5。运行无需 Python、Blender 或联网。

- [操作与策略](docs/开始游戏.txt)
- [原有机制与这次修改](docs/改版说明.md)
- [成品配方和数值表](docs/塔与配方.md)
- [验证方式和结果](docs/验证.md)
- [模型替换说明](models/README.txt)

Windows 导出使用 4.3.stable 的 x86_64 发布模板。安装与编辑器版本相同的导出模板后，选择 Windows Desktop 预设。输出的可执行文件和同名 PCK 应放在同一目录，分发时一起附上引擎与字体许可。

## 模型与资源

当前模型生成器为 `docs/forge.py`。图鉴和手牌使用 GLB 渲染生成的 `art/atlas.png`。历史 Blender 脚本仅用于参考，执行时会覆盖同名模型。详细步骤见[改版说明](docs/改版说明.md)。
