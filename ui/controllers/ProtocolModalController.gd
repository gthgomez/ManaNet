class_name ProtocolModalController
extends RefCounted
## Endless-mode Legendary Protocol selection modal (MAX_ACTIVE = 2).
## Opens at Endless milestones so players make meaningful late-run strategic
## choices directly backed by LegendaryProtocols.gd and GameState.add_protocol().

signal protocol_chosen(protocol_id: String)
signal skipped()

const Protocols := preload("res://simulation/core/LegendaryProtocols.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")

var modal := PanelContainer.new()
var _heading := UI.label("LEGENDARY PROTOCOL", 18, UI.SUN, true, true)
var _sub := UI.label("", 13, UI.BODY, false, true)
var _grid := GridContainer.new()
var _skip_btn: Button
var _btns: Array[Button] = []

func _init(hud_layer: CanvasLayer) -> void:
	modal.visible = false
	modal.z_index = 105
	UI.modal(modal, 12)
	hud_layer.add_child(modal)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	modal.add_child(stack)

	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_heading)
	stack.add_child(_sub)

	var scroll := ScrollContainer.new()
	UI.list(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(scroll)

	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)

	_skip_btn = UI.button("Keep Current Protocols", _on_skip, "quiet", 13)
	stack.add_child(_skip_btn)

func is_open() -> bool:
	return modal.visible

func open(gs: GameState, host: Node) -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_btns.clear()
	_sub.text = "Endless Wave %d  ·  Active %d / %d  ·  Choose one strategic protocol" % [
		gs.wave, gs.active_protocols.size(), Protocols.MAX_ACTIVE]
	var vp := Layout.viewport_size(host)
	_grid.columns = 1 if vp.x < 500 else 2
	for p in Protocols.PROTOCOLS:
		var pid := str(p.id)
		var already := gs.has_protocol(pid)
		var can_pick := Protocols.can_add(gs.active_protocols, pid)
		var plate := PanelContainer.new()
		plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plate.add_theme_stylebox_override("panel", UI.plate(
			Color("132638") if already else UI.SURFACE,
			UI.MINT if already else UI.EDGE, 1, 8))
		_grid.add_child(plate)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 3)
		plate.add_child(box)
		box.add_child(UI.section(str(p.tag), UI.SUN if can_pick else UI.MINT))
		box.add_child(UI.label(str(p.name), 15, UI.ICE, true, true))
		box.add_child(UI.label(str(p.desc), 12, UI.BODY, false, true))
		var btn := UI.button("Active" if already else ("Activate" if can_pick else "Limit Reached"), _on_pick.bind(pid), "on" if already else ("gold" if can_pick else "quiet"), 12)
		btn.disabled = not can_pick
		box.add_child(btn)
		if can_pick:
			_btns.append(btn)
	var rect := Layout.modal_rect(vp, Vector2(minf(680.0, vp.x - 16.0), minf(420.0, vp.y - 16.0)), host)
	Layout.apply_modal(modal, rect)
	modal.visible = true
	if not _btns.is_empty():
		_btns[0].grab_focus()
	else:
		_skip_btn.grab_focus()

func _on_pick(pid: String) -> void:
	modal.visible = false
	protocol_chosen.emit(pid)

func _on_skip() -> void:
	modal.visible = false
	skipped.emit()
