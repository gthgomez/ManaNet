class_name PlanModeController
extends RefCounted
## Production UI controller for build-phase Planning Mode backed by BuildPlan.
## Lets players stage multiple ghost placements without spending Credits,
## preview combined coverage and Mana Network links, undo/redo/remove ghosts,
## and commit the entire plan atomically.

signal deployed(result: Dictionary)
signal cancelled()

const Plan := preload("res://simulation/core/BuildPlan.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")

var plan := Plan.new()
var active: bool = false
var bar := PanelContainer.new()
var status_lbl := UI.label("", 12, UI.ICE, true, true)
var undo_btn: Button
var redo_btn: Button
var del_btn: Button
var cancel_btn: Button
var deploy_btn: Button
var toggle_btn: Button

var _gs_ref: Callable = Callable()
var _on_feedback: Callable = Callable()

func _init(hud_layer: CanvasLayer, resolve_gs: Callable, on_feedback: Callable = Callable()) -> void:
	_gs_ref = resolve_gs
	_on_feedback = on_feedback

	toggle_btn = UI.button("Plan", _on_toggle_pressed, "nav", 13)
	toggle_btn.custom_minimum_size = Vector2(64, 38)
	toggle_btn.tooltip_text = "Enter Planning Mode to stage defenders before spending Credits."
	toggle_btn.z_index = 51
	hud_layer.add_child(toggle_btn)

	bar.visible = false
	bar.z_index = 62
	bar.add_theme_stylebox_override("panel", UI.plate(Color("0a1828f0"), UI.MINT, 1, 6, 8))
	hud_layer.add_child(bar)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	bar.add_child(vbox)

	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(status_lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	vbox.add_child(row)

	undo_btn = UI.button("Undo", _on_undo, "quiet", 12)
	redo_btn = UI.button("Redo", _on_redo, "quiet", 12)
	del_btn = UI.button("Del", _on_remove_last, "quiet", 12)
	cancel_btn = UI.button("Cancel", exit_mode, "quiet", 12)
	deploy_btn = UI.button("Deploy", _on_deploy, "gold", 12)
	for b in [undo_btn, redo_btn, del_btn, cancel_btn, deploy_btn]:
		b.custom_minimum_size = Vector2(54, 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)

func _on_toggle_pressed() -> void:
	if active:
		exit_mode()
	else:
		enter_mode()

func enter_mode() -> void:
	var gs: GameState = _gs_ref.call() if _gs_ref.is_valid() else null
	if gs == null or not gs.wave_ready or gs.game_state != "playing":
		return
	active = true
	bar.visible = true
	toggle_btn.text = "Exit Plan"
	UI.style(toggle_btn, "selected", 12)
	refresh(gs)

func exit_mode() -> void:
	if not active and plan.entries.is_empty():
		return
	active = false
	plan.clear()
	bar.visible = false
	toggle_btn.text = "Plan"
	UI.style(toggle_btn, "nav", 13)
	cancelled.emit()

func stage_ghost(tower_type: String, pos: Vector2) -> bool:
	if not active:
		return false
	var gs: GameState = _gs_ref.call() if _gs_ref.is_valid() else null
	if gs == null:
		return false
	var ok := plan.add_ghost(tower_type, pos)
	if ok:
		refresh(gs)
		if _on_feedback.is_valid():
			_on_feedback.call("Staged %s (%d planned)" % [Plan.Types.TOWER_TYPES[tower_type].name, plan.entries.size()])
	return ok

func refresh(gs: GameState) -> void:
	if not active:
		return
	var cost := plan.total_cost_for(gs)
	var rem := gs.gold - cost
	var links := plan.preview_links(gs)
	var v := plan.validate(gs)
	var valid := bool(v.get("ok", false))
	if plan.entries.is_empty():
		status_lbl.text = "PLAN MODE: Pick a defender & tap map (0 Credits spent)"
		status_lbl.add_theme_color_override("font_color", UI.ICE)
	elif valid:
		var link_txt := (" · %d net links" % links.size()) if gs.mana_network_enabled else ""
		status_lbl.text = "%d staged · %dc total · %dc left%s" % [plan.entries.size(), cost, rem, link_txt]
		status_lbl.add_theme_color_override("font_color", UI.MINT)
	else:
		status_lbl.text = "%d staged · %s" % [plan.entries.size(), str(v.get("reason", "Invalid plan"))]
		status_lbl.add_theme_color_override("font_color", UI.ROSE)
	undo_btn.disabled = plan._undo_stack.is_empty()
	redo_btn.disabled = plan._redo_stack.is_empty()
	del_btn.disabled = plan.entries.is_empty()
	deploy_btn.disabled = not valid

func layout(viewport: Vector2, anchor_btn: Control, top_bar_end_y: float, shop_top_y: float, tray_switch_x := INF) -> void:
	var docked := (viewport.x >= 790.0 and viewport.y >= 460.0) or (viewport.x >= 560. and viewport.y < 460.)
	var bw := 78.0 if active else 66.0
	var bh := 34.0 if docked else 40.0
	if docked:
		var bx := anchor_btn.position.x if anchor_btn != null else 12.0
		var by := shop_top_y - bh - 12.0
		Layout.apply_rect(toggle_btn, Rect2(Vector2(bx, by), Vector2(bw, bh)))
	elif anchor_btn != null:
		var bx := anchor_btn.position.x + anchor_btn.size.x + 8.0
		if bx + bw > viewport.x - 8.0:
			bx = maxf(8.0, anchor_btn.position.x - bw - 8.0)
		Layout.apply_rect(toggle_btn, Rect2(Vector2(bx, anchor_btn.position.y + (anchor_btn.size.y - bh) * 0.5), Vector2(bw, bh)))
	var right_edge := minf(viewport.x - 8., tray_switch_x - 8.)
	var bar_w := minf(480., right_edge - 8.)
	var bar_x := minf((viewport.x - bar_w) * .5, right_edge - bar_w)
	var bar_h := 72.0 if viewport.y < 380.0 else 78.0
	var bar_y := maxf(top_bar_end_y + 4.0, shop_top_y - bar_h - 6.0)
	Layout.apply_rect(bar, Rect2(Vector2(bar_x, bar_y), Vector2(bar_w, bar_h)))

func _on_undo() -> void:
	var gs: GameState = _gs_ref.call() if _gs_ref.is_valid() else null
	if plan.undo() and gs != null:
		refresh(gs)

func _on_redo() -> void:
	var gs: GameState = _gs_ref.call() if _gs_ref.is_valid() else null
	if plan.redo() and gs != null:
		refresh(gs)

func _on_remove_last() -> void:
	var gs: GameState = _gs_ref.call() if _gs_ref.is_valid() else null
	if not plan.entries.is_empty() and plan.remove_ghost(plan.entries.size() - 1) and gs != null:
		refresh(gs)

func _on_deploy() -> void:
	var gs: GameState = _gs_ref.call() if _gs_ref.is_valid() else null
	if gs == null:
		return
	var res := plan.commit(gs)
	if bool(res.get("ok", false)):
		active = false
		bar.visible = false
		toggle_btn.text = "Plan"
		UI.style(toggle_btn, "nav", 13)
		deployed.emit(res)
	else:
		refresh(gs)
		if _on_feedback.is_valid():
			_on_feedback.call(str(res.get("reason", "Deploy failed — rolled back")))
