extends SceneTree
## Test in a separate data directory. Pass -- --save-qa, never overwrites real slots.
func _init():call_deferred("run")
func run():
	if not OS.get_cmdline_user_args().has("--save-qa"):quit(2);return
	var m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.muted=true
	m.set_process(false)
	m.restart()
	m.auto_place()
	m.confirm_keep(m.placed_this_wave[0])
	while m.wave_active:m.simulation_tick()
	assert(m.wave==1 and m.draft.size()==5)
	var after=m.draft.duplicate(true)
	var gold=m.gold
	m.auto_place()
	m.confirm_keep(m.placed_this_wave.back())
	while m.wave_active:m.simulation_tick()
	m.resume_data=JSON.parse_string(FileAccess.get_file_as_string(m.SAVE))
	m.restore()
	assert(m.wave==2 and m.placed_gems.size()==2 and m.blocks.size()==8)
	assert(m.grid.full_path().size()>0 and m.gold>gold)
	assert(m.phase=="place" and m.draft.size()==5 and m.draft!=after)
	m.auto_place()
	m.confirm_keep(m.placed_this_wave[0])
	while m.wave_active:m.simulation_tick()
	assert(m.wave==3)
	m.clear_save()
	print("SAVE PASS")
	quit()
