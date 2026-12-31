extends Control
class_name MapSelectScreen

const Maps := preload("res://data/maps.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")
const Card := preload("res://ui/widgets/MapCard.gd")
const Data := preload("res://ui/MapExplorerData.gd")
const DetailView := preload("res://ui/controllers/MapDetailView.gd")
const GAP := 10
const PAGE_SIZE := 6
var ORDER: Array = []
const FILTERS := ["all", "favorites", "progress", "uncompleted"]
const FILTER_LABEL := {
	"all": "All",
	"favorites": "Favorites",
	"progress": "In Progress",
	"uncompleted": "Uncleared",
}

@onready var _card_container: Control = $Scroll/Cards
@onready var _back_btn: Button = $TopBar/BackBtn
@onready var _top_bar: HBoxContainer = $TopBar
@onready var _title: Label = $TopBar/Title
@onready var _scroll: ScrollContainer = $Scroll

var _shards_lbl := UI.label("0", 18, UI.ICE, true)
var _shards_pill := UI.balance_pill(_shards_lbl)
var _filter_toggle := UI.button("Filter", _toggle_filters, "nav", 16)
var _filter_popup := PanelContainer.new()
var _filter_btns: Dictionary = {}
var _empty_lbl: Label
var _show_all_btn: Button

var _play_btns: Array[Button] = []
var _cards: Array = []
var _visible_order: Array[int] = []
var _previous: Button
var _next: Button
var _count := UI.label("", 15, UI.BODY, true)
var _step := 1
var _columns := 3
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

func _start_run(map_id: int, mode: String) -> void:
	if has_meta("leaving"):
		return
	Data.remember_selection(map_id, mode)
	Progression.pending_mode = mode
	Progression.pending_resume = ""
	Progression.pending_map_id = map_id
	UI.go(self, "res://scenes/GameScreen.tscn")

func _exit_tree() -> void:
	JuiceManager.set_music_phase(JuiceManager.Music.MENU)

func _ready() -> void:
	JuiceManager.set_music_phase(JuiceManager.Music.CITY)
	ORDER = Data.ordered_map_ids()
	UI.city(self)
	_prefs = Data.load_prefs()
	_saved_info = Data.checkpoint_info(Progression.checkpoint())
	_top_bar.add_child(_shards_pill)
	UI.header(_top_bar, _title, _back_btn, _shards_pill)
	_shards_lbl.text = str(Progression.get_banked_rp())
	_title.text = "MAP EXPLORER"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_back_btn.pressed.connect(_on_back)
	FocusManager.back_pressed.connect(_on_back_signal)

	_build_filter_strip()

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

	var profile := Progression.get_profile()
	for id in ORDER:
		var prog := Data.map_progress(profile, id)
		var is_fav := Data.is_favorite(id, _prefs)
		var card_save := _saved_info if (not _saved_info.is_empty() and int(_saved_info.map_id) == id) else {}
		var card := Card.new(Maps.MAPS[id], _on_card_selected.bind(id), prog, is_fav, card_save, _on_card_favorite_toggled)
		_card_container.add_child(card)
		_cards.append(card)
		card.play.focus_entered.connect(_reveal_map.bind(id))
		card.fav_btn.focus_entered.connect(_reveal_map.bind(id))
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
	if requested < 0:
		requested = ORDER.find(int(_prefs.last_map_id))
	Progression.focus_sector = -1
	_play_btns[maxi(requested, 0)].grab_focus()

func _build_filter_strip() -> void:
	add_child(_filter_toggle)
	add_child(_filter_popup)
	_filter_popup.z_index = 8
	_filter_popup.add_theme_stylebox_override("panel", UI.plate(Color("091729"), UI.CYAN, 1, 6))
	var choices := GridContainer.new()
	choices.columns = 2
	_filter_popup.add_child(choices)
	for key in FILTERS:
		var button := UI.button(FILTER_LABEL[key], _set_filter.bind(key), "quiet", 16)
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(126, 50)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choices.add_child(button)
		_filter_btns[key] = button
	# Trap both Tab and directional navigation inside the open two-column picker.
	for i in FILTERS.size():
		var choice: Button = _filter_btns[FILTERS[i]]
		choice.focus_next = _filter_btns[FILTERS[(i + 1) % FILTERS.size()]].get_path()
		choice.focus_previous = _filter_btns[FILTERS[i - 1]].get_path()
		choice.focus_neighbor_left = _filter_btns[FILTERS[i ^ 1]].get_path()
		choice.focus_neighbor_right = choice.focus_neighbor_left
		choice.focus_neighbor_top = _filter_btns[FILTERS[i ^ 2]].get_path()
		choice.focus_neighbor_bottom = choice.focus_neighbor_top
	_refresh_filter_buttons()
	_filter_popup.hide()

func _toggle_filters() -> void:
	_filter_popup.visible = not _filter_popup.visible
	if _filter_popup.visible:
		move_child(_filter_popup, -1)
		_filter_btns[_active_filter].grab_focus()
	else:
		_filter_toggle.grab_focus()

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
			return has_save or (int(prog.get("best_wave", 0)) > 0 and not prog.mastered)
		"uncompleted":
			return int(prog.get("earned_count", 0)) == 0
	return true

func _set_filter(fkey: String) -> void:
	_filter_popup.hide()
	_filter_toggle.grab_focus()
	_active_filter = fkey
	_filter_toggle.text = "Filter" if fkey == "all" else FILTER_LABEL[fkey]
	UI.style(_filter_toggle, "nav" if fkey == "all" else "selected", 16)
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
		UI.style(btn, "selected" if active else "quiet", 16 if size.y >= 380 else 12)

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
	if _visible_order.is_empty():
		_back_btn.focus_neighbor_bottom = _show_all_btn.get_path()
		return
	var buttons: Array[Button] = []
	for id in _visible_order:
		buttons.append(_play_btns[ORDER.find(id)])
	_back_btn.focus_neighbor_bottom = buttons[0].get_path()
	for i in buttons.size():
		var slot := i % PAGE_SIZE
		var btn := buttons[i]
		var above := buttons[i - _columns] if slot >= _columns else _back_btn
		var below := buttons[i + _columns] if slot + _columns < PAGE_SIZE and i + _columns < buttons.size() else _filter_toggle
		btn.focus_neighbor_top = above.get_path()
		btn.focus_neighbor_bottom = below.get_path()
		btn.focus_neighbor_left = buttons[maxi(0, i - 1)].get_path()
		btn.focus_neighbor_right = buttons[mini(buttons.size() - 1, i + 1)].get_path()

func _on_card_favorite_toggled(map_id: int, _now_fav: bool) -> void:
	_prefs = Data.load_prefs()
	if _active_filter == "favorites":
		var old_index := _visible_order.find(map_id)
		_rebuild_visible_order()
		_apply_layout()
		if _visible_order.is_empty():
			_show_all_btn.grab_focus()
		else:
			var next_id := _visible_order[clampi(old_index, 0, _visible_order.size() - 1)]
			_cards[ORDER.find(next_id)].fav_btn.grab_focus()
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
	# Each horizontal page is a complete two-row board in reading order.
	_columns = 2 if w < 490 else 3
	var gap := 6 if tiny else GAP
	var top := area.position.y + (51. if tiny else 58.)
	# Wide screens have room for a single navigation row above the routes.
	# Keep the original bottom row for compact layouts and save recovery.
	var single_row := w >= 880 and not _resume
	var bottom := area.end.y - (0. if single_row else 48.)
	if single_row:
		_top_bar.size.x = w - 370.
		_back_btn.custom_minimum_size.x = 96.
		_title.add_theme_font_size_override("font_size", 23)
	var rows := ceili(float(PAGE_SIZE) / _columns)
	var h := maxf(110., bottom - top - gap)
	var cell := Vector2(floorf((w + gap) / _columns), floorf((h + gap) / rows))
	var span := cell.x * _columns - gap
	_step = int(span + gap)
	var y := top
	Layout.apply_rect(_scroll, Rect2(area.position.x, y, span, h))
	var pages := maxi(1, ceili(float(_visible_order.size()) / PAGE_SIZE))
	_card_container.custom_minimum_size = Vector2(_step * pages - gap, h)
	for i in _visible_order.size():
		var card: Control = _cards[ORDER.find(_visible_order[i])]
		var slot := i % PAGE_SIZE
		var x := floorf(float(i) / PAGE_SIZE) * _step + (slot % _columns) * cell.x
		card.position = Vector2(x, floorf(float(slot) / _columns) * cell.y)
		card.size = cell - Vector2.ONE * gap
	_wire_gallery_focus()
	Layout.apply_rect(_empty_lbl, Rect2(area.position.x, y, w, h * 0.5))
	Layout.apply_rect(_show_all_btn, Rect2(area.position.x + (w - 170.0) * 0.5, y + h * 0.5 + 8.0, 170.0, 48.0))
	var bw := minf(174., w * .19)
	var fw := minf(178., w * .28)
	Layout.apply_rect(_previous, Rect2(area.position.x, bottom, bw, 48))
	Layout.apply_rect(_next, Rect2(area.position.x + span - bw, bottom, bw, 48))
	var fx := area.position.x + bw + gap
	Layout.apply_rect(_filter_toggle, Rect2(fx, bottom, fw, 48))
	var popup_w := minf(w, 366.)
	Layout.apply_rect(_filter_popup, Rect2(minf(fx, area.end.x - popup_w), bottom - 124, popup_w, 118))
	var center := Rect2(fx + fw + gap, bottom, span - 2 * bw - fw - gap * 3, 48)
	Layout.apply_rect(_count, center)
	if _resume:
		_count.hide()
		_resume.clip_text = true
		Layout.apply_rect(_resume, center)
	if single_row:
		_previous.text = "<"
		_next.text = ">"
		var x := area.end.x - 360.
		var y0 := area.position.y
		Layout.apply_rect(_filter_toggle, Rect2(x, y0, 116, 48))
		Layout.apply_rect(_filter_popup, Rect2(area.end.x - popup_w, y0 + 54., popup_w, 118))
		Layout.apply_rect(_previous, Rect2(x + 124, y0, 52, 48))
		Layout.apply_rect(_count, Rect2(x + 180, y0, 122, 48))
		Layout.apply_rect(_next, Rect2(x + 308, y0, 52, 48))
	_update_controls()
	if is_instance_valid(_detail):
		Layout.apply_rect(_detail, area)
	await get_tree().process_frame
	if is_inside_tree() and not is_instance_valid(_detail):
		for i in _visible_order.size():
			var btn: Button = _play_btns[ORDER.find(_visible_order[i])]
			if btn.has_focus() or _cards[ORDER.find(_visible_order[i])].fav_btn.has_focus():
				first = i
		_seek(first, false)

func _index() -> int:
	return roundi(float(_scroll.scroll_horizontal) / maxf(1., _step)) * PAGE_SIZE

func _cancel_slide() -> void:
	if is_instance_valid(_slide_tween):
		_slide_tween.kill()
	_slide_tween = null

func _step_by(direction: int) -> void:
	var start := _destination if _slide_tween and _slide_tween.is_running() else _index()
	_seek(start + direction * PAGE_SIZE)

func _seek(index: int, animate := true) -> void:
	_cancel_slide()
	var slot := clampi(index, 0, maxi(0, _visible_order.size() - 1))
	_destination = slot - slot % PAGE_SIZE
	var x := floori(float(_destination) / PAGE_SIZE) * _step
	var focus := get_viewport().gui_get_focus_owner()
	var focus_btn_idx := _play_btns.find(focus)
	var star_focused := false
	if focus_btn_idx < 0 and focus != null:
		for i in _cards.size():
			if _cards[i].fav_btn == focus:
				focus_btn_idx = i
				star_focused = true
				break
	if focus_btn_idx >= 0:
		var map_id: int = ORDER[focus_btn_idx]
		var vis_pos := _visible_order.find(map_id)
		if vis_pos >= 0 and (vis_pos < _destination or vis_pos >= _destination + PAGE_SIZE):
			_changing_focus = true
			var target_vis := mini(_destination + vis_pos % PAGE_SIZE, _visible_order.size() - 1)
			var card = _cards[ORDER.find(_visible_order[target_vis])]
			if star_focused:
				card.fav_btn.grab_focus()
			else:
				card.play.grab_focus()
			_changing_focus = false
	if animate and x != _scroll.scroll_horizontal and not Progression.get_settings().get("reduce_motion", false):
		_slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_property(_scroll, "scroll_horizontal", x, 0.16)
	else:
		_scroll.scroll_horizontal = x
	_update_controls()

func _snap() -> void:
	# A one-card swipe should turn the page even without inertial scrolling.
	var offset := float(_scroll.scroll_horizontal) / maxf(1., _step) - float(_destination) / PAGE_SIZE
	var direction := int(signf(offset)) if absf(offset) >= 0.25 else 0
	_seek(_destination + direction * PAGE_SIZE)

func _reveal_map(map_id: int) -> void:
	if _changing_focus or is_instance_valid(_detail):
		return
	var vis_pos := _visible_order.find(map_id)
	if vis_pos < 0:
		return
	_seek(vis_pos, false)

func _update_controls(_value := 0.0) -> void:
	if not _next:
		return
	var total := _visible_order.size()
	var i := _index()
	_previous.disabled = i == 0 or total <= PAGE_SIZE
	_next.disabled = i + PAGE_SIZE >= total or total <= PAGE_SIZE
	var short := size.x < 660 or _filter_toggle.position.y < _scroll.position.y
	_previous.text = "<" if short else "<  Previous"
	_next.text = ">" if short else "Next  >"
	_previous.accessibility_name = "Previous page of maps"
	_next.accessibility_name = "Next page of maps"
	if total == 0:
		_count.text = "0 / 0"
	else:
		_count.text = "%d - %d   /   %d" % [i + 1, mini(total, i + PAGE_SIZE), total]

func _input(event: InputEvent) -> void:
	if is_instance_valid(_detail) or is_instance_valid(_codex):
		return
	if _filter_popup.visible and event is InputEventMouseButton and event.pressed:
		if not _filter_popup.get_global_rect().has_point(event.position) and not _filter_toggle.get_global_rect().has_point(event.position):
			_toggle_filters()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and _scroll.visible and _scroll.get_global_rect().has_point(event.position):
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
			_step_by(1 if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT] else -1)
			get_viewport().set_input_as_handled()

func _on_card_selected(map_id: int) -> void:
	var button: Button = _play_btns[ORDER.find(map_id)]
	if _filter_popup.visible or has_meta("leaving") or not _scroll.visible or not _scroll.get_global_rect().has_point(button.get_global_rect().get_center()):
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
	_set_gallery_visible(true)
	_scroll.scroll_horizontal = _gallery_return_scroll
	_apply_layout()
	_update_controls()
	var idx := ORDER.find(_gallery_return_map_id)
	if idx >= 0 and idx < _cards.size() and _cards[idx].visible:
		_play_btns[idx].grab_focus()
	elif not _visible_order.is_empty():
		_play_btns[ORDER.find(_visible_order[0])].grab_focus()
	else:
		_show_all_btn.grab_focus()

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
		if _detail._codex_btn.is_visible_in_tree():
			_detail._codex_btn.grab_focus()

func _set_gallery_visible(vis: bool) -> void:
	_top_bar.visible = vis
	_filter_toggle.visible = vis
	_filter_popup.hide()
	_previous.visible = vis
	_next.visible = vis
	_count.visible = vis and _resume == null
	if _resume:
		_resume.visible = vis
	if not vis:
		_scroll.visible = false
		_empty_lbl.visible = false
		_show_all_btn.visible = false
	else:
		_rebuild_visible_order()

func _on_back_signal() -> void:
	# FocusManager routes Escape and controller Back through this single path.
	get_viewport().set_input_as_handled()
	if is_instance_valid(_codex):
		_close_codex()
	elif is_instance_valid(_detail):
		_detail.handle_cancel()
	else:
		_on_back()

func _on_back() -> void:
	if _filter_popup.visible:
		_toggle_filters()
		return
	UI.go(self, "res://scenes/MenuScreen.tscn")
