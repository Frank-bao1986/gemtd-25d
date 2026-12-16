extends Node3D
## 宝石TD 2.5D • 幽晶矿谷。沿用五选一、四向迷宫、祭坛、晋升和战斗状态体系。
## 操作与平衡说明见 docs/改版说明.md。
const STEP = 1.0 / 30.0
var SAVE := "user://qa_checkpoint.json" if OS.get_cmdline_user_args().has("--save-qa") else "user://valley_v1.json"
var paused := false
var rerolled := false
var bank := 0.0
var round_kills := 0
var round_hits := 0
var losses := 0
var auto_start := true
var muted := false
var quiet := false
var sounds := {}
var audio_cd := 0.0
var preview := {}
var preview_at := Vector2i(-5,-5)
var preview_version := -1
var resume_data := {}
var quick := false
var effect_time := 0.0
var chosen_keep: Variant
const HAMMER_COST := 15
const SWAP_COST := 100
var swap_mode:=false
var traps
var show_recipes:=true
const WARRIOR_RACE := {"warrior_b": "sapphire", "warrior_r": "ruby", "warrior_y": "topaz", "warrior_e": "emerald", "warrior_d": "moonstone", "warrior_p": "amethyst"}

# ---------- 数据 ----------
var gems_data: Dictionary
var waves_data: Dictionary
var recipes_data: Dictionary
var map_data: Dictionary
var combo_recipes: Array = []
var combo_by_id: Dictionary = {}
var unlocked_secrets: Dictionary = {}
var grid := GemGrid.new()

# ---------- 局面 ----------
var gold := 0
var mine_hp := 0
var wave := 0
var draft: Array = []
var draft_idx := 0
var phase := "place"            # place | select | altar | wave
var placed_this_wave: Array = []
var placed_gems: Array = []     # {type,lv,cell,cd,node | cid,lv,cell,cd,skill_cd,node}
var blocks: Dictionary = {}     # Vector2i -> Node3D
var enemies: Array = []
var wave_active := false
var spawn_queue: Array = []
var selected_gem: Variant = null
var hammer_mode := false
var msg := ""
var game_over := false
var game_speed := 1
var game_time := 0.0
var rng := RandomNumberGenerator.new()
var hover_cell := Vector2i(-1, -1)

# 祭坛
var altar_options: Array = []
var altar_open := false
var altar_from := ""
var combo_used_this_wave := false

# 统计（冒烟测试断言用）
var stat_spawned := 0
var stat_kills := 0
var stat_damage := 0.0

# ---------- 子系统 ----------
var visuals: GemVisuals
var fx: FX3D
var hud: HUD3D

# ---------- 3D 场景节点 ----------
var cam_rig: Node3D
var cam: Camera3D
var world_root: Node3D
var fx_root: Node3D
var ground_mi: MeshInstance3D
var hover_quad: MeshInstance3D
var selection_ring: MeshInstance3D
# 路线可视化：路面丝带 + 流向箭头 + S/1..5/M 编号圆盘
var route_mi: MeshInstance3D
var route_visible := true

const CAM_PITCH := deg_to_rad(42.0)
const CAM_D_MIN := 8.0
const CAM_D_MAX := 46.0
var cam_d := 28.0
var drag_active := false

func _ready() -> void:
	Engine.max_fps = 60
	_load_json("res://data/gems.json", func(d): gems_data = d)
	_load_json("res://data/waves.json", func(d): waves_data = d)
	_load_json("res://data/recipes.json", func(d): recipes_data = d)
	_load_json("res://data/map.json", func(d): map_data = d)
	_load_json("res://data/combo_recipes.json", func(d): combo_recipes = d.get("combos", []))
	for rec in combo_recipes:
		combo_by_id[String(rec["id"])] = rec
	grid.setup(map_data)
	rng.randomize()
	traps=preload("res://src/traps.gd").new(self)
	visuals = GemVisuals.new(self)
	_build_scene()
	for key in ["place","coin","fusion","start","lose","clear","hit","tap"]:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://art/" + key + ".wav")
		sounds[key] = player
		add_child(player)
	restart()
	if not OS.get_cmdline_user_args().has("--qa") and not OS.get_cmdline_user_args().has("--save-qa") and FileAccess.file_exists(SAVE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if d is Dictionary and d.get("version")==1 and d.get("wave",0)>0:
			resume_data = d
			hud.modal = "resume"

func sound(key:String):
	if not muted and not quick and sounds.has(key):
		sounds[key].play()

func checkpoint():
	if quick or OS.get_cmdline_user_args().has("--qa"):return
	var d = {"version":1,"wave":wave,"gold":gold,"mine":mine_hp,"towers":[],"blocks":[],"draft":draft,"rng":str(rng.state),"kills":stat_kills,"losses":losses,"secrets":unlocked_secrets,"speed":game_speed}
	for g in placed_gems:
		d.towers.append([g.cell.x,g.cell.y,g.get("cid",g.get("type","")),g.lv,g.get("cd",0),g.get("skill_cd",0)])
	d.traps=traps.save_rows()
	for c in blocks:d.blocks.append([c.x,c.y])
	var f=FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()
		DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE+".tmp"),ProjectSettings.globalize_path(SAVE))

func clear_save():
	if not quick and not OS.get_cmdline_user_args().has("--qa") and FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func restore():
	var d=resume_data
	restart()
	wave=int(d.wave)
	mine_hp=int(d.mine)
	gold=int(d.gold)
	draft=d.draft.duplicate(true)
	rng.state=int(d.rng)
	stat_kills=int(d.kills)
	losses=int(d.losses)
	game_speed=int(d.speed)
	unlocked_secrets=d.secrets
	for b in d.blocks:
		var c=Vector2i(b[0],b[1])
		grid.set_block(c,true)
		_make_block(c)
	for row in d.towers:
		var g={"cell":Vector2i(row[0],row[1]),"lv":int(row[3]),"cd":float(row[4]),"skill_cd":float(row[5])}
		g["cid" if combo_by_id.has(row[2]) else "type"]=row[2]
		placed_gems.append(g)
		grid.set_block(g.cell,true)
		_add_gem_visual(g)
	traps.restore(d.get("traps",[]))
	_refresh_ground_colors()
	msg="已恢复第 %d 波开局" % (wave+1)

func restart() -> void:
	paused=false
	bank=0
	losses=0
	chosen_keep=null
	hud.modal=""
	hud.pin=""
	traps.clear()
	selection_ring.visible=false
	cam_d=28.0
	_apply_cam()
	for g in placed_gems: g["node"].queue_free()
	for c in blocks: blocks[c].queue_free()
	for e in enemies:
		if e.has("node"):e.node.queue_free()
	placed_gems.clear(); blocks.clear(); enemies.clear()
	fx.clear()
	grid.reset_blocks()
	_path_ver = -1
	gold = int(map_data["start_gold"]); mine_hp = int(map_data["mine_hp"])
	wave = 0; wave_active = false; spawn_queue.clear(); game_over = false
	selected_gem = null; hammer_mode = false; game_time = 0.0; game_speed = 1
	stat_spawned = 0; stat_kills = 0; stat_damage = 0.0
	unlocked_secrets.clear()
	altar_options.clear(); altar_open = false; altar_from = ""; combo_used_this_wave = false
	hud.hide_altar()
	_refresh_ground_colors()
	next_wave_when_ready()

func _load_json(path: String, setter: Callable) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "无法打开 " + path)
	setter.call(JSON.parse_string(f.get_as_text()))

# ============================================================
# 场景搭建：灯光 / 相机 / 地面 / 拾取
# ============================================================
func _build_scene() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("15232b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("edeaff")
	env.ambient_light_energy=.57
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -31, 0)
	sun.light_energy = .94
	sun.light_color = Color("fff0d7")
	sun.shadow_enabled = true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_opacity=.68
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)
	var rim=DirectionalLight3D.new()
	rim.light_color=Color("96c8ff")
	rim.light_energy=.81
	rim.rotation_degrees=Vector3(-24,141,0)
	add_child(rim)
	var scenery=load("res://models/valley.glb").instantiate()
	visuals.paint_model(scenery)
	add_child(scenery)
	for child in scenery.get_children():
		if child is MeshInstance3D:child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	cam_rig = Node3D.new(); add_child(cam_rig)
	cam = Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.far = 300.0
	cam_rig.add_child(cam)
	_apply_cam()

	world_root = Node3D.new(); add_child(world_root)
	fx_root = Node3D.new(); add_child(fx_root)
	fx = FX3D.new(self, visuals, fx_root)
	hud = HUD3D.new(self)

	# 地面：优先用模型地砖（manifest.tiles，3 款烘焙进单 ArrayMesh），否则程序化 quad
	ground_mi = MeshInstance3D.new()
	ground_mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground_mat.shader=preload("res://src/glade.gdshader")
	ground_mat.set_shader_parameter("meadow",preload("res://art/glade.png"))
	ground_mi.material_override=ground_mat
	add_child(ground_mi)
	_load_tile_meshes()

	# 怪物路线图（丝带+箭头，半透明顶点色）
	route_mi = MeshInstance3D.new()
	var rmat := StandardMaterial3D.new()
	rmat.vertex_color_use_as_albedo = true
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	route_mi.material_override = rmat
	add_child(route_mi)

	hover_quad = MeshInstance3D.new()
	hover_quad.mesh = visuals.quad_mesh()
	hover_quad.material_override = visuals.emissive_mat(Color(1, 1, 1, 0.35))
	hover_quad.visible = false
	hover_quad.rotate_x(-PI / 2)
	world_root.add_child(hover_quad)
	selection_ring = MeshInstance3D.new()
	selection_ring.mesh = visuals.torus_mesh()
	selection_ring.material_override = visuals.emissive_mat(Color(1, 0.9, 0.3, 0.9))
	selection_ring.visible = false
	world_root.add_child(selection_ring)



	# 编号由 HUD 投影绘制，保持远景可读

# ============================================================
# 相机与拾取
# ============================================================
func _apply_cam() -> void:
	_set_cam_focus(Vector3(grid.cols * 0.5, 0.0, grid.rows * 0.5))

func _set_cam_focus(focus: Vector3) -> void:
	cam_rig.position = focus
	var back := Vector3(0, sin(CAM_PITCH), cos(CAM_PITCH)) * 65.0
	cam.position = back
	cam.look_at(focus, Vector3.UP)
	cam.size=cam_d
	cam.position+=cam.transform.basis*Vector3(cam_d*0.208,-cam_d*0.002,0)
	# 立即刷新全局变换：同帧内 _zoom_at 还要用 project_ray_* 反算地面交点
	cam_rig.force_update_transform()
	cam.force_update_transform()
	_update_lv_label_alpha()

## 屏幕点 → 地面（y=0）交点；射线不与地面相交时返回 null
func _screen_to_ground(sp: Vector2) -> Variant:
	var from := cam.project_ray_origin(sp)
	var dir := cam.project_ray_normal(sp)
	if absf(dir.y) < 0.0001: return null
	var t := -from.y / dir.y
	if t < 0.0 or t > 500.0: return null
	return from + dir * t

## 滚轮缩放：朝鼠标指向的地面位置缩放（该点在屏幕上的位置保持不动），
## 而不是绕固定焦点——32×32 的棋盘上找塔时差别很大。
func _zoom_at(sp: Vector2, dir: float) -> void:
	var before: Variant = _screen_to_ground(sp)
	var step := maxf(1.0, cam_d * 0.12)
	var nd := clampf(cam_d + dir * step, CAM_D_MIN, CAM_D_MAX)
	if is_equal_approx(nd, cam_d): return
	cam_d = nd
	_set_cam_focus(cam_rig.position)
	if before == null: return
	var after: Variant = _screen_to_ground(sp)
	if after == null: return
	var b: Vector3 = before
	var a: Vector3 = after
	_pan(b.x - a.x, b.z - a.z)

func focus_cell(c: Vector2i) -> void:
	_set_cam_focus(Vector3(c.x + 0.5, 0.0, c.y + 0.5))

func _pan(dx: float, dz: float) -> void:
	var f := cam_rig.position
	f.x = clampf(f.x + dx, 2.0, grid.cols - 2.0)
	f.z = clampf(f.z + dz, 2.0, grid.rows - 2.0)
	_set_cam_focus(f)

func screen_to_cell(sp: Vector2) -> Vector2i:
	var from := cam.project_ray_origin(sp)
	var dir := cam.project_ray_normal(sp)
	if absf(dir.y) < 0.0001:
		return Vector2i(-1, -1)
	var t := -from.y / dir.y
	if t < 0.0 or t > 500.0:
		return Vector2i(-1, -1)
	var p := from + dir * t
	var c := Vector2i(int(floor(p.x)), int(floor(p.z)))
	return c if grid.in_bounds(c) else Vector2i(-1, -1)

func cell_center3(c: Vector2i) -> Vector3:
	return Vector3(c.x + 0.5, 0.0, c.y + 0.5)

func cell_center(c: Vector2i) -> Vector2:
	return Vector2(float(c.x) + 0.5, float(c.y) + 0.5)

# ============================================================
# 输入
# ============================================================
func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_MIDDLE and not ev.pressed:drag_active=false
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode==KEY_TAB:get_viewport().set_input_as_handled()
		if ev.keycode==KEY_F11:
			var mode=DisplayServer.window_get_mode()
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
			return
		if ev.keycode==KEY_ESCAPE:
			if altar_open:on_altar_skip()
			elif hud.modal=="resume":restore()
			elif hud.modal!="":hud.modal=""
			elif not traps.pending.is_empty():traps.cancel()
			elif selected_gem!=null or hammer_mode:deselect()
			elif not game_over:paused=not paused
			return
		if game_over:
			if ev.keycode==KEY_R:restart()
			return
		if hud.modal!="" or altar_open:return
		if not traps.pending.is_empty() and ev.keycode not in [KEY_C,KEY_T,KEY_P,KEY_G]:return
		if ev.keycode==KEY_SPACE or ev.keycode==KEY_P:
			if paused or wave_active or ev.keycode==KEY_P:paused=not paused
			elif phase=="select" and chosen_keep!=null:confirm_keep(chosen_keep)
			elif phase=="ready":start_wave()
			else:msg="请先放满 5 颗，再选一颗保留"
			return
		if paused:return
		match ev.keycode:
			KEY_TAB:
				if phase=="place" and not draft.is_empty():pick_draft((draft_idx+1)%draft.size())
			KEY_F:open_altar_manual()
			KEY_V:show_recipes=not show_recipes
			KEY_G:hud.open_traps()
			KEY_H:_toggle_hammer()
			KEY_T:_toggle_route()
			KEY_B:hud.modal="book"
			KEY_R:hud.modal="reset"
			KEY_Z:undo()
			KEY_Q:auto_place()
			KEY_C:
				cam_d=28
				_apply_cam()
			KEY_1:game_speed=1
			KEY_2:game_speed=2
			KEY_3:game_speed=4
			KEY_4:game_speed=10
		return
	if hud.modal!="" or paused or game_over or altar_open:return
	if ev is InputEventMouseButton and ev.pressed:
		match ev.button_index:
			MOUSE_BUTTON_LEFT:
				var c:=screen_to_cell(ev.position)
				if c.x>=0:_on_cell_clicked(c)
			MOUSE_BUTTON_RIGHT:
				if not traps.pending.is_empty():traps.cancel()
				else:deselect()
			MOUSE_BUTTON_MIDDLE:drag_active=true
			MOUSE_BUTTON_WHEEL_UP:_zoom_at(ev.position,-1.0)
			MOUSE_BUTTON_WHEEL_DOWN:_zoom_at(ev.position,1.0)
	if ev is InputEventMouseMotion and drag_active:
		if not ev.button_mask & MOUSE_BUTTON_MASK_MIDDLE:drag_active=false
		else:_pan(-ev.relative.x*cam_d/900,-ev.relative.y*cam_d/900/sin(CAM_PITCH))

func deselect():
	traps.pending.clear()
	swap_mode=false
	selected_gem=null
	chosen_keep=null
	selection_ring.visible=false
	hammer_mode=false
	msg=""

func pick_draft(i:int):
	deselect()
	draft_idx=i
	sound("tap")

func pick_keep(g:Dictionary):
	deselect()
	chosen_keep=g
	selection_ring.position=cell_center3(g.cell)+Vector3.UP*.095
	selection_ring.visible=true
	sound("tap")

func _on_cell_clicked(c:Vector2i):
	if game_over or altar_open or paused:return
	if not traps.pending.is_empty():
		traps.place(c)
		return
	if swap_mode:
		swap_combo(selected_gem,c)
		return
	if hammer_mode:
		hammer_smash(c)
		return
	if traps.cells.has(c) and not wave_active:
		traps.move_from(c)
		return
	var g=gem_at(c)
	if selected_gem!=null and selected_gem.has("cid") and not wave_active and g!=selected_gem and (blocks.has(c) or (g!=null and g.has("cid"))):
		hud.confirm_swap(c)
		return
	if phase=="select" and placed_this_wave.has(g):
		if chosen_keep==g:confirm_keep(g)
		else:pick_keep(g)
		return
	if g!=null:
		if selected_gem==g:
			deselect()
		elif selected_gem!=null and not wave_active and not placed_this_wave.has(g) and not placed_this_wave.has(selected_gem) and adjacent(g,selected_gem):
			var a=selected_gem
			deselect()
			if try_merge(a,g):sound("fusion")
		else:
			deselect()
			selected_gem=g
			selection_ring.visible=true
			selection_ring.position=cell_center3(c)+Vector3.UP*.095
		return
	if selected_gem!=null:
		if blocks.has(c) and not wave_active and not placed_this_wave.has(selected_gem):
			swap_block_gem(c,selected_gem)
			sound("tap")
		else:deselect()
		return
	if phase=="place":place_draft_at(c)

func undo():
	if traps.spent_new:
		msg="已消耗本轮宝石铺设陷阱，无法撤回"
		return
	if phase not in ["place","select"] or placed_this_wave.is_empty():return
	var g=placed_this_wave.pop_back()
	deselect()
	draft.push_front({"type":g.type,"lv":g.lv})
	draft_idx=0
	grid.set_block(g.cell,false)
	placed_gems.erase(g)
	g.node.queue_free()
	phase="place"
	_refresh_ground_colors()
	sound("tap")

func reroll():
	if phase!="place" or rerolled or gold<45 or not placed_this_wave.is_empty():return
	gold-=45
	var used=combo_used_this_wave
	deselect()
	roll_draft()
	combo_used_this_wave=used
	rerolled=true
	sound("coin")

func auto_place():
	if phase!="place":return
	deselect()
	var path=map_path()
	var spots=[]
	for c in path:
		for dir in [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]:
			var q:Vector2i=c+dir
			if grid.in_bounds(q) and not grid.is_blocked(q) and not traps.cells.has(q) and not _path_cells.has(q) and not spots.has(q):spots.append(q)
	if spots.size()<draft.size():
		for y in range(32):
			for x in range(32):
				var q=Vector2i(x,y)
				if not grid.is_blocked(q) and not traps.cells.has(q) and not _path_cells.has(q) and not spots.has(q):spots.append(q)
	for i in 5:
		if draft.is_empty() or spots.is_empty():break
		var j=int(spots.size()*(i+.5)/5.0)
		place_draft_at(spots.pop_at(j))

func price(g:Dictionary)->int:
	return [0,65,110,175,260,0][int(g.lv)]

func polish():
	var g=selected_gem
	if g==null or g.has("cid") or placed_this_wave.has(g) or wave_active or g.lv>=5 or gold<price(g):return
	gold-=price(g)
	g.lv+=1
	_rebuild_gem_lv_visuals(g)
	fx.ring(cell_center3(g.cell),1.4,gem_color(g))
	sound("coin")

# 回合流程
func roll_gem_level() -> int:
	var cfg: Dictionary = map_data["gem_levels"]
	var p1: float = maxf(float(cfg["floor"]), 1.0 - float(cfg["decay"]) * float(wave))
	if rng.randf() < p1: return 1
	return rng.randi_range(2, int(cfg["max"]))

func roll_draft() -> void:
	deselect()
	rerolled=false
	draft.clear(); draft_idx = 0
	placed_this_wave.clear()
	combo_used_this_wave = false
	phase = "place"
	var keys := gems_data.keys()
	for i in 5:
		draft.append({"type": keys[rng.randi_range(0, keys.size() - 1)], "lv": roll_gem_level()})

func next_wave_when_ready() -> void:
	if game_over or wave_active: return
	if wave >= int(waves_data["total"]):
		clear_save(); game_over = true; msg = "%d 波全部守住！" % int(waves_data["total"]); return
	traps.new_hand()
	roll_draft()
	if wave>0:checkpoint()
	msg = "放置 5 颗宝石，选 1 颗留作防御塔" if wave==0 else "上波击杀 %d 只   ·   漏怪 %d 只   ·   结算 +%d 金" % [round_kills,round_hits,10+wave*2]

func wave_groups(wave:int)->Array:
	var groups:Array=[]
	for w in waves_data.waves:
		if int(w.wave)==wave:groups=w.groups.duplicate(true)
	if groups.is_empty():
		var rule:Dictionary=waves_data.default_rule
		var order=["grunt","grunt","runner","swarm","brute","armored","shielder","imp","stealth","ghost","titan"]
		var roster=[]
		for t in order:
			if wave>=int(rule.get(t+"_from",22)):roster.append(t)
		var first=roster[(wave*7+2)%roster.size()]
		var second="flyer" if wave%4==0 else roster[(wave*3+1)%roster.size()]
		var count=8+int(wave*.32)
		for t in [first,second]:
			var size=int(count*.65) if groups.is_empty() else int(count*.55)
			if t=="swarm":size*=2
			if t=="titan":size=2+int(wave/25)
			groups.append({"type":t,"count":size,"gap":.22 if t=="swarm" else (1.2 if t=="titan" else .53)})
	if wave % 10 == 0:
		var has_boss := false
		for g in groups:
			if String(g["type"]).begins_with("boss"): has_boss = true
		if not has_boss:
			var btype := "boss"
			if wave >= 50: btype = "boss3"
			elif wave >= 30: btype = "boss2"
			groups.append({"type": btype, "count": 1, "gap": 5.0})
	return groups

func hp_factor(w:int)->float:
	return 1.0+(w-1)*float(waves_data.hp_growth)+(w-1)*(w-1)*float(waves_data.hp_quadratic)

func start_wave() -> void:
	if not traps.pending.is_empty():return
	if phase!="ready" or wave_active or game_over or altar_open or not draft.is_empty() or not placed_this_wave.is_empty() or wave>=int(waves_data.total):return
	deselect()
	wave+=1
	traps.reset_wave()
	round_hits=0
	round_kills=0
	bank=0.0
	var hp_mul:=hp_factor(wave)
	var groups:=wave_groups(wave)
	sound("start")
	refresh_auras()
	spawn_queue.clear()
	var t := 0.0
	for g in groups:
		for i in int(g["count"]):
			spawn_queue.append({"at": game_time + t, "type": g["type"], "hpMul": hp_mul})
			t += float(g["gap"])
		t += 1.5
	wave_active = true
	phase = "wave"
	msg = "第 %d 波开始" % wave

func confirm_keep(g:Dictionary):
	if phase!="select" or not placed_this_wave.has(g) or not draft.is_empty():return
	finish_pick(g)

func finish_pick(g:Variant):
	deselect()
	for o in placed_this_wave.duplicate():
		if not placed_gems.has(o): placed_this_wave.erase(o)
	for o in placed_this_wave:
		if o == g: continue
		var idx := placed_gems.find(o)
		if idx >= 0: placed_gems.remove_at(idx)
		_free_gem_node(o)
		_make_block(o["cell"])
	placed_this_wave.clear()
	selected_gem = null; selection_ring.visible = false
	phase="ready"
	msg="布防完成"
	# 放怪前扫描祭坛：有配方则弹出（每波限一条）
	if not combo_used_this_wave:
		scan_altar()
		if not altar_options.is_empty():
			altar_open = true; altar_from = "keep"
			phase = "altar"
			hud.show_altar(altar_options)
			msg = "合成祭坛：有 %d 条配方可选" % altar_options.size()
			_refresh_ground_colors()
			return
	_refresh_ground_colors()
	if auto_start:start_wave()

func place_draft_at(cell: Vector2i) -> void:
	if phase != "place": return
	if draft_idx < 0 or draft_idx >= draft.size(): return
	if not grid.in_bounds(cell) or grid.is_blocked(cell): return
	if traps.cells.has(cell):msg="此处有陷阱，先将它移走";return
	if grid.waypoints.has(cell):msg="路标必须保持畅通";return
	if not grid.placement_ok(cell):
		msg = "不能把路完全堵死！"; return
	sound("place")
	var d: Dictionary = draft[draft_idx]
	grid.set_block(cell, true)
	var g := {"type": d["type"], "lv": int(d["lv"]), "cell": cell, "cd": 0.0}
	_add_gem_visual(g)
	placed_gems.append(g)
	placed_this_wave.append(g)
	draft.remove_at(draft_idx)
	draft_idx = min(draft_idx, draft.size() - 1)
	msg = ""
	_refresh_ground_colors()
	if draft.is_empty():
		phase = "select"
		msg = "点击本轮宝石，确认保留。也可在祭坛合成。"

func gem_at(c: Vector2i) -> Variant:
	for g in placed_gems:
		if g["cell"] == c: return g
	return null

func adjacent(a: Dictionary, b: Dictionary) -> bool:
	var d: Vector2i = a["cell"] - b["cell"]
	return abs(d.x) + abs(d.y) == 1

func _make_block(cell: Vector2i) -> void:
	var node := visuals.block_model()
	node.position = cell_center3(cell)
	world_root.add_child(node)
	blocks[cell] = node
	node.rotation.y=fmod(cell.x*2.312+cell.y*7.458,TAU)

func _consume_gem(g: Dictionary) -> void:
	# 合成消耗：原位变石块（与 2D 版一致）
	placed_gems.erase(g)
	placed_this_wave.erase(g)
	_free_gem_node(g)
	_make_block(g["cell"])
	if g == selected_gem:
		selected_gem = null; selection_ring.visible = false

func _free_gem_node(g: Dictionary) -> void:
	if g.has("node"): g["node"].queue_free()

# ============================================================
# 合成：普通合并 + 战士晋升 + 组合配方（规则与 2D 版一致）
# ============================================================
func try_merge(a: Dictionary, b: Dictionary) -> bool:
	if wave_active or a==b or not placed_gems.has(a) or not placed_gems.has(b):return false
	# 合成塔不参与普通合并；战士可用「战士 + 同色≥Lv3宝石」晋升
	if a.has("cid") or b.has("cid"):
		var w: Variant = null; var mat: Variant = null
		if a.has("cid") and WARRIOR_RACE.has(a["cid"]): w = a; mat = b
		elif b.has("cid") and WARRIOR_RACE.has(b["cid"]): w = b; mat = a
		if w == null: msg = "合成塔之间不能合并"; return false
		if mat.has("cid"): msg = "合成塔之间不能合并"; return false
		if not adjacent(a, b): msg = "需要相邻"; return false
		if String(mat["type"]) != WARRIOR_RACE[w["cid"]]: msg = "战士晋升需要同色宝石"; return false
		if int(mat["lv"]) < 3: msg = "战士晋升需要Lv3以上同色宝石"; return false
		if w.lv>=5:msg="战士已满级";return false
		_consume_gem(mat)
		w["lv"] = int(w["lv"]) + 1
		_rebuild_gem_lv_visuals(w)
		msg = "%s 晋升 Lv%d（技能强化）" % [combo_by_id[w["cid"]]["name"], int(w["lv"])]
		fx.ring(cell_center3(w["cell"]), 1.2, Color(1, 0.85, 0.4), 0.6)
		return true
	if a == b: return false
	var lv_a := int(a["lv"]); var lv_b := int(b["lv"])
	if lv_a != lv_b: msg = "等级不同不能合成"; return false
	if lv_a >= int(recipes_data["max_level"]): msg = "已满级"; return false
	if not adjacent(a, b): msg = "需要相邻"; return false
	if a["type"] == b["type"]:
		# 连通组 ≥4 → 升2级（4合1）
		var group: Array = [a, b]
		var j=0
		while j<group.size() and group.size()<4:
			for g in placed_gems:
				if g.has("cid") or g in group or g.type!=a.type or int(g.lv)!=lv_a:continue
				if placed_this_wave.has(g) and not placed_this_wave.has(a) and not placed_this_wave.has(b):continue
				if adjacent(g,group[j]):group.append(g)
				if group.size()>=4:break
			j+=1
		if group.size()>=4 and lv_a<=3:
			b["lv"]=lv_a+2
			var consumed := 0
			for g in group:
				if g == b: continue
				if consumed >= 3: break
				_consume_gem(g)
				consumed += 1
			msg = "4合1：%s 升到 Lv%d" % [gems_data[b["type"]]["name"], int(b["lv"])]
			_rebuild_gem_lv_visuals(b)
			fx.ring(cell_center3(b["cell"]), 1.4, gem_color(b), 0.7)
			fx.burst(cell_center3(b["cell"]) + Vector3(0, 0.8, 0), gem_color(b), 0.5, 1.0)
			return true
		b["lv"] = lv_a + 1
		_consume_gem(a)
		msg = "%s 升到 Lv%d" % [gems_data[b["type"]]["name"], int(b["lv"])]
		_rebuild_gem_lv_visuals(b)
		fx.ring(cell_center3(b["cell"]), 1.2, gem_color(b), 0.6)
		return true
	msg="仅可合并相邻的同色同级宝石，异色请用祭坛"
	return false

func merge_partner(g:Variant):
	if g==null or g.has("cid"):return null
	for a in placed_gems:
		if g==a or not adjacent(a,g):continue
		if a.has("cid"):
			if WARRIOR_RACE.get(a.cid,"")==g.type and a.lv<5 and g.lv>=3:return a
		elif a.type==g.type and g.lv==a.lv and g.lv<5:return a
	return null

func merge_pick():
	var g=chosen_keep
	var a=merge_partner(g)
	if a==null or phase!="select":return
	if a.has("cid"):
		if try_merge(g,a):finish_pick(null)
	elif try_merge(a,g):confirm_keep(g)
	sound("fusion")

# ---------- 合成祭坛（36 条配方） ----------
func open_altar_manual() -> void:
	if wave_active or altar_open or game_over:return
	if combo_used_this_wave:
		msg = "本波已合成过 1 条（每波限一条）"; return
	scan_altar()
	if altar_options.is_empty():
		msg = "暂无可用配方，放满后可使用本轮宝石"; return
	deselect()
	altar_open = true; altar_from = phase
	phase = "altar"
	hud.show_altar(altar_options)
	msg = "合成祭坛：选一条合成"

func scan_altar() -> void:
	altar_options.clear()
	for rec in combo_recipes:
		var chosen: Array = []
		if rec.has("special_requires"):
			if _match_special(String(rec["special_requires"]), chosen):
				altar_options.append({"recipe": rec, "gems": chosen})
		elif _match_recipe(rec["requires"], chosen):
			altar_options.append({"recipe": rec, "gems": chosen})

func eligible(g:Dictionary)->bool:
	return phase!="place" or not placed_this_wave.has(g)

func _match_special(kind: String, chosen: Array) -> bool:
	if kind == "five_colors_min4":
		var by_color: Dictionary = {}
		for g in placed_gems:
			if not eligible(g) or g.has("cid") or int(g["lv"]) < 4: continue
			var t := String(g["type"])
			if not by_color.has(t): by_color[t] = g
		if by_color.size() >= 5 and placed_gems.any(func(q):return eligible(q) and not q.has("cid") and q.lv<5):
			var i := 0
			for t in by_color:
				if i >= 5: break
				chosen.append(by_color[t]); i += 1
			return true
		return false
	if kind == "warriors5x3":
		var by_war: Dictionary = {}
		for g in placed_gems:
			if not g.has("cid") or not WARRIOR_RACE.has(g["cid"]): continue
			if int(g["lv"]) < 5: continue
			by_war[String(g["cid"])] = g
		if by_war.size() >= 3:
			var i := 0
			for cid in by_war:
				if i >= 3: break
				chosen.append(by_war[cid]); i += 1
			return true
		return false
	return false

func _match_recipe(need: Array, chosen: Array) -> bool:
	if need.is_empty(): return true
	var t: String = String(need[0][0]); var lv := int(need[0][1])
	for g in placed_gems:
		if chosen.has(g) or not eligible(g): continue
		if t.begins_with("@"):
			if not g.has("cid") or String(g["cid"]) != t.substr(1): continue
		else:
			if g.has("cid") or String(g["type"]) != t or int(g["lv"]) != lv: continue
		chosen.append(g)
		if _match_recipe(need.slice(1), chosen): return true
		chosen.pop_back()
	return false

func execute_combo(opt: Dictionary) -> void:
	var rec: Dictionary = opt["recipe"]
	var mat_gems: Array = opt["gems"]
	if mat_gems.is_empty() or combo_used_this_wave or wave_active:return
	for q in mat_gems:
		if q not in placed_gems:return
	var use_new=mat_gems.any(func(q):return placed_this_wave.has(q))
	deselect()
	sound("fusion")
	# 贤者之石：不产塔，自选一座未满级普通塔直升 1 级（不消耗）
	if bool(rec.get("boost", false)):
		var target=opt.get("target",null)
		if target==null:
			for q in placed_gems:
				if eligible(q) and not q.has("cid") and q.lv<5:target=q;break
		if target!=null and not target.has("cid") and target.lv<5 and target in placed_gems:
			unlocked_secrets[rec.id]=true
			target["lv"] = int(target["lv"]) + 1
			var tp := cell_center3(target["cell"])
			for i in 3: fx.ring(tp, 1.6, Color(1, 0.85, 0.4, 0.9), 0.5 + 0.15 * i)
			_rebuild_gem_lv_visuals(target)
			msg = "贤者之石：%s 直升 Lv%d！" % [gems_data[target["type"]]["name"], int(target["lv"])]
		combo_used_this_wave = true
		if altar_open: close_altar_and_continue()
		return
	var core_cell: Vector2i = mat_gems[0]["cell"]
	for g in mat_gems:
		if g["cell"] == core_cell: continue
		_consume_gem(g)
	var cg := {"cid": rec["id"], "lv": 1, "cell": core_cell, "cd": 0.0, "skill_cd": 0.0}
	placed_gems.erase(mat_gems[0])
	if placed_this_wave.has(mat_gems[0]): placed_this_wave.erase(mat_gems[0])
	_free_gem_node(mat_gems[0])
	placed_gems.append(cg)
	_add_gem_visual(cg)
	combo_used_this_wave = true
	var first_secret := bool(rec.get("secret", false)) and not unlocked_secrets.has(rec["id"])
	if first_secret: unlocked_secrets[rec["id"]] = true
	var cp := cell_center3(core_cell)
	for i in 3: fx.ring(cp, 1.6, Color(1, 0.85, 0.4, 0.9), 0.5 + 0.15 * i)
	fx.burst(cp + Vector3(0, 0.8, 0), Color(1, 0.9, 0.5), 0.6, 1.2)
	fx.text(cp, String(rec["name"]), Color(1, 0.9, 0.5), 40, 1.1)
	if cam_d<25:focus_cell(core_cell)
	msg = "发现秘方：%s！已解锁图鉴" % String(rec["name"]) if first_secret else "合成成功：%s！" % String(rec["name"])
	_refresh_ground_colors()
	if use_new:
		altar_open=false
		altar_options.clear()
		hud.hide_altar()
		finish_pick(null)
	elif altar_open:close_altar_and_continue()

func on_altar_pick(opt: Dictionary) -> void:
	execute_combo(opt)

func on_altar_skip() -> void:
	msg = "已跳过合成（材料保留）"
	close_altar_and_continue()

func close_altar_and_continue() -> void:
	altar_open = false; altar_options.clear()
	hud.hide_altar()
	if altar_from=="keep":
		phase="ready"
		if auto_start:start_wave()
	else:phase=altar_from
	altar_from=""

# Preview counts provisional gems too. Crafting eligibility still uses eligible().
func uses_gem(rec:Dictionary,g:Dictionary)->bool:
	if rec.has("pair"):return g.get("type","") in rec.pair
	if rec.has("special_requires"):
		if rec.special_requires=="five_colors_min4":return not g.has("cid") and g.lv>=4
		return WARRIOR_RACE.has(g.get("cid","")) and g.lv==5
	for req in rec.requires:
		if req[0]=="@"+g.get("cid","") or (g.get("type","")==req[0] and g.lv==req[1]):return true
	return false

func stock(include_new:bool)->Dictionary:
	var counts={}
	var colors={}
	var warriors={}
	var upgradable=false
	for g in placed_gems:
		if not include_new and not eligible(g):continue
		var id:String
		if g.has("cid"):
			id="@"+g.cid
			if WARRIOR_RACE.has(g.cid) and g.lv==5:warriors[g.cid]=true
		else:
			id=g.type+str(int(g.lv))
			counts[g.type]=int(counts.get(g.type,0))+1
			if g.lv>=4:colors[g.type]=true
			if g.lv<5:upgradable=true
		counts[id]=int(counts.get(id,0))+1
	return {"counts":counts,"colors":colors,"warriors":warriors,"upgradable":upgradable}

func needs(rec:Dictionary,inventory:Dictionary)->Dictionary:
	var missing={}
	var total=0
	if rec.has("special_requires"):
		var colors=rec.special_requires=="five_colors_min4"
		total=maxi(0,5-inventory.colors.size() if colors else 3-inventory.warriors.size())
		if total>0:missing["其他颜色的 4 级以上宝石" if colors else "其他职业的 5 级战士"]=total
		if colors and not inventory.upgradable and total==0:
			missing["可升阶的普通塔"]=1
			total=1
	else:
		var trap=rec.has("pair")
		var taken={}
		for req in rec.pair if trap else rec.requires:
			var key:String=req if trap else req[0]
			var label:String
			if key.begins_with("@"):label=combo_by_id[key.substr(1)].name
			else:
				label=gems_data[key].name
				if not trap:
					key+=str(int(req[1]))
					label+=" %d级"%int(req[1])
			taken[key]=int(taken.get(key,0))+1
			if taken[key]>int(inventory.counts.get(key,0)):
				missing[label]=int(missing.get(label,0))+1
				total+=1
	var parts=[]
	for key in missing:parts.append(key+(" ×%d"%missing[key] if missing[key]>1 else ""))
	return {"n":total,"text":"、".join(parts)}

func recipe_missing(rec:Dictionary)->int:
	return needs(rec,stock(false)).n

# ---------- 锤子与交换 ----------
func _toggle_hammer() -> void:
	if wave_active:return
	var prev=hammer_mode
	deselect()
	hammer_mode = not prev
	msg = "锤子模式：点击石块将其击碎（%d 金币）· 右键取消" % HAMMER_COST if hammer_mode else "已退出锤子模式"

func hammer_smash(cell: Vector2i) -> void:
	if wave_active:return
	if blocks.has(cell):
		if gold < HAMMER_COST:
			msg = "金币不足：砸石头需要 %d 金币" % HAMMER_COST
			return
		sound("coin")
		gold -= HAMMER_COST
		blocks[cell].queue_free()
		blocks.erase(cell)
		grid.set_block(cell, false)
		var cc := cell_center3(cell)
		fx.burst(cc + Vector3(0, 0.4, 0), Color(0.7, 0.7, 0.75), 0.5, 1.2)
		fx.text(cc, "-%d" % HAMMER_COST, Color(1, 0.85, 0.3), 24, 0.8)
		msg = "石块已击碎（-%d 金币）" % HAMMER_COST
		_refresh_ground_colors()
	elif gem_at(cell) != null:
		msg = "锤子只能砸碎石块，不能砸宝石塔"
	else:
		msg = "这里没有石块"

func arm_swap():
	if selected_gem==null or not selected_gem.has("cid") or wave_active:return
	if gold<SWAP_COST:
		msg="换位需要 100 金"
		return
	swap_mode=true
	msg="点击任意石块或另一座合成塔换位，花费 100 金"

func valid_swap(g,c:Vector2i)->bool:
	if g==null or g not in placed_gems or not g.has("cid") or g.cell==c:return false
	if not traps.can_plan() or not traps.pending.is_empty() or g in placed_this_wave:return false
	var other=gem_at(c)
	return blocks.has(c) or (other!=null and other.has("cid") and other not in placed_this_wave)

func swap_combo(g,c:Vector2i)->bool:
	if not valid_swap(g,c):
		msg="只能选择其他合成塔或石块，右键取消"
		return false
	if gold<SWAP_COST:
		msg="金币不足，换位需要 100 金"
		return false
	var old:Vector2i=g.cell
	var other=gem_at(c)
	if other!=null:
		other.cell=old
		other.node.position=cell_center3(old)
	else:_move_stone(c,old)
	g.cell=c
	g.node.position=cell_center3(c)
	gold-=SWAP_COST
	deselect()
	sound("coin")
	_refresh_ground_colors()
	for cell in [old,c]:fx.ring(cell_center3(cell),.89,Color("ffcc74"),.47)
	msg="合成塔已换位，花费 100 金"
	return true

func _move_stone(src:Vector2i,dst:Vector2i):
	var rock=blocks[src]
	blocks.erase(src)
	blocks[dst]=rock
	rock.position=cell_center3(dst)

func swap_block_gem(bcell:Vector2i,g:Dictionary)->void:
	if g.has("cid"):
		swap_combo(g,bcell)
		return
	if not traps.can_plan() or g not in placed_gems or g in placed_this_wave or not blocks.has(bcell):return
	_move_stone(bcell,g.cell)
	g.cell=bcell
	g.node.position=cell_center3(bcell)
	selection_ring.position=cell_center3(bcell)+Vector3.UP*.1
	msg="已交换位置"
	_refresh_ground_colors()

# ============================================================
# 3D 视觉挂载（模型全部出自 GemVisuals：用户模型或基础模型）
# ============================================================
func gem_color(g: Dictionary) -> Color:
	if g.has("cid"):
		var c: Array = combo_by_id[g["cid"]]["color"]
		return Color(c[0], c[1], c[2])
	var c2: Array = gems_data[g["type"]]["color"]
	return Color(c2[0], c2[1], c2[2])

func gem_name(g: Dictionary) -> String:
	if g.has("cid"): return String(combo_by_id[g["cid"]]["name"])
	return String(gems_data[g["type"]]["name"])

func gem_special(g: Dictionary) -> String:
	if g.has("cid"): return String(combo_by_id[g["cid"]].get("special", ""))
	return String(gems_data[g["type"]]["special"])

func gem_skill(g: Dictionary) -> String:
	if g.has("cid"): return String(combo_by_id[g["cid"]].get("skill", ""))
	return ""

func gem_base(g: Dictionary) -> Dictionary:
	if g.has("cid"): return combo_by_id[g["cid"]]["base"]
	return gems_data[g["type"]]["base"]

func gem_dmg_type(g: Dictionary) -> String:
	if g.has("cid"): return String(combo_by_id[g["cid"]]["dmgType"])
	return String(gems_data[g["type"]]["dmgType"])

func table(g:Dictionary)->Dictionary:
	return combo_by_id[g.cid] if g.has("cid") else gems_data[g.type]

func radius(g:Dictionary)->float:
	return float(gem_base(g).range)+(g.lv-1)*.18

func attack(g:Dictionary)->float:
	return float(gem_base(g).dmg)*pow(1.42,g.lv-1)

func rate_of(g:Dictionary)->float:
	return float(gem_base(g).rate)*(1+.08*(g.lv-1))*_aura_haste

func stats(g:Dictionary)->String:
	var kind={"physical":"物理","magic":"魔法","pure":"纯粹"}[gem_dmg_type(g)]
	return "%s %d   ×%.2f/秒   %.1f 格" % [kind,roundi(attack(g)*aura_damage_mult(g)),rate_of(g),radius(g)]

func gem_tip(g:Dictionary)->String:
	var lines=["%s  Lv.%d"%[gem_name(g),g.lv],stats(g),table(g).desc]
	if g.has("cid") and WARRIOR_RACE.has(g.cid) and g.lv>1:lines.append("技能冷却缩短至基础的 %.0f%%"%(100/(1+.25*(g.lv-1))))
	if wave_active:lines.append("本波伤害  %d"%int(g.get("dealt",0)))
	return "\n".join(lines)

## 悬停敌人的详情卡
func enemy_tip(e: Dictionary) -> String:
	var et: Dictionary = waves_data["enemies"][e["type"]]
	var lines: Array = [String(et["name"])]
	lines.append("生命 %d / %d   突破 −%d" % [ceili(e.hp),ceili(e.maxhp),et.leak])
	lines.append("速度 %.1f · 赏金 %d" % [float(et["speed"]), int(et["bounty"])])
	var ar := float(et["armor"]); var mr := float(et["magicRes"])
	if ar > 0.0: lines.append("护甲 %d%%（物理减伤）" % int(round(ar * 100)))
	if mr > 0.0: lines.append("魔抗 %d%%（魔法减伤）" % int(round(mr * 100)))
	if bool(et.get("fly", false)): lines.append("飞行：无视地块直线飞行")
	if bool(et.get("stealth", false)): lines.append("隐身：需真视才能攻击")
	if bool(et.get("enrage", false)): lines.append("狂暴：血量低于 50% 时速度 ×1.8")
	return "\n".join(lines)

## 悬停详情：优先敌人（取离射线落点最近的），其次本格宝石塔
func _hover_tip(mp: Vector2, cell: Vector2i) -> String:
	if wave_active and not enemies.is_empty() and cell.x >= 0:
		var best:Variant=null
		var best_d=clampf(535/cam_d,15,60)
		for e in enemies:
			var d=cam.unproject_position(elev(e,1.25 if e.fly else .55)).distance_to(mp)
			if d<best_d:best=e;best_d=d
		if best!=null:return enemy_tip(best)
	if cell.x >= 0:
		var g: Variant = gem_at(cell)
		if g != null: return gem_tip(g)
	return ""

func _add_gem_visual(g: Dictionary) -> void:
	var root := Node3D.new()
	root.position = cell_center3(g["cell"])
	var model := visuals.gem_model(g)
	model.name = "Model"
	root.add_child(model)
	_add_contact_blob(root, visuals.model_aabb(model), 0.02)
	g.prism=model.get_node_or_null("Prism")
	g.orbit=model.get_node_or_null("Orbit")
	if g.prism:g.float_y=g.prism.position.y
	_build_gem_lv_visuals(g, root, gem_color(g))
	g["node"] = root
	world_root.add_child(root)

## 接触阴影：一块径向渐隐的暗色贴片压在地面上，配合 SSAO 消除模型"浮"感
func _add_contact_blob(root: Node3D, box: AABB, y: float) -> void:
	var blob := MeshInstance3D.new()
	blob.name = "Blob"
	blob.mesh = visuals.quad_mesh()
	blob.material_override = visuals.blob_mat()
	blob.rotation.x = -PI / 2
	blob.position = Vector3(0, y, 0)
	var s := clampf(maxf(box.size.x, box.size.z) * 1.35, 0.7, 1.9)
	blob.scale = Vector3(s, s, 1.0)
	root.add_child(blob)

## 等级环 + 等级标签（LV 前缀命名，升阶时按名字清掉重建）
func _build_gem_lv_visuals(g: Dictionary, root: Node3D, col: Color) -> void:
	for i in (1 if int(g.lv)>1 else 0):
		var ring := MeshInstance3D.new()
		ring.name = "LVring%d" % i
		var t := TorusMesh.new()
		t.inner_radius=.468;t.outer_radius=.481;t.rings=24;t.ring_segments=4
		ring.mesh = t
		ring.material_override = visuals.emissive_mat(Color(col,.58))
		ring.position = Vector3(0, 0.06 + i * 0.05, 0)
		root.add_child(ring)
	# 迷你徽章：只显示 Lv（名字走悬停详情卡），字号×像素=世界高度约 0.17，不到 1/5 格。
	# 高度按模型实际顶部定位（原来固定 y=1.5，矮宝石的标签会飘在塔上方很远、和后排塔的标签叠在一起）。
	var top := 0.9
	var mn := root.get_node_or_null("Model")
	if mn is Node3D: top = visuals.model_height(mn)
	var lbl := Label3D.new()
	lbl.name = "LVlabel"
	lbl.text = str(int(g.lv)) if not g.has("cid") or WARRIOR_RACE.has(g.cid) else ""
	lbl.font_size = 22
	lbl.pixel_size = 0.018
	lbl.position = Vector3(.33,.38,.35)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.outline_size = 6
	lbl.modulate = Color(1, 1, 1, 0.9 * _lv_label_alpha)
	lbl.visible = _lv_label_alpha > 0.01
	root.add_child(lbl)

## 近景时相邻塔的 Lv 标签会互相遮挡：拉近时淡出、拉远时恢复
var _lv_label_alpha := 1.0
func _update_lv_label_alpha() -> void:
	var a := clampf((cam_d - 11.0) / 5.0, 0.0, 1.0)
	if is_equal_approx(a, _lv_label_alpha): return
	_lv_label_alpha = a
	for g in placed_gems:
		var n: Node3D = g["node"]
		if n == null or not is_instance_valid(n): continue
		var lbl := n.get_node_or_null("LVlabel") as Label3D
		if lbl == null: continue
		lbl.modulate = Color(1, 1, 1, 0.9 * a)
		lbl.visible = a > 0.01

func _rebuild_gem_lv_visuals(g: Dictionary) -> void:
	var root: Node3D = g["node"]
	if root == null or not is_instance_valid(root): return
	for ch in root.get_children():
		if String(ch.name).begins_with("LV"):
			root.remove_child(ch)
			ch.queue_free()
	_build_gem_lv_visuals(g, root, gem_color(g))

## 3色合成换色后重建模型主体
func _rebuild_gem_visual(g: Dictionary) -> void:
	var root: Node3D = g["node"]
	if root == null or not is_instance_valid(root): return
	for ch in root.get_children():
		if String(ch.name) == "Model": ch.queue_free()
	var model := visuals.gem_model(g)
	model.name = "Model"
	root.add_child(model)

# ============================================================
# 敌人：出怪与移动（寻路复用 GemGrid；冻结/中毒/狂暴/回血与 2D 版一致）
# ============================================================
var _path_cache: Array[Vector2i] = []
var _path_ver := -1
func map_path() -> Array[Vector2i]:
	if _path_ver != grid.version:
		_path_cache = grid.full_path()
		_path_ver = grid.version
	return _path_cache

func spawn_enemy(s: Dictionary) -> void:
	var et: Dictionary = waves_data["enemies"][s["type"]]
	var hp := roundf(float(et["hp"]) * float(s["hpMul"]))
	var e := {
		"type": s["type"], "hp": hp, "maxhp": hp,
		"speed": float(et["speed"]), "x": float(grid.spawn.x) + 0.5, "y": float(grid.spawn.y) + 0.5,
		"path": map_path(), "pi": 0, "slow_t": 0.0, "freeze_t": 0.0,
		"poison_t": 0.0, "poison_dps": 0.0, "leaked": false,
	}
	e["et"]=et
	e["fly"]=et.get("fly",false)
	e["boss"]=String(e.type).begins_with("boss")
	e["pi"]=1
	e["progress"]=0.0
	e.lane=sin(stat_spawned*4.12)*.178
	if not quick:_add_enemy_visual(e)
	enemies.append(e)
	stat_spawned += 1

func _add_enemy_visual(e: Dictionary) -> void:
	e.et=waves_data.enemies[e.type]
	var et: Dictionary = waves_data["enemies"][e["type"]]
	var root := Node3D.new()
	var fly := bool(et.get("fly", false))
	var base_y := 0.0 if fly else -ENEMY_GROUND_Y
	var model := visuals.enemy_model(e["type"], et, base_y)
	model.name = "Model"
	root.add_child(model)
	root.position = Vector3(e["x"], ENEMY_FLY_Y if fly else ENEMY_GROUND_Y, e["y"])
	# 接触阴影：贴在地面（而不是跟着模型悬空），飞行怪的影子落在正下方
	var ground_local := -(ENEMY_FLY_Y if fly else ENEMY_GROUND_Y)
	_add_contact_blob(root, visuals.model_aabb(model), ground_local + 0.02)
	# —— 血条：深色底 + 左对齐填充，浮在模型头顶（按模型实际高度定位，飞行怪/BOSS 都适用）——
	var top := visuals.model_height(model) + base_y
	var bar := Node3D.new()
	bar.name = "HPBar"
	bar.position = Vector3(0, top + 0.34, 0)
	var bg := MeshInstance3D.new()
	var bgq := QuadMesh.new(); bgq.size = Vector2(.824,.112)
	bg.mesh = bgq
	bg.material_override = visuals.emissive_mat(Color(.015,.02,.03,.97))
	bar.add_child(bg)
	# 外层节点是缩放枢轴（贴在填充条左端）：scale.x 收缩时左端固定，血条从左往右减
	# （Godot 4.3 QuadMesh 无 center 属性，用 父枢轴 + 子网格偏移 实现）
	var fill := Node3D.new()
	fill.position = Vector3(-0.39,0,.002)
	var fq := QuadMesh.new(); fq.size = Vector2(0.78, 0.065)
	var fm := MeshInstance3D.new()
	fm.mesh = fq
	fm.position = Vector3(0.39, 0.0, 0.0)
	fm.material_override = visuals.emissive_mat(HP_GREEN)
	fill.add_child(fm)
	bar.add_child(fill)
	bar.visible = false
	root.add_child(bar)
	# Boss 保留数字血量（血量巨大，光看比例条不直观）
	var is_boss := String(e["type"]).begins_with("boss")
	var lbl := Label3D.new()
	lbl.text = ""
	lbl.font_size = 18
	lbl.pixel_size = 0.007
	lbl.outline_size = 5
	lbl.position = Vector3(0, top + 0.64, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.visible = is_boss
	root.add_child(lbl)
	e["node"] = root
	e.model=model
	e.joints=[]
	for joint in model.get_children():
		if "Foot" in joint.name or "Arm" in joint.name or "Wing" in joint.name:
			var side=-1 if joint.name.begins_with("L") or joint.name.ends_with("L") else 1
			if joint.name.ends_with("1"):side*=-1
			e.joints.append([joint,side,"Wing" in joint.name])
	e["fly"] = fly
	e["hp_bar"] = bar
	e["hp_fill"] = fill
	e["boss"] = is_boss
	e["hp_label"] = lbl
	world_root.add_child(root)

const HP_GREEN := Color(0.15, 0.8, 0.28)
const HP_YELLOW := Color(0.95, 0.75, 0.12)
const HP_RED := Color(0.9, 0.14, 0.14)
## 敌人根节点离地高度。敌人模型按「底面贴地」制作，所以地面怪的模型子节点要下沉同样距离。
const ENEMY_GROUND_Y := 0.55
const ENEMY_FLY_Y := 0.9

func settle():
	for i in range(enemies.size()-1,-1,-1):
		var e=enemies[i]
		if e.hp>0 and not e.leaked:continue
		if e.leaked:
			losses+=1
			round_hits+=1
			mine_hp=maxi(0,mine_hp-int(e.et.leak))
			if not quick:fx.text(cell_center3(grid.exit_pt),"−%d"%e.et.leak,Color.SALMON,42)
			sound("lose")
		else:
			stat_kills+=1
			round_kills+=1
			gold+=int(e.et.bounty)
			if not quick:
				var ep=e.node.position
				fx.burst(ep, Color("ffbb58") if e.boss else Color("97eeff"),.4,1.6 if e.boss else .65)
				if e.boss:fx.ring(ep,2.4,Color.GOLD,.8)
				if game_speed<=2 or e.boss:fx.gold_text(ep,int(e.et.bounty))
		if not quick:e.node.queue_free()
		enemies.remove_at(i)

# Movement consumes all fractional distance even when crossing a waypoint.
func update_enemies(dt:float)->void:
	for e in enemies:
		if e.hp<=0:continue
		var et:Dictionary=e.et
		if not traps.cells.is_empty():
			traps.tick_status(e,dt)
			if e.hp<=0:continue
		if e.poison_t>0:
			var tick=minf(dt,e.poison_t)*e.poison_dps
			e.poison_t-=dt
			damage(e,tick,e.get("poison_source",{}))
		if e.hp<=0:continue
		if et.has("regen"):e.hp=minf(e.maxhp,e.hp+et.regen*dt)
		var speed=e.speed
		if e.freeze_t>0 or e.get("bind_t",0.)>0:speed=0
		elif e.slow_t>0:speed*=1.0-e.get("slow",.35)
		e.freeze_t=maxf(0,e.freeze_t-dt)
		e.slow_t=maxf(0,e.slow_t-dt)
		if et.get("enrage",false) and e.hp<e.maxhp*.5:speed*=1.8
		var remain:float=speed*dt
		while remain>.00001:
			var target=cell_center(grid.exit_pt if e.fly else e.path[e.pi])
			var pos=Vector2(e.x,e.y)
			var delta=target-pos
			var travel=delta.length()
			if travel>.001:e.yaw=atan2(delta.x,delta.y)
			var next=pos.move_toward(target,remain)
			e.x=next.x
			e.y=next.y
			remain-=travel
			if remain>=0:
				e.pi+=1
				if e.fly or e.pi>=e.path.size():
					e.leaked=true
					break
		e.progress=(e.x-.5)/31.0 if e.fly else (e.pi-1.0)/maxi(1,e.path.size()-1)
	settle()

func sync_units():
	for e in enemies:
		var t=game_time*minf(e.speed*3.4,12.0)+e.x*.2
		var walk=0.0 if e.freeze_t>0 or e.get("bind_t",0.)>0 else sin(t)
		var angle=float(e.get("yaw",0))
		var off=float(e.get("lane",0.0))
		e.node.position=Vector3(e.x+cos(angle)*off,ENEMY_FLY_Y if e.fly else ENEMY_GROUND_Y,e.y-sin(angle)*off)
		e.model.rotation.y=e.get("yaw",0)
		e.model.position.y=(.112*walk if e.fly else -ENEMY_GROUND_Y+.058*absf(walk))
		if e.get("dots",{}).has("quake"):
			e.model.position.y+=.084*absf(sin(game_time*29.))
			e.node.position.x+=.059*sin(game_time*31.)
		for joint in e.joints:
			if joint[2]:joint[0].rotation.z=walk*.52*joint[1]
			else:joint[0].rotation.x=walk*.435*joint[1]
		if e.et.get("stealth",false) and e.get("stealth_dim",true)==e.get("revealed",false):
			e.stealth_dim=not e.get("revealed",false)
			visuals.set_ghost(e.model,e.stealth_dim)
		var pct=clampf(e.hp/e.maxhp,0,1)
		e.hp_bar.visible=true
		e.hp_bar.basis=cam.global_transform.basis
		e.hp_fill.scale.x=maxf(.01,pct)
		var col=HP_GREEN if pct>.6 else (HP_YELLOW if pct>.3 else HP_RED)
		if e.freeze_t>0:col=Color.CYAN
		elif e.get("bind_t",0.)>0:col=Color("64efc0")
		elif e.get("mark_t",0.)>0:col=Color("ff76b0")
		elif e.poison_t>0 or e.get("dots",{}).has("venom"):col=Color("bf79ff")
		e.hp_fill.get_child(0).material_override=visuals.emissive_mat(col)
		if e.boss:e.hp_label.text="%d%%"%ceili(pct*100)

var _aura_haste:=1.0
var sights=[]
func refresh_auras():
	sights.clear()
	_aura_haste=1.0
	for g in placed_gems:
		var rec=table(g)
		if rec.get("sight",false):sights.append([cell_center(g.cell),radius(g)])
		if gem_special(g)=="aura_haste":_aura_haste=1.25
	for g in placed_gems:
		g.amp=aura_damage_mult(g)
		g.center=cell_center(g.cell)
		g.radius2=radius(g)*radius(g)
		g.sp=gem_special(g)
		g.sk=gem_skill(g)
		g.burn=table(g).get("burn",0)
		g.dealt=0.0

func slow(e,amount,time):
	if e.slow_t<=0 or e.get("slow",0)<=amount:
		e.slow_t=time
		e.slow=amount

func damage(e,amount,g):
	if e.hp<=0:return
	if e.get("mark_t",0.)>0:amount*=1.+traps.recipes.mark.amp
	var hit=minf(amount,e.hp)
	e.hp-=hit
	stat_damage+=hit
	if not g.is_empty():
		g.dealt=g.get("dealt",0)+hit
		if e.hp<=0 and "blood" in g.get("sp",""):
			mine_hp=mini(mine_hp+1,int(map_data.mine_hp))

func update_gems(dt:float)->void:
	for e in enemies:
		e.pos=Vector2(e.x,e.y)
		e.revealed=not e.et.get("stealth",false)
		if not e.revealed:
			for area in sights:
				if e.pos.distance_to(area[0])<=area[1]:e.revealed=true;break
	for g in placed_gems:
		var lv=int(g.lv)
		var center2:Vector2=g.center
		var sp:String=g.sp
		var sk:String=g.sk
		if g.burn>0 or sp=="slow":
			var active=false
			for e in enemies:
				if not e.revealed:continue
				var dist=center2.distance_squared_to(e.pos)
				if sp=="slow" and dist<=g.radius2:
					slow(e,.35+.04*(lv-1),.16)
					active=true
				if g.burn>0 and dist<=6.25:
					damage(e,g.burn*dt,g)
					active=true
			if active and not quick and game_time>g.get("pulse",0):
				g.pulse=game_time+1.4
				fx.ring(cell_center3(g.cell),radius(g) if sp=="slow" else 2.5,gem_color(g),.62)
		if sk!="":
			g.skill_cd=float(g.get("skill_cd",0))-dt
			if g.skill_cd<=0 and cast_skill(sk,g,center2,lv):
				var periods={"frost_nova":12,"flame_burst":8,"thunder_chain":6,"wall_pulse":12,"true_light":10,"poison_mist":9,"devour":15,"stomp":15}
				g.skill_cd=periods[sk]/(1.0+.25*(lv-1))
		g.cd=maxf(-dt,g.cd-dt)
		if g.cd>0:continue
		var targets=[]
		for e in enemies:
			if e.hp>0 and e.revealed and e.pos.distance_squared_to(center2)<=g.radius2:targets.append(e)
		if targets.is_empty():continue
		g.cd+=1.0/rate_of(g)
		var n=3 if sp=="split" else (5 if sp=="split5" else 1)
		var air=sp in ["anti_air","see_all"]
		targets.sort_custom(func(a,b):
			if air and a.fly!=b.fly:return a.fly
			return a.progress>b.progress)
		var dmg=attack(g)
		for i in mini(n,targets.size()):
			var e=targets[i]
			deal_damage(e,dmg,gem_dmg_type(g),sp,g,cell_center3(g.cell)+Vector3.UP*.94)
			if sp=="chain":chain_zap(e,g,dmg*.75,3)
			if sp=="freeze_blood":chain_zap(e,g,dmg*.55,4)

func chain_zap(from_e: Dictionary, gem: Dictionary, dmg: float, jumps: int) -> void:
	var cur: Variant = from_e
	var hit = [from_e]
	for j in jumps:
		var best: Variant = null; var best_d := 999.0
		for e in enemies:
			if not e.revealed or hit.has(e) or float(e["hp"]) <= 0.0: continue
			var d: float = Vector2(e["x"], e["y"]).distance_to(Vector2(cur["x"], cur["y"]))
			if d < 3.0 and d < best_d: best = e; best_d = d
		if best == null: break
		fx.zap(_impact(cur),_impact(best),Color("51bbff"),.296)
		deal_damage(best, dmg, gem_dmg_type(gem), "", gem, elev(best, 1.4),true)
		hit.append(best)
		if gem_special(gem)=="freeze_blood":best.freeze_t=maxf(best.freeze_t,.38)
		cur = best
		dmg *= 0.75

func _impact(e:Dictionary)->Vector3:
	var yaw=float(e.get("yaw",0))
	var h=1.36 if e.fly else (.85 if e.get("boss",false) or e.get("type","")=="titan" else .58)
	return elev(e,h)+Vector3(cos(yaw),0,-sin(yaw))*e.get("lane",0.0)

func elev(e: Dictionary, h: float) -> Vector3:
	return Vector3(float(e["x"]), h, float(e["y"]))

# ---------- 战士主动技能（8 种，与 2D 版数值一致） ----------
func cast_skill(sk: String, g: Dictionary, center2: Vector2, lv: int) -> bool:
	var visible=enemies.filter(func(e):return e.hp>0 and (e.get("revealed",true) or sk=="true_light"))
	if visible.is_empty():return false
	var c3 := cell_center3(g["cell"])
	match sk:
		"frost_nova":
			var hit_any := false
			for e in visible:
				if Vector2(e["x"], e["y"]).distance_to(center2) <= 2.0:
					var et: Dictionary = waves_data["enemies"][e["type"]]
					e["freeze_t"] = 0.7 if bool(et.get("fly", false)) else 1.5 + (lv - 1) * 0.3
					hit_any = true
			if hit_any:
				fx.ring(c3, 2.2, Color(0.35, 0.75, 1.0, 0.95), 0.8)
				fx.burst(c3 + Vector3(0, 0.6, 0), Color(0.8, 0.95, 1.0), 0.45, 1.8)
			return hit_any
		"flame_burst":
			# 敌人最密集点引爆
			var best: Variant = null; var best_n := 0
			for e in visible:
				var n := 0
				for o in visible:
					if Vector2(o["x"], o["y"]).distance_to(Vector2(e["x"], e["y"])) <= 1.5: n += 1
				if n > best_n: best_n = n; best = e
			if best == null: return false
			var bx := float(best["x"]); var by := float(best["y"])
			var bp := _impact(best)
			fx.ring(Vector3(bx,0,by), 1.6, Color(1.0, 0.42, 0.08, 0.95), 0.65)
			fx.burst(bp, Color(1.0, 0.7, 0.2), 0.65, 1.8)
			for e in visible:
				if Vector2(e["x"], e["y"]).distance_to(Vector2(bx, by)) <= 1.5:
					var bdmg := 260.0 + 100.0 * (lv - 1)
					damage(e,bdmg,g)
					fx.text(elev(e,.6), str(int(bdmg)), Color(1.0, 0.65, 0.3), 34, 0.7)
			return true
		"thunder_chain":
			var sorted := visible.duplicate()
			sorted.sort_custom(func(a, b): return a.progress>b.progress)
			var cnt := 0
			for e in sorted:
				if cnt >= 8: break
				fx.zap(c3 + Vector3(0, 1.3, 0), _impact(e), Color(0.45, 0.75, 1.0), 0.3)
				var tdmg := 145.0 + 70.0 * (lv - 1)
				damage(e,tdmg,g)
				fx.text(elev(e,.6), str(int(tdmg)), Color(0.7, 0.9, 1.0), 32, 0.7)
				cnt += 1
			return cnt > 0
		"wall_pulse":
			# 定住2格内地面怪（飞行免疫）
			var hit_any2 := false
			for e in visible:
				var et2: Dictionary = waves_data["enemies"][e["type"]]
				if bool(et2.get("fly", false)): continue
				if Vector2(e["x"], e["y"]).distance_to(center2) <= 2.0:
					e["freeze_t"] = 2.0 + (lv - 1) * 0.4
					hit_any2 = true
			if hit_any2:
				fx.ring(c3, 2.2, Color(0.85, 0.7, 0.3, 0.9), 0.8)
				fx.ring(c3, 1.1, Color(1.0, 0.9, 0.55, 0.9), 0.55)
			return hit_any2
		"true_light":
			# 全场狙击血量最高敌人（可打隐身/飞行）
			var best2: Variant = null
			for e in visible:
				if best2 == null or float(e["hp"]) > float(best2["hp"]): best2 = e
			if best2 == null: return false
			fx.beam(c3 + Vector3(0, 1.5, 0), _impact(best2), Color(1.0, 0.9, 0.45), 0.55, 0.16)
			fx.hit(_impact(best2), Color(1, 0.95, 0.6), 0.5, 1.6)
			fx.burst(_impact(best2), Color(1, 0.95, 0.6), 0.6, 1.5)
			var sdmg := 480.0 + 200.0 * (lv - 1)
			damage(best2,sdmg,g)
			fx.text(elev(best2,.6), str(int(sdmg)), Color(1, 0.9, 0.5), 44, 0.9)
			return true
		"poison_mist":
			var hit_any3 := false
			for e in visible:
				if Vector2(e["x"], e["y"]).distance_to(center2) <= 2.0:
					e["poison_t"] = 5.0
					e.poison_source=g
					e["poison_dps"] = 90.0 + 42.0 * (lv - 1)
					hit_any3 = true
			if hit_any3:
				fx.ring(c3, 2.2, Color(0.45, 0.95, 0.3, 0.8), 0.95)
				fx.ring(c3, 1.4, Color(0.7, 0.35, 0.95, 0.75), 0.75)
			return hit_any3
		"devour":
			# 梦幻虾王：吞掉1只血量最低的小怪（boss/titan/隐身免疫）
			var victim: Variant = null
			for e in visible:
				if String(e["type"]).begins_with("boss") or String(e["type"]) == "titan" or bool(waves_data["enemies"][e["type"]].get("stealth", false)): continue
				if victim == null or float(e["hp"]) < float(victim["hp"]): victim = e
			if victim == null: return false
			fx.beam(c3 + Vector3(0, 1.0, 0), _impact(victim), Color(0.95, 0.25, 0.5), 0.5, 0.14)
			fx.vortex(_impact(victim), Color(0.95, 0.35, 0.55), 0.55)
			fx.text(elev(victim,.6), "吞噬!", Color(0.95, 0.5, 0.45), 26, 0.9)
			damage(victim,victim.hp,g)
			return true
		"stomp":
			# 宝石巨人：全场践踏眩晕1s + 伤害
			if visible.is_empty(): return false
			for e in visible:
				e["freeze_t"] = maxf(float(e["freeze_t"]), 1.0)
				var stdmg := 850.0 * (1.0 + 0.25 * (lv - 1))
				damage(e,stdmg,g)
			fx.ring(c3, 12.0, Color(1.0, 0.75, 0.25, 0.9), 1.0)
			fx.ring(c3, 8.0, Color(1.0, 0.45, 0.15, 0.8), 0.8)
			fx.burst(c3 + Vector3(0, 0.8, 0), Color(1.0, 0.8, 0.4), 0.9, 4.0)
			return true
	return false

# ---------- 伤害结算 ----------
func aura_damage_mult(gem:Dictionary)->float:
	var m=1.0
	if not gem.has("cell"):return m
	for a in placed_gems:
		if a==gem or not adjacent(a,gem):continue
		if a.get("type","")=="emerald" and gem_dmg_type(gem)=="physical":m+=.12*a.lv
		m+=float(table(a).get("aura",0))
	return m

func resist(et,dtype):
	return 1.0-(et.armor if dtype=="physical" else et.magicRes if dtype=="magic" else 0.0)

func poison(e,g,dps,time):
	if e.poison_t<=0 or dps>=e.poison_dps:
		e.poison_t=time
		e.poison_source=g
		e.poison_dps=dps

func deal_damage(e:Dictionary,dmg:float,dtype:String,sp:String,g:Dictionary,origin:Vector3,chained:=false):
	if e.hp<=0:return
	var et:Dictionary=waves_data.enemies[e.type]
	var value=dmg*g.get("amp",1.0)
	if sp in ["anti_air","see_all"] and e.fly:value*=2
	var crit=false
	match sp:
		"crit":
			if rng.randf()<.15:crit=true;value*=5 if g.has("cid") else 3
		"crit30":
			if rng.randf()<.30:crit=true;value*=6
		"cleave_crit":
			if rng.randf()<.20:crit=true;value*=5
		"freeze_chance":
			if rng.randf()<.5:e.freeze_t=maxf(.8,e.freeze_t)
		"freeze_blood":e.freeze_t=maxf(.38,e.freeze_t)
		"slow_hit":slow(e,.6,1.2)
		"cleave_slow":slow(e,.7,1.5)
		"pierce","pierce_blood":slow(e,.4,1.0);dtype="pure"
		"random_proc":
			match rng.randi()%3:
				0:crit=true;value*=5
				1:e.freeze_t=maxf(1,e.freeze_t)
				2:poison(e,g,180,5)
		"execute":
			if not e.fly and not e.boss and e.type!="titan" and rng.randf()<.3:
				value=e.hp
				dtype="pure"
				crit=true
		"poison_splash":
			for o in enemies:
				if o.revealed and o.pos.distance_to(e.pos)<=1.5:poison(o,g,110,4)
	if g.get("cid","")=="adams_star":poison(e,g,310,4)
	var final=value*resist(et,dtype)
	damage(e,final,g)
	var splash=sp in ["cleave","cleave_slow","cleave_crit","cleave_blood"]
	if splash:
		for o in enemies:
			if o!=e and o.revealed and o.pos.distance_to(e.pos)<=1.5:damage(o,value*.55*resist(o.et,dtype),g)
	if quick:return
	if audio_cd<=0:sound("hit");audio_cd=.11
	var col=gem_color(g).lightened(.25)
	var to=_impact(e)
	if chained:fx.hit(to,col,.245,.72)
	else:
		if g.get("prism"):origin=g.prism.global_position
		fx.shoot(g,origin,to,crit)
	if splash:fx.ring(elev(e,.02),1.5,col,.39)
	if crit:fx.burst(to,Color("ffad42"),.45,1.08)
	if not quiet and (crit or game_speed<=2) and game_time>=e.get("number_at",0):
		e.number_at=game_time+.27
		fx.text(to+Vector3.UP*.266,str(roundi(final))+("!" if crit else ""),Color("ffbd5a") if crit else Color.WHITE,41 if crit else 31,.58)

# ============================================================
# 地面：地砖静态合批，石路与建筑暗部使用寻路遮罩
# ============================================================
var _path_cells := {}
var _overlaps := {}

# ---------- 地砖模型：manifest.tiles 的 .glb 烘焙进单 ArrayMesh（静态，只烘一次） ----------
# 地形只烘焙一次。放置、拆除和切换路线只更新每格两字节的遮罩。
var _tile_geo: Array = []   # 每款: 去索引 PackedVector3Array
var ground_mat:=ShaderMaterial.new()
var route_map:ImageTexture

func _load_tile_meshes() -> void:
	var paths: Variant = visuals.manifest.get("tiles", null)
	if paths == null or not (paths is Array): return
	for pth in (paths as Array):
		var ps: PackedScene = load(String(pth)) as PackedScene
		if ps == null: continue
		var inst := ps.instantiate()
		var mesh := _find_mesh_in(inst)
		inst.free()
		if mesh == null: continue
		var vpos := PackedVector3Array()
		for s in mesh.get_surface_count():
			var a: Array = mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				for k in v.size(): vpos.append(v[k])
			else:
				for k in idx.size(): vpos.append(v[idx[k]])
		if not vpos.is_empty(): _tile_geo.append(vpos)
	if _tile_geo.is_empty(): return
	# 静态地砖几何，表面材质根据世界坐标采样
	# 关键：地砖整体下沉 0.12 → 顶面恰在 y=0，路线丝带/悬停框/等级环等原有元素不被埋
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cy in grid.rows:
		for cx in grid.cols:
			var vp: PackedVector3Array = _tile_geo[(cx * 31 + cy * 17 + cx * cy) % _tile_geo.size()]
			var off := Vector3(float(cx) + 0.5, -0.12, float(cy) + 0.5)
			for k in ((vp.size() / 3) * 3):
				st.add_vertex(vp[k] + off)
	st.generate_normals()
	ground_mi.mesh = st.commit()

func _find_mesh_in(n: Node) -> Mesh:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		return (n as MeshInstance3D).mesh
	for ch in n.get_children():
		var m := _find_mesh_in(ch)
		if m != null: return m
	return null

func _refresh_ground_colors() -> void:
	_path_cells.clear()
	_overlaps.clear()
	for c in map_path():
		if _path_cells.has(c):_overlaps[c]=1
		_path_cells[c] = true
	if not wave_active:_aura_haste=1.25 if placed_gems.any(func(g):return g.get("cid","")=="world_tree") else 1.0
	traps.check_route()
	_rebuild_route()
	if not ground_mi.mesh:
		# Replacement projects may omit the tile GLBs.
		var plane:=PlaneMesh.new()
		plane.size=Vector2(grid.cols,grid.rows)
		ground_mi.mesh=plane
		ground_mi.position=Vector3(grid.cols*.5,0,grid.rows*.5)
	var mask:=Image.create(grid.cols,grid.rows,false,Image.FORMAT_RG8)
	if route_visible:
		for cell in _path_cells:mask.set_pixelv(cell,Color.RED)
	for cell in blocks:mask.set_pixelv(cell,Color.GREEN)
	for g in placed_gems:mask.set_pixelv(g.cell,Color.GREEN)
	if route_map==null:
		route_map=ImageTexture.create_from_image(mask)
		ground_mat.set_shader_parameter("route_map",route_map)
	else:
		route_map.update(mask)

func _cquad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)

# ============================================================
# 怪物路线图：路面金色丝带 + 每3格流向箭头 + 必经点编号圆盘
# （S=出生点，1..5=必须依次经过的途经点，M=矿洞终点）
# 路径随阻挡变化（BFS 重新寻路），所以每次地面刷新时一并重建
# ============================================================
const ROUTE_Y := 0.055
const ARROW_Y := 0.062
const ARROW_COL := Color(1.0, .874, .508, .91)

func _rebuild_route():
	var path=map_path()
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in path.size()-1:
		var a=cell_center3(path[i])+Vector3.UP*ROUTE_Y
		var b=cell_center3(path[i+1])+Vector3.UP*ROUTE_Y
		var d=b-a
		var v=d.cross(Vector3.UP)
		var w=v*.32
		var col=Color(.86,.61,.29,.105)
		_cquad(st,a+w,b+w,b-w,col)
		_cquad(st,a+w,b-w,a-w,col)
		if i%2==0 and not path[i] in grid.waypoints and not (i>0 and path[i] in _overlaps):
			for k in [-1,1]:
				var mid=a+Vector3.UP*.02
				var q=mid+v*.197*k-d*.111
				_cquad(st,q,q-d*.13,mid+d*.084,ARROW_COL)
				_cquad(st,q,mid+d*.084,mid+d*.214,ARROW_COL)
	st.generate_normals()
	route_mi.mesh=st.commit()
	route_mi.visible=route_visible

func _toggle_route() -> void:
	route_visible = not route_visible
	_refresh_ground_colors()
	route_mi.visible = route_visible
	msg = "路线显示: %s（T 切换）" % ("开" if route_visible else "关")

# ============================================================
# 主循环
# ============================================================
func simulation_tick():
	game_time+=STEP
	while not spawn_queue.is_empty() and spawn_queue[0].at<=game_time:
		spawn_enemy(spawn_queue.pop_front())
	update_enemies(STEP)
	if mine_hp<=0:
		game_over=true
		wave_active=false
		msg="矿洞失守"
		clear_save()
		return
	traps.trigger(STEP)
	if not enemies.is_empty():
		update_gems(STEP)
		settle()
	if spawn_queue.is_empty() and enemies.is_empty():
		wave_active=false
		gold+=10+wave*2
		sound("clear")
		next_wave_when_ready()

func _process(raw_dt:float)->void:
	audio_cd-=raw_dt
	hud.paint.queue_redraw()
	hover_quad.visible=false
	if paused or game_over or altar_open or hud.modal!="":return
	var dt=minf(raw_dt,.12)
	effect_time+=dt
	ground_mat.set_shader_parameter("grid_weight",.29 if wave_active else 1.0)
	var mv=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	mv.x+=int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A))
	mv.y+=int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))
	if mv!=Vector2.ZERO:_pan(mv.x*cam_d*dt*.78,mv.y*cam_d*dt*.78)
	var mp=get_viewport().get_mouse_position()
	hover_cell=screen_to_cell(mp) if hud.on_board(mp) else Vector2i(-1,-1)
	if not traps.pending.is_empty() or swap_mode:
		preview_at=Vector2i(-5,-5)
		if hover_cell.x>=0:
			hover_quad.visible=true
			hover_quad.position=cell_center3(hover_cell)+Vector3.UP*.115
			var valid=valid_swap(selected_gem,hover_cell) if swap_mode else traps.can_place(hover_cell)
			hover_quad.material_override=visuals.emissive_mat(Color(.22,1,.78,.6) if valid else Color(1,.33,.19,.55))
	elif hover_cell.x>=0 and (phase=="place" or hammer_mode):
		if preview_at!=hover_cell or grid.version!=preview_version:
			preview_at=hover_cell
			preview=preview_route(hover_cell)
			preview_version=grid.version
		hover_quad.visible=true
		hover_quad.position=cell_center3(hover_cell)+Vector3.UP*.083
		hover_quad.material_override=visuals.emissive_mat(Color(.22,1,.78,.58) if preview.ok and not hammer_mode else Color(1,.33,.19,.51))
	if wave_active:
		bank+=dt*game_speed
		while bank>=STEP and wave_active:
			bank-=STEP
			simulation_tick()
		sync_units()
	traps.animate(dt)
	fx.update(dt)
	for g in placed_gems:
		if g.get("prism"):
			g.prism.position.y=g.float_y+.049*sin(effect_time*2.6+g.cell.x)
			g.prism.rotation.y=effect_time*.41
		if g.get("orbit"):g.orbit.rotation.y=effect_time*1.25

func preview_route(c:Vector2i)->Dictionary:
	var bad={"ok":false,"diff":0}
	if grid.is_blocked(c) or grid.waypoints.has(c) or traps.cells.has(c):return bad
	var result={"ok":true,"diff":0}
	if not _path_cells.has(c):return result
	var prev=map_path().size()
	var ver=grid.version
	grid.set_block(c,true)
	var route=grid.full_path()
	grid.set_block(c,false)
	grid.version=ver
	if route.is_empty():return bad
	result.diff=route.size()-prev
	result.path=route
	return result


func _exit_tree():
	if hud!=null:
		hud.hits.clear()
		if is_instance_valid(hud.paint):hud.paint.ui=null
