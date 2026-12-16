extends SceneTree
## 框架版冒烟测试：放置→保留→出波→攻击→合成→祭坛配方→锤子
## 运行：Godot_v4.3 --headless --path <项目> --script tests/test_slice.gd -- --qa

func _init():
	call_deferred("_run")

func _run():
	var ps: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: Node = ps.instantiate()
	root.add_child(main)
	main.muted=true
	# 1) 初始数据与 2D 版一致
	assert(int(main.map_data["mine_hp"]) == 1000, "mine_hp not 1000")
	assert(main.combo_recipes.size() == 36, "expected 36 combo recipes, got %d" % main.combo_recipes.size())
	assert(main.phase == "place" and main.draft.size() == 5, "draft should be 5")
	print("init OK: gold=", main.gold, " draft=", main.draft.size(), " recipes=", main.combo_recipes.size())
	# 2) 放置 5 颗：优先贴着路径放（保证塔能打怪）
	var path_list: Array[Vector2i] = main.map_path()
	var placed := 0
	for pc in path_list:
		if placed >= 5: break
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			if placed >= 5: break
			var c: Vector2i = pc + d
			if not main.grid.in_bounds(c) or main.grid.is_blocked(c): continue
			var before: int = main.placed_gems.size()
			main.place_draft_at(c)
			if main.placed_gems.size() > before: placed += 1
	if placed < 5:
		for y in range(main.grid.rows):
			for x in range(main.grid.cols):
				if placed >= 5: break
				var c2 := Vector2i(x, y)
				if main.grid.is_blocked(c2): continue
				var before2: int = main.placed_gems.size()
				main.place_draft_at(c2)
				if main.placed_gems.size() > before2: placed += 1
			if placed >= 5: break
	assert(placed == 5, "could not place 5 gems, got %d" % placed)
	assert(main.phase == "select", "phase should be select, got " + main.phase)
	print("place OK: gems=", main.placed_gems.size())
	# 3) 保留一颗有伤害的宝石 → 其余变石块 → 自动开波（或祭坛）
	var keep: Variant = null
	for g in main.placed_gems:
		if float(main.gems_data[g["type"]]["base"]["dmg"]) > 0.0:
			keep = g; break
	if keep == null: keep = main.placed_gems[0]
	main.confirm_keep(keep)
	if main.altar_open:
		main.on_altar_skip()
	assert(main.phase == "wave" and main.wave == 1, "wave 1 should start")
	assert(main.blocks.size() == 4, "4 gems should become blocks, got %d" % main.blocks.size())
	print("keep OK: blocks=", main.blocks.size(), " msg=", main.msg)
	# 4) 跑波：出怪、移动、攻击结算
	var guard := 0
	while main.wave_active and guard < 4000:
		main._process(0.016 * 10)
		guard += 1
	print("sim OK: spawned=", main.stat_spawned, " kills=", main.stat_kills,
		" dmg=", int(main.stat_damage), " remain=", main.enemies.size(),
		" mine=", main.mine_hp, " gold=", main.gold)
	assert(main.stat_spawned > 0, "no enemies spawned")
	assert(main.stat_damage > 0.0, "gems dealt no damage")
	# 5) 锤子
	main.restart()
	main._process(0.016)   # 进一轮主循环
	var c0 := Vector2i(15, 15)
	main.grid.set_block(c0, true)
	main._make_block(c0)
	var g0: int = main.gold
	main.hammer_smash(c0)
	assert(not main.blocks.has(c0) and main.gold == g0 - 15, "hammer smash failed")
	print("hammer OK: -15 gold, block removed")
	# 6) 普通合成：两颗同级红宝石相邻 → 升一级；4连通 → 升2级
	var g1 := {"type": "ruby", "lv": 1, "cell": Vector2i(2, 2), "cd": 0.0}
	var g2 := {"type": "ruby", "lv": 1, "cell": Vector2i(3, 2), "cd": 0.0}
	main.grid.set_block(g1["cell"], true); main.grid.set_block(g2["cell"], true)
	main._add_gem_visual(g1); main._add_gem_visual(g2)
	main.placed_gems.append(g1); main.placed_gems.append(g2)
	assert(main.try_merge(g1, g2), "merge failed")
	assert(int(g2["lv"]) == 2, "level not raised: %d" % int(g2["lv"]))
	assert(main.blocks.has(g1["cell"]), "consumed gem should become block")
	print("merge OK: ruby Lv", g2["lv"])
	# 7) 祭坛配方：3 颗蓝宝石 Lv1 → 蓝宝石战士
	main.restart()
	var trio: Array = []
	for i in 3:
		var sg := {"type": "sapphire", "lv": 1, "cell": Vector2i(10 + i, 10), "cd": 0.0}
		main.grid.set_block(sg["cell"], true)
		main._add_gem_visual(sg)
		main.placed_gems.append(sg)
		trio.append(sg)
	main.scan_altar()
	var found: Variant = null
	for opt in main.altar_options:
		if String(opt["recipe"]["id"]) == "warrior_b": found = opt
	assert(found != null, "warrior_b recipe not detected by altar scan")
	main.execute_combo(found)
	var warrior: Variant = null
	for g in main.placed_gems:
		if g.has("cid") and String(g["cid"]) == "warrior_b": warrior = g
	assert(warrior != null, "warrior not created")
	assert(main.combo_used_this_wave, "combo_used_this_wave should be set")
	print("altar OK: warrior_b Lv", warrior["lv"])
	# 8) 战士晋升：战士 + 同色 Lv3 宝石（战士在 (10,10)，材料需相邻）
	var mat := {"type": "sapphire", "lv": 3, "cell": Vector2i(9, 10), "cd": 0.0}
	main.grid.set_block(mat["cell"], true)
	main._add_gem_visual(mat)
	main.placed_gems.append(mat)
	assert(main.try_merge(warrior, mat), "warrior promote failed")
	assert(int(warrior["lv"]) == 2, "warrior level should be 2")
	print("promote OK: warrior_b Lv2")
	# 9) 配方进度统计（右侧面板逻辑）
	var miss: int = main.recipe_missing(main.combo_by_id["silver"])
	assert(miss < 99, "recipe_missing broken for silver")
	print("recipe_missing OK: silver missing=", miss)
	print("PASS")
	await process_frame
	await process_frame
	quit(0)
