模型替换步骤
============
1. 把模型文件放进这个文件夹（gemtd-25d/models/），支持 .glb / .gltf / .tscn
   例如：models/ruby.glb

2. 打开 data/model_manifest.json，把对应键的 null 改成路径：
   "gems": { "ruby": "res://models/ruby.glb", ... }
   （漏写 res:// 前缀也行，会自动补全）

   需要微调时写成对象：
   "ruby": { "path": "res://models/ruby.glb", "scale": 1.0, "y": 0.0 }
   scale = 统一缩放，y = 整体上下偏移（对不齐地面时用）

3. 保存，回 Godot 编辑器（首次会自动导入 .glb 生成 .import），F5 运行即生效。
   填 null / 不填 / 文件不存在 → 自动回退程序化基础模型，不会报错。

模型制作约定
------------
- 1 单位 = 1 格；模型原点放在格子中心、底面贴地（y=0）
- 宝石塔建议整体不超过 1.5 单位高，别挡住视线
- 等级环、Lv 标签、选中圈、血条、飘字是程序挂件，和你的模型互不干扰
- 带动画直接打进 .glb（后续接播放逻辑）
- 材质：Godot 会导入 .glb 里的 PBR 材质；发光效果在 Godot 里把材质的
  emission 打开即可

键位速查
--------
gems    宝石：ruby / sapphire / topaz / emerald / moonstone / amethyst
block   石块（未保留或用作材料的格子）
tiles   地砖：3 款 .glb 列表（tile_a/b/c），按格子哈希混铺；Godot 中顶面 y=0.12、
        烘焙到棋盘时统一下沉 0.12；置空数组 [] 则回退平滑程序化地面
enemies 敌人：grunt runner armored flyer stealth brute swarm
        shielder imp ghost titan boss boss2 boss3（见 data/waves.json）
combos  合成变身：按配方 id（见 data/combo_recipes.json，36 条全部已配模型，
        文件在 models/combos/<配方id>.glb，manifest 已自动登记）
fx      特效预制（.tscn）：beam / ring / burst / hit / vortex / zap


当前资源
--------
生成器 docs/forge.py 输出 6 种基础宝石、36 种合成形态、14 种敌人，
另含 block.glb、valley.glb 与三种地砖。贤者之石是升阶效果，模型用于图鉴。
Prism / Orbit 为浮动节点。LFoot / RFoot、ArmL / ArmR、LWing / RWing
等节点由游戏按名称做轻量动画。若更换 GLB，应当重新渲染 art/atlas.png。
原 Blender 脚本作为历史参考保留，执行旧脚本会覆盖新模型。
