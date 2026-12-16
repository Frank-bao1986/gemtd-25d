extends SceneTree
## 验证"迷你徽章 + 悬停详情卡"：放两颗塔和一只怪，手动调用 show_tip 渲染详情卡后截图

func _init():
	call_deferred("_run")

func _run():
	var ps: PackedScene = load("res://scenes/main.tscn")
	var main: Node = ps.instantiate()
	root.add_child(main)
	# 手动放两颗塔：红宝石 Lv3、合成石 silver（直接构造，不走配方）
	var path_list: Array[Vector2i] = main.map_path()
	var c1: Vector2i = path_list[6] + Vector2i(0, -1)
	main.grid.set_block(c1, true)
	var g1 := {"type": "ruby", "lv": 3, "cell": c1, "cd": 0.0}
	main._add_gem_visual(g1)
	main.placed_gems.append(g1)
	var c2: Vector2i = path_list[8] + Vector2i(0, -1)
	main.grid.set_block(c2, true)
	var g2 := {"cid": "silver", "lv": 2, "cell": c2, "cd": 0.0}
	main._add_gem_visual(g2)
	main.placed_gems.append(g2)
	# 出一只怪悬停看血条与详情
	main.phase="ready"
	main.draft.clear()
	main.placed_this_wave.clear()
	main.start_wave()
	var guard := 0
	while guard < 1500 and main.enemies.size() < 2:
		main._process(0.016)
		guard += 1
	main.cam_d = 8.0
	main._set_cam_focus(Vector3(float(c2.x), 0.0, float(c2.y)))
	# 停掉主循环，否则每帧 _process 会按（无单位的）鼠标位置把详情卡重新隐藏
	main.set_process(false)
	# 手动展示：怪详情 + 塔详情各截一张
	var e: Dictionary = main.enemies[0]
	main.hud.show_tip(main.enemy_tip(e), Vector2(420, 300))
	for i in 6:
		await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("user://shot_tip_enemy.png")
	main.hud.show_tip(main.gem_tip(g2), Vector2(420, 300))
	for i in 3:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("user://shot_tip_gem.png")
	main.hud.show_tip("", Vector2.ZERO)
	root.get_viewport().get_texture().get_image().save_png("user://shot_tip_off.png")
	print("saved 3 tips; enemies=", main.enemies.size())
	quit(0)
