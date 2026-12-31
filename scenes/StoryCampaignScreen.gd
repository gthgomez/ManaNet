extends Control
class_name StoryCampaignScreen
## Dedicated 5-chapter, 11-mission Story Campaign browser.
## Separate from Classic Defense; tracks prerequisites, objectives, and
## non-duplicable first-clear Shards rewards via Progression.

const Story := preload("res://simulation/core/StoryCampaign.gd")
const Maps := preload("res://data/maps.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")

var _active_chapter: int = 0
var _header := HBoxContainer.new()
var _back_btn := UI.button("‹  Menu", _back, "quiet", 14)
var _title := UI.label("STORY CAMPAIGN", 18, UI.SUN, true)
var _progress_lbl := UI.label("", 13, UI.MINT, true)
var _tabs := HBoxContainer.new()
var _tab_btns: Array[Button] = []
var _summary_lbl := UI.label("", 13, UI.BODY, false, true)
var _scroll := ScrollContainer.new()
var _confirmation: ConfirmationDialog
var _list := VBoxContainer.new()

func _ready() -> void:
	UI.city(self)
	_header.add_theme_constant_override("separation", 8)
	add_child(_header)
	_back_btn.custom_minimum_size = Vector2(92, 48)
	_header.add_child(_back_btn)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header.add_child(_title)
	_progress_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header.add_child(_progress_lbl)

	_tabs.add_theme_constant_override("separation", 6)
	add_child(_tabs)
	for i in Story.CHAPTERS.size():
		var ch: Dictionary = Story.CHAPTERS[i]
		var tbtn := UI.button("Ch %d" % int(ch.number), _select_chapter.bind(i), "quiet", 13)
		tbtn.size_flags_horizontal = SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(0, 40)
		_tabs.add_child(tbtn)
		_tab_btns.append(tbtn)

	_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_summary_lbl)

	UI.list(_scroll)
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)

	resized.connect(_arrange)
	_select_chapter(0)
	_arrange()
	_tab_btns[0].grab_focus()

func _arrange() -> void:
	var area := Layout.centered_rect(size, Layout.top_margin(size, self), Layout.bottom_margin(size, self), 980, self)
	var compact := area.size.y < 380 or area.size.x < 600
	Layout.apply_rect(_header, Rect2(area.position, Vector2(area.size.x, 48)))
	_title.add_theme_font_size_override("font_size", 14 if compact else 20)
	Layout.apply_rect(_tabs, Rect2(area.position.x, area.position.y + 52, area.size.x, 38 if compact else 44))
	var sum_h := 32.0 if compact else 42.0
	_summary_lbl.add_theme_font_size_override("font_size", 12 if compact else 14)
	Layout.apply_rect(_summary_lbl, Rect2(area.position.x, area.position.y + (94 if compact else 102), area.size.x, sum_h))
	var list_y := area.position.y + (94 if compact else 102) + sum_h + 4
	Layout.apply_rect(_scroll, Rect2(area.position.x, list_y, area.size.x, maxf(60.0, area.end.y - list_y)))

func _select_chapter(index: int) -> void:
	_active_chapter = clampi(index, 0, Story.CHAPTERS.size() - 1)
	var ch: Dictionary = Story.CHAPTERS[_active_chapter]
	var all_m := Story.all_missions()
	var cleared_total := 0
	for m in all_m:
		if Progression.is_story_mission_completed(str(m.id)):
			cleared_total += 1
	_progress_lbl.text = "%d / %d" % [cleared_total, all_m.size()]
	for i in _tab_btns.size():
		UI.style(_tab_btns[i], "selected" if i == _active_chapter else "quiet", 13)
	_summary_lbl.text = "Chapter %d: %s  —  %s" % [int(ch.number), str(ch.title), str(ch.summary)]
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var order: Array = []
	for m in ch.missions:
		var mid := str(m.id)
		var g_idx := -1
		for gi in all_m.size():
			if str(all_m[gi].id) == mid:
				g_idx = gi
				break
		var unlocked := (g_idx <= 0) or Progression.is_story_mission_completed(str(all_m[g_idx - 1].id))
		var cleared := Progression.is_story_mission_completed(mid)
		var map_name := str(Maps.MAPS[int(m.map_id)].name) if int(m.map_id) < Maps.MAPS.size() else "Unknown"
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UI.plate(
			Color("102636") if cleared else (UI.SURFACE if unlocked else Color("0a1420")),
			UI.MINT if cleared else (UI.EDGE if unlocked else Color("2a3a4c")), 1, 10))
		_list.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var copy := VBoxContainer.new()
		copy.size_flags_horizontal = SIZE_EXPAND_FILL
		copy.add_theme_constant_override("separation", 2)
		row.add_child(copy)
		var badge := "CLEARED" if cleared else ("READY" if unlocked else "LOCKED")
		var badge_col := UI.MINT if cleared else (UI.SUN if unlocked else UI.DIM)
		copy.add_child(UI.label("%s  ·  %s  [%s]" % [mid, str(m.title), badge], 15, badge_col, true, true))
		copy.add_child(UI.label(str(m.objective), 16, UI.ICE if unlocked else UI.DIM, false, true))
		copy.add_child(UI.label("%s  ·  %s  ·  %d waves  ·  %d+ INT  ·  First clear: +%d Shards" % [
			map_name, str(m.mode).capitalize(), int(m.goal_waves), int(m.min_integrity), int(m.shards)], 15, UI.BODY if unlocked else UI.DIM, false, true))
		var play := UI.button("Replay" if cleared else ("Deploy" if unlocked else "Locked"), _launch.bind(m), "nav" if cleared else ("gold" if unlocked else "quiet"), 16)
		play.custom_minimum_size = Vector2(122, 60)
		play.disabled = not unlocked
		play.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(play)
		if not play.disabled:
			order.append(play)
	if not order.is_empty():
		FocusManager.setup_dpad_neighbors(order, true)
	_scroll.scroll_vertical = 0

func _launch(mission: Dictionary) -> void:
	if has_meta("leaving"):
		return
	var saved := Progression.checkpoint()
	if saved.is_empty():
		_deploy(mission)
		return
	if is_instance_valid(_confirmation):
		_confirmation.queue_free()
	_confirmation = ConfirmationDialog.new()
	_confirmation.title = "Replace saved run?"
	_confirmation.dialog_text = "Your next checkpoint will replace %s, wave %d.\nDeploy this story mission?" % [
		Maps.MAPS[int(saved.map)].name, int(saved.wave)]
	_confirmation.ok_button_text = "Deploy"
	_confirmation.cancel_button_text = "Keep save"
	_confirmation.confirmed.connect(_deploy.bind(mission), CONNECT_ONE_SHOT)
	add_child(_confirmation)
	_confirmation.popup_centered()
	_confirmation.get_cancel_button().grab_focus()

func _deploy(mission: Dictionary) -> void:
	Progression.pending_resume = ""
	Progression.pending_map_id = int(mission.map_id)
	Progression.pending_mode = str(mission.mode)
	Progression.pending_story_mission_id = str(mission.id)
	UI.go(self, "res://scenes/GameScreen.tscn")

func _back() -> void:
	Progression.pending_story_mission_id = ""
	UI.go(self, "res://scenes/MenuScreen.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
