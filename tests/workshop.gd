extends SceneTree
## Exercise the actual HUD, including click-through map previews and placement.
var m
var out=""
func _init():call_deferred("go")
func frame():
	m.hud.paint.queue_redraw()
	await process_frame
	await process_frame
func shot(name):
	if out!="":root.get_texture().get_image().save_png(out+"/"+name+".png")
	print(name)
func click(point,button=MOUSE_BUTTON_LEFT):
	var ev=InputEventMouseButton.new()
	ev.position=point
	ev.button_index=button
	ev.pressed=true
	root.push_input(ev,true)
	ev.pressed=false
	root.push_input(ev,true)
	await frame()
func go():
	var args=OS.get_cmdline_user_args()
	if args.size()>1:out=args[1]
	m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.muted=true
	m.draft.clear()
	for id in ["sapphire","moonstone","emerald","ruby","topaz"]:m.draft.append({"type":id,"lv":1})
	var spots=[Vector2i(14,15),Vector2i(17,17),Vector2i(16,15),Vector2i(19,15),Vector2i(18,17)]
	for c in spots:
		await click(m.hud.screen(c))
		assert(m.gem_at(c)!=null)
	assert(m.phase=="select")
	shot("preview")
	await click(Vector2(615,854))
	assert(m.hud.modal=="traps")
	await click(Vector2(648,277))
	assert(m.hud.trap_id=="fire")
	shot("workshop")
	await click(Vector2(1115,658))
	assert(not m.traps.pending.is_empty() and m.hud.modal=="")
	var c=Vector2i(18,16)
	m.hover_cell=c
	await frame()
	shot("placing")
	await click(m.hud.screen(m.grid.spawn))
	assert(m.placed_this_wave.size()==5 and not m.traps.pending.is_empty())
	await click(m.hud.screen(c),MOUSE_BUTTON_RIGHT)
	assert(not m.traps.used and m.traps.cells.is_empty() and m.traps.pending.is_empty())
	await click(Vector2(615,854))
	await click(Vector2(648,277))
	await click(Vector2(1115,658))
	await click(m.hud.screen(c))
	assert(m.traps.cells.has(c) and m.traps.used and m.blocks.size()==2 and m.placed_this_wave.size()==3)
	shot("laid")
	await click(m.hud.screen(c))
	var dest=Vector2i(0,15)
	await click(m.hud.screen(dest))
	assert(m.traps.cells.has(dest) and not m.traps.cells.has(c))
	await click(Vector2(1353,174))
	assert(m.chosen_keep!=null)
	await click(Vector2(1490,530))
	assert(m.wave_active and m.placed_gems.size()==1 and m.blocks.size()==4)
	for i in 34:m._process(.03334)
	assert(m.traps.activations>0 and m.traps.dealt>0)
	m.restart()
	for id in ["silver","volcano"]:
		var g={"cid":id,"lv":1,"cd":0.,"cell":Vector2i(12+9*m.placed_gems.size(),13)}
		m.placed_gems.append(g)
		m.grid.set_block(g.cell,true)
		m._add_gem_visual(g)
	var a=m.placed_gems[0]
	var b=m.placed_gems[1]
	var old_a=a.cell
	var old_b=b.cell
	m._refresh_ground_colors()
	await frame()
	await click(m.hud.screen(a.cell))
	await click(m.hud.screen(b.cell))
	assert(m.hud.modal=="swap" and m.gold==200)
	shot("swap")
	await click(Vector2(990,574))
	assert(m.gold==100 and a.cell==old_b and b.cell==old_a)
	print("WORKSHOP PASS")
	quit()
