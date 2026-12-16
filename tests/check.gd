extends SceneTree
## Windowed Godot 4.3. Click through a turn, then render a deliberately staged combat fixture.
var m
var out="user://"
func _init():call_deferred("run")
func snap(n):
	m.hud.paint.queue_redraw()
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out+n+".png")
	print("shot ",n)
func click(x,y):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=Vector2(x,y)
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)
	m.hud.paint.queue_redraw()
	await process_frame
	await process_frame
func run():
	if OS.get_cmdline_user_args().size()>1:out=OS.get_cmdline_user_args()[-1]+"/"
	m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.rng.seed=3412
	m.restart()
	m.set_process(false)
	m._process(.01)
	await snap("board")
	await click(1363,245)
	assert(m.draft_idx==1)
	await click(893,306)
	assert(m.draft.size()==4)
	assert(m.placed_this_wave[0].cell==Vector2i(24,9))
	await click(1274,528)
	assert(m.draft.size()==5)
	await click(1510,523)
	assert(m.phase=="select")
	await snap("keep")
	await click(1373,178)
	assert(m.chosen_keep!=null)
	await click(1492,527)
	if m.altar_open:m.on_altar_skip()
	assert(m.wave_active and m.placed_gems.size()==1)
	await click(1434,33)
	assert(m.paused)
	await click(780,321)
	assert(not m.paused)
	await click(1153,855)
	assert(m.hud.modal=="book")
	await snap("book")
	await click(1138,173)
	assert(m.hud.page==6)
	await click(1329,402)
	assert(m.hud.species==13)
	await snap("bestiary")
	await click(1330,175)
	assert(m.hud.page==7)
	await click(921,703)
	assert(m.hud.watch==60)
	await snap("forecast")
	await click(983,171)
	assert(m.hud.page==5)
	await snap("basics")
	await click(538,174)
	await snap("advanced")
	await click(1412,88)
	assert(m.hud.modal=="")
	m.restart()
	m.draft=[{"type":"sapphire","lv":1},{"type":"moonstone","lv":1},{"type":"topaz","lv":1},{"type":"emerald","lv":1},{"type":"ruby","lv":1}]
	m.auto_place()
	m.hud.paint.queue_redraw()
	await process_frame
	await process_frame
	await click(1374,847)
	assert(m.altar_open)
	await snap("altar")
	await click(934,696)
	assert(m.wave_active and m.placed_gems.size()==1 and m.blocks.size()==4)
	m.restart()
	m.wave=45
	m.draft.clear()
	m.phase="ready"
	for row in [[2,10,"ruby"],[2,12,"warrior_r"],[1,14,"silver_knight"],[5,7,"world_tree"],[7,9,"lapis"],[9,9,"great_pink_diamond"],[3,9,"amethyst"],[1,7,"sapphire"],[7,6,"crown_prince"],[4,11,"topaz_sapphire"]]:
		var g={"cell":Vector2i(row[0],row[1]),"cd":0.0,"lv":2}
		g["cid" if m.combo_by_id.has(row[2]) else "type"]=row[2]
		m.grid.set_block(g.cell,true)
		m.placed_gems.append(g)
		m._add_gem_visual(g)
	for c in [Vector2i(2,9),Vector2i(2,11),Vector2i(2,13),Vector2i(3,11),Vector2i(6,9),Vector2i(8,9),Vector2i(6,10),Vector2i(6,11),Vector2i(5,11),Vector2i(3,7),Vector2i(2,7),Vector2i(6,7),Vector2i(7,7)]:
		m.grid.set_block(c,true)
		m._make_block(c)
	m._refresh_ground_colors()
	m.start_wave()
	m.cam_d=9.8
	m._set_cam_focus(Vector3(4.61,0,10.64))
	for i in 458:
		m._process(.032)
		if i%45==0:await process_frame
	await snap("combat")
	m.hud.modal="help"
	await snap("guide")
	m.hud.modal=""
	print("INTERACTION PASS")
	quit()
