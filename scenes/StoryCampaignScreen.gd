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
var _title := UI.label("THE ARCANA INCIDENT", 18, UI.SUN, true)
var _progress_lbl := UI.label("", 13, UI.MINT, true)
var _tabs := HBoxContainer.new()
var _tab_btns: Array[Button] = []
var _summary_lbl := UI.label("", 13, UI.BODY, false, true)
var _scroll := ScrollContainer.new()
var _confirmation: ConfirmationDialog
var _list := VBoxContainer.new()
var _missions := Story.all_missions()
var _next_id := ""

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
		_tabs.add_child(tbtn)
		_tab_btns.append(tbtn)
	FocusManager.setup_dpad_neighbors(_tab_btns, false)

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
	var first_chapter := Story.CHAPTERS.size() - 1
	var cleared := 0
	for m in _missions:
		if Progression.is_story_mission_completed(m.id):
			cleared += 1
		elif _next_id.is_empty():
			_next_id = m.id
			first_chapter = int(m.chapter) - 1
	_progress_lbl.text = "%d / %d" % [cleared, _missions.size()]
	_select_chapter(first_chapter)
	_arrange()
	_tab_btns[_active_chapter].grab_focus()

func _arrange() -> void:
	var area := Layout.centered_rect(size, Layout.top_margin(size, self), Layout.bottom_margin(size, self), 980, self)
	var compact := area.size.y < 380 or area.size.x < 600
	_title.text = "ARCANA" if area.size.x < 390 else "THE ARCANA INCIDENT"
	_back_btn.custom_minimum_size.x = 68 if compact else 92
	Layout.apply_rect(_header, Rect2(area.position, Vector2(area.size.x, 48)))
	_title.add_theme_font_size_override("font_size", 14 if compact else 20)
	Layout.apply_rect(_tabs, Rect2(area.position.x, area.position.y + 52, area.size.x, 48))
	var sum_h := 44.0 if area.size.x < 480 else (32.0 if compact else 42.0)
	_summary_lbl.add_theme_font_size_override("font_size", 13 if compact else 15)
	Layout.apply_rect(_summary_lbl, Rect2(area.position.x, area.position.y + 102, area.size.x, sum_h))
	var list_y := area.position.y + 104 + sum_h
	Layout.apply_rect(_scroll, Rect2(area.position.x, list_y, area.size.x, maxf(60.0, area.end.y - list_y)))

func _select_chapter(index: int) -> void:
	_active_chapter = clampi(index, 0, Story.CHAPTERS.size() - 1)
	var ch: Dictionary = Story.CHAPTERS[_active_chapter]
	var active := _tab_btns[_active_chapter]
	for i in _tab_btns.size():
		var chapter: Dictionary = Story.CHAPTERS[i]
		var total: int = chapter.missions.size()
		var done := 0
		for m in chapter.missions:
			done += int(Progression.is_story_mission_completed(m.id))
		var tab := _tab_btns[i]
		tab.text = "Ch %d\n%d/%d" % [i + 1, done, total]
		tab.accessibility_name = "Chapter %d, %s, %d of %d cleared" % [i + 1, chapter.title, done, total]
		UI.style(tab, "selected" if i == _active_chapter else ("on" if done == total else "quiet"), 13)
	_summary_lbl.text = "%s   /   %s" % [ch.title, ch.summary]
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var order := [active]
	for m in _missions:
		if m.chapter == ch.number:
			order.append(_mission_card(m))
	FocusManager.setup_dpad_neighbors(order)
	_back_btn.focus_neighbor_bottom = active.get_path()
	for tab in _tab_btns:
		tab.focus_neighbor_bottom = order[1].get_path()
		tab.focus_neighbor_top = _back_btn.get_path()
	_scroll.scroll_vertical = 0

func _mission_card(m: Dictionary) -> Control:
	var cleared := Progression.is_story_mission_completed(m.id)
	var unlocked: bool = m.previous_id == "" or Progression.is_story_mission_completed(m.previous_id)
	var badge := "CLEARED" if cleared else ("NEXT" if unlocked else "LOCKED")
	var tint := UI.MINT if cleared else (UI.SUN if unlocked else UI.DIM)
	var card := PanelContainer.new()
	card.name = "Mission" + str(m.id)
	card.mouse_filter = MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("panel", UI.plate(
		Color("102636") if cleared else (UI.SURFACE if unlocked else Color("0a1420")),
		tint if unlocked else UI.EDGE, 1, 10))
	_list.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 3)
	row.add_child(copy)
	var heading := "%s  /  %s   ·   %s" % [m.id, m.title, badge]
	var objective := "%s  ·  %s  ·  %d waves  ·  %d+ Integrity" % [
		Maps.MAPS[m.map_id].name, str(m.mode).capitalize(), m.goal_waves, m.min_integrity]
	copy.add_child(UI.label(heading, 16, tint, true, true))
	copy.add_child(UI.label(objective, 14, UI.ICE, true, true))
	if unlocked:
		copy.add_child(UI.label("%s   /   %s" % [BrandCopy.SENTINEL_ID, m.transmission], 14, UI.BODY, false, true))
		copy.add_child(UI.label(m.tactic, 14, UI.CYAN, false, true))
		if cleared:
			copy.add_child(UI.label("RECOVERED   /   " + str(m.debrief), 14, UI.MINT, false, true))
	else:
		copy.add_child(UI.label("Clear %s to receive the next transmission." % m.previous_id, 14, UI.DIM, false, true))
	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 108
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(actions)
	var rewarded: bool = m.id in Progression.get_profile().get("story_rewarded_missions", [])
	var reward := "Bonus claimed" if rewarded else "First clear\n+%d Shards" % m.shards
	var caption := UI.label(reward, 13, tint, false, true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actions.add_child(caption)
	var play := UI.button("Replay" if cleared else ("Deploy" if unlocked else "Locked"),
		_launch.bind(m), "nav" if cleared else ("gold" if unlocked else "quiet"), 15)
	play.disabled = not unlocked
	play.accessibility_name = "%s, %s, %s, %s" % [play.text, heading, objective, reward]
	actions.add_child(play)
	if m.id == _next_id or (_next_id.is_empty() and m.id == _missions.back().id):
		_reveal_next.call_deferred(card)
	if unlocked:
		return play
	card.focus_mode = FOCUS_ALL
	card.accessibility_name = "%s, clear %s first" % [heading, m.previous_id]
	return card

func _reveal_next(card: Control) -> void:
	# Wrapped text changes card heights after the scroll container first measures.
	await get_tree().process_frame
	if is_instance_valid(card) and card.is_inside_tree():
		_scroll.scroll_vertical = int(card.position.y)

func _launch(mission: Dictionary) -> void:
	if has_meta("leaving"):
		return
	if Progression.has_pending_run():
		_summary_lbl.text = "Retry your unsaved run from the main menu before deploying."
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
