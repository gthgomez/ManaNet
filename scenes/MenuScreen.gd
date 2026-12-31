extends Control
class_name MenuScreen

const UI := preload("res://ui/theme/MenuTheme.gd")
const Wordmark := preload("res://ui/widgets/Wordmark.gd")
const Maps := preload("res://data/maps.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")

@onready var _actions: VBoxContainer = $Actions
@onready var _play_btn: Button = $Actions/PlayBtn
@onready var _base_btn: Button = $Actions/CyberDeckBtn
@onready var _settings_btn: Button = $Actions/SettingsBtn

var _logo := Wordmark.new()
var _tagline := UI.label(BrandCopy.PRODUCT_TAGLINE, 15, UI.BODY)
var _sentinel := UI.label(BrandCopy.sentinel_status_line(), 14, UI.MINT, true)
var _context := UI.label("", 15, UI.ICE)
var _record := UI.label("", 14, UI.BODY)
var _version := UI.label("v" + str(ProjectSettings.get_setting("application/config/version")), 12, UI.DIM)
var _rp_pill_label := UI.label("0", 18, UI.ICE, true)
var _rp_pill := UI.balance_pill(_rp_pill_label)
var _mute_btn := CheckButton.new()
var _mute_pill := PanelContainer.new()
var _retry: Button
var _archive := UI.button("Threat Archive", _open_archive, "nav", 15)
var _operations := UI.button("City grid", _open_grid, "on", 15)
var _story_btn := UI.button("Story", _open_story, "gold", 15)
var _resume: Button
var _quick_play: Button
var _library: PanelContainer
var _billboard := 0.
var _messages: Array[String] = []

func _open_grid() -> void:
	UI.go(self,"res://scenes/Operations.tscn")

func _open_story() -> void:
	UI.go(self,"res://scenes/StoryCampaignScreen.tscn")

func _process(delta: float) -> void:
	_billboard += delta
	if _billboard >= 6. and _messages.size()>1:
		_billboard = 0.
		_messages.append(_messages.pop_front())
		_sentinel.text = _messages[0]

func _replay_last(map_id: int, mode: String) -> void:
	if has_meta("leaving") or Progression.has_pending_run():
		return
	if not Progression.checkpoint().is_empty():
		_resume_checkpoint()
		return
	Progression.pending_map_id = map_id
	Progression.pending_mode = mode
	Progression.pending_resume = ""
	Progression.pending_story_mission_id = ""
	UI.go(self, "res://scenes/GameScreen.tscn")

func _resume_checkpoint() -> void:
	var record := Progression.checkpoint()
	if record.is_empty() or Progression.has_pending_run():
		return
	var chapter := str(record.checkpoint).ends_with("/won")
	if chapter:
		# Reopen the saved choice without recording another win or paying it twice.
		var gs := Progression.Snapshot.decode(record)
		if gs == null:
			return
		Progression.pending_end_stats = {"won":true,"run_id":gs.run_id,"mode":gs.mode,
			"map_id":gs.map_id,"waves":gs.wave,"goal":gs.goal,"perfect_waves":gs.stat_perfect_waves,
			"lives":gs.lives,"towers_placed":gs.stat_towers_placed,"enemies_killed":gs.stat_enemies_killed,
			"gold_earned":gs.stat_gold_earned,"credits_left":gs.gold,"reopened":true}
		gs.dispose()
		Progression.pending_map_id = int(record.map)
		Progression.pending_mode = record.mode
		UI.go(self,"res://scenes/EndScreen.tscn")
		return
	Progression.pending_map_id = int(record.map)
	Progression.pending_mode = record.mode
	Progression.pending_resume = "next"
	UI.go(self,"res://scenes/GameScreen.tscn")
var _close: Button
var _summary: Label

func _ready() -> void:
	UI.city(self, true)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.accessibility_name = BrandCopy.PRODUCT_NAME
	add_child(_logo)
	for item in [_tagline,_sentinel,_context,_record,_version]:
		add_child(item)
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.font(_sentinel, true, 2)
	UI.font(_tagline, false, 2)
	UI.style(_play_btn,"gold",32)
	UI.style(_base_btn,"nav",20)
	UI.style(_settings_btn,"nav",20)
	_base_btn.icon = preload("res://assets/sprites/production/ui/cyber_deck.svg")
	_settings_btn.icon = preload("res://assets/sprites/production/ui/settings.svg")
	for btn in [_base_btn,_settings_btn]:
		btn.expand_icon = true
		for state in ["normal","hover","pressed","disabled"]:
			var surface: StyleBox = btn.get_theme_stylebox(state)
			surface.content_margin_left = 26
			surface.content_margin_right = 26
	_play_btn.pressed.connect(UI.go.bind(self, "res://scenes/MapSelectScreen.tscn"))
	_base_btn.pressed.connect(UI.go.bind(self, "res://scenes/CyberDeckScreen.tscn"))
	_settings_btn.pressed.connect(UI.go.bind(self, "res://scenes/SettingsScreen.tscn"))
	add_child(_archive)
	add_child(_operations)
	_settings_btn.reparent(self)
	_actions.add_child(_story_btn)
	_actions.move_child(_story_btn, 1)
	_story_btn.text = "Story campaign"
	UI.style(_story_btn, "selected", 20)
	_play_btn.accessibility_description = "Choose a district and campaign difficulty"
	add_child(_rp_pill)
	_mute_pill.add_theme_stylebox_override("panel", UI.plate(Color("0c192bef"), UI.EDGE))
	_mute_btn.text = "Sound"
	_mute_btn.tooltip_text = "Master sound"
	_mute_btn.add_theme_font_size_override("font_size",16)
	_mute_btn.add_theme_color_override("font_color", UI.ICE)
	_mute_btn.add_theme_color_override("font_pressed_color", UI.SUN)
	_mute_btn.set_pressed_no_signal(not Progression.get_settings().get("audio_muted",false))
	_mute_btn.toggled.connect(_toggle_sound)
	_mute_pill.add_child(_mute_btn)
	add_child(_mute_pill)
	_refresh_history()
	var order := [_mute_btn,_settings_btn,_archive,_operations,_play_btn,_story_btn,_base_btn]
	var saved := Progression.checkpoint()
	var online := 0
	for district in preload("res://ui/widgets/CityNetwork.gd").districts(Progression.get_profile()):
		online += int(district.saved > 0)
	var next_unlock := preload("res://ui/MapExplorerData.gd").next_unlock_summary(Progression.get_profile())
	var greeting := "CHOOSE A MAP OR FOLLOW THE STORY" if Progression.get_profile().get("run_history", []).is_empty() else BrandCopy.sentinel_status_line()
	_messages.assign([greeting, "%d / %d DISTRICTS ONLINE" % [online, Maps.MAPS.size()]])
	if int(next_unlock.get("cost", 0)) > 0:
		var unlock_msg := "READY: %s" % next_unlock.label if bool(next_unlock.ready) else "NEXT: %s (%d/%d)" % [next_unlock.label, int(next_unlock.banked), int(next_unlock.cost)]
		_messages.append(unlock_msg)
	_sentinel.text = _messages[0]
	set_process(not Progression.get_settings().reduce_motion)
	if not saved.is_empty() and not Progression.has_pending_run():
		var title := "Continue  ·  %s W%d" % [Maps.MAPS[int(saved.map)].name, saved.wave]
		if str(saved.checkpoint).ends_with("/won"):
			title = "Continue Victory  ·  W%d" % saved.wave
		var saved_gs := Progression.Snapshot.decode(saved)
		var saved_meta := "%s  ·  %s  ·  Wave %d" % [Maps.MAPS[int(saved.map)].name, str(saved.mode).capitalize(), int(saved.wave)]
		if saved_gs != null:
			saved_meta += "  ·  %d INT  ·  %d Credits" % [saved_gs.lives, saved_gs.gold]
			saved_gs.dispose()
		_resume = UI.button(title, _resume_checkpoint, "gold", 16)
		_resume.tooltip_text = saved_meta
		_sentinel.text = saved_meta
		_messages.push_front(saved_meta)
		_actions.add_child(_resume)
		_actions.move_child(_resume, 0)
		order.insert(4, _resume)
		_play_btn.text = "Map Explorer"
		UI.style(_play_btn, "nav", 20)
	if saved.is_empty() and not Progression.has_pending_run():
		var prefs := preload("res://ui/MapExplorerData.gd").load_prefs()
		var last_id := int(prefs.last_map_id)
		if last_id >= 0 and last_id < Maps.MAPS.size():
			var mode := str(prefs.last_mode)
			_quick_play = UI.button("Quick Play  ·  %s  /  %s" % [Maps.MAPS[last_id].name, mode.capitalize()],
				_replay_last.bind(last_id, mode), "nav", 15)
			_quick_play.clip_text = true
			_actions.add_child(_quick_play)
			_actions.move_child(_quick_play, 1)
			order.insert(5, _quick_play)
	if Progression.has_pending_run():
		for btn in [_play_btn, _story_btn, _operations]:
			btn.disabled = true
			btn.tooltip_text = BrandCopy.UNSAVED_MENU
		_retry = UI.button(BrandCopy.SAVE_RETRY, _retry_save, "warn")
		_retry.name = "RetrySaveBtn"
		_retry.tooltip_text = BrandCopy.UNSAVED_MENU
		_actions.add_child(_retry)
		order.append(_retry)
	FocusManager.setup_dpad_neighbors(order)
	FocusManager.set_neighbor(_play_btn,"left",_mute_btn)
	FocusManager.set_neighbor(_mute_btn,"right",_play_btn)
	resized.connect(_apply_layout)
	_apply_layout()
	FocusManager.register_initial_focus(_retry if _retry else (_resume if _resume else _play_btn))

func _toggle_sound(enabled: bool) -> void:
	if not Progression.set_setting("audio_muted", not enabled):
		_mute_btn.set_pressed_no_signal(not enabled)
	JuiceManager.configure_from_progression()

func _retry_save() -> void:
	var result: Dictionary = Progression.retry_pending_run()
	if result.get("save_failed",true):
		_retry.text = "Save failed • Retry"
		return
	_retry.text = BrandCopy.SAVE_OK
	_retry.disabled = true
	UI.go(self, "res://scenes/MenuScreen.tscn")

func _refresh_history() -> void:
	_rp_pill_label.text = str(Progression.get_banked_rp())
	var history: Array = Progression.get_profile().get("run_history", [])
	_context.text = "%d districts   ·   %d to %d waves" % [Maps.MAPS.size(), Intel.CHAPTERS.front(), Intel.CHAPTERS.back()]
	var next_unlock := preload("res://ui/MapExplorerData.gd").next_unlock_summary(Progression.get_profile())
	_record.text = ("Next unlock: %s (%d/%d Shards)" % [next_unlock.label, int(next_unlock.banked), int(next_unlock.cost)]) if int(next_unlock.get("cost", 0)) > 0 else "All Cyber-Deck unlocks owned"
	if history.is_empty():
		return
	var best := 0
	var wins := 0
	var retired := 0
	for entry in history:
		best = maxi(best, int(entry.get("waves",0)))
		wins += int(entry.get("won",false))
		retired += int(entry.get("abandoned", false) and not entry.get("won", false))
	var last: Dictionary = history.back()
	var id := int(last.get("map_id",-1))
	if id >= 0 and id < Maps.MAPS.size():
		_context.text = "%s  ·  Last reached Wave %d" % [Maps.MAPS[id].name, last.get("waves",0)]
	_record.text = "Best: Wave %d   ·   %dW / %dL" % [best, wins, history.size()-wins-retired]
	if retired:
		_record.text += "  ·  %d retired" % retired

func _center(item: Control, y: float, w: float, h: float) -> void:
	Layout.apply_rect(item,Rect2(roundf((size.x-w)*.5),roundf(y),roundf(w),roundf(h)))

func _apply_layout() -> void:
	var w := size.x
	var h := size.y
	var margin := Layout.edge_margin(size,self)
	var top := Layout.top_margin(size,self)
	var small := h < 495
	var narrow := w < 520
	var available := w-2*margin
	var logo_w := minf(available, minf(w*(.77 if narrow else .47),h*.93))
	var bw := minf(available,clampf(w*.36,250,450))
	var gap := 6 if small else 12
	var action_h := 48 if small else 60
	var play_h := action_h if _resume else (50 if small else 70)
	if _resume:
		_resume.custom_minimum_size.y = action_h
	var actions_h := play_h+(action_h+gap)*(2+int(_retry != null)+int(_resume != null)+int(_quick_play != null))
	var footer := 0 if small else 68
	var y := minf(h*.47,h-actions_h-footer-Layout.bottom_margin(size,self))
	_actions.add_theme_constant_override("separation",gap)
	_play_btn.custom_minimum_size.y = play_h
	_play_btn.add_theme_font_size_override("font_size",18 if _resume else (25 if small else 34))
	for btn in [_base_btn, _story_btn]:
		btn.custom_minimum_size.y = action_h
		btn.add_theme_font_size_override("font_size",17 if small else 20)
	_center(_actions,y,bw,actions_h)
	_logo.visible = y > top+74
	_center(_logo,maxf(top+53,y*.39),logo_w,maxf(0.,minf(logo_w/8.,minf(y-top-58,y*.31))))
	_tagline.visible = not small and not narrow and y > 252
	_tagline.add_theme_font_size_override("font_size",clampi(int(w*.014),12,18))
	_center(_tagline,y*.69,w,28)
	_sentinel.visible = y > 183
	_center(_sentinel,y-44,w,24)
	_context.visible = not small
	_record.visible = not small
	_center(_context,y+actions_h+13,w,23)
	_center(_record,y+actions_h+37,w,20)
	_version.visible = not small and not narrow
	Layout.apply_rect(_version,Rect2(margin,h-34,68,22))
	UI.compact_balance(_rp_pill,narrow)
	var pw := 94.0 if narrow else 154.0
	Layout.apply_rect(_rp_pill,Rect2(w-margin-pw,top,pw,48))
	var block := minf(520.,available-pw-126.)
	var aw := floorf((block-10.)/3.)
	_settings_btn.text = "Settings" if aw >= 64 else ""
	_settings_btn.icon = preload("res://assets/sprites/production/ui/settings.svg") if aw >= 104 or aw < 64 else null
	_settings_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if aw < 64 else HORIZONTAL_ALIGNMENT_LEFT
	_settings_btn.tooltip_text = "Settings"
	_settings_btn.accessibility_name = "Settings"
	for state in ["normal", "hover", "pressed", "disabled"]:
		var surface := _settings_btn.get_theme_stylebox(state)
		surface.content_margin_left = 6
		surface.content_margin_right = 6
	_operations.text = "City & trials" if aw >= 135 else "City"
	for button in [_settings_btn,_archive,_operations]:
		button.add_theme_font_size_override("font_size",12 if aw < 95 else 14)
	_archive.text = "Armory & threats" if aw >= 146 else "Intel"
	var start := margin+118+(available-118-pw-block)*.5
	Layout.apply_rect(_settings_btn, Rect2(start,top,aw,48))
	Layout.apply_rect(_archive, Rect2(start+aw+5,top,aw,48))
	Layout.apply_rect(_operations, Rect2(start+(aw+5)*2,top,aw,48))
	Layout.apply_rect(_mute_pill,Rect2(margin,top,118,48))

const Intel := preload("res://simulation/core/WaveDirector.gd")
const NOTES := {
	"Enemy":"The breach sends a scout down the shortest open lane.",
	"SwarmMinion":"Shards of a broken core travel in dense packs.",
	"Dashling":"A courier burns its reserves for speed.",
	"FastScout":"A stolen veil conceals it from ordinary towers.",
	"FlyingDrone":"A scout hides in the static above the lane.",
	"ArmoredTank":"Layered iron absorbs a share of each strike.",
	"HeavyBrute":"A captive capacitor shields its chassis.",
	"Splitter":"Three Fragments escape when its shell breaks.",
	"Restorer":"A stolen conduit heals a wounded neighbor.",
	"WardWeaver":"A loom of light grants temporary allied shields.",
	"ManaLeech":"Drains nearby towers and slows their attacks.",
	"PhaseRunner":"Slips out of reach after a short warning.",
	"BossShieldBrute":"A relic guard absorbs a fixed number of strikes.",
	"BossSwarmCarrier":"A brood nests inside its veiled hull.",
	"BossRegenerator":"A living forge repairs its wounds.",
	"BossPhantom":"The king disappears between pulses.",
	"BossColossus":"Heavy armor crumbles with each hit.",
	"BossArchon":"Calls in healers and shield bearers."
}

var _codex: PanelContainer
var _codex_btn: Button

func _open_codex() -> void:
	if is_instance_valid(_codex):
		return
	_library.hide()
	_codex = preload("res://ui/controllers/TowerCodex.gd").new()
	add_child(_codex)
	_codex.open(_close_codex)

func _close_codex() -> void:
	_codex.queue_free()
	_codex = null
	_library.show()
	_codex_btn.grab_focus()

func _open_archive() -> void:
	if is_instance_valid(_library):
		return
	_actions.hide()
	_mute_pill.hide()
	_archive.hide()
	_operations.hide()
	_settings_btn.hide()
	_library = PanelContainer.new()
	var frame_style := UI.plate(Color("0c192b"), UI.EDGE)
	frame_style.set_content_margin_all(12)
	_library.add_theme_stylebox_override("panel", frame_style)
	add_child(_library)
	_library.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body := VBoxContainer.new()
	_library.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	var known: Dictionary = Progression.get_profile().get("threats", {})
	_summary = UI.label("Threat Archive  %d / %d" % [known.size(), Intel.ROSTER.size()], 17, UI.ICE, true)
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_summary)
	_codex_btn = UI.button("Tower Codex", _open_codex, "on", 14)
	header.add_child(_codex_btn)
	_close = UI.button("Back", _close_archive)
	_close.custom_minimum_size = Vector2(88,48)
	header.add_child(_close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var records: Dictionary = Progression.get_profile().get("records", {})
	for map_id in Maps.MAPS.size():
		for mode in Intel.GOALS:
			for route in ["direct", "continued"]:
				var key := "%d/%s/endless/%s" % [map_id, mode, route]
				if records.has(key):
					list.add_child(UI.label("Endless  ·  %s  ·  %s (%s)  ·  Best %d" % [Maps.MAPS[map_id].name, mode.capitalize(), route, records[key]], 15, UI.SUN, true, true))
	var actors := preload("res://rendering/arcana/Units.gd").new()
	var added := {}
	var known_index := list.get_child_count()
	for index in Intel.FORMATIONS.size():
		var ids: PackedStringArray = Intel.FORMATIONS[index].split(" ")
		if Intel.BOSSES.has(index+1):
			ids.append(Intel.BOSSES[index+1])
		for id in ids:
			if added.has(id):
				continue
			added[id] = true
			var data: Array = Intel.ROSTER[id]
			var row := HBoxContainer.new()
			row.focus_mode = Control.FOCUS_ALL
			list.add_child(row)
			if known.has(id):
				list.move_child(row,known_index)
				known_index += 1
			var portrait := preload("res://ui/widgets/ThreatDemo.gd").new()
			portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			portrait.custom_minimum_size = Vector2(80,84)
			var frame := AtlasTexture.new()
			var visual := actors.resolve_actor(id)
			frame.atlas = load("res://assets/arcana/%s.png" % visual)
			var side := 384 if visual.begins_with("Boss") else 256
			frame.region = Rect2(0,0,side,side)
			portrait.texture = frame
			portrait.play(id,known.has(id))
			row.add_child(portrait)
			var copy := VBoxContainer.new()
			copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(copy)
			if not known.has(id):
				portrait.modulate = Color("415673")
				copy.add_child(UI.label("Unknown  ·  Wave %d" % (index+1),16,UI.DIM))
				continue
			copy.add_child(UI.label("%s  ·  Wave %d  ·  %d defeated" % [data[0],index+1,known[id]],16,UI.ICE,true,true))
			copy.add_child(UI.label(data[7] if data.size()>7 else NOTES[id],15,UI.BODY,false,true))
			copy.add_child(UI.label("Counter  /  " + str(data[1]),15,UI.MINT,true,true))
	_close.grab_focus()

func _close_archive() -> void:
	_library.queue_free()
	_library = null
	_actions.show()
	_mute_pill.show()
	_archive.show()
	_operations.show()
	_settings_btn.show()
	_archive.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_library) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _codex != null:
			_close_codex()
		else:
			_close_archive()
