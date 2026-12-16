extends SceneTree
## 验证敌人头顶血条：出几只怪，手动压到不同血量段（绿/黄/红/满血隐藏），截图检查

func _init():
	call_deferred("_run")

func _run():
	var ps: PackedScene = load("res://scenes/main.tscn")
	var main: Node = ps.instantiate()
	root.add_child(main)
	main.phase="ready"
	main.draft.clear()
	main.placed_this_wave.clear()
	main.start_wave()
	var guard := 0
	while guard < 1500 and main.enemies.size() < 4:
		main._process(0.016)
		guard += 1
	# 4 只怪分别压到：满血(100%)、50%(黄)、15%(红)、75%(绿)
	var hps := [1.0, 0.5, 0.15, 0.75]
	for i in min(hps.size(), main.enemies.size()):
		main.enemies[i]["hp"] = float(main.enemies[i]["maxhp"]) * hps[i]
	main._process(0.016)  # 触发血条刷新
	main.set_process(false)
	main.cam_d = 9.0
	var cx := 0.0; var cy := 0.0
	for e in main.enemies:
		cx += float(e["x"]); cy += float(e["y"])
	cx /= main.enemies.size(); cy /= main.enemies.size()
	main._set_cam_focus(Vector3(cx, 0.0, cy))
	for i in 8:
		await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("user://shot_hpbar.png")
	print("saved hpbar; enemies=", main.enemies.size())
	quit(0)
