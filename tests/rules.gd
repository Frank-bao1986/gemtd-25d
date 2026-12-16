extends SceneTree
## Run on an isolated user data directory. No campaign saves are written with --qa.
var m
func _init():call_deferred("go")
func add_tower(id,lv):
	var c=Vector2i(2+m.placed_gems.size(),5)
	var g={"lv":lv,"cell":c,"cd":0}
	g["cid" if m.combo_by_id.has(id) else "type"]=id
	m.grid.set_block(c,true)
	m.placed_gems.append(g)
	m._add_gem_visual(g)
	return g
func go():
	m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.muted=true
	for c in m.grid.waypoints:assert(not m.grid.placement_ok(c))
	m.grid.set_block(Vector2i(1,16),true)
	m.grid.set_block(Vector2i(0,15),true)
	assert(not m.grid.placement_ok(Vector2i(0,17)))
	m.restart()
	m.start_wave()
	assert(not m.wave_active)
	m.auto_place()
	m.undo()
	assert(m.draft.size()==1 and m.placed_this_wave.size()==4)
	m.restart()
	for i in 4:add_tower("ruby",1)
	assert(m.try_merge(m.placed_gems[0],m.placed_gems[1]))
	assert(m.placed_gems.size()==1 and m.placed_gems[0].lv==3)
	m.restart()
	for i in 4:add_tower("ruby",4)
	assert(m.try_merge(m.placed_gems[0],m.placed_gems[1]))
	assert(m.placed_gems.size()==3 and m.placed_gems[0].lv==5)
	m.restart()
	for i in ["ruby","sapphire","moonstone"]:add_tower(i,1)
	assert(not m.try_merge(m.placed_gems[0],m.placed_gems[1]))
	assert(m.placed_gems.size()==3)
	m.restart()
	m.draft=[{"type":"sapphire","lv":1},{"type":"moonstone","lv":1},{"type":"topaz","lv":1},{"type":"emerald","lv":1},{"type":"ruby","lv":1}]
	m.auto_place()
	m.open_altar_manual()
	assert(m.altar_open)
	m.on_altar_pick(m.altar_options[0])
	assert(m.placed_gems.size()==1 and m.blocks.size()==4 and m.wave_active and m.combo_used_this_wave)
	m.restart()
	for rec in m.combo_recipes:
		m.restart()
		if rec.id=="gem_giant":
			for k in ["warrior_r","warrior_b","warrior_y"]:add_tower(k,5)
		elif rec.id=="philosophers_stone":
			for k in m.gems_data:add_tower(k,4)
		else:
			for mat in rec.requires:add_tower(mat[0].trim_prefix("@"),int(mat[1]))
		assert(m.recipe_missing(rec)==0,rec.id)
		m.scan_altar()
		var matched=m.altar_options.filter(func(x):return x.recipe.id==rec.id)
		assert(matched.size()==1,rec.id)
		m.execute_combo(matched.front())
		assert(m.combo_used_this_wave)
		if rec.id=="philosophers_stone":
			assert(m.placed_gems.size()==6 and m.placed_gems[0].lv==5)
		else:
			assert(m.placed_gems.size()==1 and m.placed_gems[0].cid==rec.id,rec.id)
			m.refresh_auras()
			for j in 4:
				m.spawn_enemy({"type":"armored","hpMul":50.0})
				var e=m.enemies.back()
				e.x=2.6+j*.22
				e.y=6.5
			m.update_gems(m.STEP)
			assert(m.stat_damage>0,rec.id)
		await process_frame
	m.restart()
	var lunar=add_tower("moonstone",3)
	m.refresh_auras()
	m.spawn_enemy({"type":"ghost","hpMul":5.0})
	var ghost=m.enemies[0]
	m.update_gems(m.STEP)
	assert(not ghost.revealed)
	ghost.x=3
	ghost.y=5
	m.update_gems(m.STEP)
	assert(ghost.revealed and ghost.hp<ghost.maxhp)
	lunar.cd=0
	ghost.x=12
	m.update_gems(m.STEP)
	assert(not ghost.revealed)
	m.restart()
	m.spawn_enemy({"type":"boss3","hpMul":1})
	var boss=m.enemies[0]
	boss.hp=0
	boss.freeze_t=10.0
	m.update_enemies(m.STEP)
	assert(m.enemies.is_empty() and m.stat_kills==1 and m.mine_hp==1000)
	print("RULES PASS / 36 RECIPES / 35 ATTACKS / FROZEN DEATH / SIGHT / LEVELS / PATH / ECONOMY")
	quit()
