extends SceneTree
## 视觉验证：沿路摆满 6 种宝石 + 若干合成塔，开波让怪进场，
## 从「默认视角」和「近景」各截一张，检查模型美观度与接地/比例是否正确。

func _init():
	call_deferred("_run")

func _place(main, cell: Vector2i, g: Dictionary) -> bool:
	if not main.grid.in_bounds(cell) or main.grid.is_blocked(cell):
		return false
	main.grid.set_block(cell, true)
	main._path_ver = -1
	if main.map_path().is_empty():
		# 这一格会把路堵死（BFS 无解）→ 撤销，换下一格
		main.grid.set_block(cell, false)
		main._path_ver = -1
		return false
	g["cell"] = cell
	g["cd"] = 0.0
	main._add_gem_visual(g)
	main.placed_gems.append(g)
	return true

func _run():
	var ps: PackedScene = load("res://scenes/main.tscn")
	var main: Node = ps.instantiate()
	root.add_child(main)
	await process_frame

	main.draft.clear()
	main.phase = "place"

	# 沿路径两侧摆 6 种基础宝石
	var path_list: Array[Vector2i] = main.map_path()
	var types := ["ruby", "sapphire", "topaz", "emerald", "moonstone", "amethyst"]
	var ti := 0
	for pc in path_list:
		if ti >= types.size():
			break
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			if ti >= types.size():
				break
			var c: Vector2i = pc + d
			if _place(main, c, {"type": types[ti], "lv": 1 + (ti % 3)}):
				ti += 1

	# 再摆几个代表性合成塔
	var combos := ["silver", "volcano", "kohinoor", "world_tree", "warrior_r", "gem_giant"]
	var ci := 0
	for pc in path_list:
		if ci >= combos.size():
			break
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			if ci >= combos.size():
				break
			var c: Vector2i = pc + d
			if _place(main, c, {"cid": combos[ci], "lv": 2}):
				ci += 1

	# 放几个石块（必须避开路径，否则 BFS 寻路失败 → 路线丝带消失、怪直接判漏）
	var path_set := {}
	for pc in main.map_path():
		path_set[pc] = true
	var placed_blocks := 0
	for c in [Vector2i(10, 12), Vector2i(11, 12), Vector2i(20, 20), Vector2i(21, 20), Vector2i(14, 14)]:
		if placed_blocks >= 3:
			break
		if main.grid.in_bounds(c) and not main.grid.is_blocked(c) and not path_set.has(c):
			main.grid.set_block(c, true)
			main._path_ver = -1
			if main.map_path().is_empty():
				main.grid.set_block(c, false)
				main._path_ver = -1
				continue
			main._make_block(c)
			placed_blocks += 1

	main._refresh_ground_colors()
	print("DIAG path=", main.map_path().size(), " path_cells=", main._path_cells.size(),
		" route_surf=", main.route_mi.mesh.get_surface_count() if main.route_mi.mesh != null else -1)
	main.phase="ready"
	main.draft.clear()
	main.placed_this_wave.clear()
	main.start_wave()

	# 跑到场上有若干怪
	var guard := 0
	while guard < 3000 and main.wave_active and main.enemies.size() < 6:
		main._process(0.016)
		guard += 1
	for i in 30:
		main._process(0.016)
		await process_frame

	# ---- 远景（默认视角）----
	main.cam_d = 22.0
	main._apply_cam()
	for i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("user://verify_far.png")

	# ---- 近景：对准塔群 ----
	var focus := Vector3(0, 0, 0)
	if not main.placed_gems.is_empty():
		var g: Dictionary = main.placed_gems[main.placed_gems.size() / 2]
		var cc: Vector2i = g["cell"]
		focus = Vector3(cc.x + 0.5, 0.0, cc.y + 0.5)
	main.cam_d = 9.0
	main._set_cam_focus(focus)
	for i in 6:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("user://verify_near.png")

	print("saved verify_far.png / verify_near.png  gems=", main.placed_gems.size(),
		" enemies=", main.enemies.size(), " spawned=", main.stat_spawned)
	quit(0)
