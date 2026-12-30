extends Control
class_name MapSelectScreen

const Maps := preload("res://data/maps.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")
const Card := preload("res://ui/widgets/MapCard.gd")
const GAP := 16
const ORDER := [2,1,0,3]

@onready var _card_container: HBoxContainer = $Scroll/Cards
@onready var _back_btn: Button = $TopBar/BackBtn
@onready var _top_bar: HBoxContainer = $TopBar
@onready var _title: Label = $TopBar/Title
@onready var _scroll: ScrollContainer = $Scroll

var _shards_lbl := UI.label("0",18,UI.ICE,true)
var _shards_pill := UI.balance_pill(_shards_lbl)
var _mod_scroll: ScrollContainer
var _mod_strip: HBoxContainer
var _mod_rp_lbl: Label
var _mod_btns: Dictionary = {}
var _play_btns: Array[Button] = []
var _previous: Button
var _next: Button
var _count := UI.label("",15,UI.BODY,true)
var _step := 1
var _columns := 1
var _slide_tween: Tween
var _destination := 0
var _changing_focus := false

var _mode_button: Button
var _resume: Button
var _mode := "beginner"

func _cycle_mode() -> void:
	var names := GameState.Director.GOALS.keys()
	_mode = names[(names.find(_mode) + 1) % names.size()]
	_refresh_mode()

func _refresh_mode() -> void:
	var cfg := Progression.get_run_config()
	var hits := int(cfg.get("starting_lives_override", -1))
	if hits < 0:
		hits = GameState.Director.LIVES[_mode] + int(cfg.get("extra_lives", 0))
	_mode_button.text = "%s  ›\n%d waves · %d hits" % [_mode.capitalize(), GameState.Director.GOALS[_mode], hits]

func _resume_saved() -> void:
	var record := Progression.checkpoint()
	if record.is_empty():
		return
	Progression.pending_map_id = int(record.map)
	Progression.pending_mode = record.mode
	Progression.pending_resume = "endless" if record.wave == GameState.Director.CHAPTERS.back() and not record.get("endless",false) and str(record.get("checkpoint","")).ends_with("/won") else "next"
	UI.go(self, "res://scenes/GameScreen.tscn")

func _ready() -> void:
	UI.city(self)
	_top_bar.add_child(_shards_pill)
	UI.header(_top_bar,_title,_back_btn,_shards_pill)
	_shards_lbl.text = str(Progression.get_banked_rp())
	_title.text = ""
	_title.mouse_filter = Control.MOUSE_FILTER_PASS
	_mode_button = UI.button("", _cycle_mode, "selected", 13)
	_title.add_child(_mode_button)
	_mode_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_refresh_mode()
	var saved := Progression.checkpoint()
	if not saved.is_empty():
		var resumed := Progression.Snapshot.decode(saved)
		if resumed != null:
			_resume = UI.button("Resume %d" % (resumed.wave + (1 if resumed.game_state == "won" else 0)), _resume_saved, "gold", 12)
			if resumed.game_state == "won" and resumed.goal == GameState.Director.CHAPTERS.back():
				_resume.text = "Endless"
			_resume.tooltip_text = "%s · %s" % [Maps.MAPS[resumed.map_id].name, resumed.mode.capitalize()]
			add_child(_resume)
		resumed.dispose()
	_back_btn.pressed.connect(_on_back)
	FocusManager.back_pressed.connect(_on_back)
	_build_modifier_strip()
	_scroll.scroll_deadzone = 8
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.get_h_scroll_bar().value_changed.connect(_update_controls)
	_scroll.scroll_started.connect(_cancel_slide)
	# Seeking sets scroll_horizontal, which can cancel a touch drag. Wait
	# until Godot has finished emitting scroll_ended before changing it.
	_scroll.scroll_ended.connect(_snap, CONNECT_DEFERRED)
	_card_container.add_theme_constant_override("separation",GAP)
	for id in ORDER:
		var card := Card.new(Maps.MAPS[id],_on_play_map.bind(id))
		_card_container.add_child(card)
		card.play.focus_entered.connect(_reveal.bind(_play_btns.size()))
		_play_btns.append(card.play)
	_previous = UI.button("‹  Previous",_step_by.bind(-1))
	_next = UI.button("Next  ›",_step_by.bind(1))
	add_child(_previous)
	add_child(_next)
	add_child(_count)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	FocusManager.setup_dpad_neighbors(_play_btns,false)
	_back_btn.focus_neighbor_bottom = _play_btns.front().get_path()
	for btn in _play_btns:
		btn.focus_neighbor_top = _back_btn.get_path()
		if not _mod_btns.is_empty():
			btn.focus_neighbor_bottom = _mod_btns.values().front().get_path()
	resized.connect(_apply_layout)
	_apply_layout()
	# A delayed grab can undo a player's first scroll on a slow launch.
	# These buttons already belong to the tree and the first card is at x=0.
	var requested := ORDER.find(Progression.focus_sector)
	Progression.focus_sector = -1
	_play_btns[maxi(requested,0)].grab_focus()

func _apply_layout() -> void:
	if not _next:
		return
	_cancel_slide()
	var first := _index()
	var area := Layout.centered_rect(size,Layout.top_margin(size,self),Layout.bottom_margin(size,self),1290,self)
	var w := area.size.x
	UI.compact_balance(_shards_pill,w < 540)
	UI.place_header(_top_bar,area)
	var top := area.position.y+ (55 if size.y < 420 else 65)
	var bottom := area.end.y-48
	var mod_h := 62 if _mod_scroll.visible else 0
	if _mod_scroll.visible:
		Layout.apply_rect(_mod_scroll,Rect2(area.position.x,bottom-mod_h,w,58))
	var h := minf(565,bottom-top-mod_h-(6 if size.y < 420 else 14))
	_columns = 1 if h < 244 else clampi(floori((w+GAP)/285.),1,3)
	var card_w := floori((w+GAP)/_columns)-GAP
	_step = card_w+GAP
	var span := _columns*_step-GAP
	var middle := (area.position.y+bottom+48-mod_h)*.5
	var y := floorf(middle-h*.5)
	Layout.apply_rect(_scroll,Rect2(area.position.x,y,span,h))
	for card in _card_container.get_children():
		card.custom_minimum_size = Vector2(card_w,h)
	var bw := minf(198., (w-(126 if _resume else 95))*.5)
	Layout.apply_rect(_previous,Rect2(area.position.x,bottom,bw,48))
	Layout.apply_rect(_next,Rect2(area.end.x-bw,bottom,bw,48))
	Layout.apply_rect(_count,Rect2(area.position.x+bw,bottom,w-2*bw,48))
	if _resume:
		_count.hide()
		Layout.apply_rect(_resume, Rect2(area.position.x + bw + 3, bottom, w - 2*bw - 6, 48))
	for i in _play_btns.size():
		if _play_btns[i].has_focus():
			first = clampi(first, i-_columns+1, i)
	# A resize changes both card width and the range of the scrollbar.
	# Seek only after the HBox has finished measuring the new children.
	await get_tree().process_frame
	if is_inside_tree():
		_seek(first,false)

func _index() -> int:
	return clampi(roundi(float(_scroll.scroll_horizontal)/_step),0,ORDER.size()-_columns)

func _cancel_slide() -> void:
	if is_instance_valid(_slide_tween):
		_slide_tween.kill()
	_slide_tween = null

func _step_by(direction: int) -> void:
	var start := _destination if _slide_tween and _slide_tween.is_running() else _index()
	_seek(start+direction)

func _seek(index: int, animate := true) -> void:
	_cancel_slide()
	_destination = clampi(index,0,ORDER.size()-_columns)
	var x := _destination*_step
	# A wheel or swipe can move the old keyboard selection outside the clip.
	# Transfer focus to the newly exposed card before accepting another action.
	var focus := get_viewport().gui_get_focus_owner()
	var previous := _play_btns.find(focus)
	if previous >= 0 and (previous < _destination or previous >= _destination+_columns):
		_changing_focus = true
		var target := _destination+_columns-1 if previous < _destination else _destination
		_play_btns[target].grab_focus()
		_changing_focus = false
	if animate and x != _scroll.scroll_horizontal and not Progression.get_settings().get("reduce_motion",false):
		_slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_property(_scroll,"scroll_horizontal",x,.16)
	else:
		_scroll.scroll_horizontal = x
	_update_controls()

func _snap() -> void:
	_seek(_index())

func _reveal(index: int) -> void:
	if _changing_focus:
		return
	var first := _index()
	_seek(clampi(first,index-_columns+1,index),false)

func _update_controls(_value := 0.) -> void:
	if not _next:
		return
	var i := _index()
	_previous.disabled = i == 0
	_next.disabled = i+_columns >= ORDER.size()
	var short := size.x < 510
	_previous.text = "‹" if short else ("‹  Previous" if _previous.disabled else "‹  "+Maps.MAPS[ORDER[i-1]].name)
	_next.text = "›" if short else ("Next  ›" if _next.disabled else Maps.MAPS[ORDER[i+_columns]].name+"  ›")
	_previous.accessibility_name = "Previous map"
	_next.accessibility_name = "Next map"
	_count.text = ("%d / %d" % [i+1,ORDER.size()] if _columns == 1 else "%d – %d   /   %d" % [i+1,i+_columns,ORDER.size()])

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _scroll.get_global_rect().has_point(event.position):
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_RIGHT,MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_LEFT]:
			_step_by(1 if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_RIGHT] else -1)
			get_viewport().set_input_as_handled()

func _on_play_map(map_id: int) -> void:
	var button: Button = _play_btns[ORDER.find(map_id)]
	if has_meta("leaving") or not _scroll.get_global_rect().has_point(button.get_global_rect().get_center()):
		return
	Progression.pending_mode = _mode
	Progression.pending_resume = ""
	Progression.pending_map_id = map_id
	UI.go(self,"res://scenes/GameScreen.tscn")

func _on_back() -> void:
	UI.go(self,"res://scenes/MenuScreen.tscn")

func _build_modifier_strip() -> void:
	# A row of five unlocked modifiers does not fit a phone landscape. Wrap it
	# in a horizontal scroller so every modifier remains reachable.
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
	strip_lbl.add_theme_font_size_override("font_size", 12)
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
		btn.custom_minimum_size = Vector2(0, Layout.MIN_TOUCH_HEIGHT)
		UI.style(btn, "quiet", 14)
		btn.custom_minimum_size.x = 126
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
	# Do not render an orphan "MODIFIERS:" heading when nothing is owned yet.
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
		UI.style(btn, "selected" if is_active else "quiet", 14)
		# Grey out incompatible mods when one is already selected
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
