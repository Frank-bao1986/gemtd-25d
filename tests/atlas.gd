extends SceneTree
# Re-render the inventory portraits after changing GLBs. Run in windowed mode.
func _init():
	call_deferred("go")
func go():
	root.transparent_bg=true
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(1440,1260)
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=14.0
	cam.position=Vector3(0,16,25)
	cam.look_at(Vector3.ZERO)
	var light=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-42,-27,0)
	light.light_energy=.91
	root.add_child(light)
	var fill=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-36,148,0)
	fill.light_color=Color("8dc9f8")
	fill.light_energy=.82
	root.add_child(fill)
	var env=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("ffefeb")
	env.ambient_light_energy=.59
	cam.environment=env
	var visuals=GemVisuals.new(root)
	var paths=JSON.parse_string(FileAccess.get_file_as_string("res://data/model_manifest.json"))
	var i=0
	for section in ["gems","combos","enemies"]:
		for k in paths[section]:
			var n=load(paths[section][k]).instantiate()
			visuals.paint_model(n)
			root.add_child(n)
			var box=AABB()
			for m in n.get_children():
				if m is MeshInstance3D:box=box.merge(m.transform*m.mesh.get_aabb())
			n.rotation.y=-.39 if section=="enemies" else -.2
			n.scale=Vector3.ONE*1.68/maxf(box.size.x,maxf(box.size.y*.89+box.size.z*.24,box.size.z))
			n.position=cam.global_transform.basis*Vector3((i%8-3.5)*2,(3-floor(i/8.0))*2,0)-n.basis*box.get_center()
			i+=1
	for j in 5:await process_frame
	root.get_texture().get_image().save_png("res://art/atlas.png")
	quit()
