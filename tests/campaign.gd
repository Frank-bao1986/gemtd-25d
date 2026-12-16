extends SceneTree
# Simulate normal gameplay, no damage/health/roll overrides. Only rendering is skipped.
func _init():call_deferred("go")
func go():
	var m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.quick=true
	m.set_process(false)
	var args=OS.get_cmdline_user_args()
	var smart=not args.has("random")
	var with_traps=args.has("traps")
	var triggers=0
	m.rng.seed=int(args[-1]) if args[-1].is_valid_int() else 813
	m.restart()
	var num=0
	while not m.game_over and m.wave<60:
		var best=null
		var score=-100
		m.auto_place()
		assert(m.phase=="select")
		for g in m.placed_this_wave:
			var x=g.cell.x
			var y=g.cell.y
			var s=g.lv*2+(2 if g.type in ["amethyst","ruby","moonstone"] else 0)
			if y>=13 and y<=19:s+=3
			if abs(x-24)<4:s+=3
			if s>score or best==null:
				best=g
				score=s
			if not smart:break
		if smart and m.gold>105:
			for old in m.placed_gems:
				if old.has("cid") or old in m.placed_this_wave:continue
				if old.lv<5 and old.type in ["moonstone","amethyst","ruby"] and (abs(old.cell.y-16)<4 or abs(old.cell.x-24)<4) and m.gold>=m.price(old):
					m.selected_gem=old
					m.polish()
					break
		if with_traps:
			# Protect the desired tower and spend only two otherwise discarded gems.
			var mats={}
			for g in m.placed_this_wave:
				if g!=best:mats[g.type]=g
			for rec in m.traps.recipes.values():
				if not mats.has(rec.pair[0]) or not mats.has(rec.pair[1]):continue
				var pair=[mats[rec.pair[0]],mats[rec.pair[1]]]
				m.traps.begin(rec.id,pair)
				for cell in m.map_path():
					if m.traps.can_place(cell):
						assert(m.traps.place(cell))
						break
				assert(m.traps.pending.is_empty())
				break
		m.confirm_keep(best)
		if m.altar_open:
			if smart:
				m.on_altar_pick(m.altar_options.front())
				num+=1
			else:m.on_altar_skip()
		assert(m.wave_active)
		var steps=0
		while m.wave_active and steps<15000:
			m.simulation_tick()
			steps+=1
		triggers+=m.traps.activations
		print(m.wave," hp ",m.mine_hp," leaked ",m.round_hits," kills ",m.round_kills," combos ",num," time ",steps/30," towers ",m.placed_gems.size()," gold ",m.gold)
		if steps==15000:quit(1);return
		await process_frame
	if with_traps:
		assert(triggers>0 and m.traps.cells.size()>0)
		print("TRAP CAMPAIGN ",m.traps.cells.size()," traps / ",triggers," triggers")
	print("RESULT ",m.wave," ",m.stat_kills,"/",m.stat_spawned," mine ",m.mine_hp," combos ",num)
	quit(0)
