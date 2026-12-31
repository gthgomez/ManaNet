extends PanelContainer
## Scrub sampled state instead of re-simulating combat with different frame times.
const UI := preload("res://ui/theme/MenuTheme.gd")
const Maps := preload("res://data/maps.gd")
const Lane := preload("res://rendering/LaneGuide.gd")
const Code := preload("res://simulation/core/ChallengeCode.gd")
var lab = Progression.lab
var board := Control.new()
var seek := HSlider.new()
var status := UI.label("",14,UI.ICE,true,true)
var caption := UI.label("",14,UI.MINT,true,true)
var play := UI.button("Play ½×",_toggle,"nav",14)
var mode := UI.button("Detect",_detect,"nav",14)
var share := UI.button("Share",_share,"nav",14)
var practice := UI.button("Practice",_practice,"gold",14)
var input := LineEdit.new()
var detecting := false
var playing := false
var cursor := 0.
var exit_btn: Button
var actions := HBoxContainer.new()
var top := HBoxContainer.new()
var title := UI.section("BREACH LAB", UI.SUN)

func open(close: Callable) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.modal(self,10)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",3)
	add_child(stack)
	exit_btn = UI.button("Back",close,"quiet",14)
	stack.add_child(top)
	top.add_child(exit_btn)
	top.add_child(title)
	top.add_child(status)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	board.size_flags_vertical = SIZE_EXPAND_FILL
	board.clip_contents = true
	board.draw.connect(_paint)
	stack.add_child(board)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(caption)
	seek.custom_minimum_size.y = 38
	seek.min_value = 0
	seek.max_value = maxi(0,lab.frames.size()-1)
	seek.step = 1
	seek.value_changed.connect(_scrub)
	seek.drag_started.connect(_stop)
	stack.add_child(seek)
	input.editable = false
	input.custom_minimum_size.y = 38
	input.hide()
	stack.add_child(input)
	stack.add_child(actions)
	for btn in [play, mode, share, practice]:
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		actions.add_child(btn)
	practice.disabled = lab.boundary.is_empty()
	share.disabled = practice.disabled
	play.disabled = lab.frames.size() < 2
	seek.value = seek.max_value
	_scrub(seek.value)
	resized.connect(_arrange)
	_arrange()
	_stop()
	exit_btn.grab_focus()

func _arrange() -> void:
	title.visible = size.x >= 550
	for btn in actions.get_children():
		btn.add_theme_font_size_override("font_size",12 if size.x<500 else 15)
	caption.add_theme_font_size_override("font_size",12 if size.y<400 else 15)
	board.queue_redraw()

func _scrub(index: float) -> void:
	var frame: Dictionary = lab.frames[int(index)]
	cursor = frame.ms
	status.text = "Wave %d  /  −%.1f s  /  %d Integrity" % [lab.outcome.wave,(lab.frames.back().ms-cursor)/1000.,frame.integrity]
	caption.text = "Squares defend  ·  Rings mark stealth  ·  Mint links show support"
	if detecting:
		caption.text = "Mint lanes show detection range. Look for gaps before the exit."
	for leak in lab.outcome.leaks:
		if leak.ms > frame.ms:
			break
		var unit: Array = GameState.Director.ROSTER.get(leak.kind,[leak.kind,"Watch the exit"])
		var flags := PackedStringArray()
		if leak.shield > 0:
			flags.append("%d shield" % leak.shield)
		if leak.veiled:
			flags.append("veiled")
		if leak.supported:
			flags.append("recent support")
		var advice := str(unit[1])
		if leak.veiled:
			advice += " · Add Rail/Cryo/Tesla detection"
		elif int(lab.outcome.get("credits", 0)) >= 80:
			advice += " · %dc unspent Credits" % int(lab.outcome.get("credits", 0))
		caption.text = "%s escaped  ·  %d HP%s\n%s" % [unit[0],leak.hp,("  ·  "+", ".join(flags)) if not flags.is_empty() else "",advice]
	board.queue_redraw()

func _paint() -> void:
	var frame: Dictionary = lab.frames[int(seek.value)]
	var path: Array = Maps.MAPS[lab.outcome.map].path if lab.replay_lane.is_empty() else lab.replay_lane
	board.draw_rect(Rect2(Vector2.ZERO,board.size),UI.INK)
	var factor := minf(board.size.x/900.,board.size.y/540.)
	if factor <= 0.:
		return
	board.draw_set_transform(board.size*.5-Vector2(450,300)*factor,0.,Vector2.ONE*factor)
	board.draw_polyline(PackedVector2Array(path),Color("334962"),32.)
	board.draw_polyline(PackedVector2Array(path),UI.DIM,2.)
	for tower in frame.towers:
		if detecting and tower[3]:
			for segment in Lane.spans(path,tower[0],tower[2]):
				board.draw_line(segment[0],segment[1],UI.MINT,9.)
		board.draw_rect(Rect2(tower[0]-Vector2(12,12),Vector2(24,24)),UI.MINT if tower[3] else UI.DIM)
	for unit in frame.enemies:
		var p: Vector2 = unit[0]
		if unit[5].is_finite():
			board.draw_line(p,unit[5],UI.MINT,5.)
		board.draw_circle(p,13.,UI.SUN if unit[1] in ["Restorer","WardWeaver"] else UI.ROSE)
		if unit[3] > 0:
			board.draw_arc(p,16.,0,TAU,20,Lane.ICE,3.)
		if unit[4]:
			board.draw_arc(p,20.,0,TAU,20,Lane.PULSE,3.)
		board.draw_line(p-Vector2(15,24),p+Vector2(30*unit[2]-15,-24),UI.MINT,4.)
	for leak in lab.outcome.leaks:
		if frame.ms >= leak.ms and frame.ms-leak.ms < 900:
			var end: Vector2 = path.back()
			board.draw_arc(Vector2(873,end.y),24,0,TAU,32,UI.ROSE,7.)

func _toggle() -> void:
	if playing:
		_stop()
		return
	if seek.value >= seek.max_value:
		seek.value = 0
	play.text = "Pause"
	playing = true
	set_process(true)

func _stop() -> void:
	playing = false
	play.text = "Play ½×"
	set_process(false)

func _process(delta: float) -> void:
	var target := cursor+delta*500.
	while seek.value < seek.max_value and lab.frames[int(seek.value)+1].ms <= target:
		seek.value += 1
	cursor = target
	if seek.value >= seek.max_value:
		_stop()

func _detect() -> void:
	detecting = not detecting
	mode.text = "All units" if detecting else "Detect"
	_scrub(seek.value)

func _practice() -> void:
	if Progression.lab.queue(lab.boundary,"Practice"):
		practice.disabled = true
		UI.go(self,"res://scenes/GameScreen.tscn")

func _share() -> void:
	_stop()
	input.visible = not input.visible
	seek.visible = not input.visible
	share.text = "Timeline" if input.visible else "Share"
	play.disabled = input.visible or lab.frames.size()<2
	if input.visible:
		input.text = Code.export_code(lab.boundary)
		input.grab_focus()
		input.select_all()
		caption.text = "Copy this code. Open Challenges in City grid to play with three changes."
		if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			DisplayServer.clipboard_set(input.text)
	else:
		_scrub(seek.value)
