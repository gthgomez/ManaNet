extends Control
class_name EndScreen

# Port of screens/end.py — win / game-over screen with run stats.
# Stats are passed via Node metadata (set_meta) by GameScreen before instantiation.

const _MAPS_DATA := preload("res://data/maps.gd")
const _LAYOUT := preload("res://ui/layout/ResponsiveLayout.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const _BRAND := preload("res://ui/theme/BrandCopy.gd")

@onready var _panel: PanelContainer = $Panel
@onready var _title_lbl: Label     = $Panel/VBox/TitleLabel
@onready var _sub_lbl: Label       = $Panel/VBox/SubLabel
@onready var _stats_box: VBoxContainer = $Panel/VBox/StatsScroll/StatsBox
@onready var _retry_btn: Button    = $Panel/VBox/BtnRow/RetryBtn
@onready var _map_btn: Button      = $Panel/VBox/BtnRow/MapBtn
@onready var _menu_btn: Button     = $Panel/VBox/MenuBtn
var _reward_lbl: Label = null

var _next_btn: Button

var _endless_btn: Button

func _next_chapter(destination := "next") -> void:
	var saved := Progression.checkpoint()
	if saved.is_empty() or saved.id != Progression.pending_end_stats.get("run_id"):
		return
	Progression.pending_resume = destination
	Progression.pending_map_id = int(saved.map)
	_fade_to("res://scenes/GameScreen.tscn")

func _ready() -> void:
	UI.city(self, true)
	get_viewport().size_changed.connect(_apply_layout)
	_apply_visuals()
	_retry_btn.pressed.connect(_on_retry)
	_map_btn.pressed.connect(_on_change_map)
	_menu_btn.pressed.connect(_on_menu)

	# One tap from the result to spending Shards: motivation peaks here.
	var deck_btn := UI.button(_BRAND.META_SCREEN, func(): _fade_to("res://scenes/CyberDeckScreen.tscn"))
	$Panel/VBox/BtnRow.add_child(deck_btn)
	_apply_layout()

	var stats: Dictionary = Progression.pending_end_stats
	var won: bool          = stats.get("won", get_meta("won", false))
	var rp_earned: int     = stats.get("rp_earned", get_meta("rp_earned", 0))
	var waves: int         = stats.get("waves", get_meta("waves", 0))
	var perfect_waves: int = stats.get("perfect_waves", get_meta("perfect_waves", 0))
	var lives: int         = stats.get("lives", get_meta("lives", 0))
	var goal: int = stats.get("goal", GameState.Director.GOALS.beginner)
	var map_id: int        = stats.get("map_id", get_meta("map_id", 0))
	var towers: int        = stats.get("towers_placed", get_meta("towers_placed", 0))
	var kills: int         = stats.get("enemies_killed", get_meta("enemies_killed", 0))
	var gold: int          = stats.get("gold_earned", get_meta("gold_earned", 0))

	var profile: Dictionary = Progression.load_profile()
	var banked_rp: int = profile.get("banked_rp", 0)
	var save_failed: bool = bool(stats.get("save_failed", false)) or Progression.has_pending_run()

	if won and stats.has("run_id"):
		deck_btn.hide()
		_endless_btn = UI.button("Endless", _next_chapter.bind("endless"), "nav", 14)
		_endless_btn.tooltip_text = "Keep your defense. Earn 6 Shards per five waves."
		_endless_btn.disabled = save_failed
		$Panel/VBox/BtnRow.add_child(_endless_btn)
		_apply_layout()
	if won and goal < GameState.Director.CHAPTERS.back() and stats.has("run_id"):
		var following: int = GameState.Director.CHAPTERS[GameState.Director.CHAPTERS.find(goal) + 1]
		_next_btn = UI.button("Continue · %d" % following, _next_chapter, "gold", 13)
		_next_btn.disabled = save_failed
		$Panel/VBox/BtnRow.add_child(_next_btn)
		_apply_layout()
	if won:
		_title_lbl.text = "VICTORY!"
		_title_lbl.add_theme_color_override("font_color", UI.MINT)
	else:
		_title_lbl.text = "GAME OVER"
		_title_lbl.add_theme_color_override("font_color", UI.ROSE)

	var map_name: String = _MAPS_DATA.MAPS[map_id]["name"] if map_id >= 0 and map_id < _MAPS_DATA.MAPS.size() else "Unknown"
	if save_failed:
		_sub_lbl.text = _BRAND.SAVE_FAILED_BODY
		_sub_lbl.add_theme_color_override("font_color", UI.SUN)
		_add_retry_save_button()
	elif stats.get("endless", false):
		_sub_lbl.text = "%s   ·   Endless   ·   %d cleared" % [map_name, waves]
	elif won:
		_sub_lbl.text = "%s   ·   All %d waves cleared" % [map_name, goal]
	else:
		_sub_lbl.text = "%s   ·   Survived %d of %d waves" % [map_name, waves, goal]

	if not save_failed:
		# Fixed reward line: visible even when the stats region scrolls on a
		# 320px-tall result screen.
		_reward_lbl = UI.label("", 17, UI.SUN, true)
		_reward_lbl.text = _BRAND.end_stat_shards(rp_earned, banked_rp)
		_reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		$Panel/VBox.add_child(_reward_lbl)
		$Panel/VBox.move_child(_reward_lbl, _sub_lbl.get_index() + 1)

	_add_stat("Defenders Built",   str(towers),                         Color.WHITE)
	_add_stat("Intrusions Cleared", str(kills),                         Color.WHITE)
	_add_stat("%s Earned" % _BRAND.CURRENCY_RUN, str(gold),             Color(1.0, 0.82, 0.2))
	if stats.has("credits_left"):
		_add_stat("Unspent Credits", str(stats["credits_left"]), UI.SUN)
	_add_stat("%s Remaining" % _BRAND.CORE_RESOURCE, str(lives),        Color.WHITE)
	_add_stat("Perfect Waves",     "%d / %d" % [perfect_waves, waves],  Color(0.2, 0.8, 1.0))

	var newly_unlocked: Array = stats.get("newly_unlocked_variants", [])
	var milestone_deltas: Array = stats.get("milestone_deltas", [])

	if not newly_unlocked.is_empty():
		var sep1 := HSeparator.new()
		_stats_box.add_child(sep1)
		for variant_label in newly_unlocked:
			_add_stat("UNLOCKED", variant_label, UI.SUN)

	if not milestone_deltas.is_empty():
		var sep2 := HSeparator.new()
		_stats_box.add_child(sep2)
		var prog_hdr := Label.new()
		prog_hdr.text = "TOWER PROGRESS"
		prog_hdr.add_theme_font_size_override("font_size", 13)
		prog_hdr.add_theme_color_override("font_color", UI.MINT)
		_stats_box.add_child(prog_hdr)
		for delta in milestone_deltas:
			_add_milestone_row(delta)

	# Stats rows are built above; re-run layout so compact font sizes apply and
	# the scroll region is measured with real content.
	_apply_layout()
	FocusManager.register_initial_focus($Panel/VBox/RetrySaveBtn if save_failed else _retry_btn)

func _add_milestone_row(delta: Dictionary) -> void:
	var row := HBoxContainer.new()
	var name_lbl := Label.new()
	name_lbl.text = str(delta.get("label", "?"))
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_color_override("font_color", UI.BODY)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(name_lbl)
	# Key contract mirrors Progression.record_run()'s milestone_deltas entries.
	var uses_now: int = delta.get("uses_now", 0)
	var kills_now: int = delta.get("kills_now", 0)
	var uses_max: int = maxi(1, delta.get("uses_max", 0))
	var kills_max: int = maxi(1, delta.get("kills_max", 0))
	var u_pct: int = mini(100, int(float(uses_now) / float(uses_max) * 100.0))
	var k_pct: int = mini(100, int(float(kills_now) / float(kills_max) * 100.0))
	var prog_text: String = "Place %d%%  Kill %d%%" % [u_pct, k_pct]
	var prog_lbl := Label.new()
	prog_lbl.text = prog_text
	UI.font(prog_lbl, true)
	prog_lbl.add_theme_color_override("font_color", Color(0.75, 0.80, 0.90))
	prog_lbl.add_theme_font_size_override("font_size", 12)
	row.add_child(prog_lbl)
	_stats_box.add_child(row)

func _apply_visuals() -> void:
	UI.font(_title_lbl, true, 2)
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_color_override("font_color", UI.BODY)
	UI.style(_retry_btn, "gold")
	UI.style(_map_btn)
	UI.style(_menu_btn, "quiet")
	UI.list($Panel/VBox/StatsScroll)

func _apply_layout() -> void:
	var viewport := _LAYOUT.viewport_size(self)
	var rect := _LAYOUT.modal_rect(viewport, Vector2(604, 558), self)
	var compact := rect.size.y < 430 or rect.size.x < 480
	var narrow := rect.size.x < 395
	var pad := 8 if compact else 16
	UI.modal(_panel, pad)
	var stack := $Panel/VBox
	stack.add_theme_constant_override("separation", 4 if compact else 7)
	$Panel/VBox/Sep.visible = not compact
	$Panel/VBox/Sep2.visible = not compact
	_title_lbl.add_theme_font_size_override("font_size", 26 if compact else 38)
	_sub_lbl.size.x = rect.size.x - 2 * pad
	_sub_lbl.add_theme_font_size_override("font_size", 13 if compact else 16)
	if _reward_lbl:
		_reward_lbl.add_theme_font_size_override("font_size", 14 if compact else 17)

	var actions := $Panel/VBox/BtnRow.get_children().filter(func(item): return item.visible)
	$Panel/VBox/BtnRow.columns = 1 if narrow else actions.size()
	for action in actions:
		action.custom_minimum_size = Vector2(0, 48)
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.add_theme_font_size_override("font_size", 14 if compact else 16)
		FocusManager.set_neighbor(action, "bottom", _menu_btn)
		for direction in ["top", "left", "right"]:
			FocusManager.set_neighbor(action, direction, action)
	FocusManager.set_neighbor(_menu_btn, "top", actions.back() if narrow else _retry_btn)
	FocusManager.setup_dpad_neighbors(actions, narrow)
	var retry := stack.get_node_or_null("RetrySaveBtn")
	if retry and not retry.disabled:
		for action in actions:
			FocusManager.set_neighbor(action, "top", retry)
			if narrow:
				break
		FocusManager.set_neighbor(retry, "bottom", _retry_btn)
	for child in _stats_box.get_children():
		if child is HBoxContainer:
			for lbl in child.get_children():
				if lbl is Label:
					lbl.add_theme_font_size_override("font_size", 13 if compact else 15)
	_LAYOUT.apply_modal(_panel, rect)

func _add_stat(label: String, value: String, val_color: Color) -> void:
	var row := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_color_override("font_color", UI.BODY)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(lbl)
	var val := Label.new()
	val.text = value
	UI.font(val, true)
	val.add_theme_color_override("font_color", val_color)
	row.add_child(val)
	_stats_box.add_child(row)

func _add_retry_save_button() -> void:
	var retry_save := Button.new()
	retry_save.name = "RetrySaveBtn"
	retry_save.text = _BRAND.SAVE_RETRY
	retry_save.custom_minimum_size.y = _LAYOUT.MIN_TOUCH_HEIGHT
	UI.style(retry_save, "gold")
	UI.style(_retry_btn, "nav")
	retry_save.pressed.connect(_on_retry_save)
	$Panel/VBox.add_child(retry_save)
	$Panel/VBox.move_child(retry_save, _stats_box.get_index() + 1)

func _on_retry_save() -> void:
	var result: Dictionary = Progression.retry_pending_run()
	var retry_save := $Panel/VBox.get_node_or_null("RetrySaveBtn")
	if not result.get("persisted", false):
		_sub_lbl.text = "Still not saved. Your earlier profile is unchanged."
		return
	_sub_lbl.text = _BRAND.SAVE_OK
	_sub_lbl.add_theme_color_override("font_color", UI.MINT)
	Progression.pending_end_stats["save_failed"] = false
	Progression.pending_end_stats["persisted"] = true
	if _endless_btn:
		_endless_btn.disabled = false
	if _next_btn:
		_next_btn.disabled = false
	if retry_save is Button:
		retry_save.text = _BRAND.SAVE_OK
		retry_save.disabled = true
		UI.style(_retry_btn, "gold")
		_retry_btn.grab_focus()
		_apply_layout()

func _on_retry() -> void:
	var map_id: int = Progression.pending_end_stats.get("map_id", get_meta("map_id", 0))
	Progression.pending_map_id = map_id
	_fade_to("res://scenes/GameScreen.tscn")

func _on_change_map() -> void:
	_fade_to("res://scenes/MapSelectScreen.tscn")

func _on_menu() -> void:
	_fade_to("res://scenes/MenuScreen.tscn")

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_menu()
		get_viewport().set_input_as_handled()

func _fade_to(path: String) -> void:
	UI.go(self, path)
