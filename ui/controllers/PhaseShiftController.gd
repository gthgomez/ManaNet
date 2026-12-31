extends Node2D
## Only the pending preview lives here. The simulation owns both road changes.
const UI := preload("res://ui/theme/MenuTheme.gd")
const Reality := preload("res://simulation/core/RealityEngine.gd")
var button: Button
var armed := false
var _showing_detour := false
var _state: Callable
var _feedback: Callable

func _init(hud: CanvasLayer, resolve_state: Callable, feedback: Callable) -> void:
	name = "SouthPreview"
	hide()
	_state = resolve_state
	_feedback = feedback
	button = UI.button("Phase Shift", _toggle, "selected", 13)
	button.name = "PhaseShift"
	button.tooltip_text = "Preview a longer south route for the next wave. Start Wave commits it."
	button.custom_minimum_size = Vector2(112, 38)
	button.z_index = 51
	button.hide()
	hud.add_child(button)

func layout(viewport: Vector2, plan: Button, wave: Button, category: Button) -> void:
	var bounds := plan.get_rect()
	var x := bounds.end.x + 7.
	var w := button.custom_minimum_size.x
	# Keep the proposed south lane visible above the short-phone dock.
	if viewport.y < 460. and viewport.x >= 560.:
		x = category.position.x - w - 7.
	if x + w > category.position.x - 5.:
		x = minf(wave.position.x, bounds.position.x) - w - 7.
	if x < 6.:
		x = 8.
		bounds.position.y -= button.custom_minimum_size.y + 6.
	button.position = Vector2(minf(x,viewport.x-w-6.),bounds.position.y)
	button.size = button.custom_minimum_size

func cancel() -> void:
	if not armed:
		return
	armed = false
	hide()
	button.text = "Phase Shift"
	UI.style(button,"selected",13)

func _toggle() -> void:
	if armed:
		cancel()
		_feedback.call("Normal route restored")
		return
	var gs: GameState = _state.call()
	var reason := Reality.obstruction(gs)
	if not reason.is_empty():
		_feedback.call(reason)
		return
	armed = true
	show()
	button.text = "Undo shift"
	UI.style(button,"on",13)
	_feedback.call("South detour · Start to reroute one wave")

func refresh(gs: GameState, renderer: GameRenderer, can_show: bool) -> void:
	button.visible = can_show and Reality.available(gs)
	if not button.visible:
		cancel()
	if _showing_detour != gs.phase_shifted:
		_showing_detour = gs.phase_shifted
		if renderer.arcana:
			renderer.district.lane.mesh = renderer.district.road_mesh(gs.path)
		else:
			renderer.rebuild_path_for_map(gs.path)

func _draw() -> void:
	var route := PackedVector2Array(Reality.SOUTH)
	draw_polyline(route, Color("071929cf"), 39., true)
	draw_polyline(route, Color("60f1da66"), 29., true)
	for i in range(route.size()-1):
		var a := route[i]
		var b := route[i+1]
		var axis := (b-a).normalized()
		var side := axis.orthogonal()
		for t in [.25,.5,.75]:
			var p := a.lerp(b,t)
			draw_line(p-axis*5.+side*6.,p+axis*4.,UI.MINT,3.,true)
			draw_line(p-axis*5.-side*6.,p+axis*4.,UI.MINT,3.,true)
	for point in [route[0], route[-1]]:
		draw_circle(point,16.,UI.INK)
		draw_circle(point,15.,UI.MINT,false,3.,true)
		draw_circle(point,5.,UI.MINT)
