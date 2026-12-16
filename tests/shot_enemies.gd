extends SceneTree
## 敌人模型验证：把 14 种敌人排成两行（全部面朝相机），检查造型、朝向、接地、
## 血条/标签位置与隐身半透明。

func _init():
	call_deferred("_run")

func _spawn_at(main, etype: String, cell: Vector2i) -> void:
	var et: Dictionary = main.waves_data["enemies"][etype]
	var hp := float(et["hp"])
	var e := {
		"type": etype, "hp": hp, "maxhp": hp, "speed": 0.0,
		"x": float(cell.x) + 0.5, "y": float(cell.y) + 0.5,
		"path": main.map_path(), "pi": 0,
		"slow_t": 0.0, "freeze_t": 9999.0,   # 冻结：原地不动，方便截图
		"poison_t": 0.0, "poison_dps": 0.0, "leaked": false,
	}
	e.et=et
	main._add_enemy_visual(e)
	main.enemies.append(e)

func _run():
	var ps: PackedScene = load("res://scenes/main.tscn")
	var main: Node = ps.instantiate()
	root.add_child(main)
	await process_frame
	main.draft.clear()

	var types := ["grunt", "runner", "armored", "flyer", "stealth", "brute", "swarm",
		"shielder", "imp", "ghost", "titan", "boss", "boss2", "boss3"]
	var base := Vector2i(5, 5)
	for i in types.size():
		var r := i / 7
		var c := i % 7
		_spawn_at(main, types[i], base + Vector2i(c * 2, r * 3))
	main._refresh_ground_colors()
	# update_enemies 只在 wave_active 时推进；这里不需要出怪，只为了让血条刷新起来
	main.phase="wave"
	main.wave_active = true
	main.spawn_queue.clear()

	# 全部转成面朝相机（+Z），检查正面造型与眼睛
	for e in main.enemies:
		(e["node"] as Node3D).rotation.y = 0.0
		# 扣一点血，让血条显示出来，检查血条高度是否贴合模型头顶
		e["hp"] = float(e["maxhp"]) * 0.6

	main.cam_d = 13.0
	main._set_cam_focus(Vector3(base.x + 6.5, 0.0, base.y + 2.0))
	for i in 8:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("user://verify_enemies.png")

	# 近景：看接地与接触阴影
	main.cam_d = 7.5
	main._set_cam_focus(Vector3(base.x + 4.0, 0.0, base.y + 1.5))
	for i in 8:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("user://verify_enemies_near.png")

	print("saved verify_enemies.png / verify_enemies_near.png enemies=", main.enemies.size())
	quit(0)
