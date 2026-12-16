extends SceneTree
## 验证 manifest 替换链路：模拟用户放一个 .tscn 模型替换 ruby 塔

func _init():
	call_deferred("_run")

func _run():
	var ps: PackedScene = load("res://scenes/main.tscn")
	var main: Node = ps.instantiate()
	root.add_child(main)
	# 写一个"用户模型"tscn（等价于用户放进 models/ 的文件；文本格式最贴近真实场景）
	var p := "user://user_gem_test.tscn"
	var txt := "[gd_scene format=3]\n\n[sub_resource type=\"BoxMesh\" id=\"BoxMesh_x\"]\nsize = Vector3(2, 2, 2)\n\n[node name=\"UserGem\" type=\"Node3D\"]\n\n[node name=\"Model\" type=\"MeshInstance3D\" parent=\".\"]\nmesh = SubResource(\"BoxMesh_x\")\n"
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(txt)
	f = null
	assert(ResourceLoader.exists(p), "user tscn not created")
	# 注入 manifest：ruby → 用户模型
	main.visuals.manifest["gems"] = {"ruby": {"path": p, "scale": 1.0, "y": 0.0}}
	var m: Node3D = main.visuals.gem_model({"type": "ruby", "lv": 1, "cell": Vector2i(5, 5), "cd": 0.0})
	var found := false
	if m.name == "UserGem": found = true
	for ch in m.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is BoxMesh:
			found = true
	assert(found, "user model NOT used for ruby (root=%s children=%d)" % [m.name, m.get_child_count()])
	# sapphire 未配置 → 回退基础八面体
	var m2: Node3D = main.visuals.gem_model({"type": "sapphire", "lv": 1, "cell": Vector2i(6, 5), "cd": 0.0})
	var fallback := false
	if m2 is MeshInstance3D: fallback = true
	for ch in m2.get_children():
		if ch is MeshInstance3D: fallback = true
	assert(fallback, "fallback broken for sapphire")
	print("manifest replace OK: ruby→user model, sapphire→base model")
	m.free()
	m2.free()
	await process_frame
	quit(0)
