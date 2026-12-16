extends SceneTree
## Godot 4.3, isolated --save-qa slot. Exercise real units, effects, inventory and saves.
var m
var field
var road=Vector2i(0,15)
func _init():call_deferred("go")

func tower(id,level=1):
	var c=Vector2i(4+m.placed_gems.size(),6)
	var g={"cell":c,"lv":level,"cd":.75,"skill_cd":1.25}
	g["cid" if m.combo_by_id.has(id) else "type"]=id
	m.grid.set_block(c,true)
	m.placed_gems.append(g)
	m._add_gem_visual(g)
	return g

func enemy(type):
	m.spawn_enemy({"type":type,"hpMul":100})
	var e=m.enemies.back()
	e.x=road.x+.5
	e.y=road.y+.5
	e.pi=2
	e.revealed=true
	return e

func go():
	if not OS.get_cmdline_user_args().has("--save-qa"):quit(2);return
	m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.muted=true
	field=m.traps
	m.restart()
	var stone=Vector2i(21,12)
	m.grid.set_block(stone,true)
	m._make_block(stone)
	var a=tower("warrior_r",4)
	var b=tower("silver")
	var basic=tower("topaz")
	var ca=a.cell
	var cb=b.cell
	var path=m.map_path().duplicate()
	m.gold=99
	assert(not m.swap_combo(a,stone))
	assert(not m.swap_combo(a,b.cell))
	assert(m.gold==99 and m.blocks.has(stone) and a.cell==ca)
	m.gold=200
	assert(not m.swap_combo(a,ca) and not m.swap_combo(a,basic.cell) and not m.swap_combo(a,road))
	m.wave_active=true
	assert(not m.swap_combo(a,stone) and not m.swap_combo(a,b.cell))
	m.wave_active=false
	assert(m.swap_combo(a,stone) and m.gold==100)
	assert(a.cell==stone and m.blocks.has(ca) and m.grid.is_blocked(ca))
	assert(m.swap_combo(a,cb) and m.gold==0)
	assert(a.cell==cb and b.cell==stone and a.cd==.75 and a.skill_cd==1.25 and a.lv==4)
	assert(a.node.position==m.cell_center3(cb) and m.map_path()==path)
	m.swap_block_gem(ca,basic)
	assert(m.gold==0 and basic.cell==ca)
	m.restart()
	var red=tower("ruby")
	m.placed_this_wave.append(red)
	var warrior=m.combo_by_id.warrior_r
	assert(m.needs(warrior,m.stock(true))=={"n":2,"text":"红宝石 1级 ×2"})
	assert(m.recipe_missing(warrior)==3)
	tower("ruby",2)
	tower("amethyst")
	var star=m.combo_by_id.star_ruby
	assert(m.needs(star,m.stock(true)).n==0 and m.recipe_missing(star)==1)
	assert(m.hud.recipe_rows(red)[0].any(func(row):return row.rec.id=="star_ruby" and not row.ready))
	m.phase="select"
	assert(m.hud.recipe_rows(red)[0].any(func(row):return row.rec.id=="star_ruby" and row.ready))
	m.restart()
	var silver=tower("silver")
	assert(m.uses_gem(m.combo_by_id.silver_knight,silver))
	assert(m.needs(m.combo_by_id.silver_knight,m.stock(true)).text=="蓝宝石 2级、红宝石 2级")
	assert(m.uses_gem(m.combo_by_id.gem_giant,tower("warrior_e",5)))
	# Two fresh ingredients can fund a trap and the other three a tower.
	m.restart()
	m.draft.clear()
	for id in ["topaz","emerald","sapphire","moonstone","topaz"]:
		m.draft.append({"type":id,"lv":1})
	m.auto_place()
	var placed=m.placed_this_wave.duplicate()
	m.pick_keep(placed[3])
	field.begin("spikes",[placed[0],placed[1]])
	assert(field.place(road) and m.chosen_keep==placed[3])
	m.undo()
	assert(m.placed_this_wave.size()==3 and m.draft.is_empty())
	m.open_altar_manual()
	assert(m.altar_open and m.altar_options[0].recipe.id=="silver")
	m.on_altar_pick(m.altar_options[0])
	assert(m.wave_active and m.blocks.size()==4 and m.placed_gems.size()==1 and field.cells.has(road))
	while m.wave_active:m.simulation_tick()
	assert(not field.used and field.cells.has(road) and m.wave==1)
	# A trap can kill by itself. Payment and kill credit must occur only once.
	m.restart()
	field._install(road,"spikes",1.)
	m.spawn_enemy({"type":"grunt","hpMul":1.})
	var weak=m.enemies[0]
	weak.y=road.y+.5
	var money=m.gold
	field.trigger(m.STEP)
	m.settle()
	m.settle()
	assert(m.enemies.is_empty() and m.stat_kills==1 and m.gold==money+weak.et.bounty)
	m.restart()
	field._install(road,"net",1.)
	var boss=enemy("boss")
	field.trigger(m.STEP)
	assert(boss.bind_t<1. and boss.bind_t>0)
	for id in field.recipes:
		m.restart()
		var rec=field.recipes[id]
		var pair=[tower(rec.pair[0],3),tower(rec.pair[1],2)]
		var route=m.map_path().duplicate()
		field.begin(id,pair)
		assert(not field.place(Vector2i(4,4)) and not field.place(m.grid.spawn))
		assert(not field.used and m.placed_gems.size()==2)
		assert(field.place(road) and field.used)
		assert(m.placed_gems.is_empty() and m.blocks.size()==2)
		assert(m.map_path()==route and not m.grid.is_blocked(road) and not m.combo_used_this_wave)
		assert(not field.can_place(road) and not field.usable(id,pair))
		assert(is_equal_approx(field.cells[road].factor,1.54))
		var air=enemy("flyer")
		field.trigger(m.STEP)
		assert(field.activations==0)
		var target=enemy("grunt")
		var other=enemy("armored")
		m.wave_active=true
		field.trigger(m.STEP)
		field.trigger(m.STEP)
		assert(field.activations==1 and air.hp==air.maxhp and not air.has("dots"))
		match id:
			"net":
				assert(target.bind_t>1 and target.freeze_t==0)
				var y=target.y
				m.update_enemies(.1)
				assert(target.y==y)
			"fire","venom","quake":
				assert(target.dots.has(id))
				field.tick_status(target,.33)
				var before=target.hp
				field.tick_status(target,.33)
				assert(before<target.maxhp and target.hp<before and field.dealt>0)
				if id=="quake":assert(target.slow_t>0)
			"frost":assert(target.freeze_t>0 and target.hp<target.maxhp)
			"spikes":assert(is_equal_approx(target.maxhp-target.hp,other.maxhp-other.hp))
			"bolt":assert(target.hp<target.maxhp and other.hp<other.maxhp)
			"mark":
				m.damage(target,100,{})
				assert(is_equal_approx(target.maxhp-target.hp,125))
		m.sync_units()
		m.fx.update(.07)
		field.animate(.06)
		field.animate(.05)
		if id=="spikes":assert(field.cells[road].blades.visible)
		for k in 190:field.tick_status(target,m.STEP)
		assert(target.get("dots",{}).is_empty() and target.get("bind_t",0)<=0 and target.get("mark_t",0)<=0)
		print("OK ",id)
	m.restart()
	var left=tower("sapphire")
	var right=tower("moonstone")
	field.begin("frost",[left,right])
	var origin=Vector2i(0,13)
	assert(field.place(origin))
	m.grid.set_block(Vector2i(0,14),true)
	m._make_block(Vector2i(0,14))
	m._refresh_ground_colors()
	assert(not field.cells[origin].online)
	var alt=m.map_path()[2]
	field.move_from(origin)
	assert(field.place(alt) and field.cells[alt].online and not field.cells.has(origin))
	m.wave=4
	m.next_wave_when_ready()
	assert(not field.used)
	m.resume_data=JSON.parse_string(FileAccess.get_file_as_string(m.SAVE))
	m.restore()
	assert(field.cells.size()==1 and field.cells[alt].id=="frost" and field.cells[alt].online)
	m.resume_data.erase("traps")
	m.restore()
	assert(field.cells.is_empty() and m.wave==4)
	m.clear_save()
	print("TRAP RULES PASS")
	quit()
