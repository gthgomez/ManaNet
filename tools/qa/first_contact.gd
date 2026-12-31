extends SceneTree
## Native rendered review of live district, loadout and story surfaces.
## Use an isolated profile, QA_SHOT_DIR and --resolution 568x320 or 1280x720.
var screen: Node
var output := OS.get_environment("QA_SHOT_DIR")
var profile

func _initialize() -> void:
	if OS.get_environment("MANANET_PROFILE_PATH").is_empty() or output.is_empty():
		printerr("Set MANANET_PROFILE_PATH and QA_SHOT_DIR to isolated locations")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(output)
	run.call_deferred()

func show_screen(scene: String) -> void:
	if is_instance_valid(screen):
		screen.queue_free()
		await process_frame
	screen = load("res://scenes/" + scene + ".tscn").instantiate()
	root.add_child(screen)
	await create_timer(.35).timeout

func shot(id: String) -> void:
	await create_timer(.19).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_png(output.path_join(id + ".png")) != OK:
		quit(1)
	print("Captured ", id)

func run() -> void:
	create_timer(48.).timeout.connect(func(): quit(3))
	var win := DisplayServer.window_get_size()
	root.content_scale_size = win
	root.size = win
	profile = root.get_node("Progression")
	await show_screen("MenuScreen")
	await shot("home")
	await show_screen("MapSelectScreen")
	await shot("districts")
	screen._play_btns[0].pressed.emit()
	await shot("detail")
	screen._detail._network_btn.pressed.emit()
	await shot("links")
	for id in [2, 4, 6, 11]:
		profile.pending_map_id = id
		await show_screen("GameScreen")
		await shot("district-%02d" % id)
		if id == 2:
			screen._plan_ctrl.toggle_btn.pressed.emit()
			screen._plan_ctrl.stage_ghost("archer", Vector2(440,240))
			await shot("plan")
			if screen._plan_ctrl.bar.get_global_rect().intersects(screen._shop_cat_btn.get_global_rect()) or screen._plan_ctrl.toggle_btn.visible:
				push_error("Plan overlaps a tray control")
				quit(5)
				return
			screen._plan_ctrl.cancel_btn.pressed.emit()
			for row in [["archer",Vector2(440,240)],["lightning",Vector2(360,240)]]:
				screen._dispatch({"type":"place_tower","tower_type":row[0],"pos":row[1]}, Time.get_ticks_msec())
			screen.view_state.exit_placement()
			await shot("linked")
			var gs: GameState = screen.game_state
			if gs.towers.size() != 2 or gs.network_links.size() != 1:
				quit(4)
				return
			var unit: Tower = gs.towers[0]
			screen._details.open(unit,gs)
			screen._details._expand(unit, "Top")
			await shot("upgrade")
			screen._details.close(gs)
			screen._dispatch({"type":"start_wave"},Time.get_ticks_msec())
			await create_timer(1.5).timeout
			await shot("combat")
			if screen._fold.visible:
				screen._fold.pressed.emit()
				await shot("tray-hidden")
				screen._fold.pressed.emit()
	await show_screen("StoryCampaignScreen")
	await shot("story")
	await show_screen("CyberDeckScreen")
	await shot("deck")
	await show_screen("Operations")
	screen._show_page(2)
	await shot("trials")
	screen._show_page(3)
	await shot("mastery")
	screen.queue_free()
	await process_frame
	root.get_node("JuiceManager").stop_all()
	await create_timer(.35).timeout
	quit(0)
