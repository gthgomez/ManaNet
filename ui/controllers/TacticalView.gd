extends Control
## An inspectable schematic over the frozen battlefield. Never ticks simulation.
const UI := preload("res://ui/theme/MenuTheme.gd")
const Guide := preload("res://rendering/LaneGuide.gd")
const LAYERS := ["All ranges", "Detection", "Targets"]
var state: GameState
var layer := 0
var selected
var summary := UI.label("", 14, UI.ICE, true, true)
var controls := HBoxContainer.new()
var mode: Button
var back: Button
var origin: Vector2
var factor: float

func open(gs: GameState, leave: Callable) -> void:
	state = gs
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(controls)
	mode = UI.button(LAYERS[0], _cycle, "nav", 14)
	back = UI.button("Back", leave, "gold", 14)
	for btn in [back, mode, UI.button("Next unit", _next, "nav", 14)]:
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		controls.add_child(btn)
	add_child(summary)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	summary.mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(_arrange)
	_arrange()
	_select(null)
	mode.grab_focus()

func _arrange() -> void:
	var safe := preload("res://ui/layout/ResponsiveLayout.gd").compute_safe_insets(self, size)
	var width := size.x-safe.x-safe.z-16
	controls.position = Vector2(safe.x+8,safe.y+4)
	controls.size = Vector2(width,48)
	summary.position = Vector2(safe.x+8,size.y-safe.w-56)
	summary.size = Vector2(width,52)
	factor = maxf(.01, minf(width/900., (summary.position.y-controls.position.y-48)/600.))
	origin = Vector2(safe.x+8+width*.5,(summary.position.y+controls.position.y+48)*.5) - Vector2(450,300)*factor
	queue_redraw()

func _cycle() -> void:
	layer = (layer+1)%LAYERS.size()
	mode.text = LAYERS[layer]
	_select(null)

func _next() -> void:
	var items := state.enemies + state.towers
	if not items.is_empty():
		_select(items[(items.find(selected)+1)%items.size()])

func _gui_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)) and event.pressed:
		var nearest
		var distance := 26.
		for unit in state.enemies + state.towers:
			var d: float = event.position.distance_to(origin + unit.pos * factor)
			if d < distance:
				distance = d
				nearest = unit
		_select(nearest)
		accept_event()

func _select(unit) -> void:
	selected = unit
	if unit is Tower:
		summary.text = "%s  ·  %s  ·  %d range  ·  Target %s" % [unit.tower_name, Guide.role(unit), roundi(unit.effective_range()), unit.target_mode.capitalize()]
	elif unit is Enemy:
		var info: Array = GameState.Director.ROSTER.get(unit.type_name,[unit.type_name,""])
		var detail := str(info[1])
		if unit.disrupt_until > state.sim_now():
			detail = "EMP for %.1f s" % ((unit.disrupt_until-state.sim_now())*.001)
		elif unit.link_target != null and unit.link_until > state.sim_now():
			detail = ("Healing " if unit.type_name=="Restorer" else "Shielding ") + unit.link_target.type_name
		elif unit.pulse_due > state.sim_now():
			detail += "  ·  pulse %.1f s" % ((unit.pulse_due-state.sim_now())*.001)
		summary.text = "%s  ·  %d/%d HP  ·  %d shield\n%s" % [info[0],unit.health,unit.max_health,unit.shields+unit.ward_hp,detail]
	else:
		summary.text = ["PAUSED   /   Select a defender or threat  ·  Dashed marks identify detectors",
			"DETECTION   /   Highlighted lanes can reveal cloaked threats",
			"TARGETS   /   White lines show priority  ·  Mint links show support"][layer]
	queue_redraw()

func _draw() -> void:
	if state == null:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("071321fb"))
	draw_set_transform(origin,0,Vector2.ONE*factor)
	var road := PackedVector2Array(state.path)
	draw_polyline(road, Color("293c56"), 32., true)
	draw_polyline(road, Color("607590"), 2., true)
	var now := state.sim_now()
	for t: Tower in state.towers:
		var detect := t.can_see_stealth()
		var color := UI.SUN if t == selected else UI.MINT
		if layer == 1 and detect:
			for piece in Guide.spans(state.path,t.pos,t.effective_range()):
				draw_line(piece[0],piece[1],UI.MINT,8.,true)
		if t == selected or (layer==0 and selected == null):
			draw_arc(t.pos,t.effective_range(),0,TAU,64,Color(color,1.0 if selected != null else .28),2.,true)
		if layer == 2 or selected != null:
			var target := t.select_target(state.enemies,now)
			if target != null and (selected == null or t == selected or target == selected):
				draw_line(t.pos,target.pos,Color(UI.ICE,.72),2.,true)
		draw_rect(Rect2(t.pos-Vector2(11,11),Vector2(22,22)),color)
		if detect:
			draw_dashed_line(t.pos-Vector2(16,16),t.pos+Vector2(16,-16),color,3.,5.)
	for enemy: Enemy in state.enemies:
		if enemy.link_target != null and enemy.link_until > now:
			draw_line(enemy.pos,enemy.link_target.pos,UI.MINT,5.,true)
		var p := enemy.pos
		var support := enemy.type_name in ["Restorer","WardWeaver"]
		draw_circle(p,12.,UI.SUN if support else UI.ROSE)
		if support:
			draw_line(p-Vector2(7,0),p+Vector2(7,0),UI.INK,4.)
			draw_line(p-Vector2(0,7),p+Vector2(0,7),UI.INK,4.)
		if enemy.stealthed:
			draw_arc(p,17,0,TAU,24,Guide.PULSE,3.)
		draw_line(p-Vector2(14,21),p+Vector2(14,-21),UI.INK,5.)
		draw_line(p-Vector2(14,21),p+Vector2(28.*enemy.health/maxi(enemy.max_health,1)-14,-21),UI.MINT,4.)
	if selected != null:
		draw_arc(selected.pos,25,0,TAU,32,UI.ICE,3.,true)
