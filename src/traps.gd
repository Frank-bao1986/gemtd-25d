extends RefCounted
## Ground traps occupy a separate layer. They never enter the BFS wall table.
var main
var recipes:Dictionary={}
var cells:Dictionary={}
var pending:Dictionary={}
var used:=false
var spent_new:=false
var dealt:=0.
var activations:=0

func _init(game):
	main=game
	for rec in JSON.parse_string(FileAccess.get_file_as_string("res://data/traps.json")):
		rec.icon=load("res://art/traps/"+rec.id+".svg")
		rec.tint=Color(rec.color)
		recipes[rec.id]=rec

func clear():
	for t in cells.values():
		if t.has("node"):t.node.queue_free()
	cells.clear()
	pending.clear()
	new_hand()
	dealt=0.
	activations=0

func new_hand():
	used=false
	spent_new=false
	pending.clear()

func can_plan()->bool:
	return main.phase in ["place","select","ready"] and not (main.paused or main.game_over or main.wave_active or main.altar_open)

# Every recipe uses two different colors. New, low-level gems are offered first.
func options(kind:String)->Array:
	var choices=[]
	for g in main.placed_gems:
		if g.get("type","")==kind:choices.append(g)
	choices.sort_custom(func(a,b):
		var pa=int(not main.eligible(a))*40+int(a==main.chosen_keep)*20+int(not main.placed_this_wave.has(a))*10+int(a.lv)
		var pb=int(not main.eligible(b))*40+int(b==main.chosen_keep)*20+int(not main.placed_this_wave.has(b))*10+int(b.lv)
		return pa<pb)
	return choices

func power(pair:Array)->float:
	return 1.+.18*(int(pair[0].lv)+int(pair[1].lv)-2)

func describe(r:Dictionary,scale_factor:=1.)->String:
	var n=roundi(r.get("damage",0)*scale_factor)
	match r.id:
		"net":return "网住地面敌人 %.1f 秒"%r.hold
		"fire":return "灼烧 %.1f 秒，每秒 %d 魔法伤害"%[r.duration,n]
		"frost":return "冻结 %.1f 秒，造成 %d 魔法伤害"%[r.hold,n]
		"quake":return "震荡减速 %d%%，%.1f 秒内每秒 %d 物理伤害"%[r.slow*100,r.duration,n]
		"spikes":return "尖刃破土，造成 %d 纯粹伤害"%n
		"bolt":return "电击最多 %d 个目标，各 %d 魔法伤害"%[r.count,n]
		"venom":return "减速 %d%%，%.1f 秒内每秒 %d 纯粹毒伤"%[r.slow*100,r.duration,n]
		"mark":return "受伤提高 %d%%，持续 %.1f 秒"%[r.amp*100,r.duration]
	return ""

func usable(id:String,pair:Array)->bool:
	if used or not can_plan() or not recipes.has(id) or pair.size()!=2:return false
	for i in 2:
		var g=pair[i]
		if g not in main.placed_gems or not main.eligible(g) or g.get("type","")!=recipes[id].pair[i]:return false
	return true

func begin(id:String,pair:Array):
	if not usable(id,pair):return
	main.hud.modal=""
	main.selected_gem=null
	main.selection_ring.hide()
	main.hammer_mode=false
	main.swap_mode=false
	pending={"id":id,"pair":pair.duplicate()}
	main.msg="点击高亮石路铺设，右键取消并保留材料"

func move_from(cell:Vector2i):
	if not can_plan() or not cells.has(cell):return
	main.selected_gem=null
	main.selection_ring.hide()
	main.hammer_mode=false
	main.swap_mode=false
	pending={"id":cells[cell].id,"from":cell}
	main.msg="点击另一处石路移动陷阱，右键取消"

func cancel():
	pending.clear()
	if main.chosen_keep!=null:
		main.selection_ring.position=main.cell_center3(main.chosen_keep.cell)+Vector3.UP*.095
		main.selection_ring.show()
	main.msg="已取消铺设"

func can_place(c:Vector2i)->bool:
	return main._path_cells.has(c) and not cells.has(c) and c not in main.grid.waypoints and not main.grid.is_blocked(c)

func place(c:Vector2i)->bool:
	if pending.is_empty() or not can_plan():return false
	if not can_place(c):
		main.msg="请选择空闲石路，避开路标和已有陷阱"
		return false
	var id:String=pending.id
	if pending.has("from"):
		var src:Vector2i=pending.from
		if not cells.has(src):return false
		var t:Dictionary=cells[src]
		cells.erase(src)
		t.cell=c
		if t.has("node"):t.node.position=main.cell_center3(c)
		cells[c]=t
	else:
		# Only commit once both ingredients and the destination are still valid.
		var pair:Array=pending.pair
		if not usable(id,pair):return false
		var factor=power(pair)
		spent_new=pair.any(func(g):return g in main.placed_this_wave)
		for g in pair:
			if g==main.chosen_keep:main.chosen_keep=null
			main._consume_gem(g)
		_install(c,id,factor)
		used=true
	pending.clear()
	if main.chosen_keep!=null:main.selection_ring.show()
	main._refresh_ground_colors()
	main.sound("fusion")
	main.fx.ring(main.cell_center3(c),.76,recipes[id].tint,.46)
	main.msg=recipes[id].name+"已铺设，准备阶段点击可免费移动"
	return true

func _install(c:Vector2i,id:String,factor:float):
	var t={"id":id,"cell":c,"factor":factor,"cd":0.,"dealt":0.,"online":true,"anim":0.}
	cells[c]=t
	if main.quick:return
	var root:=Node3D.new()
	root.position=main.cell_center3(c)
	main.world_root.add_child(root)
	t.node=root
	var glyph:=Sprite3D.new()
	glyph.texture=recipes[id].icon
	glyph.pixel_size=.96/glyph.texture.get_width()
	glyph.rotation.x=-PI*.5
	glyph.position.y=.105
	glyph.render_priority=3
	glyph.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glyph)
	t.glyph=glyph
	if id!="spikes":return
	var blades:=Node3D.new()
	root.add_child(blades)
	t.blades=blades
	var mesh:=CylinderMesh.new()
	mesh.top_radius=0.
	mesh.bottom_radius=.107
	mesh.height=1.14
	mesh.radial_segments=5
	var metal:=StandardMaterial3D.new()
	metal.albedo_color=Color("e4c8a1")
	metal.metallic=.66
	metal.roughness=.31
	metal.emission_enabled=true
	metal.emission=Color("49311d")
	mesh.material=metal
	for i in 9:
		var spike:=MeshInstance3D.new()
		spike.mesh=mesh
		spike.position=Vector3((i%3-1)*.418,.59,(floori(i/3.)-1)*.407)
		spike.rotation.z=(1-i%3)*.16
		blades.add_child(spike)
	blades.hide()

func check_route():
	for t in cells.values():
		t.online=main._path_cells.has(t.cell)
		if t.has("glyph"):t.glyph.modulate=Color.WHITE if t.online else Color("d76e608c")

func save_rows()->Array:
	var rows=[]
	for t in cells.values():rows.append([t.cell.x,t.cell.y,t.id,t.factor])
	return rows

func restore(rows:Array):
	for row in rows:
		var c:=Vector2i(row[0],row[1])
		if recipes.has(row[2]) and main.grid.in_bounds(c) and not main.grid.is_blocked(c) and not cells.has(c) and c not in main.grid.waypoints:
			_install(c,row[2],float(row[3]))

func reset_wave():
	dealt=0.
	activations=0
	for t in cells.values():
		t.cd=0.
		t.dealt=0.
		t.anim=0.

func _hurt(e:Dictionary,t:Dictionary,amount:float,kind:String):
	if e.hp<=0:return
	var before:float=e.hp
	main.damage(e,amount*main.resist(e.et,kind),t)
	dealt+=before-e.hp

func tick_status(e:Dictionary,dt:float):
	for key in ["bind_t","trap_guard","mark_t"]:
		if e.get(key,0.)>0:e[key]=maxf(0.,e[key]-dt)
	if not e.has("dots"):return
	for id in e.dots.keys():
		var dot:Dictionary=e.dots[id]
		_hurt(e,dot.source,dot.dps*minf(dt,dot.time),dot.kind)
		dot.time-=dt
		if dot.time<=0:e.dots.erase(id)

func _apply(e:Dictionary,t:Dictionary,r:Dictionary):
	var damage:float=r.get("damage",0)*t.factor
	match t.id:
		"net","frost":
			if e.get("trap_guard",0.)<=0 and e.freeze_t<=0 and e.get("bind_t",0.)<=0:
				var hold:float=r.hold*(.4 if e.boss else 1.)
				if t.id=="net":e.bind_t=hold
				else:e.freeze_t=hold
				e.trap_guard=hold+1.25
			if t.id=="frost":_hurt(e,t,damage,"magic")
		"spikes":_hurt(e,t,damage,"pure")
		"bolt":_hurt(e,t,damage,"magic")
		"mark":e.mark_t=r.duration
		"fire","quake","venom":
			if not e.has("dots"):e.dots={}
			var kind={"fire":"magic","quake":"physical","venom":"pure"}[t.id]
			if not e.dots.has(t.id) or e.dots[t.id].dps<=damage:
				e.dots[t.id]={"dps":damage,"source":t,"time":r.duration,"kind":kind}
			if r.has("slow"):main.slow(e,r.slow,r.duration)

func trigger(dt:float):
	if cells.is_empty():return
	for t in cells.values():t.cd=maxf(0.,t.cd-dt)
	for e in main.enemies:
		if e.fly or e.hp<=0:continue
		var at:=Vector2i(floori(e.x),floori(e.y))
		if not cells.has(at):continue
		var t:Dictionary=cells[at]
		if not t.online or t.cd>0:continue
		var r:Dictionary=recipes[t.id]
		t.cd=r.cd
		t.anim=.53
		activations+=1
		var center:Vector2=main.cell_center(at)
		var p:Vector3=main.cell_center3(at)+Vector3.UP*.12
		main.fx.ring(p,r.radius,r.tint,.52)
		main.fx.burst(p,r.tint,.39,.79)
		var nearby=[]
		for o in main.enemies:
			if o.fly or o.hp<=0:continue
			if center.distance_squared_to(Vector2(o.x,o.y))<=r.radius*r.radius:nearby.append(o)
		if t.id=="bolt":
			nearby.sort_custom(func(a,b):return a.progress>b.progress)
			if nearby.size()>r.count:nearby.resize(int(r.count))
		for o in nearby:
			if t.id=="bolt":
				var target:Vector3=main._impact(o)
				main.fx.zap(p,target,r.tint,.32)
				p=target
			_apply(o,t,r)

func animate(dt:float):
	for t in cells.values():
		if not t.has("glyph"):continue
		if t.online:t.glyph.modulate=Color.WHITE if not main.wave_active or t.cd<=0 else Color("77716c")
		if t.has("blades"):
			t.blades.visible=t.anim>0.
			if t.anim>0:
				var k=1.-t.anim/.53
				t.blades.scale.y=maxf(.01,minf(1.,minf(k*8.,(1.-k)*2.4)))
		t.anim=maxf(0.,t.anim-dt)
