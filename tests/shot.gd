extends SceneTree
## 渲染验证：搭一个"有塔有怪有特效"的局面，跑几帧后保存视口截图（窗口模式运行）

func _init():
	call_deferred("_run")

func _run():
	var ps: PackedScene = load("res://scenes/main.tscn")
	var main: Node = ps.instantiate()
	root.add_child(main)
	# 沿路放 6 颗塔
	var path_list: Array[Vector2i] = main.map_path()
	# 造一批指定材料（绕过随机 draft）：6 种宝石各一颗做展示
	main.draft.clear()
	for t in [["ruby", 2], ["sapphire", 1], ["topaz", 2], ["emerald", 1], ["moonstone", 2], ["amethyst", 1]]:
		main.draft.append({"type": t[0], "lv": int(t[1])})
	main.draft_idx = 0
	var placed := 0
	for pc in path_list:
		if placed >= 6: break
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			if placed >= 5: break
			var c: Vector2i = pc + d
			if not main.grid.in_bounds(c) or main.grid.is_blocked(c): continue
			var before: int = main.placed_gems.size()
			main.place_draft_at(c)
			if main.placed_gems.size() > before: placed += 1
	# 6 塔全保留（不走 confirm_keep，否则 5 颗变石块看不到宝石模型）
	if not main.wave_active:
		main.phase="ready"
		main.draft.clear()
		main.placed_this_wave.clear()
		main.start_wave()
	# 手动放一颗额外紫水晶（对空）在第 6 格
	var extra := {"type": "amethyst", "lv": 2, "cell": Vector2i(path_list[10] + Vector2i(0, -1)), "cd": 0.0}
	if main.grid.in_bounds(extra["cell"]) and not main.grid.is_blocked(extra["cell"]):
		main.grid.set_block(extra["cell"], true)
		main._add_gem_visual(extra)
		main.placed_gems.append(extra)
	# 跑到"场上有≥4只怪在塔射程附近"的瞬间截图
	var guard := 0
	while guard < 2500 and main.wave_active and main.enemies.size() < 4:
		main._process(0.016)
		guard += 1
	# 相机拉近对准塔群（S 点附近）
	main.cam_d = 8.0
	main._set_cam_focus(Vector3(4.0, 0.0, 16.0))
	# 再跑几帧让特效活跃
	for i in 40:
		main._process(0.016)
		await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("user://shot.png")
	print("saved: ", OS.get_user_data_dir() + "/shot.png", " spawned=", main.stat_spawned, " enemies=", main.enemies.size())
	quit(0)
