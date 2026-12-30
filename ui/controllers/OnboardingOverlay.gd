class_name OnboardingOverlay
extends RefCounted
## Compact, non-blocking interactive tutorial overlay backed by OnboardingTracker.
## Advances only on real production gameplay events and awards a one-time Shards
## bonus on completion (persisted in Progression to prevent duplicates).

const Tracker := preload("res://ui/controllers/OnboardingTracker.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")

var tracker := Tracker.new()
var panel := PanelContainer.new()
var title_lbl := UI.label("", 12, UI.SUN, true, true)
var prompt_lbl := UI.label("", 11, UI.ICE, false, true)
var skip_btn: Button
var _on_complete: Callable = Callable()

func _init(hud_layer: CanvasLayer, on_complete: Callable = Callable()) -> void:
	_on_complete = on_complete
	panel.visible = false
	panel.z_index = 56
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UI.plate(Color("0d1c2ee8"), UI.SUN, 1, 6, 8))
	hud_layer.add_child(panel)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 1)
	row.add_child(col)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(title_lbl)
	col.add_child(prompt_lbl)

	skip_btn = UI.button("Skip", _on_skip, "quiet", 11)
	skip_btn.custom_minimum_size = Vector2(54, 34)
	skip_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(skip_btn)

func maybe_start(_is_story: bool, is_exercise: bool) -> void:
	if is_exercise:
		return
	var enabled := bool(Progression.get_settings().get("show_upgrade_tutorial", true))
	var already_done := Progression.is_tutorial_completed()
	if enabled and not already_done:
		tracker.reward_claimed = Progression.is_tutorial_reward_claimed()
		tracker.start(false)
		_refresh()

func replay() -> void:
	tracker.reward_claimed = Progression.is_tutorial_reward_claimed()
	tracker.start(true)
	_refresh()

func notify(event_id: String) -> void:
	if not tracker.active:
		return
	if tracker.advance_for_event(event_id):
		if tracker.completed:
			var bonus := 0
			if tracker.can_claim_reward() and tracker.mark_reward_claimed():
				var res := Progression.mark_tutorial_completed(15)
				bonus = int(res.get("bonus_shards", 0))
			else:
				Progression.mark_tutorial_completed(0)
			panel.visible = false
			if _on_complete.is_valid():
				_on_complete.call(bonus)
		else:
			_refresh()

func _refresh() -> void:
	var step := tracker.current_step()
	if step.is_empty():
		panel.visible = false
		return
	panel.visible = true
	var step_id := str(step.get("id", ""))
	title_lbl.text = "GUIDE %d/%d · %s" % [tracker.step_index + 1, Tracker.STEPS.size(), str(step.title)]
	prompt_lbl.text = str(step.prompt)
	if step_id == "claim_reward":
		skip_btn.text = "Claim" if not tracker.reward_claimed else "Done"
		skip_btn.custom_minimum_size = Vector2(62, 34)
	else:
		skip_btn.text = "Skip"
		skip_btn.custom_minimum_size = Vector2(54, 34)

func _on_skip() -> void:
	var step := tracker.current_step()
	if str(step.get("id", "")) == "claim_reward":
		notify("claim_reward")
		return
	tracker.skip()
	panel.visible = false

func layout(viewport: Vector2, top_bar_end_y: float) -> void:
	var w := minf(330.0, viewport.x - 16.0)
	var h := 44.0 if viewport.y < 380.0 else 50.0
	Layout.apply_rect(panel, Rect2(Vector2(8.0, top_bar_end_y + 4.0), Vector2(w, h)))
