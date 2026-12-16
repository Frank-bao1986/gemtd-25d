extends SceneTree
## Demonstration of a prepared route. The ordinary wave queue moves every monster.
func _init():call_deferred("go")
func go():
	var m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.rng.seed=154
	m.restart()
	m.muted=true
	m.wave=45
	m.draft.clear()
	m.phase="ready"
	var field=m.traps
	var types=["fire","net","spikes","quake","frost","mark","bolt","venom"]
	for j in types.size():
		var cell=Vector2i(10+[0,2,4,5,7,8,9,11][j],8)
		assert(field.can_place(cell))
		field._install(cell,types[j],1.36)
	for item in [[11,6,"ruby"],[13,11,"amethyst"],[15,6,"silver"],[16,11,"malachite"],[18,6,"warrior_y"],[20,11,"topaz_sapphire"],[21,6,"star_ruby"],[10,11,"emerald"]]:
		var g={"cell":Vector2i(item[0],item[1]),"lv":1,"cd":0.}
		g["cid" if m.combo_by_id.has(item[2]) else "type"]=item[2]
		m.grid.set_block(g.cell,true)
		m.placed_gems.append(g)
		m._add_gem_visual(g)
	for pair in [[10,6],[12,6],[12,5],[13,6],[16,6],[17,6],[18,5],[21,5],[20,6],[19,6],[14,11],[15,11],[14,12],[17,11],[21,11],[21,12],[11,11],[12,11]]:
		var c=Vector2i(pair[0],pair[1])
		m.grid.set_block(c,true)
		m._make_block(c)
	m._refresh_ground_colors()
	m.start_wave()
	m.cam_d=9.62
	m._set_cam_focus(Vector3(16.,0,8.04))
	root.warp_mouse(Vector2(1150,711))
	for i in 151:m._process(.1)
	m.muted=false
	var args=OS.get_cmdline_user_args()
	for i in 216:
		m._process(1./24.)
		if args.has("--movie"):await process_frame
		elif i in [6,68,112,142,193] and args.size()>1:
			await process_frame
			await process_frame
			root.get_texture().get_image().save_png(args[1]+"/road%d.png"%i)
	print("ROAD ",field.activations," activations / ",roundi(field.dealt)," damage")
	assert(field.activations>=8 and field.dealt>0.)
	quit()
