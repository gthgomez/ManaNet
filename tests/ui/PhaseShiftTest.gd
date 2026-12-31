extends Node
## Use the same GUI dispatch as the player journey suite. Exercise the real
## GameScreen and mesh, plus the mobile layout at 568 and 960 logical pixels.
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func click(button: Button) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		get_viewport().push_input(event)
		await get_tree().process_frame

func _ready() -> void:
	var save := OS.get_temp_dir().path_join("mananet-phase-%d.json" % Time.get_ticks_usec())
	Progression.initialize(save)
	Progression.pending_map_id = 2
	var game: GameScreen = load("res://scenes/GameScreen.tscn").instantiate()
	add_child(game)
	JuiceManager.configure(false)
	for size: Vector2i in [Vector2i(568,320), Vector2i(640,360), Vector2i(800,600), Vector2i(960,445), Vector2i(1280,720)]:
		get_tree().root.content_scale_size = size
		get_tree().root.size = size
		DisplayServer.window_set_size(size)
		await get_tree().process_frame
		await get_tree().process_frame
		var phase: Button = game._phase.button
		for frame in range(12):
			if phase.is_visible_in_tree():
				break
			await get_tree().process_frame
		var rect := phase.get_global_rect()
		check(phase.is_visible_in_tree() and get_viewport().get_visible_rect().encloses(rect), "visible at %s" % size)
		for point in GameState.Reality.SOUTH:
			check(not rect.has_point(game._world_to_screen(point)), "preview remains visible at %s" % size)
		for btn in [game._wave_btn, game._plan_ctrl.toggle_btn, game._shop_cat_btn, game._shop_scroll]:
			check(not rect.intersects(btn.get_global_rect()), "clear of %s at %s" % [btn.name,size])
		await click(phase)
		check(game._phase.armed and game.game_state.path.size()==12, "preview only at %s" % size)
		await click(phase)
		check(not game._phase.armed and game.game_state.wave_ready, "cancel preview at %s" % size)
	var lane: MeshInstance2D = game.renderer.district.lane
	var original := (lane.mesh as ArrayMesh).surface_get_array_len(0)
	await click(game._phase.button)
	await click(game._wave_btn)
	await get_tree().process_frame
	check(game.game_state.phase_shifted and not game._phase.button.visible, "shift committed")
	check((lane.mesh as ArrayMesh).surface_get_array_len(0)>original, "visual road changed")
	var clock := Time.get_ticks_msec()
	for i in range(6000):
		clock += 16
		game.game_state.update_simulation(clock)
		if game.game_state.wave_ready:
			break
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.game_state.wave == 2 and (lane.mesh as ArrayMesh).surface_get_array_len(0)==original, "UI restores lane")
	game.queue_free()
	JuiceManager.stop_all()
	await get_tree().process_frame
	await get_tree().process_frame
	if FileAccess.file_exists(save):
		DirAccess.remove_absolute(save)
	print("PhaseShiftTest passed=%d failed=%d" % [checks-failures,failures])
	get_tree().quit(1 if failures else 0)
