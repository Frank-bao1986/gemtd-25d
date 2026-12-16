extends SceneTree
## Visual regression fixture. Stages wave 46 in the vertical section of the real path.
## Normal meshes, HUD, combat routines and damage values. No campaign data is written.
var m
func _init():call_deferred("go")
func go():
	m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.rng.seed=3412
	m.restart()
	m.wave=45
	m.draft.clear()
	m.phase="ready"
	var layout=[
		[21,11,"world_tree"],[27,11,"warrior_p"],[26,16,"topaz_sapphire"],
		[22,14,"warrior_r"],[21,17,"silver_knight"],[27,14,"lapis"],
		[20,13,"star_ruby"],[28,17,"great_pink_diamond"],[20,16,"amethyst"],
		[26,10,"sea_pearl"],[29,12,"north_sword_eye"]]
	for row in layout:
		var g={"cell":Vector2i(row[0],row[1]),"cd":0.0,"lv":2}
		g["cid" if m.combo_by_id.has(row[2]) else "type"]=row[2]
		m.grid.set_block(g.cell,true)
		m.placed_gems.append(g)
		m._add_gem_visual(g)
	for t in [[20,11],[21,12],[21,13],[20,15],[21,15],[22,15],[22,16],[27,10],[28,12],[28,13],[28,14],[27,16],[28,16],[29,16],[26,18]]:
		var cell=Vector2i(t[0],t[1])
		m.grid.set_block(cell,true)
		m._make_block(cell)
	m._refresh_ground_colors()
	m.start_wave()
	assert(m.map_path().has(Vector2i(24,14)))
	m.cam_d=9.49
	m._set_cam_focus(Vector3(24.49,0,13.81))
	m.ground_mat.set_shader_parameter("grid_weight",.29)
	var args=OS.get_cmdline_user_args()
	if args.has("--movie"):
		# Enter the frame using normal movement, pathfinding, timers and combat.
		m.muted=true
		for tick in 745:
			m.simulation_tick()
			if tick%3==2:m.fx.update(.1)
		m.muted=false
		for frame in 168:
			m._process(1./24.)
			await process_frame
		quit()
		return
	for i in 5:
		m.spawn_enemy(m.spawn_queue.pop_at(0 if i%2==0 else -1))
		var e=m.enemies.back()
		e.x=24.5
		e.y=18.46-2.017*i
		e.progress=.57-i*.011
		e.yaw=.1*sin(i*3.9)
		e.pos=Vector2(e.x,e.y)
		e.revealed=true
		e.hp*=.37+.59*absf(sin(i*2.18))
	m.game_time=6.
	m.effect_time=6.
	for i in 6:
		var g=m.placed_gems[i]
		var e=m.enemies[[4,3,1,2,0,2][i]]
		m.deal_damage(e,m.attack(g),m.gem_dmg_type(g),g.sp,g,m.cell_center3(g.cell)+Vector3.UP*.94)
		if g.sp=="chain":m.chain_zap(e,g,m.attack(g)*.75,3)
		m.fx.update(.019)
	m.sync_units()
	m.fx.update(.073)
	m.hud.paint.queue_redraw()
	await process_frame
	await process_frame
	if args.size()>1:root.get_texture().get_image().save_png(args[1]+"/spells.png")
	# All spell mappings, active skills, effect budgets and cleanup.
	for group in ["gems","combos"]:
		for id in m.visuals.manifest[group]:
			assert(m.fx.FAMILY.has(id))
			var caster={"cid":id} if group=="combos" else {"type":id}
			m.fx.shoot(caster,Vector3(21,1,15),Vector3(24,.67,14),true)
	m.fx.update(.078)
	for skill in ["frost_nova","flame_burst","thunder_chain","wall_pulse","true_light","poison_mist","devour","stomp"]:
		m.cast_skill(skill,m.placed_gems[0],Vector2(24.5,13.8),2)
		m.fx.update(.02)
	m.fx.update(1.5)
	m.enemies[0].freeze_t=.5
	m.enemies[1].poison_t=.8
	m.fx.update(.04)
	assert(m.fx.mesh.get_surface_count()==1)
	m.game_speed=10
	for i in 130:
		m.fx.zap(Vector3.UP,Vector3.ONE,Color.YELLOW)
		m.fx.text(Vector3.ONE,"100",Color.RED)
	m.fx.update(.04)
	assert(m.fx.active.size()<=m.fx.MAX_EFFECTS)
	assert(m.fx.labels.size()<=m.fx.MAX_LABELS)
	assert(m.fx.mesh.get_surface_count()==1)
	m.fx.update(1.5)
	assert(m.fx.active.is_empty() and m.fx.labels.is_empty())
	m.restart()
	assert(m.fx.mesh.get_surface_count()==0)
	print("SPELLS PASS")
	quit()
