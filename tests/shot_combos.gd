extends SceneTree
## 合成宝石全家福：把 36 个 combo 形态各摆一颗到空地上，渲染截图检查造型

func _init():
	call_deferred("_run")

func _run():
	var ps: PackedScene = load("res://scenes/main.tscn")
	var main: Node = ps.instantiate()
	root.add_child(main)
	await process_frame

	# 清空 draft，直接在空格里造 combo 塔（不走合成流程，只为展示模型）
	# 6x6 方阵摆在地图中部 x=13..18, y=9..14（避开路径带观察）
	var ids: Array = main.combo_by_id.keys()
	ids.sort()
	var placed := 0
	var cells := [Vector2i(13, 9), Vector2i(14, 9), Vector2i(15, 9), Vector2i(16, 9), Vector2i(17, 9), Vector2i(18, 9),
		Vector2i(13, 10), Vector2i(14, 10), Vector2i(15, 10), Vector2i(16, 10), Vector2i(17, 10), Vector2i(18, 10),
		Vector2i(13, 11), Vector2i(14, 11), Vector2i(15, 11), Vector2i(16, 11), Vector2i(17, 11), Vector2i(18, 11),
		Vector2i(13, 13), Vector2i(14, 13), Vector2i(15, 13), Vector2i(16, 13), Vector2i(17, 13), Vector2i(18, 13),
		Vector2i(13, 14), Vector2i(14, 14), Vector2i(15, 14), Vector2i(16, 14), Vector2i(17, 14), Vector2i(18, 14),
		Vector2i(13, 15), Vector2i(14, 15), Vector2i(15, 15), Vector2i(16, 15), Vector2i(17, 15), Vector2i(18, 15)]
	for i in ids.size():
		if i >= cells.size(): break
		var spot: Vector2i = cells[i]
		if main.grid.is_blocked(spot):
			continue
		var g := {"cid": String(ids[i]), "lv": 1, "cell": spot, "cd": 0.0}
		main.grid.set_block(spot, true)
		main._add_gem_visual(g)
		main.placed_gems.append(g)
		placed += 1
	print("placed combos: ", placed)

	# 关掉路线显示避免遮挡
	main.route_visible = false
	main._rebuild_route()

	# 相机对准方阵（近一档看细节）
	main.cam_d = 6.5
	main._set_cam_focus(Vector3(15.0, 0.0, 11.5))
	for i in 10:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("user://shot_combos.png")
	print("saved: ", OS.get_user_data_dir() + "/shot_combos.png")
	quit(0)
