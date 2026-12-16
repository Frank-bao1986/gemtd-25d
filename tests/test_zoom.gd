extends SceneTree
## 滚轮缩放测试：验证「朝鼠标位置缩放」——缩放前后鼠标指向的地面点必须保持不动。
## 同时检查 Lv 标签的近景淡出、敌人模型是否真的从 manifest 加载。

func _init():
	call_deferred("_run")

func _run():
	var ps: PackedScene = load("res://scenes/main.tscn")
	var main: Node = ps.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var fails := 0
	var vp := root.get_viewport()
	var vs := vp.get_visible_rect().size
	var center := vs * 0.5

	# ---- 1) 朝鼠标缩放：地面锚点不动 ----
	# 用视口尺寸的相对偏移（headless 下视口只有 64×64，绝对像素会飞出屏幕）
	for off in [Vector2(0, 0), Vector2(0.16, -0.15), Vector2(-0.19, 0.20)]:
		var sp: Vector2 = center + vs * off
		var before: Variant = main._screen_to_ground(sp)
		var d0: float = main.cam_d
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_WHEEL_UP
		ev.pressed = true
		ev.position = sp
		main._unhandled_input(ev)
		await process_frame
		var after: Variant = main._screen_to_ground(sp)
		var d1: float = main.cam_d
		if d1 >= d0:
			print("FAIL 滚轮上滚没有拉近：%.2f -> %.2f" % [d0, d1]); fails += 1
		elif before == null or after == null:
			print("FAIL 射线没打到地面"); fails += 1
		else:
			var drift: float = (before as Vector3).distance_to(after as Vector3)
			if drift > 0.02:
				print("FAIL 锚点漂移 %.4f（应 < 0.02）" % drift); fails += 1
			else:
				print("OK   缩放 %.1f -> %.1f，锚点漂移 %.5f" % [d0, d1, drift])

	# ---- 2) 拉远：Lv 标签应重新出现 ----
	main.cam_d = 22.0
	main._set_cam_focus(main.cam_rig.position)
	if main._lv_label_alpha < 0.99:
		print("FAIL 远景 Lv 标签应完全可见，alpha=%.2f" % main._lv_label_alpha); fails += 1
	else:
		print("OK   远景 Lv 标签 alpha=%.2f" % main._lv_label_alpha)
	main.cam_d = 9.0
	main._set_cam_focus(main.cam_rig.position)
	if main._lv_label_alpha > 0.01:
		print("FAIL 近景 Lv 标签应淡出，alpha=%.2f" % main._lv_label_alpha); fails += 1
	else:
		print("OK   近景 Lv 标签 alpha=%.2f（已淡出）" % main._lv_label_alpha)

	# ---- 3) 敌人模型必须来自 manifest（不是程序化胶囊） ----
	var types := ["grunt", "runner", "armored", "flyer", "stealth", "brute", "swarm",
		"shielder", "imp", "ghost", "titan", "boss", "boss2", "boss3"]
	for t in types:
		var et: Dictionary = main.waves_data["enemies"][t]
		var m: Node3D = main.visuals.enemy_model(t, et, -0.55)
		var tris := 0
		for mi in main.visuals._mesh_instances(m):
			for s in mi.mesh.get_surface_count():
				var a: Array = mi.mesh.surface_get_arrays(s)
				var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				tris += (idx.size() if not idx.is_empty() else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		var h: float = main.visuals.model_height(m)
		if tris < 60 or h < 0.2:
			print("FAIL %s 看起来还是程序化占位（tris=%d h=%.2f）" % [t, tris, h]); fails += 1
		else:
			print("OK   %-9s tris=%-5d 高=%.2f" % [t, tris, h])
		m.free()

	print("ZOOM/LABEL/ENEMY TEST: %s (fails=%d)" % [("PASS" if fails == 0 else "FAIL"), fails])
	quit(1 if fails > 0 else 0)
