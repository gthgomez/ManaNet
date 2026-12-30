extends Control
class_name MapSelectScreen

const Maps := preload("res://data/maps.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")
const Card := preload("res://ui/widgets/MapCard.gd")
const Data := preload("res://ui/MapExplorerData.gd")
const DetailView := preload("res://ui/controllers/MapDetailView.gd")
const GAP := 16
var ORDER: Array = []
const FILTERS := ["all", "favorites", "progress", "uncompleted"]
const FILTER_LABEL := {
	"all": "All",
	"favorites": "Favorites",
	"progress": "In Progress",
	"uncompleted": "Uncompleted",
}

@onready var _card_container: HBoxContainer = $Scroll/Cards
@onready var _back_btn: Button = $TopBar/BackBtn
@onready var _top_bar: HBoxContainer = $TopBar
@onready var _title: Label = $TopBar/Title
@onready var _scroll: ScrollContainer = $Scroll

var _shards_lbl := UI.label("0", 18, UI.ICE, true)
var _shards_pill := UI.balance_pill(_shards_lbl)
var _filter_scroll: ScrollContainer
var _filter_strip: HBoxContainer
var _filter_btns: Dictionary = {}
var _quick_play_btn: Button
var _empty_lbl: Label
var _show_all_btn: Button

var _mod_scroll: ScrollContainer
var _mod_strip: HBoxContainer
var _mod_rp_lbl: Label
var _mod_btns: Dictionary = {}
var _play_btns: Array[Button] = []
var _cards: Array = []
var _visible_order: Array[int] = []
var _previous: Button
var _next: Button
var _count := UI.label("", 15, UI.BODY, true)
var _step := 1
var _columns := 1
var _slide_tween: Tween
var _destination := 0
var _changing_focus := false

var _resume: Button
var _active_filter := "all"
var _saved_info: Dictionary = {}
var _prefs: Dictionary = {}
var _detail: DetailView
var _codex: PanelContainer
var _gallery_return_map_id := -1
var _gallery_return_scroll := 0

func _resume_saved() -> void:
	var record := Progression.checkpoint()
	if record.is_empty():
		return
	var info := Data.checkpoint_info(record)
	if info.is_empty():
		return
	Progression.pending_map_id = info.map_id
	Progression.pending_mode = info.mode
	Progression.pending_resume = info.resume_kind
	UI.go(self, "res://scenes/GameScreen.tscn")

func _quick_play() -> void:
	var last_id := int(_prefs.get("last_map_id", -1))
	var last_mode := str(_prefs.get("last_mode", "beginner"))
	if last_id < 0 or last_id >= Maps.MAPS.size():
		return
	if not _saved_info.is_empty():
		_open_detail(last_id, last_mode)
		return
	_start_run(last_id, last_mode)

func _start_run(map_id: int, mode: String) -> void:
	if has_meta("leaving"):
		return
	Data.remember_selection(map_id, mode)
	Progression.pending_mode = mode
	Progression.pending_resume = ""
	Progression.pending_map_id = map_id
	UI.go(self, "res://scenes/GameScreen.tscn")

func _ready() -> void:
	ORDER = Data.ordered_map_ids()
	UI.city(self)
	_prefs = Data.load_prefs()
	_saved_info = Data.checkpoint_info(Progression.checkpoint())
	_top_bar.add_child(_shards_pill)
	UI.header(_top_bar, _title, _back_btn, _shards_pill)
	_shards_lbl.text = str(Progression.get_banked_rp())
	_title.text = "MAP EXPLORER"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_back_btn.pressed.connect(_on_back)
	FocusManager.back_pressed.connect(_on_back_signal)

	_build_filter_strip()
	_build_modifier_strip()

	if not _saved_info.is_empty():
		_resume = UI.button("Resume %s" % _saved_info.label, _resume_saved, "gold", 12)
		_resume.tooltip_text = "%s · %s" % [_saved_info.map_name, str(_saved_info.mode).capitalize()]
		add_child(_resume)

	_empty_lbl = UI.label("No maps match this filter yet.", 16, UI.BODY, true, true)
	_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_lbl.visible = false
	add_child(_empty_lbl)

	_show_all_btn = UI.button("Show All Maps", _set_filter.bind("all"), "selected", 14)
	_show_all_btn.visible = false
	add_child(_show_all_btn)

	_scroll.scroll_deadzone = 8
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.get_h_scroll_bar().value_changed.connect(_update_controls)
	_scroll.scroll_started.connect(_cancel_slide)
	# Seeking sets scroll_horizontal, which can cancel a touch drag. Wait
	# until Godot has finished emitting scroll_ended before changing it.
	_scroll.scroll_ended.connect(_snap, CONNECT_DEFERRED)
	_card_container.add_theme_constant_override("separation", GAP)

	var profile := Progression.get_profile()
	for id in ORDER:
		var prog := Data.map_progress(profile, id)
		var is_fav := Data.is_favorite(id, _prefs)
		var card_save := _saved_info if (not _saved_info.is_empty() and int(_saved_info.map_id) == id) else {}
		var card := Card.new(Maps.MAPS[id], _on_card_selected.bind(id), prog, is_fav, card_save, _on_card_favorite_toggled)
		_card_container.add_child(card)
		_cards.append(card)
		card.play.focus_entered.connect(_reveal_map.bind(id))
		_play_btns.append(card.play)

	_previous = UI.button("‹  Previous", _step_by.bind(-1))
	_next = UI.button("Next  ›", _step_by.bind(1))
	add_child(_previous)
	add_child(_next)
	add_child(_count)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_rebuild_visible_order()
	_wire_gallery_focus()

	resized.connect(_apply_layout)
	_apply_layout()
	var requested := ORDER.find(Progression.focus_sector)
	Progression.focus_sector = -1
	_play_btns[maxi(requested, 0)].grab_focus()

func _build_filter_strip() -> void:
	_filter_scroll = ScrollContainer.new()
	_filter_scroll.clip_contents = true
	_filter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_filter_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_filter_scroll.scroll_deadzone = 12
	_filter_scroll.follow_focus = true
	add_child(_filter_scroll)

	_filter_strip = HBoxContainer.new()
	_filter_strip.add_theme_constant_override("separation", 6)
	_filter_strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_filter_scroll.add_child(_filter_strip)

	for fkey in FILTERS:
		var btn := UI.button(FILTER_LABEL[fkey], _set_filter.bind(fkey), "selected" if fkey == _active_filter else "quiet", 12)
		btn.custom_minimum_size = Vector2(78, 36)
		btn.toggle_mode = true
		btn.set_pressed_no_signal(fkey == _active_filter)
		_filter_strip.add_child(btn)
		_filter_btns[fkey] = btn

	var last_id := int(_prefs.get("last_map_id", -1))
	if last_id >= 0 and last_id < Maps.MAPS.size():
		var last_mode := str(_prefs.get("last_mode", "beginner")).capitalize()
		_quick_play_btn = UI.button("Quick Play: %s · %s" % [Maps.MAPS[last_id].name, last_mode], _quick_play, "on", 12)
		_quick_play_btn.custom_minimum_size = Vector2(150, 36)
		_quick_play_btn.tooltip_text = "Launch your last selected map and difficulty"
		_filter_strip.add_child(_quick_play_btn)

func _matches_filter(map_id: int) -> bool:
	if _active_filter == "all":
		return true
	var profile := Progression.get_profile()
	var prog := Data.map_progress(profile, map_id)
	match _active_filter:
		"favorites":
			return Data.is_favorite(map_id, _prefs)
		"progress":
			var has_save := not _saved_info.is_empty() and int(_saved_info.map_id) == map_id
			return has_save or int(prog.get("best_wave", 0)) > 0
		"uncompleted":
			return not bool(prog.get("mastered", false))
	return true

func _set_filter(fkey: String) -> void:
	_active_filter = fkey
	_rebuild_visible_order()
	_refresh_filter_buttons()
	_wire_gallery_focus()
	_seek(0, false)
	_apply_layout()

func _refresh_filter_buttons() -> void:
	for fkey in FILTERS:
		var btn: Button = _filter_btns[fkey]
		var active: bool = fkey == _active_filter
		btn.set_pressed_no_signal(active)
		UI.style(btn, "selected" if active else "quiet", 12)

func _rebuild_visible_order() -> void:
	_visible_order.clear()
	for i in ORDER.size():
		var map_id: int = ORDER[i]
		var show: bool = _matches_filter(map_id)
		_cards[i].visible = show
		if show:
			_visible_order.append(map_id)
	var is_empty: bool = _visible_order.is_empty()
	_scroll.visible = not is_empty
	_empty_lbl.visible = is_empty
	_show_all_btn.visible = is_empty

func _wire_gallery_focus() -> void:
	var vis_btns: Array[Button] = []
	for id in _visible_order:
		vis_btns.append(_play_btns[ORDER.find(id)])
	if not vis_btns.is_empty():
		FocusManager.setup_dpad_neighbors(vis_btns, false)
		_back_btn.focus_neighbor_bottom = vis_btns.front().get_path()
		for btn in vis_btns:
			btn.focus_neighbor_top = _back_btn.get_path()
			if not _mod_btns.is_empty():
				btn.focus_neighbor_bottom = _mod_btns.values().front().get_path()

func _on_card_favorite_toggled(map_id: int, _now_fav: bool) -> void:
	_prefs = Data.load_prefs()
	if _active_filter == "favorites":
		_rebuild_visible_order()
		_wire_gallery_focus()
		_seek(0, false)
		_apply_layout()
	# Keep card state synced if detail view changed it
	var idx := ORDER.find(map_id)
	if idx >= 0 and idx < _cards.size():
		_cards[idx].set_favorite(Data.is_favorite(map_id, _prefs))

func _apply_layout() -> void:
	if not _next:
		return
	_cancel_slide()
	var first := _index()
	var area := Layout.centered_rect(size, Layout.top_margin(size, self), Layout.bottom_margin(size, self), 1290, self)
	var w := area.size.x
	var tiny := size.y < 380
	UI.compact_balance(_shards_pill, w < 540)
	UI.place_header(_top_bar, area)
	var filter_h := 30.0 if tiny else 38.0
	for fkey in FILTERS:
		var fbtn: Button = _filter_btns[fkey]
		fbtn.custom_minimum_size = Vector2(72 if tiny else 78, 28 if tiny else 36)
		fbtn.add_theme_font_size_override("font_size", 11 if tiny else 12)
	if _quick_play_btn:
		_quick_play_btn.custom_minimum_size = Vector2(140 if tiny else 150, 28 if tiny else 36)
	var top := area.position.y + (50.0 if tiny else 58.0)
	Layout.apply_rect(_filter_scroll, Rect2(area.position.x, top, w, filter_h))
	top += filter_h + (4.0 if tiny else 8.0)
	var bottom := area.end.y - 48.0
	var mod_h := 48.0 if (_mod_scroll.visible and tiny) else (56.0 if _mod_scroll.visible else 0.0)
	if _mod_scroll.visible:
		Layout.apply_rect(_mod_scroll, Rect2(area.position.x, bottom - mod_h, w, 48.0 if tiny else 52.0))
	var gap_below := 2.0 if tiny else 10.0
	var h := minf(520.0, maxf(96.0, bottom - top - mod_h - gap_below))
	var vis_count := maxi(1, _visible_order.size())
	_columns = 1 if h < 244 else clampi(floori((w + GAP) / 270.0), 1, mini(3, vis_count))
	var card_w := floori((w + GAP) / _columns) - GAP
	_step = card_w + GAP
	var span := _columns * _step - GAP
	var y := floorf(top + (bottom - mod_h - top - h) * 0.5)
	Layout.apply_rect(_scroll, Rect2(area.position.x, y, span, h))
	for card in _cards:
		card.custom_minimum_size = Vector2(card_w, h)
	Layout.apply_rect(_empty_lbl, Rect2(area.position.x, y, w, h * 0.5))
	Layout.apply_rect(_show_all_btn, Rect2(area.position.x + (w - 170.0) * 0.5, y + h * 0.5 + 8.0, 170.0, 48.0))
	var bw := minf(198.0, (w - (134.0 if _resume else 95.0)) * 0.5)
	Layout.apply_rect(_previous, Rect2(area.position.x, bottom, bw, 48.0))
	Layout.apply_rect(_next, Rect2(area.end.x - bw, bottom, bw, 48.0))
	Layout.apply_rect(_count, Rect2(area.position.x + bw, bottom, w - 2.0 * bw, 48.0))
	if _resume:
		_count.hide()
		Layout.apply_rect(_resume, Rect2(area.position.x + bw + 3.0, bottom, w - 2.0 * bw - 6.0, 48.0))
	if is_instance_valid(_detail):
		Layout.apply_rect(_detail, area)
	await get_tree().process_frame
	if is_inside_tree() and not is_instance_valid(_detail):
		for i in _visible_order.size():
			var btn: Button = _play_btns[ORDER.find(_visible_order[i])]
			if btn.has_focus():
				first = clampi(first, i - _columns + 1, i)
		_seek(first, false)

func _index() -> int:
	var max_idx := maxi(0, _visible_order.size() - _columns)
	return clampi(roundi(float(_scroll.scroll_horizontal) / maxf(1.0, float(_step))), 0, max_idx)

func _cancel_slide() -> void:
	if is_instance_valid(_slide_tween):
		_slide_tween.kill()
	_slide_tween = null

func _step_by(direction: int) -> void:
	var start := _destination if _slide_tween and _slide_tween.is_running() else _index()
	_seek(start + direction)

func _seek(index: int, animate := true) -> void:
	_cancel_slide()
	var max_idx := maxi(0, _visible_order.size() - _columns)
	_destination = clampi(index, 0, max_idx)
	var x := _destination * _step
	var focus := get_viewport().gui_get_focus_owner()
	var focus_btn_idx := _play_btns.find(focus)
	if focus_btn_idx >= 0:
		var map_id: int = ORDER[focus_btn_idx]
		var vis_pos := _visible_order.find(map_id)
		if vis_pos >= 0 and (vis_pos < _destination or vis_pos >= _destination + _columns):
			_changing_focus = true
			var target_vis := clampi(_destination + _columns - 1 if vis_pos < _destination else _destination, 0, _visible_order.size() - 1)
			_play_btns[ORDER.find(_visible_order[target_vis])].grab_focus()
			_changing_focus = false
	if animate and x != _scroll.scroll_horizontal and not Progression.get_settings().get("reduce_motion", false):
		_slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_property(_scroll, "scroll_horizontal", x, 0.16)
	else:
		_scroll.scroll_horizontal = x
	_update_controls()

func _snap() -> void:
	_seek(_index())

func _reveal_map(map_id: int) -> void:
	if _changing_focus or is_instance_valid(_detail):
		return
	var vis_pos := _visible_order.find(map_id)
	if vis_pos < 0:
		return
	var first := _index()
	_seek(clampi(first, vis_pos - _columns + 1, vis_pos), false)

func _update_controls(_value := 0.0) -> void:
	if not _next:
		return
	var total := _visible_order.size()
	var i := _index()
	_previous.disabled = i == 0 or total <= _columns
	_next.disabled = i + _columns >= total or total <= _columns
	var short := size.x < 510
	_previous.text = "‹" if short else ("‹  Previous" if _previous.disabled else "‹  " + str(Maps.MAPS[_visible_order[i - 1]].name))
	_next.text = "›" if short else ("Next  ›" if _next.disabled else str(Maps.MAPS[_visible_order[i + _columns]].name) + "  ›")
	_previous.accessibility_name = "Previous map"
	_next.accessibility_name = "Next map"
	if total == 0:
		_count.text = "0 / 0"
	else:
		_count.text = ("%d / %d" % [i + 1, total] if _columns == 1 else "%d – %d  /  %d" % [i + 1, mini(total, i + _columns), total])

func _input(event: InputEvent) -> void:
	if is_instance_valid(_detail) or is_instance_valid(_codex):
		return
	if event is InputEventMouseButton and event.pressed and _scroll.visible and _scroll.get_global_rect().has_point(event.position):
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
			_step_by(1 if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT] else -1)
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(_codex):
			_close_codex()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(_detail):
			if _detail.handle_cancel():
				get_viewport().set_input_as_handled()

func _on_card_selected(map_id: int) -> void:
	var button: Button = _play_btns[ORDER.find(map_id)]
	if has_meta("leaving") or not _scroll.visible or not _scroll.get_global_rect().has_point(button.get_global_rect().get_center()):
		return
	var default_mode := str(_prefs.get("last_mode", "beginner"))
	if not _saved_info.is_empty() and int(_saved_info.map_id) == map_id:
		default_mode = str(_saved_info.mode)
	_open_detail(map_id, default_mode)

func _open_detail(map_id: int, mode: String) -> void:
	if is_instance_valid(_detail):
		return
	_gallery_return_map_id = map_id
	_gallery_return_scroll = _scroll.scroll_horizontal
	_detail = DetailView.new()
	add_child(_detail)
	var area := Layout.centered_rect(size, Layout.top_margin(size, self), Layout.bottom_margin(size, self), 1290, self)
	Layout.apply_rect(_detail, area)
	_detail.open(map_id, mode, {
		"back": _close_detail,
		"start": _start_run,
		"resume": _resume_saved,
		"favorite": _on_detail_favorite_changed,
		"codex": _open_codex,
	})
	_set_gallery_visible(false)

func _close_detail() -> void:
	if not is_instance_valid(_detail):
		return
	_detail.queue_free()
	_detail = null
	_prefs = Data.load_prefs()
	_refresh_mod_strip()
	_set_gallery_visible(true)
	_rebuild_visible_order()
	_wire_gallery_focus()
	_scroll.scroll_horizontal = _gallery_return_scroll
	_update_controls()
	var idx := ORDER.find(_gallery_return_map_id)
	if idx >= 0 and idx < _cards.size() and _cards[idx].visible:
		_play_btns[idx].grab_focus()
	elif not _visible_order.is_empty():
		_play_btns[ORDER.find(_visible_order[0])].grab_focus()

func _on_detail_favorite_changed(map_id: int) -> void:
	_prefs = Data.load_prefs()
	var idx := ORDER.find(map_id)
	if idx >= 0 and idx < _cards.size():
		_cards[idx].set_favorite(Data.is_favorite(map_id, _prefs))

func _open_codex() -> void:
	if is_instance_valid(_codex):
		return
	if is_instance_valid(_detail):
		_detail.hide()
	_codex = preload("res://ui/controllers/TowerCodex.gd").new()
	add_child(_codex)
	_codex.open(_close_codex)

func _close_codex() -> void:
	if not is_instance_valid(_codex):
		return
	_codex.queue_free()
	_codex = null
	if is_instance_valid(_detail):
		_detail.show()

func _set_gallery_visible(vis: bool) -> void:
	_top_bar.visible = vis
	_filter_scroll.visible = vis
	_previous.visible = vis
	_next.visible = vis
	_count.visible = vis and _resume == null
	if _resume:
		_resume.visible = vis
	_mod_scroll.visible = vis and not _mod_btns.is_empty()
	if not vis:
		_scroll.visible = false
		_empty_lbl.visible = false
		_show_all_btn.visible = false
	else:
		_rebuild_visible_order()

func _on_back_signal() -> void:
	if is_instance_valid(_codex):
		_close_codex()
	elif is_instance_valid(_detail):
		_detail.handle_cancel()
	else:
		_on_back()

func _on_back() -> void:
	UI.go(self, "res://scenes/MenuScreen.tscn")

func _build_modifier_strip() -> void:
	_mod_scroll = ScrollContainer.new()
	_mod_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_mod_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_mod_scroll.scroll_deadzone = 12
	_mod_scroll.follow_focus = true
	add_child(_mod_scroll)
	_mod_strip = HBoxContainer.new()
	_mod_strip.add_theme_constant_override("separation", 6)
	_mod_strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mod_scroll.add_child(_mod_strip)

	var strip_lbl := Label.new()
	strip_lbl.text = "CHALLENGES"
	strip_lbl.add_theme_font_size_override("font_size", 11)
	strip_lbl.add_theme_color_override("font_color", Color(0.55, 0.60, 0.70))
	strip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mod_strip.add_child(strip_lbl)

	var unlocked: Array = Progression.get_profile().get("unlocked", [])
	for entry in Progression.MAP_MODIFIERS:
		var mid: String = entry[0]
		if mid not in unlocked:
			continue
		var btn := Button.new()
		btn.text = entry[2]
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(120, Layout.MIN_TOUCH_HEIGHT)
		UI.style(btn, "quiet", 13)
		btn.tooltip_text = str(entry[3]).replace(" RP", " Shards")
		btn.pressed.connect(_on_mod_toggled.bind(mid))
		_mod_strip.add_child(btn)
		_mod_btns[mid] = btn

	_mod_rp_lbl = Label.new()
	_mod_rp_lbl.add_theme_font_size_override("font_size", 12)
	_mod_rp_lbl.add_theme_color_override("font_color", Color(0.47, 0.90, 1.0))
	_mod_rp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mod_strip.add_child(_mod_rp_lbl)

	_refresh_mod_strip()
	_mod_scroll.visible = not _mod_btns.is_empty()

func _on_mod_toggled(mod_id: String) -> void:
	if mod_id == Progression.get_active_modifier():
		Progression.set_active_modifier("")
	elif mod_id == Progression.get_active_modifier_2():
		Progression.set_active_modifier_2("")
	elif Progression.get_active_modifier() == "":
		Progression.set_active_modifier(mod_id)
	else:
		Progression.set_active_modifier_2(mod_id)
	_refresh_mod_strip()

func _refresh_mod_strip() -> void:
	if _mod_strip == null:
		return
	var active: Array = Progression.get_active_modifier_ids()
	var mod1: String = str(active[0]) if not active.is_empty() else ""
	for mid in _mod_btns:
		var btn: Button = _mod_btns[mid]
		var is_active: bool = mid in active
		btn.button_pressed = is_active
		UI.style(btn, "selected" if is_active else "quiet", 13)
		if active.size() == 1 and not is_active:
			var compatible: bool = Progression._modifiers_compatible(mod1, mid)
			btn.modulate.a = 1.0 if compatible else 0.35
			btn.disabled = not compatible
		else:
			btn.modulate.a = 1.0
			btn.disabled = false

	if _mod_rp_lbl:
		if active.is_empty():
			_mod_rp_lbl.text = ""
		elif active.size() == 1:
			var mult: float = Progression.MODIFIER_RP_MULT.get(active[0], 1.0)
			_mod_rp_lbl.text = BrandCopy.shards_mult(mult, false)
		else:
			var m_a: float = Progression.MODIFIER_RP_MULT.get(active[0], 1.0)
			var m_b: float = Progression.MODIFIER_RP_MULT.get(active[1], 1.0)
			var stacked: float = maxf(m_a, m_b) + 0.5
			_mod_rp_lbl.text = BrandCopy.shards_mult(stacked, true)
