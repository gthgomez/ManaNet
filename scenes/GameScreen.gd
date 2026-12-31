extends Node2D
class_name GameScreen

# Main game screen — port of screens/game.py.
# Owns GameState, ViewState, GameRenderer, InputController.
# Wires the simulation → render → input pipeline each frame.

const UI := preload("res://ui/theme/MenuTheme.gd")
const _DECK := preload("res://ui/ArcanaDeck.gd")
var _command_panel: PanelContainer
var _faces := {}
var _instruments: Array[MarginContainer] = []
var _hud_bounds := Rect2()
var _instrument_rims: Array[Control] = []
const _MAPS := preload("res://data/maps.gd")
const _TT   := preload("res://data/tower_types.gd")
const _LAYOUT := preload("res://ui/layout/ResponsiveLayout.gd")
const _THEME := preload("res://ui/theme/GameTheme.gd")
const _BRAND := preload("res://ui/theme/BrandCopy.gd")
const _UP   := preload("res://data/upgrade_paths.gd")
const _PLACEMENT_HINTS := preload("res://ui/controllers/PlacementHints.gd")
const _RUN_SETUP := preload("res://ui/controllers/RunSetup.gd")
const _WAVE_SHOP_CTRL := preload("res://ui/controllers/WaveShopModalController.gd")
const _DETAILS_CTRL := preload("res://ui/controllers/TowerDetailsOverlayController.gd")
const _PLAN_CTRL := preload("res://ui/controllers/PlanModeController.gd")
const _ONBOARD_CTRL := preload("res://ui/controllers/OnboardingOverlay.gd")
const _PROTO_CTRL := preload("res://ui/controllers/ProtocolModalController.gd")
const _STORY := preload("res://simulation/core/StoryCampaign.gd")
const _MANA_NET := preload("res://simulation/core/ManaNetwork.gd")
const _INTEL := preload("res://ui/controllers/BattlefieldIntel.gd")
const _SHORTCUTS := preload("res://ui/controllers/ShortcutGuide.gd")
const _INSIGHTS := preload("res://ui/controllers/RunInsights.gd")
const _TOWER_SPRITE_PATHS: Dictionary = {
	"archer": "res://assets/sprites/production/towers/plasma_repeater.svg",
	"mage": "res://assets/sprites/production/towers/flux_crucible.svg",
	"cannon": "res://assets/sprites/production/towers/nova_bombard.svg",
	"sniper": "res://assets/sprites/production/towers/rail_ballista.svg",
	"frost": "res://assets/sprites/production/towers/cryo_obelisk.svg",
	"lightning": "res://assets/sprites/production/towers/tesla_spire.svg",
}
const _MAP_BG_PATHS: Dictionary = {
	0: "res://assets/sprites/production/environment/s_curve.svg",
	1: "res://assets/sprites/production/environment/gauntlet.svg",
	2: "res://assets/sprites/production/environment/spiral.svg",
}
const _UI_ICON_PATHS: Dictionary = {
	"credits": "res://assets/sprites/production/ui/credits.svg",
	"integrity": "res://assets/sprites/production/ui/integrity.svg",
	"shards": "res://assets/sprites/production/ui/shards.svg",
	"patch": "res://assets/sprites/production/ui/patch.svg",
	"cyber_deck": "res://assets/sprites/production/ui/cyber_deck.svg",
	"boss_warning": "res://assets/sprites/production/ui/boss_warning.svg",
}

# Child node references (assigned in _ready)
@onready var renderer: Node2D           = $GameRenderer
@onready var hud_layer: CanvasLayer      = $HudLayer

# Created in code
var game_state: GameState      = null
var view_state: Object         = null
var input_ctrl: Object         = null

# HUD Control nodes (created dynamically in _build_hud)
var _wave_btn: Button   = null
var _pause_btn: Button  = null
var _speed_btns: Array  = []   # [Button x3]
var _speed_group: ButtonGroup = null
var _sell_btn: Button   = null
var _target_btn: Button = null
var _msg_label: Label   = null
var _gold_label: Label  = null
var _lives_label: Label = null
var _integrity_bar: ProgressBar = null
var _integrity_max: int = 10
var _wave_label: Label  = null
var _tower_panel: PanelContainer = null
var _tower_panel_box: VBoxContainer = null
var _tower_panel_margin: MarginContainer = null
var _tower_panel_scroll: ScrollContainer = null
## True while a short viewport docks the tower panel over the shop so upgrade,
## target, and sell stay reachable. The shop returns when the tower is cleared.
var _compact_tower_panel: bool = false
var _tower_name_label: Label = null
var _tower_portrait: TextureRect
var _portrait_key := ""
var _base_upg_btn: Button = null
var _path_upg_btns: Array = []   # [Button x3]
var _shop_btns: Dictionary = {}  # tower_type -> Button
var _shop_name_labels: Dictionary = {}  # tower_type -> Label
var _shop_cost_labels: Dictionary = {}  # tower_type -> Label
var _shop_icons: Dictionary = {}  # tower_type -> TextureRect
var _promotion_modal: PanelContainer = null
var _promotion_title: Label = null
var _promotion_confirm_btn: Button = null
var _promotion_cancel_btn: Button = null
var _pause_modal: PanelContainer = null
var _pause_title: Label = null
var _pause_sector: Label
var _pause_snapshot := []
var _auto_patch_btn: Button
var _pause_status_lbl: Label = null
var _save_btn: Button
var _resume_btn: Button = null
var _restart_btn: Button = null
var _quit_btn: Button = null
var _placement_mode_btn: Button = null
var _placement_confirm_toggle_btn: Button = null
var _placement_confirm_modal: PanelContainer = null
var _placement_confirm_title: Label = null
var _placement_confirm_btn: Button = null
var _placement_cancel_btn: Button = null
var _top_bar: HBoxContainer = null
var _top_bar_bg: ColorRect = null
var _hud_sentinel_lbl: Label = null
var _dock_panel: PanelContainer = null
var _cycle_speed: Button
var _fold: Button
var _folded := false
var _speed_strip: HBoxContainer = null
var _shop_bar: HBoxContainer = null
var _shop_scroll: ScrollContainer = null
var _shop_cat_btn: Button = null
var _shop_category: String = "core"
var _modifier_badge: Label = null
var _active_modifier_id: String = ""
const Lens := preload("res://ui/widgets/PlacementLens.gd")
var _lens := Lens.new()
var _snap_btn: Button
var _placement_confirm_bar: HBoxContainer = null
var _confirm_placement_btn: Button = null
var _cancel_placement_btn: Button = null
var _info_btn: Button = null
var _close_panel_btn: Button = null
var _modal_backdrop: ColorRect = null
var _pause_body: VBoxContainer = null
var _instruction_banner: PanelContainer = null
var _instruction_label: Label = null
var _details = null   # TowerDetailsOverlayController
var _plan_ctrl = null # PlanModeController
const PhaseShift := preload("res://ui/controllers/PhaseShiftController.gd")
var _phase: PhaseShift
var _onboarding = null # OnboardingOverlay
var _protocol_modal = null # ProtocolModalController
var _protocols_offered_waves: Dictionary = {}
var _tower_stats_label: Label = null
var _wave_progress_bar: ProgressBar = null
var _wave_fill := Color.TRANSPARENT
var _integrity_fill := Color.TRANSPARENT
var _panel_tower: Tower
var _panel_wave_visible := false
var _wave_shop_modal: PanelContainer = null
var _wave_shop = null   # WaveShopModalController
var _restart_confirm_start_ms: int = 0
var _sell_confirm_start_ms: int = 0
var _sell_confirm_tower_id: int = -1
var _quit_confirm_start_ms: int = 0
var _quit_leave_unsaved: bool = false
var _run_recorded: bool = false
var _shop_repeat_click: bool = false
var _restart_confirm_bar: ProgressBar = null
var _world_rect: Rect2 = Rect2(Vector2.ZERO, _LAYOUT.BASE_SIZE)

# HUD icon textures are loaded once on first use instead of every frame.
var _ui_icon_cache: Dictionary = {}

# Dpad: track modal visibility so we can grab focus on open and restore on close
var _dpad_pause_open: bool = false
var _dpad_promo_open: bool = false
var _dpad_shop_open: bool  = false
var _dpad_place_open: bool = false
var _last_placement_focus: Button = null
var _world_scale: float = 1.0
var _backdrop_texture: Texture2D = null
var _selection_ring: SelectionRing = null
var _virtual_cursor: VirtualCursor = null
var _cursor_accel_time: float = 0.0
const _PANEL_TEXT: Color = Color(0.92, 0.94, 0.98, 1.0)
const _PANEL_MUTED: Color = Color(0.66, 0.70, 0.78, 1.0)
const _PANEL_DISABLED: Color = Color(0.50, 0.53, 0.60, 1.0)
const _SHOP_COST_AFFORD: Color = Color(1.0, 0.82, 0.2)
const _SHOP_COST_DENY: Color = Color(1.0, 0.60, 0.55)
const _Z_TOWER_PANEL: int = 52   # above the shop strip: a residual overlap must not steal taps
const _Z_WAVE_BUTTON: int = 51
const _Z_SHOP_BAR: int = 50
const _Z_INSTRUCTION: int = 55
const _Z_PLACEMENT_BAR: int = 60
const _Z_MODAL: int = 100
const _Z_OVERLAY_BACKDROP: int = 110
const _Z_OVERLAY: int = 120

# Previous lives count to detect leaks for screen shake
var _prev_lives: int = 10
var _prev_wave: int = 0
var _was_in_wave := false
var _shield_breaks := 0
var _wave_banner := preload("res://ui/widgets/WaveBanner.gd").new()
var _prev_kills: int = 0

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

const Guide := preload("res://ui/TowerGuide.gd")
var _held_since := {}
var _swipe_y := 0.0
const Lane := preload("res://rendering/LaneGuide.gd")
const Tactical := preload("res://ui/controllers/TacticalView.gd")
var _tactical: CanvasLayer
var _scan_btn: Button
var _undo_btn: Button
var _sheet_drag := false
var _preferences: Dictionary
var _before_boss := 0.0

func _configure_view() -> void:
	_preferences = Progression.get_settings()
	view_state.configure_from_settings(_preferences)
	if _preferences.mastery_style:
		var earned: Array = Progression.get_profile().get("unlocked_variants", [])
		for item in Progression.TOWER_VARIANTS:
			if item.variant_key in earned:
				view_state.mastered[item.tower_type] = true

func _ready() -> void:
	if Progression.has_pending_run():
		process_mode = Node.PROCESS_MODE_DISABLED
		Progression.pending_resume = ""
		Progression.pending_story_mission_id = ""
		Progression.lab.pending = ""
		get_tree().change_scene_to_file.call_deferred("res://scenes/MenuScreen.tscn")
		return
	view_state = ViewState.new()
	_configure_view()
	input_ctrl = InputController.new()

	# Init game state from Progression run config
	var run_config: Dictionary = Progression.fresh_config()
	var map_id: int = Progression.pending_map_id
	var lab := Progression.lab
	if not lab.pending.is_empty():
		game_state = lab.take()
		if game_state == null:
			get_tree().change_scene_to_file.call_deferred("res://scenes/Operations.tscn")
			return
		map_id = game_state.map_id
	else:
		lab.reset()
		game_state = Progression.resume_state()
		if game_state != null:
			map_id = game_state.map_id
	var map_data: Dictionary = _MAPS.MAPS[map_id]
	if game_state == null:
		game_state = GameState.new(map_data["path"], run_config, map_id)
		_RUN_SETUP.apply_variant_stats(game_state)
		_RUN_SETUP.place_starting_tower(game_state, run_config)
	else:
		run_config = game_state._run_config
	_active_modifier_id = run_config.get("modifier_id", "")
	if renderer.arcana:
		renderer.district.install(self, renderer, game_state.path, game_state.map_id)
	else:
		_backdrop_texture = load(_MAP_BG_PATHS.get(map_id, _MAP_BG_PATHS[0]))

	# Wire renderer
	renderer.game_state = game_state
	renderer.view_state = view_state
	
	if not Progression.get_settings().get("reduce_motion", false):
		modulate.a = .35
		create_tween().tween_property(self, "modulate:a", 1., .12)
	renderer.rebuild_path_for_map(map_data["path"])

	# Wire input
	input_ctrl.game_state = game_state
	input_ctrl.view_state = view_state
	if renderer.arcana:
		input_ctrl.weapon_hit_test = renderer.units.hit

	_prev_lives = game_state.lives
	_integrity_max = game_state.starting_capacity
	_prev_wave = game_state.wave
	_was_in_wave = false
	_prev_kills = game_state.stat_enemies_killed

	# Show active modifier(s) as a persistent instruction for the first few seconds
	var mod_ids: Array = game_state._active_modifier_ids
	if not mod_ids.is_empty():
		var labels: Array = mod_ids.map(func(m): return _mod_short_name(m))
		view_state.set_instruction(" + ".join(labels))
		var clear_tween := create_tween()
		clear_tween.tween_interval(4.0)
		clear_tween.tween_callback(func(): view_state.clear_instruction())

	_selection_ring = preload("res://rendering/overlays/SelectionRing.gd").new()
	_selection_ring.visible = false
	renderer.add_child(_selection_ring)
	
	_virtual_cursor = preload("res://input/VirtualCursor.gd").new()
	_virtual_cursor.visible = false
	renderer.add_child(_virtual_cursor)

	JuiceManager.configure_from_progression()
	_build_hud()
	_apply_responsive_layout()
	# Second pass after the tree has measured its content. Without it, a
	# PanelContainer whose label was measured at ~0 width keeps an enormous
	# minimum height and overflows the screen.
	call_deferred("_apply_responsive_layout")
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	_register_hud_rects()
	FocusManager.register_initial_focus(_wave_btn if _wave_btn.visible else _shop_btns.values()[0])

func _exit_tree() -> void:
	JuiceManager.set_music_phase(JuiceManager.Music.MENU)
	if game_state:
		game_state.dispose()

func _current_game_state() -> GameState:
	return game_state

func _build_hud() -> void:
	# All HUD lives in a CanvasLayer so it renders on top of the game world
	# and is not affected by screen shake.

	# ---- Top bar ----
	_top_bar_bg = ColorRect.new()
	_top_bar_bg.color = Color("061121de")
	_top_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(_top_bar_bg)
	_top_bar = HBoxContainer.new()
	# On rotation, the new bounds may be smaller than the old labels and
	# button heights. Refit once the container has measured its new minimum.
	_top_bar.minimum_size_changed.connect(_refit_top_bar, CONNECT_DEFERRED)
	_top_bar.add_theme_constant_override("separation", 12)
	hud_layer.add_child(_top_bar)

	var brand_col := VBoxContainer.new()
	brand_col.add_theme_constant_override("separation",0)
	brand_col.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_sentinel_lbl = Label.new()
	_hud_sentinel_lbl.text = _BRAND.sentinel_hud_line()
	_hud_sentinel_lbl.add_theme_font_size_override("font_size",14)
	_hud_sentinel_lbl.clip_text = true
	_hud_sentinel_lbl.add_theme_color_override("font_color",Color("66fff1"))
	brand_col.add_child(_hud_sentinel_lbl)
	_top_bar.add_child(brand_col)

	_wave_label = Label.new()
	_wave_label.text = "Wave 1 / 15"
	_THEME.apply_label(_wave_label, "body")
	_top_bar.add_child(_wave_label)

	var integrity_col := VBoxContainer.new()
	integrity_col.add_theme_constant_override("separation", 2)
	integrity_col.alignment = BoxContainer.ALIGNMENT_CENTER
	integrity_col.custom_minimum_size.x = 88.0
	var integrity_header := HBoxContainer.new()
	integrity_header.add_theme_constant_override("separation", 4)
	var integrity_icon := _DECK.stencil(Rect2(861,18,34,38))
	integrity_icon.custom_minimum_size = Vector2(20,20)
	integrity_header.add_child(integrity_icon)
	_lives_label = Label.new()
	_lives_label.text = _BRAND.integrity_percent(game_state.lives, _integrity_max)
	_THEME.apply_label(_lives_label, "body")
	integrity_header.add_child(_lives_label)
	integrity_col.add_child(integrity_header)
	_integrity_bar = ProgressBar.new()
	_integrity_bar.show_percentage = false
	_integrity_bar.custom_minimum_size = Vector2(72.0, 6.0)
	_integrity_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_integrity_bar.max_value = 10.0
	_integrity_bar.value = 10.0
	_apply_integrity_bar_style(1.0)
	integrity_col.add_child(_integrity_bar)
	_top_bar.add_child(integrity_col)

	_gold_label = Label.new()
	_gold_label.text = _BRAND.credits_hud(game_state.gold)
	_THEME.apply_label(_gold_label, "currency")
	var credits := HBoxContainer.new()
	var coin := _DECK.stencil(Rect2(1146,20,33,34))
	coin.custom_minimum_size = Vector2(19,20)
	credits.add_child(coin)
	credits.add_child(_gold_label)
	_top_bar.add_child(credits)
	_gold_label.add_theme_color_override("font_color",Color("ffebad"))
	for metric: Control in [_wave_label,integrity_col,credits]:
		var rim := _DECK.new()
		metric.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		metric.custom_minimum_size.y = 35.
		metric.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if metric is HBoxContainer:
			metric.alignment = BoxContainer.ALIGNMENT_CENTER
		if metric is Label:
			metric.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			metric.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		# Frame the group as a unit so its icon and text share a common inset.
		var index := metric.get_index()
		_top_bar.remove_child(metric)
		var wrapper := MarginContainer.new()
		_instruments.append(wrapper)
		_instrument_rims.append(rim)
		wrapper.add_theme_constant_override("margin_left",9)
		wrapper.add_theme_constant_override("margin_right",9)
		wrapper.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wrapper.add_child(metric)
		_top_bar.add_child(wrapper)
		_top_bar.move_child(wrapper,index)
		var host := Control.new()
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.show_behind_parent = true
		wrapper.add_child(host)
		wrapper.move_child(host,0)
		rim.fit(host)
		rim.offset_left = -9.
		rim.offset_right = 9.

	_msg_label = Label.new()
	_msg_label.text = ""
	_msg_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_msg_label.clip_text = true
	_msg_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_THEME.apply_label(_msg_label, "muted")
	brand_col.add_child(_msg_label)

	_speed_strip = HBoxContainer.new()
	_speed_strip.add_theme_constant_override("separation", 4)
	var speed_group := ButtonGroup.new()
	speed_group.allow_unpress = false
	_speed_group = speed_group
	for mult in [1.0, 2.0, 3.0]:
		var btn := Button.new()
		btn.text = "x%d" % int(mult)
		btn.toggle_mode = true
		btn.button_group = speed_group
		btn.custom_minimum_size = Vector2(44.0, _LAYOUT.min_touch_height(false))
		_THEME.apply_button(btn, "tab")
		btn.pressed.connect(_on_speed_pressed.bind(mult))
		_DECK.new().frame(btn)
		_speed_strip.add_child(btn)
		_speed_btns.append(btn)
	_speed_btns[0].button_pressed = true
	_cycle_speed = UI.button("1x", _cycle_pace, "selected", 20)
	_cycle_speed.tooltip_text = "Change speed"
	_cycle_speed.custom_minimum_size.x = 90
	_speed_strip.add_child(_cycle_speed)
	_top_bar.add_child(_speed_strip)

	_pause_btn = Button.new()
	_pause_btn.text = "II"
	_pause_btn.custom_minimum_size = Vector2(48.0, _LAYOUT.min_touch_height(false))
	_THEME.apply_button(_pause_btn, "secondary")
	_pause_btn.pressed.connect(_on_pause_pressed)
	_DECK.new().frame(_pause_btn)
	_top_bar.add_child(_pause_btn)

	# ---- Wave button ----
	_wave_btn = Button.new()
	_wave_btn.text = _BRAND.START_WAVE
	_wave_btn.icon = _ui_icon("patch")
	# The 64px icon inflated the button's real minimum height to 80px while the
	# layout reserved 56px, so it overlapped the shop strip.
	_wave_btn.add_theme_constant_override("icon_max_width", 28)
	_wave_btn.custom_minimum_size = Vector2(210.0, _LAYOUT.min_touch_height(true))
	_wave_btn.z_index = _Z_WAVE_BUTTON
	_THEME.apply_button(_wave_btn, "primary")
	_wave_btn.pressed.connect(_on_wave_btn_pressed)
	_DECK.new().frame(_wave_btn,true)
	hud_layer.add_child(_wave_btn)
	_fold = UI.button("Hide tray", _toggle_tray, "nav", 16)
	_fold.z_index = _Z_SHOP_BAR + 1
	_fold.hide()
	hud_layer.add_child(_fold)

	# ---- Tower selection panel ----
	_tower_panel = PanelContainer.new()
	_tower_panel.custom_minimum_size = Vector2(286.0, 178.0)
	_tower_panel.visible = false
	_tower_panel.z_index = _Z_TOWER_PANEL
	var bezel := UI.plate(Color("0e1b2bf9"), UI.EDGE, 1, 0, 10)
	bezel.set_content_margin_all(0.)
	_tower_panel.add_theme_stylebox_override("panel",bezel)
	hud_layer.add_child(_tower_panel)

	var panel_margin := MarginContainer.new()
	_tower_panel_margin = panel_margin
	panel_margin.add_theme_constant_override("margin_left", 12)
	panel_margin.add_theme_constant_override("margin_top", 10)
	panel_margin.add_theme_constant_override("margin_right", 12)
	panel_margin.add_theme_constant_override("margin_bottom", 10)
	_tower_panel.add_child(panel_margin)

	var panel_vbox := VBoxContainer.new()
	_tower_panel_box = panel_vbox
	panel_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_vbox.add_theme_constant_override("separation", 8)
	# Scroll the panel content inside its reserved 220px slot. Growing the panel
	# to its 294px content minimum pushed the bottom off-screen and under the
	# shop strip, so upgrade/sell/target became unreachable.
	var panel_scroll := ScrollContainer.new()
	_tower_panel_scroll = panel_scroll
	panel_scroll.follow_focus = true
	panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	panel_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	UI.list(panel_scroll)
	panel_margin.add_child(panel_scroll)
	panel_scroll.add_child(panel_vbox)

	_tower_name_label = Label.new()
	_tower_name_label.text = "Tower"
	_tower_name_label.add_theme_color_override("font_color", _PANEL_TEXT)
	UI.font(_tower_name_label, true)
	_tower_name_label.add_theme_font_size_override("font_size", 14)
	_tower_name_label.clip_text = true
	_tower_name_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_tower_name_label.tooltip_text = "Drag to move the upgrade sheet"
	_tower_name_label.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_tower_name_label.gui_input.connect(_move_sheet)
	_tower_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tower_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tower_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var name_hbox := HBoxContainer.new()
	_tower_portrait = _DECK.stencil(_DECK.HEADS.archer)
	_tower_portrait.custom_minimum_size = Vector2(30.,32.)
	name_hbox.add_child(_tower_portrait)
	name_hbox.add_child(_tower_name_label)

	_info_btn = Button.new()
	_info_btn.text = "i"
	_info_btn.add_theme_constant_override("icon_max_width", 20)
	_info_btn.custom_minimum_size = Vector2(_LAYOUT.MIN_TOUCH_HEIGHT, _LAYOUT.MIN_TOUCH_HEIGHT)
	UI.style(_info_btn, "nav", 18)
	_info_btn.tooltip_text = "Show all upgrade paths"
	_info_btn.pressed.connect(_on_info_pressed)
	name_hbox.add_child(_info_btn)

	# The short-screen tower sheet covers the wave/shop strip, so it needs an
	# explicit close affordance.
	_close_panel_btn = Button.new()
	_close_panel_btn.text = "×"
	_close_panel_btn.custom_minimum_size = Vector2(_LAYOUT.MIN_TOUCH_HEIGHT, _LAYOUT.MIN_TOUCH_HEIGHT)
	UI.style(_close_panel_btn, "quiet", 20)
	_close_panel_btn.tooltip_text = "Close tower panel"
	_close_panel_btn.pressed.connect(_on_close_panel_pressed)
	name_hbox.add_child(_close_panel_btn)

	panel_vbox.add_child(name_hbox)

	_tower_stats_label = Label.new()
	_tower_stats_label.text = ""
	_tower_stats_label.add_theme_color_override("font_color", _PANEL_MUTED)
	_tower_stats_label.add_theme_font_size_override("font_size", 12)
	_tower_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tower_stats_label.add_theme_color_override("font_color", Color("c0d8ea"))
	panel_vbox.add_child(_tower_stats_label)

	_base_upg_btn = Button.new()
	_base_upg_btn.text = "Upgrade (45g)"
	_base_upg_btn.custom_minimum_size = Vector2(0.0, _LAYOUT.min_touch_height(false))
	_base_upg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_base_upg_btn.clip_text = true
	_base_upg_btn.pressed.connect(_on_base_upgrade_pressed)
	UI.style(_base_upg_btn, "gold", 14)
	panel_vbox.add_child(_base_upg_btn)

	var path_row := HBoxContainer.new()
	path_row.add_theme_constant_override("separation", 6)
	panel_vbox.add_child(path_row)
	for path_name in ["Top", "Middle", "Bottom"]:
		var pbtn := Button.new()
		pbtn.text = path_name
		pbtn.custom_minimum_size = Vector2(0.0, _LAYOUT.min_touch_height(false))
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pbtn.clip_text = true
		UI.style(pbtn, "nav", 12)
		pbtn.button_down.connect(func(): _held_since[path_name] = Time.get_ticks_msec())
		pbtn.pressed.connect(_path_card.bind(path_name))
		path_row.add_child(pbtn)
		_path_upg_btns.append(pbtn)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	panel_vbox.add_child(act_row)

	_sell_btn = Button.new()
	_sell_btn.text = "Sell"
	_sell_btn.custom_minimum_size = Vector2(0.0, _LAYOUT.min_touch_height(false))
	_sell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell_btn.clip_text = true
	UI.style(_sell_btn, "quiet", 13)
	_sell_btn.pressed.connect(_on_sell_pressed)
	act_row.add_child(_sell_btn)

	_target_btn = Button.new()
	_target_btn.text = "Target: First"
	_target_btn.custom_minimum_size = Vector2(0.0, _LAYOUT.min_touch_height(false))
	_target_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_btn.clip_text = true
	UI.style(_target_btn, "selected", 13)
	_target_btn.pressed.connect(_on_target_pressed)
	act_row.add_child(_target_btn)

	_dock_panel = PanelContainer.new()
	_dock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_panel.z_index = _Z_SHOP_BAR - 1
	var dock_bg := StyleBoxFlat.new()
	dock_bg.bg_color = Color("0b1524")
	dock_bg.border_color = Color("4e748e")
	dock_bg.set_border_width_all(1)
	dock_bg.set_corner_radius_all(16)
	dock_bg.shadow_color = Color(0, 0, 0, 0.35)
	dock_bg.shadow_size = 8
	_dock_panel.add_theme_stylebox_override("panel", dock_bg)
	hud_layer.add_child(_dock_panel)
	_command_panel = PanelContainer.new()
	_command_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_command_panel.z_index = _Z_SHOP_BAR - 1
	_command_panel.add_theme_stylebox_override("panel",dock_bg)
	hud_layer.add_child(_command_panel)


	# ---- Shop strip (ScrollContainer when cards exceed phone width) ----
	_shop_scroll = ScrollContainer.new()
	_shop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_shop_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shop_scroll.follow_focus = true
	_shop_scroll.z_index = _Z_SHOP_BAR
	hud_layer.add_child(_shop_scroll)

	_shop_bar = HBoxContainer.new()
	_shop_bar.add_theme_constant_override("separation", 6)
	_shop_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_scroll.add_child(_shop_bar)

	_shop_cat_btn = UI.button("Core 1/2", _toggle_shop_category, "selected", 15)
	_shop_cat_btn.custom_minimum_size = Vector2(72.0, 32.0)
	_shop_cat_btn.tooltip_text = "Switch between Core (6) and Tech (6) defenders"
	_shop_cat_btn.z_index = _Z_SHOP_BAR + 1
	hud_layer.add_child(_shop_cat_btn)

	for ttype in _TT.TOWER_TYPES_LIST:
		var info: Dictionary = _TT.TOWER_TYPES[ttype]
		var sbtn := Button.new()
		sbtn.text = ""
		sbtn.custom_minimum_size = Vector2(126.0, 124.0)
		_THEME.apply_button(sbtn, "shop")
		var face := _DECK.new()
		face.frame(sbtn)
		_faces[ttype] = face
		sbtn.accessibility_name = info["name"]
		var shop_vbox := Control.new()
		shop_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shop_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := _DECK.tower_icon(ttype)
		if renderer.arcana and renderer.units.textures.has(ttype):
			var art := AtlasTexture.new()
			art.atlas = renderer.units.textures[ttype]
			art.region = Rect2(768,768,256,256) if ttype in renderer.units.TURNS else Rect2(0,0,256,256)
			icon.texture = art
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sbtn.tooltip_text = str(info["name"]) + " · " + Lane.role(game_state.preview_tower(ttype))
		shop_vbox.add_child(icon)
		_shop_icons[ttype] = icon
		var name_lbl := Label.new()
		name_lbl.text = info["name"]
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.max_lines_visible = 2
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_THEME.apply_label(name_lbl, "body")
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_lbl.add_theme_constant_override("line_spacing",-2)
		shop_vbox.add_child(name_lbl)
		_shop_name_labels[ttype] = name_lbl
		var cost_lbl := Label.new()
		cost_lbl.text = _BRAND.credits_amount_suffix(int(info["cost"]))
		cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_THEME.apply_label(cost_lbl, "currency")
		cost_lbl.add_theme_font_size_override("font_size", 14)
		cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var currency := _DECK.stencil(Rect2(1146,20,33,34))
		currency.name = "Coin"
		cost_lbl.add_child(currency)
		shop_vbox.add_child(cost_lbl)
		sbtn.add_child(shop_vbox)
		sbtn.button_down.connect(_on_shop_btn_down.bind(ttype))
		sbtn.pressed.connect(_on_shop_pressed.bind(ttype))
		_shop_bar.add_child(sbtn)
		_shop_btns[ttype] = sbtn
		_shop_cost_labels[ttype] = cost_lbl

	# ---- Placement Confirmation Bar ----
	_placement_confirm_bar = HBoxContainer.new()
	_placement_confirm_bar.add_theme_constant_override("separation", 10)
	_placement_confirm_bar.visible = false
	_placement_confirm_bar.z_index = _Z_PLACEMENT_BAR
	hud_layer.add_child(_placement_confirm_bar)
	_lens.hide()
	_lens.z_index = _Z_PLACEMENT_BAR - 1
	hud_layer.add_child(_lens)

	_confirm_placement_btn = Button.new()
	_confirm_placement_btn.text = "Place"
	_confirm_placement_btn.custom_minimum_size = Vector2(108.0, _LAYOUT.min_touch_height(true))
	UI.style(_confirm_placement_btn, "gold")
	_confirm_placement_btn.pressed.connect(_on_confirm_placement)
	_confirm_placement_btn.focus_entered.connect(func(): _last_placement_focus = _confirm_placement_btn)
	_placement_confirm_bar.add_child(_confirm_placement_btn)

	_cancel_placement_btn = Button.new()
	_cancel_placement_btn.text = "Cancel"
	_cancel_placement_btn.custom_minimum_size = Vector2(108.0, _LAYOUT.min_touch_height(true))
	UI.style(_cancel_placement_btn, "quiet")
	_cancel_placement_btn.pressed.connect(_on_cancel_placement)
	_cancel_placement_btn.focus_entered.connect(func(): _last_placement_focus = _cancel_placement_btn)
	_placement_confirm_bar.add_child(_cancel_placement_btn)
	_snap_btn = UI.button("Snap",_snap_to_space,"nav",14)
	_snap_btn.custom_minimum_size.x = 82
	_placement_confirm_bar.add_child(_snap_btn)

	# ---- Active modifier badge ----
	var badge_mod_ids: Array = game_state._active_modifier_ids
	if not badge_mod_ids.is_empty():
		_modifier_badge = Label.new()
		_modifier_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_modifier_badge.add_theme_font_size_override("font_size", 11)
		_modifier_badge.add_theme_color_override("font_color", UI.SUN)
		_modifier_badge.add_theme_stylebox_override("normal",
			UI.plate(UI.INK, UI.EDGE, 1, 4, 4))
		var badge_labels: Array = badge_mod_ids.map(func(m): return _mod_short_name(m))
		_modifier_badge.text = " + ".join(badge_labels)
		hud_layer.add_child(_modifier_badge)

	# ---- Instruction Banner ----
	_instruction_banner = PanelContainer.new()
	_instruction_banner.custom_minimum_size = Vector2.ZERO
	_instruction_banner.clip_contents = true
	_instruction_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_instruction_banner.z_index = _Z_INSTRUCTION
	_instruction_banner.add_theme_stylebox_override("panel",UI.plate(Color("0c1625e0"), UI.EDGE, 1, 2, 7))
	hud_layer.add_child(_instruction_banner)
	_wave_banner.z_index = _Z_INSTRUCTION
	hud_layer.add_child(_wave_banner)
	
	_instruction_label = Label.new()
	_instruction_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_instruction_label.text = _BRAND.INSTRUCTION_PICK_TOWER
	_instruction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_instruction_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# A PanelContainer sorts children while its own width is still 0. Without a
	# width floor the autowrapped label reports a ~916px minimum height. The
	# floor (not autowrap-off/clipping) fixes the panel while preserving wrapping.
	_instruction_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_instruction_label.custom_minimum_size = Vector2(400, 0)
	_THEME.apply_label(_instruction_label, "heading")
	_instruction_label.add_theme_font_size_override("font_size", 20)
	var notice := HBoxContainer.new()
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_instruction_banner.add_child(notice)
	_preview_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_icon.custom_minimum_size.x = 28
	_preview_icon.hide()
	notice.add_child(_preview_icon)
	_instruction_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notice.add_child(_instruction_label)

	# ---- Wave progress bar ----
	_wave_progress_bar = ProgressBar.new()
	_wave_progress_bar.z_index = _Z_WAVE_BUTTON
	_wave_progress_bar.min_value = 0.0
	_wave_progress_bar.max_value = 1.0
	_wave_progress_bar.value = 0.0
	_wave_progress_bar.show_percentage = false
	_wave_progress_bar.custom_minimum_size = Vector2(0., 4.)
	_wave_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_wave_progress_style(1.0)
	hud_layer.add_child(_wave_progress_bar)

	# One dim layer behind every blocking modal so the HUD does not look live
	# (and cannot receive clicks) behind wave-shop/pause dialogs.
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.color = Color("020914a6")
	_modal_backdrop.visible = false
	_modal_backdrop.z_index = 90
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_layer.add_child(_modal_backdrop)
	_build_promotion_modal()
	_build_pause_modal()
	_build_placement_confirm_modal()
	_wave_shop = _WAVE_SHOP_CTRL.new(hud_layer)
	_wave_shop.card_picked.connect(_on_wave_shop_pick)
	_wave_shop.skipped.connect(_on_wave_shop_skip)
	_wave_shop_modal = _wave_shop.modal
	_details = _DETAILS_CTRL.new(hud_layer)
	_details.resolve_game_state = _current_game_state
	_details.buy_path = _on_path_upgrade_pressed
	_details.raise_to_top = _raise_visible_modal_controls
	_plan_ctrl = _PLAN_CTRL.new(hud_layer, _current_game_state, func(msg: String): view_state.show_toast(msg, Time.get_ticks_msec(), 1400))
	if game_state.map_id == GameState.Reality.SPIRAL:
		_phase = PhaseShift.new(hud_layer, _current_game_state, func(msg: String):
			view_state.show_toast(msg, Time.get_ticks_msec(), 2400))
		renderer.add_child(_phase)
	_plan_ctrl.deployed.connect(func(res: Dictionary):
		JuiceManager.play(JuiceManager.SFX.TOWER_PLACE)
		view_state.show_toast("Deployed %d defenders · %dc spent" % [int(res.get("placed", 0)), int(res.get("cost", 0))], Time.get_ticks_msec(), 1600)
		view_state.exit_placement()
		if _onboarding:
			_onboarding.notify("place_defender")
	)
	_plan_ctrl.cancelled.connect(func():
		view_state.exit_placement()
	)
	_onboarding = _ONBOARD_CTRL.new(hud_layer, func(bonus: int):
		var msg := "Tutorial complete!" + (" +%d Shards earned!" % bonus if bonus > 0 else "")
		view_state.show_toast(msg, Time.get_ticks_msec(), 3200)
	)
	_onboarding.maybe_start(not str(game_state._run_config.get("story_mission_id", "")).is_empty(), not game_state.exercise.is_empty())
	_protocol_modal = _PROTO_CTRL.new(hud_layer)
	_protocol_modal.protocol_chosen.connect(func(pid: String):
		if game_state.add_protocol(pid):
			var info := preload("res://simulation/core/LegendaryProtocols.gd").get_by_id(pid)
			view_state.show_toast("Protocol active: %s" % str(info.get("name", pid)), Time.get_ticks_msec(), 2400)
			if game_state.paused:
				game_state.paused = false
	)
	_protocol_modal.skipped.connect(func():
		if game_state.paused:
			game_state.paused = false
	)
	_wire_hud_dpad()

func _build_promotion_modal() -> void:
	_promotion_modal = PanelContainer.new()
	_promotion_modal.visible = false
	_promotion_modal.z_index = _Z_MODAL
	UI.modal(_promotion_modal)
	hud_layer.add_child(_promotion_modal)
	var body := VBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 12)
	_promotion_modal.add_child(body)
	body.add_child(UI.section("PATH PROMOTION", UI.SUN))
	_promotion_title = UI.label("", 15, UI.ICE, true, true)
	_promotion_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_promotion_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	_promotion_confirm_btn = UI.button("Promote", _on_promotion_confirm_pressed, "gold")
	_promotion_cancel_btn = UI.button("Cancel", _on_promotion_cancel_pressed)
	for action in [_promotion_confirm_btn, _promotion_cancel_btn]:
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(action)

func _build_pause_modal() -> void:
	_pause_modal = PanelContainer.new()
	_pause_modal.visible = false
	_pause_modal.z_index = _Z_MODAL
	UI.modal(_pause_modal, 12)
	hud_layer.add_child(_pause_modal)
	var scroll := ScrollContainer.new()
	UI.list(scroll)
	_pause_modal.add_child(scroll)
	_pause_body = VBoxContainer.new()
	_pause_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pause_body.alignment = BoxContainer.ALIGNMENT_CENTER
	_pause_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_pause_body)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	_pause_body.add_child(header)
	_pause_title = UI.label("PAUSED", 23, UI.ICE, true)
	header.add_child(_pause_title)
	_pause_sector = UI.section("")
	_pause_sector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_sector.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pause_sector.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_pause_sector)
	_pause_status_lbl = UI.label("", 15, UI.BODY, false, true)
	_pause_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_body.add_child(_pause_status_lbl)
	_resume_btn = UI.button("Resume", _on_resume_pressed, "gold", 18)
	_save_btn = UI.button("Save & exit", _save_and_exit, "nav", 14)
	_pause_pair(_resume_btn, _save_btn)
	_scan_btn = UI.button("Tactical View", _open_tactical, "on", 14)
	_undo_btn = UI.button("Undo placement", _undo_last, "nav", 14)
	_pause_pair(_scan_btn, _undo_btn)
	_placement_mode_btn = UI.button("", _on_placement_mode_toggle, "nav", 15)
	_placement_confirm_toggle_btn = UI.button("", _on_placement_confirm_toggle, "nav", 15)
	_pause_pair(_placement_mode_btn, _placement_confirm_toggle_btn)
	_restart_btn = UI.button("Restart Run", _on_restart_pressed, "quiet", 15)
	_quit_btn = UI.button("Quit to Menu", _on_quit_pressed, "quiet", 15)
	_pause_pair(_restart_btn, _quit_btn)

	# Reserve the same space while armed so the second press stays on target.
	_restart_confirm_bar = ProgressBar.new()
	_restart_confirm_bar.max_value = 1.0
	_restart_confirm_bar.show_percentage = false
	_restart_confirm_bar.custom_minimum_size.y = 4
	_restart_confirm_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_restart_confirm_bar.add_theme_stylebox_override("background", UI.plate(UI.INK, UI.INK, 0))
	_restart_confirm_bar.add_theme_stylebox_override("fill", UI.plate(UI.ROSE, UI.ROSE, 0))
	_pause_body.add_child(_restart_confirm_bar)
	_auto_patch_btn = UI.button("", _toggle_auto_patch, "nav", 14)
	_auto_patch_btn.tooltip_text = "Choose a suggested Patch automatically every five clears."
	_pause_body.add_child(_auto_patch_btn)
	var keys_lbl := UI.label("Keys: " + "  ·  ".join(PackedStringArray(_SHORTCUTS.format_lines().slice(0, 4))) + "\n" + "  ·  ".join(PackedStringArray(_SHORTCUTS.format_lines().slice(4))), 10, UI.DIM, false, true)
	keys_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_body.add_child(keys_lbl)

func _undo_last() -> void:
	_dispatch({"type":"undo_placement"}, Time.get_ticks_msec())
	_undo_btn.disabled = not game_state.can_undo_placement()
	_pause_snapshot.clear()

func _open_tactical() -> void:
	if not game_state.paused or _tactical != null:
		return
	_tactical = CanvasLayer.new()
	_tactical.layer = hud_layer.layer+1
	add_child(_tactical)
	hud_layer.hide()
	var diagram := Tactical.new()
	_tactical.add_child(diagram)
	diagram.open(game_state,_close_tactical)

func _close_tactical() -> void:
	if _tactical == null:
		return
	_tactical.queue_free()
	_tactical = null
	hud_layer.show()
	_scan_btn.grab_focus()

func _path_card(path: String) -> void:
	var held := Time.get_ticks_msec() - int(_held_since.get(path, Time.get_ticks_msec()))
	_held_since.erase(path)
	if held >= 450 and not view_state.promotion_pending:
		_on_info_pressed()
		if _details.is_open():
			_details._expand(game_state.get_tower_by_id(view_state.selected_tower_id), path)
		return
	_on_path_upgrade_pressed(path)

func _move_sheet(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		_sheet_drag = event.pressed
		if event.pressed:
			_swipe_y = 0.0
		elif _compact_tower_panel and _swipe_y < -36.0 and not view_state.promotion_pending:
			_on_info_pressed()
	elif _sheet_drag and (event is InputEventScreenDrag or event is InputEventMouseMotion):
		var vp := _LAYOUT.viewport_size(self)
		_swipe_y += event.relative.y
		var target: Vector2 = _tower_panel.position + event.relative
		var safe := _LAYOUT.compute_safe_insets(self,vp)
		var low := Vector2(safe.x, _hud_bounds.end.y)
		_tower_panel.position = target.clamp(low, (vp-_tower_panel.size-Vector2(safe.z,safe.w)).max(low))
		_hud_rects_ready = false
		_tower_name_label.accept_event()

func _pause_pair(a: Button, b: Button) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_pause_body.add_child(row)
	for action in [a, b]:
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(action)

func _toggle_auto_patch() -> void:
	var enabled := bool(Progression.get_settings().get("smart_auto_patch", false))
	if not Progression.set_setting("smart_auto_patch", not enabled):
		view_state.show_toast("Could not save Auto Patch", Time.get_ticks_msec(), 3000)
	_pause_snapshot.clear()

func _refresh_pause(now_ms: int) -> void:
	_undo_btn.disabled = not game_state.can_undo_placement()
	var small := _pause_modal.size.x < 400
	var armed: bool = view_state.confirm_restart or view_state.confirm_quit
	var start := _restart_confirm_start_ms if view_state.confirm_restart else _quit_confirm_start_ms
	var left := clampi(4000 - (now_ms - start), 0, 4000)
	_restart_confirm_bar.value = left / 4000.0 if armed else 0.0
	var seconds := ceili(left / 1000.0) if armed else 0
	# The timer fill moves smoothly. Text only changes on a new second,
	# placement preference or confirmation, and never needs a frame-rate refresh.
	var snapshot := [small, seconds, view_state.confirm_restart, view_state.confirm_quit,
		_quit_leave_unsaved, view_state.placement_mode, view_state.confirm_placement_enabled,
		game_state.map_id, game_state.wave, game_state.lives, _integrity_max, game_state.gold]
	if snapshot == _pause_snapshot:
		return
	_pause_snapshot = snapshot
	var auto_patch := bool(Progression.get_settings().get("smart_auto_patch", false))
	_auto_patch_btn.visible = game_state.exercise.is_empty()
	_auto_patch_btn.text = "Smart Auto Patch  /  " + ("On" if auto_patch else "Off")
	_pause_finish(_auto_patch_btn, "on" if auto_patch else "nav", small)
	var sector: String = _MAPS.MAPS[game_state.map_id]["name"]
	if game_state.endless:
		sector += "  ·  +6 Shards / 5 waves"
	_pause_sector.text = "%s  ·  %s  ·  #%d" % [sector.to_upper(), game_state.mode.capitalize(), game_state.run_seed]
	if not game_state.exercise.is_empty():
		_pause_sector.text = "%s  /  No rewards  ·  #%d" % [game_state.exercise,game_state.run_seed]
	_pause_sector.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_status_lbl.text = "Wave %d/%s   ·   %s   ·   %s" % [
		game_state.wave, "Endless" if game_state.endless else str(game_state.goal), _BRAND.integrity_percent(game_state.lives, _integrity_max),
		_BRAND.credits_hud(game_state.gold)]
	_restart_btn.text = ("Restart?  %ds" % seconds) if view_state.confirm_restart else "Restart Run"
	_quit_btn.text = ("Quit?  %ds" % seconds) if view_state.confirm_quit else ("Retire" if game_state.endless else "Quit to Menu")
	if _quit_leave_unsaved:
		_quit_btn.text = "Quit unsaved?" if small else "Leave unsaved?  %ds" % seconds
	_placement_mode_btn.text = "Mode  ·  " + view_state.placement_mode.capitalize()
	_placement_confirm_toggle_btn.text = "Confirm  ·  " + ("On" if view_state.confirm_placement_enabled else "Off")
	_pause_finish(_placement_confirm_toggle_btn, "on" if view_state.confirm_placement_enabled else "nav", small)
	_pause_finish(_placement_mode_btn, "nav", small)
	_pause_finish(_restart_btn, "warn" if view_state.confirm_restart else "quiet", small)
	_pause_finish(_quit_btn, "warn" if view_state.confirm_quit else "quiet", small)

func _pause_finish(btn: Button, kind: String, small: bool) -> void:
	var px := 13 if small else 15
	if btn.get_meta("finish") != kind or btn.get_theme_font_size("font_size") != px:
		UI.style(btn, kind, px)

func _clear_pause_confirmations() -> void:
	view_state.confirm_restart = false
	view_state.confirm_quit = false
	_quit_leave_unsaved = false

func _build_placement_confirm_modal() -> void:
	# Built for potential future / accessibility, but P0 uses only the floating bar
	# so confirm UI never double-stacks over the map on short phone viewports.
	_placement_confirm_modal = PanelContainer.new()
	_placement_confirm_modal.visible = false
	_placement_confirm_modal.custom_minimum_size = Vector2.ZERO
	_placement_confirm_modal.clip_contents = true
	_placement_confirm_modal.z_index = _Z_MODAL
	_placement_confirm_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_THEME.apply_panel(_placement_confirm_modal, "modal")
	hud_layer.add_child(_placement_confirm_modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_placement_confirm_modal.add_child(vbox)

	_placement_confirm_title = Label.new()
	_placement_confirm_title.text = "Place tower here?"
	_placement_confirm_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placement_confirm_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_placement_confirm_title.add_theme_color_override("font_color", _PANEL_TEXT)
	vbox.add_child(_placement_confirm_title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)

	_placement_confirm_btn = Button.new()
	_placement_confirm_btn.text = "Confirm"
	_placement_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_placement_confirm_btn.custom_minimum_size = Vector2(0.0, _LAYOUT.min_touch_height(false))
	_apply_button_readability(_placement_confirm_btn)
	_placement_confirm_btn.pressed.connect(_on_confirm_placement_pressed)
	row.add_child(_placement_confirm_btn)

	_placement_cancel_btn = Button.new()
	_placement_cancel_btn.text = "Cancel"
	_placement_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_placement_cancel_btn.custom_minimum_size = Vector2(0.0, _LAYOUT.min_touch_height(false))
	_apply_button_readability(_placement_cancel_btn)
	_placement_cancel_btn.pressed.connect(_on_cancel_placement_pressed)
	row.add_child(_placement_cancel_btn)

func _wire_hud_dpad() -> void:
	# Ordered shop button list (matches _shop_bar child order)
	var shop_list: Array = []
	for child in _shop_bar.get_children():
		if child is Button:
			shop_list.append(child)

	# Speed buttons: horizontal strip
	FocusManager.setup_dpad_neighbors(_speed_btns, false)

	# Shop strip: horizontal
	FocusManager.setup_dpad_neighbors(shop_list, false)

	# Speed strip → wave button (down); wave button → speed strip (up)
	for btn in _speed_btns:
		FocusManager.set_neighbor(btn, "bottom", _wave_btn)
	if _speed_btns.size() > 0:
		FocusManager.set_neighbor(_wave_btn, "top", _speed_btns[0])

	# Wave button ↔ shop strip
	if not shop_list.is_empty():
		FocusManager.set_neighbor(_wave_btn, "bottom", shop_list[0])
		for sbtn in shop_list:
			FocusManager.set_neighbor(sbtn, "top", _wave_btn)

	# Pause button: reachable from rightmost speed button, goes down to wave button
	if _speed_btns.size() > 0:
		FocusManager.set_neighbor(_speed_btns.back(), "right", _pause_btn)
		FocusManager.set_neighbor(_pause_btn, "left", _speed_btns.back())
	FocusManager.set_neighbor(_pause_btn, "bottom", _wave_btn)

	# Tower panel: vertical chain base → paths → actions
	# Path buttons also wired horizontally among themselves
	FocusManager.setup_dpad_neighbors([_base_upg_btn] + _path_upg_btns + [_sell_btn, _target_btn], true)
	FocusManager.setup_dpad_neighbors(_path_upg_btns, false)
	# sell / target → down → first shop button
	if not shop_list.is_empty():
		FocusManager.set_neighbor(_sell_btn,   "bottom", shop_list[0])
		FocusManager.set_neighbor(_target_btn, "bottom", shop_list[0])

	FocusManager.setup_dpad_neighbors([_placement_mode_btn, _placement_confirm_toggle_btn], false)
	FocusManager.setup_dpad_neighbors([_restart_btn, _quit_btn], false)
	FocusManager.setup_dpad_neighbors([_resume_btn, _scan_btn, _placement_mode_btn, _restart_btn, _auto_patch_btn], true)
	FocusManager.setup_dpad_neighbors([_placement_confirm_toggle_btn, _quit_btn], true)
	FocusManager.set_neighbor(_placement_confirm_toggle_btn, "top", _scan_btn)
	FocusManager.setup_dpad_neighbors([_scan_btn,_undo_btn],false)
	FocusManager.set_neighbor(_undo_btn,"bottom",_placement_confirm_toggle_btn)

	# Promotion modal: horizontal pair
	FocusManager.setup_dpad_neighbors([_promotion_confirm_btn, _promotion_cancel_btn], false)

	# Placement confirm modal: horizontal pair
	FocusManager.setup_dpad_neighbors([_placement_confirm_btn, _placement_cancel_btn], false)

	# Placement confirm bar (floating): horizontal pair
	FocusManager.setup_dpad_neighbors([_confirm_placement_btn, _cancel_placement_btn, _snap_btn], false)

	# Tower panel header: info + close, then down into the upgrade controls.
	if _close_panel_btn != null:
		FocusManager.setup_dpad_neighbors([_info_btn, _close_panel_btn], false)
		FocusManager.set_neighbor(_close_panel_btn, "bottom", _base_upg_btn)

func _dpad_return_focus() -> void:
	# Called after a modal closes — return focus to the most logical HUD button.
	if _wave_btn.is_visible_in_tree():
		_wave_btn.grab_focus()
	elif not _shop_btns.is_empty():
		_shop_btns.values()[0].grab_focus()

func _try_auto_patch(now_ms: int) -> void:
	if not game_state.exercise.is_empty() or game_state.paused:
		return
	if not Progression.get_settings().get("smart_auto_patch", false):
		return
	var choice := game_state.recommended_patch()
	if choice.is_empty():
		return
	var result := game_state.apply_action({"type": "wave_shop_pick", "card_id": choice.id}, now_ms)
	if result.get("success", false):
		view_state.show_toast("Auto: %s · %s" % [choice.label, choice.reason], now_ms, 4000)
		_save_patch_boundary()

func _show_wave_shop(now_ms: int) -> void:
	if _wave_shop == null or _wave_shop.modal == null:
		return
	_wave_shop.show_shop(game_state.wave, game_state.get_wave_shop_offers(), now_ms, self, game_state.boss_name(), game_state)
	_layout_modal(_wave_shop.modal, _wave_shop.desired_size)
	_wave_shop.modal.visible = true
	_raise_visible_modal_controls()
	# WAVE_CLEAR fires on the same rising edge; playing WAVE_SHOP_OPEN too made
	# both 60ms cues overlap into one muddy click.
	_wave_shop.finish_open()

func _save_patch_boundary() -> void:
	if game_state.wave_ready and game_state.stat_waves_survived % GameState.PATCH_INTERVAL == 0:
		if not Progression.store_checkpoint(game_state):
			view_state.show_toast("Checkpoint failed · Retry from pause", Time.get_ticks_msec(), 5000)

func _on_wave_shop_pick(card_id: String, now_ms: int) -> void:
	_wave_shop_modal.visible = false
	_dispatch({"type": "wave_shop_pick", "card_id": card_id}, now_ms)
	_save_patch_boundary()
	_dpad_return_focus()

func _on_wave_shop_skip(now_ms: int) -> void:
	_wave_shop_modal.visible = false
	_dispatch({"type": "wave_shop_skip"}, now_ms)
	_save_patch_boundary()
	_dpad_return_focus()

func _apply_button_readability(btn: Button) -> void:
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not btn.has_theme_stylebox_override("normal"):
		_THEME.apply_button(btn, "secondary")
	btn.add_theme_color_override("font_color", _PANEL_TEXT)
	btn.add_theme_color_override("font_disabled_color", _PANEL_DISABLED)
	btn.add_theme_font_size_override("font_size", 12)

func _refit_top_bar() -> void:
	if _hud_bounds.has_area() and _top_bar.get_rect() != _hud_bounds:
		_LAYOUT.apply_rect(_top_bar, _hud_bounds)
		_hud_rects_ready = false

func _on_viewport_size_changed() -> void:
	_apply_responsive_layout()
	_hud_rects_ready = false
	queue_redraw()

func _draw() -> void:
	var viewport: Vector2 = _LAYOUT.viewport_size(self)
	# Letterbox only — map environment is drawn once inside GameRenderer (900×600).
	draw_rect(Rect2(Vector2.ZERO, viewport), _LAYOUT.BG_COLOR)
	if _world_rect.size.x > 1.0:
		# Subtle panels beside the playfield echo reference C framing without
		# stretching the map SVG across the HUD.
		if _world_rect.position.x > 0.5:
			draw_rect(Rect2(Vector2.ZERO, Vector2(_world_rect.position.x, viewport.y)), Color(0.02, 0.04, 0.08, 1.0))
		var right_x: float = _world_rect.end.x
		if right_x < viewport.x - 0.5:
			draw_rect(Rect2(Vector2(right_x, 0.0), Vector2(viewport.x - right_x, viewport.y)), Color(0.02, 0.04, 0.08, 1.0))

func _apply_responsive_layout() -> void:
	var viewport: Vector2 = _LAYOUT.viewport_size(self)
	_world_rect = _LAYOUT.game_world_rect(viewport)
	_world_scale = _world_rect.size.x / _LAYOUT.BASE_SIZE.x
	renderer.position = _world_rect.position
	renderer.scale = Vector2(_world_scale, _world_scale)
	if _world_frozen:
		renderer.freeze_world(Vector2i(viewport.ceil()))

	var margins: Dictionary = _LAYOUT.content_margins(viewport, self)
	var margin_l: float = float(margins["left"])
	var margin_r: float = float(margins["right"])
	var top: float = float(margins["top"])
	var bottom: float = float(margins["bottom"])
	var top_bar_h: float = maxf(_LAYOUT.min_touch_height(false), viewport.y * 0.074)
	if _LAYOUT.is_short_height(viewport):
		top_bar_h = maxf(_LAYOUT.min_touch_height(false), minf(top_bar_h, 44.0))
	var safe := _LAYOUT.compute_safe_insets(self,viewport)
	var edge := maxf(12.,viewport.x*.015)
	margin_l = maxf(edge,safe.x)
	margin_r = maxf(edge,safe.z)
	top = maxf(2.,safe.y)
	bottom = maxf(9.,safe.w)
	_top_bar.add_theme_constant_override("separation", 9 if viewport.x >= 900 else 5)
	var top_bar_rect := Rect2(Vector2(margin_l,top),Vector2(maxf(0.,viewport.x-margin_l-margin_r),top_bar_h))
	if _top_bar_bg != null:
		_LAYOUT.apply_rect(_top_bar_bg,Rect2(0,0,viewport.x,top_bar_rect.end.y+3.))
	_hud_bounds = top_bar_rect

	var compact_touch := DisplayServer.window_get_size().x <= 850 and DisplayServer.is_touchscreen_available()
	_cycle_speed.visible = compact_touch
	for pace: Button in _speed_btns:
		pace.visible = not compact_touch
	if compact_touch:
		_pause_btn.custom_minimum_size.x = 80
	else:
		_pause_btn.custom_minimum_size.x = 48
	for i in _instruments.size():
		var inset := 3 if viewport.x < 640 else 9
		_instruments[i].add_theme_constant_override("margin_left",inset)
		_instruments[i].add_theme_constant_override("margin_right",inset)
		_instrument_rims[i].offset_left = -inset
		_instrument_rims[i].offset_right = inset
	(_hud_sentinel_lbl.get_parent() as Control).visible = viewport.x >= 780.
	var scale_hud := float(_preferences.hud_scale)
	var top_font := clampi(roundi(clampf(viewport.x*.017,12.,20.)*scale_hud),11,13 if viewport.x<650 else 21)
	for lbl in [_wave_label, _lives_label, _gold_label]:
		lbl.add_theme_font_size_override("font_size",top_font)
	_msg_label.add_theme_font_size_override("font_size",15)
	_msg_label.visible = true
	for button: Button in _speed_btns + [_pause_btn]:
		button.custom_minimum_size.y = top_bar_h
	_refit_top_bar()
	if renderer.arcana:
		renderer.district.walls.size = viewport

	# Shop strip: fit 6 visible category cards cleanly even at 568x320.
	var active_types: Array = _TT.CORE_TYPES_LIST if _shop_category == "core" else _TT.TECH_TYPES_LIST
	for ttype in _shop_btns.keys():
		(_shop_btns[ttype] as Button).visible = ttype in active_types
	var tower_count: int = max(1, active_types.size())
	var gap_count: int = max(0, tower_count - 1)
	var shop_sep := 8. if viewport.x>=960. else 4.
	var short_dock := viewport.x >= 560. and viewport.y < 460.
	var docked := (viewport.x>=790. and viewport.y>=460.) or short_dock
	var dock_w := 102. if short_dock else (clampf(viewport.x*.179,145.,275.) if docked else 0.)
	var left := bool(_preferences.left_handed)
	_shop_bar.layout_direction = Control.LAYOUT_DIRECTION_RTL if left else Control.LAYOUT_DIRECTION_LTR
	var shop_x := margin_l+dock_w
	var shop_w := viewport.x-shop_x-margin_r
	var min_width := 69. if short_dock else 83.
	var needs_scroll := shop_w < tower_count*min_width+gap_count*shop_sep
	var card_w := maxf(min_width,floorf((shop_w-gap_count*shop_sep)/tower_count))
	var shop_h := clampf(viewport.y*.125,70.,115.) if card_w>=112. else 85.
	shop_h = clampf(shop_h*scale_hud,70.,maxf(85.,viewport.y*.2))
	if short_dock:
		shop_h = 74.
	var shop_y := viewport.y-bottom-shop_h-5.
	var card_h := shop_h
	var dock_left := shop_x-6. if docked else 2.
	_LAYOUT.apply_rect(_dock_panel,Rect2(dock_left,shop_y-8.,viewport.x-dock_left-2.,viewport.y-shop_y+6.))
	_LAYOUT.apply_rect(_command_panel,Rect2(2.,shop_y-8.,dock_left-2.,viewport.y-shop_y+6.))
	_command_panel.visible = docked
	_shop_bar.add_theme_constant_override("separation", int(shop_sep))
	for ttype in _shop_btns.keys():
		var shop_btn: Button = _shop_btns[ttype]
		shop_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if needs_scroll else Control.SIZE_FILL
		shop_btn.custom_minimum_size = Vector2(card_w, card_h)
		_DECK.card_layout(_shop_icons[ttype],_shop_name_labels[ttype],_shop_cost_labels[ttype],card_w,card_h)
	var content_w: float = float(tower_count) * card_w + float(gap_count) * shop_sep
	_shop_bar.custom_minimum_size = Vector2(content_w if needs_scroll else shop_w, shop_h)
	if _shop_scroll != null:
		_shop_scroll.horizontal_scroll_mode = (
			ScrollContainer.SCROLL_MODE_SHOW_ALWAYS if needs_scroll else ScrollContainer.SCROLL_MODE_DISABLED
		)
		_LAYOUT.apply_rect(_shop_scroll, Rect2(Vector2(shop_x, shop_y), Vector2(shop_w, shop_h)))
	else:
		_LAYOUT.apply_rect(_shop_bar, Rect2(Vector2(shop_x, shop_y), Vector2(shop_w, shop_h)))

	# Wave button: docked flush to top of shop strip, visually grouped
	var wave_h := _LAYOUT.min_touch_height(true)
	var wave_size := Vector2(dock_w-12. if docked else 210.,wave_h)
	_wave_btn.custom_minimum_size = wave_size
	_wave_btn.add_theme_font_size_override("font_size",11 if short_dock else (13 if wave_size.x<170. else 16))
	_wave_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var wave_y := shop_y+(shop_h-wave_h)*.5 if docked else shop_y-wave_h-12.
	var wave_x := margin_l if docked else (viewport.x-wave_size.x)*.5
	if left and not docked:
		wave_x = margin_l
	_LAYOUT.apply_rect(_wave_btn,Rect2(Vector2(wave_x,wave_y),wave_size))
	if _shop_cat_btn != null:
		var cat_w := 104.0
		var cat_h := 46.0
		var cat_x := viewport.x - margin_r - cat_w
		var cat_y := shop_y - cat_h - 6.0
		_LAYOUT.apply_rect(_shop_cat_btn, Rect2(Vector2(cat_x, cat_y), Vector2(cat_w, cat_h)))
	if _wave_progress_bar != null:
		_LAYOUT.apply_rect(_wave_progress_bar,Rect2(wave_x,shop_y+shop_h-6. if docked else shop_y-11.,wave_size.x,4.))

	if _modifier_badge != null:
		# Keep the modifier off the speed and pause hit targets.
		_modifier_badge.position = Vector2(margin_l, top_bar_rect.end.y + 6.)

	# Instruction banner below top bar; speed controls live in the bar on wide layouts.
	if _instruction_banner != null:
		var banner_w: float = minf(556.0, maxf(280.0, viewport.x - margin_l - margin_r))
		var short_ui: bool = _LAYOUT.is_small(viewport) or _LAYOUT.is_short_height(viewport)
		var banner_h: float = 35.0 if short_ui else 37.0
		var banner_font: int = 12 if short_ui else int(clampf(viewport.y * 0.028, 14.0, 18.0))
		if not short_ui:
			if banner_w < 340.0:
				banner_font = 12
			elif banner_w < 420.0:
				banner_font = 13
		var speed_bottom: float = top + top_bar_h + 1.
		var banner_y: float = minf(speed_bottom + 8.0, wave_y - banner_h - 4.0)
		banner_y = maxf(banner_y, speed_bottom + 2.0)
		_instruction_label.add_theme_font_size_override("font_size", banner_font)
		_instruction_label.custom_minimum_size = Vector2(maxf(80.0, banner_w - 56.0), 0)
		_instruction_banner.custom_minimum_size = Vector2.ZERO
		_LAYOUT.apply_modal(_instruction_banner, Rect2(
			Vector2(margin_l + (viewport.x - margin_l - margin_r - banner_w) * 0.5, banner_y),
			Vector2(banner_w, banner_h)))

	_panel_tower = null
	_layout_tower_panel(null)

	if _details != null:
		_details.reflow()
	_layout_modal(_promotion_modal, Vector2(500, 222))
	_layout_modal(_pause_modal, Vector2(470, 396 if viewport.x < 440 else 362))
	# Placement confirm modal is intentionally not shown (floating bar only).
	if _placement_confirm_modal != null:
		_placement_confirm_modal.visible = false
	if _wave_shop != null and _wave_shop.is_open():
		_wave_shop.reflow(self)
		_layout_modal(_wave_shop.modal, _wave_shop.desired_size)
	if _plan_ctrl != null:
		_plan_ctrl.layout(viewport, _wave_btn, top + top_bar_h, shop_y, _shop_cat_btn.position.x)
		if _phase:
			_phase.layout(viewport, _plan_ctrl.toggle_btn, _wave_btn, _shop_cat_btn)
	if _onboarding != null:
		_onboarding.layout(viewport, top + top_bar_h)
	_raise_core_hud_controls()
	_raise_visible_modal_controls()

func _raise_core_hud_controls() -> void:
	for node in [_wave_btn, _shop_scroll if _shop_scroll != null else _shop_bar, _instruction_banner, _placement_confirm_bar]:
		if node != null and node.get_parent() == hud_layer:
			hud_layer.move_child(node, hud_layer.get_child_count() - 1)

func _raise_visible_modal_controls() -> void:
	for node in [_promotion_modal, _pause_modal, _placement_confirm_modal, _wave_shop_modal]:
		if node != null and node.get_parent() == hud_layer and node.is_visible_in_tree():
			if node.get_index() != hud_layer.get_child_count() - 1:
				hud_layer.move_child(node, hud_layer.get_child_count() - 1)
	if _details != null and _details.overlay != null and _details.overlay.get_parent() == hud_layer:
		if _details.overlay.has_meta("backdrop"):
			var backdrop: Node = _details.overlay.get_meta("backdrop")
			if is_instance_valid(backdrop) and backdrop.get_parent() == hud_layer:
				hud_layer.move_child(backdrop, hud_layer.get_child_count() - 1)
		hud_layer.move_child(_details.overlay, hud_layer.get_child_count() - 1)

static func _mod_short_name(mod_id: String) -> String:
	match mod_id:
		"mod_iron_economy":  return "[ Iron Eco ]"
		"mod_glass_cannon":  return "[ Glass ]"
		"mod_blitz":         return "[ Blitz ]"
		"mod_hardened":      return "[ Hardened ]"
		"mod_sudden_death":  return "[ SUDDEN DEATH ]"
	return "[ %s ]" % mod_id

func _layout_modal(panel: PanelContainer, desired_size: Vector2) -> void:
	if panel == null:
		return
	var viewport: Vector2 = _LAYOUT.viewport_size(self)
	# Honor the content's real minimum size; a deferred second pass is also run
	# after the tree measures itself, so panels cannot render larger than their
	# laid-out rect (the pause modal previously overflowed the bottom edge).
	var min_size: Vector2 = panel.get_combined_minimum_size()
	var want: Vector2 = Vector2(maxf(desired_size.x, min_size.x), maxf(desired_size.y, min_size.y))
	# Center over the playfield when present so letterbox gutters don't pull modals off-map.
	var center_on: Rect2 = _world_rect if _world_rect.size.x > 1.0 and _world_rect.size.y > 1.0 else Rect2()
	var rect: Rect2 = _LAYOUT.modal_rect(viewport, want, self, center_on)
	_LAYOUT.apply_modal(panel, rect)

func _screen_to_world(pos: Vector2) -> Vector2:
	if _world_scale <= 0.0:
		return pos
	return (pos - _world_rect.position) / _world_scale

func _world_to_screen(pos: Vector2) -> Vector2:
	return _world_rect.position + pos * _world_scale

func _configure_tower_panel_density(compact: bool) -> void:
	if _tower_panel == null or _tower_panel.get_child_count() == 0:
		return
	var margin := _tower_panel.get_child(0) as MarginContainer
	if margin == null:
		return
	var pad := 4 if compact else 12
	margin.add_theme_constant_override("margin_left", pad)
	margin.add_theme_constant_override("margin_right", pad)
	margin.add_theme_constant_override("margin_top", pad)
	margin.add_theme_constant_override("margin_bottom", pad)
	if margin.get_child_count() == 0:
		return
	var scroll := margin.get_child(0)
	if scroll.get_child_count() == 0:
		return
	var vbox := scroll.get_child(0) as VBoxContainer
	if vbox == null:
		return
	vbox.add_theme_constant_override("separation", 2 if compact else 8)
	if _tower_stats_label != null:
		_tower_stats_label.visible = not compact
	var large := not compact and _LAYOUT.viewport_size(self).x >= 960.
	var button_h: float = 66. if large else _LAYOUT.min_touch_height(false)
	_info_btn.text = "Paths" if large else "i"
	_info_btn.custom_minimum_size = Vector2(98., 60.) if large else Vector2.ONE * _LAYOUT.MIN_TOUCH_HEIGHT
	_close_panel_btn.custom_minimum_size = Vector2.ONE * (60. if large else _LAYOUT.MIN_TOUCH_HEIGHT)
	_tower_stats_label.add_theme_font_size_override("font_size", 16 if large else 12)
	for btn in [_base_upg_btn, _sell_btn, _target_btn]:
		if btn is Button:
			btn.custom_minimum_size.y = button_h
	for btn in _path_upg_btns:
		if btn is Button:
			btn.custom_minimum_size.y = button_h

func _layout_tower_panel(selected: Tower) -> void:
	if _tower_panel == null:
		return
	var viewport: Vector2 = _LAYOUT.viewport_size(self)
	var margins: Dictionary = _LAYOUT.content_margins(viewport, self)
	var margin_l: float = float(margins["left"])
	var margin_r: float = float(margins["right"])
	var top: float = float(margins["top"])
	var bottom: float = float(margins["bottom"])
	var shop_y: float = viewport.y - bottom - 88.0
	if _shop_scroll != null and _shop_scroll.size.y > 0.0:
		shop_y = _shop_scroll.position.y
	var top_bar_h: float = maxf(_LAYOUT.min_touch_height(false), viewport.y * 0.074)
	if _LAYOUT.is_short_height(viewport):
		top_bar_h = maxf(_LAYOUT.min_touch_height(false), minf(top_bar_h, 44.0))
	var panel_top: float = top + top_bar_h + 6.0 + _LAYOUT.min_touch_height(false) + 8.0

	if viewport.y < 430.0:
		# Short landscape: a movable bottom sheet leaves vertical room for
		# name, upgrade, three paths, sell and target. It covers
		# the wave/shop strip while open (a close button dismisses it) instead of
		# hiding the panel and leaving upgrades unreachable.
		var sheet_top: float = top + top_bar_h + 2.0
		var sheet_h: float = maxf(140.0, viewport.y - bottom - sheet_top)
		_compact_tower_panel = true
		_configure_tower_panel_density(true)
		var sheet_w: float = minf(484.,maxf(240.0, viewport.x - margin_l - margin_r))
		var sheet_x := margin_l if _preferences.left_handed else viewport.x - margin_r - sheet_w
		_LAYOUT.apply_modal(_tower_panel, Rect2(
			Vector2(sheet_x, sheet_top), Vector2(sheet_w, sheet_h)))
		if _tower_panel_margin:
			_tower_panel_margin.add_theme_constant_override("margin_left", 6)
			_tower_panel_margin.add_theme_constant_override("margin_top", 6)
			_tower_panel_margin.add_theme_constant_override("margin_right", 6)
			_tower_panel_margin.add_theme_constant_override("margin_bottom", 6)
		if _tower_panel_box:
			# Leave room for the inner vertical scrollbar (8px) so the panel's
			# combined minimum cannot widen it past the computed rect.
			_tower_panel_box.custom_minimum_size.x = maxf(208.0, sheet_w - 28.0)
			_tower_panel_box.add_theme_constant_override("separation", 4)
		return

	_configure_tower_panel_density(false)
	var panel_h: float = 338.0 if viewport.x >= 960. else 266.0
	var hard_room: float = shop_y - panel_top - 8.0
	panel_h = minf(panel_h, maxf(120.0, hard_room))
	var panel_w := minf((556. if viewport.x >= 960. else 484.)*maxf(1.,float(_preferences.hud_scale)), viewport.x - margin_l - margin_r)
	var size: Vector2 = Vector2(panel_w, panel_h)
	var low_y: float = maxf(panel_top, shop_y - size.y - 10.0)
	var x: float = margin_l
	var y: float = low_y

	if selected != null:
		var selected_screen: Vector2 = _world_to_screen(selected.pos)
		var gap := 66.*_world_scale
		x = selected_screen.x-gap-size.x if selected_screen.x>viewport.x*.5 else selected_screen.x+gap
		if _preferences.left_handed:
			x = margin_l
		x = clampf(x,margin_l,maxf(margin_l,viewport.x-margin_r-size.x))
		y = clampf(selected_screen.y-108.,panel_top,low_y)
	else:
		x = viewport.x - margin_r - size.x
		y = low_y

	# Never let the panel sit over the centered wave button. Move it to the top
	# band instead; the instruction banner is hidden while a panel is open.
	if _wave_btn.visible and Rect2(Vector2(x, y), size).intersects(
			Rect2(_wave_btn.position, _wave_btn.size)):
		y = panel_top
	y = clampf(y, top, maxf(top, shop_y - size.y - 8.0))

	_compact_tower_panel = false
	_LAYOUT.apply_modal(_tower_panel, Rect2(Vector2(x, y), size))
	if _tower_panel_margin:
		_tower_panel_margin.add_theme_constant_override("margin_left", 12)
		_tower_panel_margin.add_theme_constant_override("margin_top", 6)
		_tower_panel_margin.add_theme_constant_override("margin_right", 12)
		_tower_panel_margin.add_theme_constant_override("margin_bottom", 6)
	if _tower_panel_box:
		_tower_panel_box.custom_minimum_size.x = maxf(208.0, size.x - 28.0)
		_tower_panel_box.add_theme_constant_override("separation", 3)

func _register_hud_rects() -> void:
	# Build Rect2 hit regions from the Control node global positions.
	# Called after _build_hud so positions are stable.
	# NOTE: These need to be re-registered after first _process frame
	# when layout has settled; we call _refresh_hud_rects() in _process.
	pass

func _refresh_hud_rects() -> void:
	var wave_rect := Rect2(_wave_btn.global_position, _wave_btn.size) if _wave_btn else Rect2()
	var pause_rect := Rect2(_pause_btn.global_position, _pause_btn.size) if _pause_btn else Rect2()
	var s1 := Rect2(_speed_btns[0].global_position, _speed_btns[0].size) if _speed_btns.size() > 0 else Rect2()
	var s2 := Rect2(_speed_btns[1].global_position, _speed_btns[1].size) if _speed_btns.size() > 1 else Rect2()
	var s3 := Rect2(_speed_btns[2].global_position, _speed_btns[2].size) if _speed_btns.size() > 2 else Rect2()
	var sell_rect := Rect2(_sell_btn.global_position, _sell_btn.size) if _sell_btn else Rect2()
	var tgt_rect := Rect2(_target_btn.global_position, _target_btn.size) if _target_btn else Rect2()

	var shop_d: Dictionary = {}
	for ttype in _shop_btns:
		if _shop_btns[ttype].is_visible_in_tree():
			shop_d[ttype] = _shop_btns[ttype].get_global_rect()

	var upg_list: Array = []
	var sel_id: int = view_state.selected_tower_id
	for i in _path_upg_btns.size():
		var btn: Button = _path_upg_btns[i]
		upg_list.append({
			"path": ["Top","Middle","Bottom"][i],
			"rect": Rect2(btn.global_position, btn.size),
			"tower_id": sel_id,
		})

	var base_rect := Rect2(_base_upg_btn.global_position, _base_upg_btn.size) if _base_upg_btn else Rect2()

	input_ctrl.register_hud(wave_rect, pause_rect, s1, s2, s3,
							sell_rect, tgt_rect, shop_d, upg_list, base_rect)

# ---------------------------------------------------------------------------
# Game loop
# ---------------------------------------------------------------------------

var _world_frozen := false
var _preview_wave := -1
var _preview_hint := ""
var _preview_icon := TextureRect.new()
var _path_signature := []
var _base_projection: Tower
var _hud_rects_ready: bool = false
var _last_speed_mult: float = -1.0
var _shop_visual_state: Dictionary = {}

func _process(_delta: float) -> void:
	# UI.go owns the fade and clears this flag if loading the next scene fails.
	# An abandoned or saved run must never resolve a final hit while leaving.
	if has_meta("leaving"):
		return
	if not _hud_rects_ready:
		_refresh_hud_rects()
		_hud_rects_ready = true

	var now_ms: int = Time.get_ticks_msec()

	# Confirmation windows expire so an armed destructive action cannot fire
	# seconds later on an unrelated tap.
	if view_state.confirm_sell and (now_ms - _sell_confirm_start_ms >= 3000 \
			or _sell_confirm_tower_id != view_state.selected_tower_id or game_state.paused):
		view_state.confirm_sell = false
	if view_state.confirm_restart and now_ms - _restart_confirm_start_ms >= 4000:
		view_state.confirm_restart = false
	if view_state.confirm_quit and now_ms - _quit_confirm_start_ms >= 4000:
		view_state.confirm_quit = false
		_quit_leave_unsaved = false

	# Detect life loss for screen-space feedback.
	if game_state.lives < _prev_lives:
		var lost: int = _prev_lives - game_state.lives
		view_state.start_screen_shake(now_ms, 7.0, 400)
		view_state.show_toast(
			"%s — %d left" % [_BRAND.life_lost_toast(lost), game_state.lives],
			now_ms,
			1200
		)
		JuiceManager.play_and_vibrate(JuiceManager.SFX.INTEGRITY_LOST, 60)
	_prev_lives = game_state.lives

	if game_state.paused:
		if _tactical != null:
			return
		if not _world_frozen:
			renderer.freeze_world(Vector2i(_LAYOUT.viewport_size(self).ceil()))
			_world_frozen = true
		_update_hud(now_ms)
		return
	if _world_frozen:
		renderer.thaw_world()
		game_state.resume_clock(now_ms)
		_world_frozen = false
	view_state.tick(now_ms)
	var previous_clears := game_state.stat_waves_survived
	game_state.update_simulation(now_ms)
	var cleared := game_state.stat_waves_survived > previous_clears
	if not game_state.wave_ready and not game_state.wave_shop_pending:
		JuiceManager.weapon_volley(game_state.towers, game_state.sim_now(), now_ms)
	if game_state.shield_breaks > _shield_breaks:
		JuiceManager.play_and_vibrate(JuiceManager.SFX.SHIELD_BREAK, 32)
	_shield_breaks = game_state.shield_breaks
	if not game_state.exercise.is_empty() and cleared:
		_on_run_ended()
		return
	if not game_state.wave_ready and not game_state.wave_shop_pending:
		Progression.lab.sample(game_state)
	# Juice: kills and wave-clear (rising edges after sim step)
	if game_state.stat_enemies_killed > _prev_kills:
		JuiceManager.play(JuiceManager.SFX.ENEMY_DEATH)
	_prev_kills = game_state.stat_enemies_killed
	if cleared and _before_boss > 0:
		game_state.set_speed(_before_boss)
		_before_boss = 0.
	if cleared:
		_discard_promotion_preview()
		JuiceManager.play(JuiceManager.SFX.WAVE_CLEAR)
		if game_state.wave_shop_pending:
			if not Progression.store_checkpoint(game_state):
				view_state.show_toast("Checkpoint failed · Retry from pause", now_ms, 5000)
	# Also handles a saved, unresolved offer before its first rendered frame.
	if game_state.wave_shop_pending and not _wave_shop_modal.visible:
		_try_auto_patch(now_ms)
	if _onboarding != null:
		_onboarding.observe(game_state)
	renderer.plan_entries = _plan_ctrl.plan.entries if (_plan_ctrl != null and _plan_ctrl.active) else []
	renderer.render_frame(now_ms)
	_update_selection_ring()
	_update_virtual_cursor(now_ms)
	_update_hud(now_ms)

	# Check for end states
	if game_state.game_state == "game_over" or game_state.game_state == "won":
		_on_run_ended()

func _ui_icon(name: String) -> Texture2D:
	if not _ui_icon_cache.has(name):
		_ui_icon_cache[name] = load(_UI_ICON_PATHS[name])
	return _ui_icon_cache[name]

func _show_incoming(wave: int) -> void:
	var id: String = game_state.featured()
	var entry: Array = GameState.Director.ROSTER[id]
	if _preview_wave != wave:
		_preview_wave = wave
		var count := 0
		var tags := PackedStringArray()
		var lines := PackedStringArray()
		for group in game_state.schedule():
			var name: String = GameState.Director.ROSTER[group.id][0]
			for tag in group.modifiers:
				tags.append(tag)
			var conditional := " (may split)" if group.conditional > 0 else ""
			lines.append("%d × %s %s%s" % [group.count, name, " ".join(group.modifiers), conditional])
			if group.id == id:
				count += group.count
		_preview_icon.texture = null
		var key: String = renderer.units.resolve_actor(id) if renderer.arcana else entry[3]
		if renderer.arcana and renderer.units.textures.has(key):
			var icon := AtlasTexture.new()
			icon.atlas = renderer.units.textures[key]
			var side := 384 if key.begins_with("Boss") else 256
			icon.region = Rect2(0, 0, side, side)
			_preview_icon.texture = icon
		_wave_btn.tooltip_text = " > ".join(lines)
		_preview_hint = "%d × %s · %s" % [count, entry[0], entry[1]]
		if not tags.is_empty():
			_preview_hint = "%s · %s · %s escort" % [entry[0], entry[1], "+".join(tags)]
	_instruction_label.text = _preview_hint
	_preview_icon.visible = _preview_icon.texture != null

func _update_hud(now_ms: int) -> void:
	# Live clear count in the persistent top bar; the only old progress cue was
	# a 5px bar near the shop.
	var in_wave: bool = not game_state.wave_ready and not game_state.wave_shop_pending
	var phase := JuiceManager.Music.BUILD
	if game_state.paused or game_state.game_state != "playing":
		phase = JuiceManager.Music.QUIET
	elif in_wave:
		phase = JuiceManager.Music.BOSS if game_state._is_boss_wave() else JuiceManager.Music.COMBAT
	JuiceManager.set_music_phase(phase, game_state.wave, game_state.map_id,
		game_state.lives > 0 and game_state.lives * 3 <= game_state.starting_capacity)
	# The wave counter advances *before* the Patch screen. Wait for combat.
	var wave_started := in_wave and (not _was_in_wave or game_state.wave != _prev_wave)
	_prev_wave = game_state.wave
	_was_in_wave = in_wave
	if wave_started:
		_wave_banner.announce(_prev_wave, now_ms, game_state.boss_name())
		var boss := game_state._is_boss_wave()
		if boss and _preferences.boss_slowdown:
			_before_boss = game_state.speed_multiplier
			game_state.set_speed(1.)
		JuiceManager.play(JuiceManager.SFX.BOSS_APPEAR if boss else JuiceManager.SFX.WAVE_START)
	var total: int = game_state.wave_target_count()
	var resolved: int = game_state.wave_resolved_count()
	var objective := "Endless" if game_state.endless else str(game_state.goal)
	if not game_state.exercise.is_empty():
		objective = "Lab"
	if in_wave:
		var divider := "\n" if _hud_bounds.size.x < 640 else "  ·  "
		_wave_label.text = "Wave %d/%s%s%d/%d" % [
			game_state.wave, objective, divider, resolved, total]
	else:
		_wave_label.text = "Wave %d / %s" % [game_state.wave, objective]
	_wave_btn.icon = null
	_wave_btn.text = "Start Boss Wave" if game_state._is_boss_wave() else _BRAND.START_WAVE
	if not game_state.exercise.is_empty():
		_wave_btn.text = "Start practice" if game_state.changes_left < 0 else "Start · %d changes left" % game_state.changes_left

	if _wave_progress_bar != null:
		_wave_progress_bar.visible = in_wave
		if in_wave:
			var ratio := float(resolved) / float(maxi(1, total))
			_wave_progress_bar.value = ratio
			_apply_wave_progress_style(ratio)

	var int_ratio: float = float(game_state.lives) / float(maxi(1, _integrity_max))
	var lives_txt: String = _BRAND.integrity_percent(game_state.lives, _integrity_max)
	if game_state.lives > _integrity_max:
		lives_txt = "Integrity %d + %d" % [_integrity_max, game_state.lives-_integrity_max]
	if _lives_label.text != lives_txt:
		_lives_label.text = lives_txt
		_juice_label(_lives_label)
	if _integrity_bar != null:
		_integrity_bar.max_value = float(_integrity_max)
		_integrity_bar.value = float(game_state.lives)
		_apply_integrity_bar_style(int_ratio)

	var gold_txt: String = _BRAND.credits_hud(game_state.gold)
	if _gold_label.text != gold_txt:
		_gold_label.text = gold_txt
		_juice_label(_gold_label)

	var sel: Tower = game_state.get_tower_by_id(view_state.selected_tower_id) if view_state.selected_tower_id >= 0 else null
	if view_state.promotion_pending and sel == null:
		_discard_promotion_preview()
	var fast_promotion: bool = Progression.get_settings().get("fast_promotion_enabled", false)
	var promo_visible: bool = view_state.promotion_pending and sel != null and not fast_promotion
	var details_visible: bool = _details.is_open()
	if details_visible and sel != null:
		_details.refresh_prices(sel, game_state.gold)
	# The tower-details overlay auto-pauses; it must not summon a pause modal on
	# top of itself (the two were rendering simultaneously).
	_save_btn.visible = game_state.exercise.is_empty() and game_state.wave_ready and game_state.stat_waves_survived > 0
	var proto_visible: bool = _protocol_modal != null and _protocol_modal.is_open()
	var pause_visible: bool = game_state.paused and game_state.game_state == "playing" and not details_visible and not proto_visible
	var has_pending: bool = view_state.has_pending_placement()
	var wave_shop_visible: bool = game_state.wave_shop_pending
	var blocking_menu_visible: bool = wave_shop_visible or promo_visible or pause_visible or has_pending or details_visible or proto_visible
	var menu_overlay_visible: bool = wave_shop_visible or promo_visible or pause_visible or details_visible or proto_visible
	if _plan_ctrl != null:
		if not game_state.wave_ready and _plan_ctrl.active:
			_plan_ctrl.exit_mode()
		_plan_ctrl.toggle_btn.visible = not _plan_ctrl.active and game_state.wave_ready and game_state.game_state == "playing" \
			and not (wave_shop_visible or promo_visible or pause_visible or details_visible or proto_visible) and not _compact_tower_panel
		_plan_ctrl.bar.visible = _plan_ctrl.active and not menu_overlay_visible
		if _plan_ctrl.active:
			_plan_ctrl.refresh(game_state)
	# Offer Legendary Protocols at Endless milestones (wave 61, 66, ...) while slots remain.
	if game_state.exercise.is_empty() and game_state.endless and game_state.wave_ready and not game_state.wave_shop_pending \
			and not menu_overlay_visible and _protocol_modal != null \
			and game_state.active_protocols.size() < 2 \
			and game_state.wave >= 61 and ((game_state.wave - 61) % 5 == 0) \
			and not _protocols_offered_waves.has(game_state.wave):
		_protocols_offered_waves[game_state.wave] = true
		game_state.paused = true
		_protocol_modal.open(game_state, self)
	var toast: String = view_state.get_toast(now_ms)
	var vp_now: Vector2 = _LAYOUT.viewport_size(self)
	var compact_hud: bool = vp_now.x < 780.0 or vp_now.y < 430.0
	if _integrity_bar != null:
		_integrity_bar.visible = not compact_hud

	# A pending placement owns the banner until the player confirms or cancels.
	# Compact HUDs also use this space for toasts during ordinary gameplay.
	if _onboarding != null:
		# On a phone the guide would cover the upper lane during combat.
		# Keep the tip in the build phase, then let the wave speak for itself.
		_onboarding.panel.visible = _onboarding.tracker.active and not (compact_hud and in_wave) and not menu_overlay_visible and not (compact_hud and not toast.is_empty()) and sel == null and not has_pending and not view_state.placement_active and not (_plan_ctrl and _plan_ctrl.active) \
			and not (game_state.wave_ready and game_state.wave > 5 and not in_wave and (toast != "" or game_state._is_boss_wave()))
	if _instruction_banner != null:
		_preview_icon.hide()
		if menu_overlay_visible or (sel != null and _tower_panel.visible) or (_onboarding != null and _onboarding.panel.visible):
			_instruction_banner.visible = false
		elif view_state.has_pending_placement():
			_instruction_banner.visible = true
			_instruction_label.text = _BRAND.INSTRUCTION_CONFIRM_PLACEMENT \
				if view_state.pending_placement_valid else _BRAND.INSTRUCTION_CANCEL_PLACEMENT
			if view_state.pending_placement_valid:
				var link_text := _link_tip(view_state.pending_placement_pos, view_state.pending_placement_type)
				if not link_text.is_empty():
					_instruction_label.text = link_text
		elif compact_hud and toast != "":
			_instruction_banner.visible = true
			_instruction_label.text = toast
		elif view_state.instruction_banner != "":
			_instruction_banner.visible = true
			_instruction_label.text = view_state.instruction_banner
		elif game_state.towers.size() == 0 and not view_state.placement_active:
			_instruction_banner.visible = true
			_instruction_label.text = _BRAND.INSTRUCTION_CHOOSE_TOWER
		elif view_state.placement_active:
			_instruction_banner.visible = true
			_instruction_label.text = _placement_hint_text()
		elif game_state.wave_ready and game_state.enemies.is_empty():
			_instruction_banner.visible = true
			_show_incoming(game_state.wave)
		else:
			_instruction_banner.visible = false

	_wave_banner.update_cue(now_ms, _instruction_banner,
		in_wave and not blocking_menu_visible and sel == null and not _instruction_banner.visible
		and not (_onboarding and _onboarding.panel.visible))
	_update_placement_confirm_bar()

	# Toast / message. Warning toasts read as warnings, not routine status.
	var status: String = game_state.boss_name() if in_wave else "Build phase"
	var badges := _INTEL.status_badges(game_state, game_state.sim_now())
	if not badges.is_empty():
		status = badges[0]
	_hud_sentinel_lbl.text = badges[1] if badges.size() > 1 else _MAPS.MAPS[game_state.map_id].name.to_upper()
	if view_state.placement_active and toast.begins_with("Drag or tap"):
		toast = ""
	_msg_label.text = toast if toast != "" else (status if status != "" else "Network defense")
	var warning_toast: bool = toast.begins_with("Integrity") or toast.contains("Need ") \
		or toast.contains("Cannot") or toast.contains("INVALID") or toast.contains("failed")
	var message_color := _THEME.RED if warning_toast else _THEME.MUTED
	if _msg_label.get_theme_color("font_color") != message_color:
		_msg_label.add_theme_color_override("font_color", message_color)
	if _instruction_label != null:
		var banner_text: String = _instruction_label.text
		var banner_color: Color = _THEME.GOLD
		if banner_text.begins_with("INVALID") or banner_text.begins_with("Integrity"):
			banner_color = _THEME.RED
		elif banner_text.begins_with("VALID"):
			banner_color = _THEME.GREEN
		elif compact_hud and warning_toast:
			banner_color = _THEME.RED
		if _instruction_label.get_theme_color("font_color") != banner_color:
			_instruction_label.add_theme_color_override("font_color", banner_color)

	if _shop_scroll != null:
		if game_state.wave_ready or view_state.placement_active:
			_folded = false
		_fold.visible = in_wave and not blocking_menu_visible and sel == null and not has_pending \
			and ((vp_now.x >= 790. and vp_now.y >= 460.) or (vp_now.x >= 560. and vp_now.y < 460.))
		if _fold.visible:
			_fold.add_theme_font_size_override("font_size", 12 if vp_now.y < 460. else 16)
			_fold.text = "Build" if _folded else "Hide tray"
			_LAYOUT.apply_rect(_fold, _wave_btn.get_rect())
		_shop_scroll.visible = not blocking_menu_visible and not _compact_tower_panel and not (_folded and _fold.visible)
		_dock_panel.visible = _shop_scroll.visible
		_command_panel.visible = _dock_panel.visible and ((vp_now.x>=790. and vp_now.y>=460.) or (vp_now.x>=560. and vp_now.y<460.))
		if _shop_cat_btn != null:
			_shop_cat_btn.visible = _shop_scroll.visible
	elif _shop_bar != null:
		_shop_bar.visible = not blocking_menu_visible
	if _speed_strip != null:
		_speed_strip.visible = not _compact_tower_panel

	if _modifier_badge:
		_modifier_badge.visible = not blocking_menu_visible and not _instruction_banner.visible and not _wave_banner.visible and not (_onboarding and _onboarding.panel.visible)

	# Wave button visibility
	_wave_btn.visible = game_state.wave_ready and game_state.game_state == "playing" and not (_plan_ctrl and _plan_ctrl.active) \
		and not blocking_menu_visible and not _compact_tower_panel


	if _phase:
		_phase.refresh(game_state, renderer, _wave_btn.visible and sel == null and not view_state.placement_active)
		if _phase.armed:
			_wave_btn.text = "Start shifted"

	# Pause button
	_pause_btn.text = ">" if game_state.paused else "II"

	# Speed button highlights (restyle only when the selection changes).
	if game_state.speed_multiplier != _last_speed_mult:
		_last_speed_mult = game_state.speed_multiplier
		_cycle_speed.text = "%dx" % int(_last_speed_mult)
		for i in _speed_btns.size():
			var mult: float = [1.0, 2.0, 3.0][i]
			_speed_btns[i].button_pressed = (game_state.speed_multiplier == mult)


	# Tower panel
	view_state.projected_range = 0.
	var was_panel_hidden: bool = not _tower_panel.visible
	_tower_panel.visible = sel != null
	if sel == null:
		_sheet_drag = false
		_compact_tower_panel = false
	if sel != null:
		if was_panel_hidden:
			_base_upg_btn.grab_focus()
		# Towers are stationary. Resizing invalidates the panel in _apply_responsive_layout.
		if was_panel_hidden or _panel_tower != sel or _panel_wave_visible != _wave_btn.visible:
			_panel_tower = sel
			_panel_wave_visible = _wave_btn.visible
			_layout_tower_panel(sel)
			for btn in _path_upg_btns:
				btn.add_theme_font_size_override("font_size", 12)
		var pnames := ["Top","Middle","Bottom"]
		if _portrait_key != sel.ttype:
			_portrait_key = sel.ttype
			_DECK.apply_tower_icon(_tower_portrait, sel.ttype)
		_tower_name_label.text = "%s\nLv. %d" % [sel.tower_name, sel.level]
		_tower_name_label.tooltip_text = sel.tower_name + "  ·  Drag to move. Swipe up for details. Hold a path to inspect."
		_tower_stats_label.text = _BRAND.tower_stats(sel.get_effective_damage(game_state.sim_now()),
			sel.effective_cooldown(), sel.effective_range())
		if game_state.mana_network_enabled:
			var syns := _MANA_NET.synergies_for_tower(game_state.network_links, sel.id)
			if game_state.is_mana_storm_disturbed(game_state.sim_now()):
				_tower_stats_label.text += "\nSTORM: links disrupted"
			elif not syns.is_empty():
				_tower_stats_label.text += "\nNet: " + ", ".join(PackedStringArray(syns)).replace("_", " ").capitalize()
			else:
				_tower_stats_label.text += "\nNet: pair within 135px"

		var signature := [sel, sel.level, sel.tracker.path_levels.duplicate(),
			sel.tracker.pending_promotion_path, sel.tracker.secondary_path, _compact_tower_panel,
			sel.effective_range(), sel.effective_cooldown(), sel.damage_mult_bonus, sel.target_hit_count, sel.burst_until, sel.splash_mult_bonus, sel.chill_mult_bonus]
		var changed: bool = signature != _path_signature
		_path_signature = signature
		# Base Upgrade Delta
		if sel.level < 5:
			var base_cost: int = sel.base_upgrade_cost()
			if changed or _base_projection == null:
				_base_projection = sel.preview_copy()
				_base_projection.level += 1
			view_state.projected_range = _base_projection.effective_range()
			var at_ms := game_state.sim_now()
			var d_dmg := _base_projection.get_effective_damage(at_ms) - sel.get_effective_damage(at_ms)
			_base_upg_btn.text = "UPGRADE (%s)  +%d DMG  +%d range" % [_BRAND.credits_amount_suffix(base_cost), d_dmg, roundi(view_state.projected_range-sel.effective_range())]
			_base_upg_btn.disabled = game_state.gold < base_cost
		else:
			_base_upg_btn.text = "MAX LEVEL"
			_base_upg_btn.disabled = true
			
		for i in _path_upg_btns.size():
			var path: String = pnames[i]
			var lvl: int = sel.tracker.path_levels[path]
			var btn: Button = _path_upg_btns[i]
			var price: int = sel.path_upgrade_cost(path) if lvl < 5 else -1
			var pending: bool = fast_promotion and sel.tracker.pending_promotion_path == path
			btn.disabled = game_state.gold < price or (not pending and not sel.tracker.can_attempt_upgrade(path))
			if not changed:
				continue
			var data := _UP.get_path_data(sel.ttype, path)
			var reason := _UP.restriction(sel, path)
			var effect := _UP.change(sel, path).replace("→", "to")
			btn.tooltip_text = data.name + "   ·   " + effect + "\n" + Guide.detail(sel, path)
			var cost: String = _BRAND.credits_amount_suffix(price) if price >= 0 else ""
			var path_status: String = reason if reason != "" else "%d to %d · %s" % [lvl, lvl + 1, cost]
			if pending:
				path_status = "Confirm · " + cost
			var compact_effect := _UP.change(sel, path, true).replace("→", "to")
			if fast_promotion and sel.tracker.has_pending_promotion() and not pending:
				path_status = "Primary to 5" if lvl > 0 else "Will lock"
			btn.text = "%s\n%s\n%s" % [data.name, compact_effect, path_status]
		_target_btn.text = "Target: %s" % sel.target_mode.capitalize()
		var sell_val: int = sel.sell_value(game_state.wave)
		_sell_btn.text = ("Sell +%s" % _BRAND.credits_amount_suffix(sell_val)) if not view_state.confirm_sell else "Confirm Sell?"
		_sell_btn.disabled = game_state.sell_disabled
		var sell_kind := "warn" if view_state.confirm_sell else "quiet"
		if _sell_btn.get_meta("finish") != sell_kind:
			UI.style(_sell_btn, sell_kind, 13)

	if _promotion_modal:
		_promotion_modal.visible = promo_visible
		if promo_visible and sel != null:
			var pending_path: String = sel.tracker.pending_promotion_path
			_promotion_title.text = Guide.title(sel, pending_path, 1) + "   ·   " + _UP.change(sel, pending_path) + "\n" + Guide.commitment(sel, pending_path)
			_promotion_confirm_btn.text = "Confirm · %dc" % sel.path_upgrade_cost(pending_path)
		if promo_visible and not _dpad_promo_open:
			_promotion_confirm_btn.grab_focus()
		elif not promo_visible and _dpad_promo_open:
			_dpad_return_focus()
		_dpad_promo_open = promo_visible

	if _pause_modal:
		_pause_modal.visible = pause_visible
		if pause_visible:
			_refresh_pause(now_ms)
		elif _dpad_pause_open:
			_clear_pause_confirmations()
		if pause_visible and not _dpad_pause_open:
			_resume_btn.grab_focus()
			# follow_focus can park the scroll on Resume, hiding the title and
			# the status line on a short viewport. Start at the top; later focus
			# moves still scroll as needed.
			if _pause_body != null and _pause_body.get_parent() is ScrollContainer:
				(_pause_body.get_parent() as ScrollContainer).scroll_vertical = 0
		elif not pause_visible and _dpad_pause_open:
			_dpad_return_focus()
		_dpad_pause_open = pause_visible

	# P0: floating confirm bar only — keep center modal hidden so it never stacks over the map.
	if _placement_confirm_modal:
		_placement_confirm_modal.visible = false
	# An overlay owns focus while it is open. Restore the previous placement
	# action when the confirmation bar becomes interactive again.
	var placement_available: bool = has_pending and not menu_overlay_visible
	if not has_pending:
		_last_placement_focus = null
	if placement_available and not _dpad_place_open:
		FocusManager.focus_first_in([_last_placement_focus, _confirm_placement_btn, _cancel_placement_btn])
	elif not has_pending and _dpad_place_open and not menu_overlay_visible:
		_dpad_return_focus()
	_dpad_place_open = placement_available

	# Shop button affordability — block active menus, dim-only for unaffordable towers.
	for ttype in _shop_btns:
		var cost: int = game_state._tower_purchase_cost(ttype)
		var can_afford: bool = game_state.gold >= cost
		var hard_disabled: bool = blocking_menu_visible or game_state.paused or ttype in game_state._disabled_towers
		var visual_state: String = "disabled" if hard_disabled else ("dim" if not can_afford else "glow")
		# Restyle only on transitions; this loop used to allocate styleboxes for
		# all six cards every frame.
		if str(_shop_visual_state.get(ttype, "")) != visual_state:
			_shop_visual_state[ttype] = visual_state
			_shop_btns[ttype].disabled = hard_disabled
			_shop_btns[ttype].modulate.a = 0.4 if hard_disabled else (0.85 if not can_afford else 1.0)
			_faces[ttype].dim = not can_afford
			_faces[ttype].queue_redraw()
			_shop_cost_labels[ttype].add_theme_color_override(
				"font_color",
				_SHOP_COST_AFFORD if can_afford and not hard_disabled else _SHOP_COST_DENY
			)
		if not blocking_menu_visible:
			var cost_lbl: Label = _shop_cost_labels[ttype]
			var cost_text: String = _BRAND.credits_amount_suffix(cost)
			if cost_lbl.text != cost_text:
				cost_lbl.text = cost_text

	# Wave shop: open modal when simulation signals shop is pending
	if game_state.wave_shop_pending and _wave_shop_modal != null and not _wave_shop_modal.visible:
		_show_wave_shop(now_ms)
	if _modal_backdrop != null:
		_modal_backdrop.visible = menu_overlay_visible
	if blocking_menu_visible:
		_raise_visible_modal_controls()

func _update_selection_ring() -> void:
	if _selection_ring == null: return
	if renderer.arcana:
		_selection_ring.visible = false
		return
	var sel: Tower = game_state.get_tower_by_id(view_state.selected_tower_id) if view_state.selected_tower_id >= 0 else null
	if sel == null:
		_selection_ring.visible = false
	else:
		_selection_ring.visible = true
		_selection_ring.position = sel.pos
		
		# Set color based on tower element/type
		var ring_color := _THEME.CYAN
		match sel.ttype:
			"mage", "lightning": ring_color = _THEME.VIOLET
			"cannon": ring_color = _THEME.ORANGE
			"sniper": ring_color = _THEME.GOLD
			"frost": ring_color = _THEME.CYAN
		
		_selection_ring.set_color(ring_color)

func _apply_wave_progress_style(ratio: float) -> void:
	if _wave_progress_bar == null:
		return
	var fill_color: Color
	if ratio >= 0.66:
		fill_color = _THEME.CYAN
	elif ratio >= 0.33:
		fill_color = _THEME.GOLD
	else:
		fill_color = _THEME.ORANGE
	if _wave_fill == fill_color:
		return
	_wave_fill = fill_color
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.12, 0.18, 0.75)
	bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(fill_color.r, fill_color.g, fill_color.b, 0.92)
	fill.set_corner_radius_all(2)
	_wave_progress_bar.add_theme_stylebox_override("background", bg)
	_wave_progress_bar.add_theme_stylebox_override("fill", fill)

func _apply_integrity_bar_style(ratio: float) -> void:
	if _integrity_bar == null:
		return
	var fill_color: Color
	if ratio >= 0.66:
		fill_color = _THEME.CYAN
	elif ratio >= 0.33:
		fill_color = _THEME.GOLD
	else:
		fill_color = _THEME.RED
	if _integrity_fill == fill_color:
		return
	_integrity_fill = fill_color
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.10, 0.14, 0.85)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(fill_color.r, fill_color.g, fill_color.b, 0.95)
	fill.set_corner_radius_all(3)
	_integrity_bar.add_theme_stylebox_override("background", bg)
	_integrity_bar.add_theme_stylebox_override("fill", fill)

func _juice_label(label: Label) -> void:
	if Progression.get_settings().get("reduce_motion", false):
		return
	var tween := create_tween()
	label.pivot_offset = label.size * 0.5
	tween.tween_property(label, "scale", Vector2(1.2, 1.2), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _placement_check(pos: Vector2, tower_type: String) -> Array:
	if game_state == null or tower_type == "":
		return [false, "Cannot place here"]
	return game_state.can_place_tower(pos, tower_type)

func _link_tip(pos: Vector2, kind: String) -> String:
	if not game_state.mana_network_enabled or kind.is_empty():
		return ""
	var forecast := GameState.ManaNet.preview(game_state.towers, game_state.network_links, game_state.tower_id_counter, pos, kind, renderer.plan_entries)
	if forecast.gained.is_empty():
		return ""
	var names := PackedStringArray()
	for pair in forecast.gained:
		names.append(pair.name)
	if not forecast.lost.is_empty():
		return "%s  /  Replaces %s" % [names[0], forecast.lost[0].name]
	return "Link %d/2  /  %s" % [names.size(), " + ".join(names)]

func _placement_hint_text() -> String:
	if view_state == null or not view_state.placement_active:
		return ""
	if view_state.waiting_for_move:
		return "Placed   /   Move to build another or tap the defender again to finish"
	var tower_type: String = view_state.placement_tower_type
	var check: Array = _placement_check(view_state.placement_ghost_pos, tower_type)
	view_state.placement_ghost_valid = bool(check[0])
	if bool(check[0]):
		var links := _link_tip(view_state.placement_ghost_pos, tower_type)
		if not links.is_empty():
			return links
		if view_state.lanes:
			var preview: Tower = renderer.placement_tower(tower_type)
			var percent := Lane.reach(game_state.path,view_state.placement_ghost_pos,preview.effective_range_at(view_state.placement_ghost_pos))
			var adv := _PLACEMENT_HINTS.advice_line(game_state, view_state.placement_ghost_pos, tower_type, renderer.plan_entries)
			return "%s  ·  %d%% route%s  ·  %s" % [Lane.role(preview),percent,(" · " + adv) if adv != "" else "","Release" if view_state.placement_mode == "drag" else "Tap"]
		if view_state.placement_mode == "drag":
			return "VALID PLACEMENT - RELEASE TO BUILD"
		return "VALID PLACEMENT - TAP TO BUILD"
	return "INVALID - %s" % _PLACEMENT_HINTS.reason_hint(str(check[1]))

func _snap_to_space() -> void:
	if view_state.has_pending_placement() and not game_state.paused:
		var at: Vector2 = view_state.pending_placement_pos
		var next := Lens.snap(game_state,at,view_state.pending_placement_type)
		if at == next:
			_snap_btn.text = "No spot"
		else:
			view_state.pending_placement_pos = next
			_update_placement_confirm_bar()
			_confirm_placement_btn.grab_focus()

func _update_placement_confirm_bar() -> void:
	if _placement_confirm_bar == null:
		return
	if view_state.has_pending_placement():
		_placement_confirm_bar.visible = not game_state.paused and not game_state.wave_shop_pending
		_lens.visible = _placement_confirm_bar.visible
		var center: Vector2 = view_state.pending_placement_pos
		if _lens.at != center:
			_snap_btn.text = "Snap"
		view_state.pending_placement_valid = _lens.refresh(game_state,center,renderer.placement_tower(view_state.pending_placement_type),_world_scale)
		_snap_btn.visible = not view_state.pending_placement_valid
		_placement_confirm_bar.reset_size()
		var pos: Vector2 = _world_to_screen(view_state.pending_placement_pos)
		var bar_size: Vector2 = _placement_confirm_bar.size
		if bar_size.x <= 1.0 or bar_size.y <= 1.0:
			bar_size = _placement_confirm_bar.get_combined_minimum_size()
		var viewport: Vector2 = _LAYOUT.viewport_size(self)
		var margins: Dictionary = _LAYOUT.content_margins(viewport, self)
		var margin_l: float = float(margins["left"])
		var margin_r: float = float(margins["right"])
		var margin_t: float = float(margins["top"])
		var margin_b: float = float(margins["bottom"])
		var max_y: float = maxf(margin_t, viewport.y - bar_size.y - margin_b)
		var next_pos: Vector2 = pos + Vector2(-bar_size.x * 0.5, 40.0)
		next_pos.x = clampf(next_pos.x, margin_l, maxf(margin_l, viewport.x - bar_size.x - margin_r))
		next_pos.y = clampf(next_pos.y, margin_t, max_y)
		if _instruction_banner != null and _instruction_banner.is_visible_in_tree():
			var instruction_bounds := _instruction_banner.get_rect()
			if Rect2(next_pos, bar_size).intersects(instruction_bounds):
				var below: float = instruction_bounds.end.y + 8.0
				var above: float = instruction_bounds.position.y - bar_size.y - 8.0
				if below <= max_y:
					next_pos.y = below
				elif above >= margin_t:
					next_pos.y = above
		_placement_confirm_bar.position = next_pos
		var left := margin_l if pos.x > viewport.x*.5 else viewport.x-margin_r-_lens.size.x
		var below_bar := viewport.y-margin_b-_lens.size.y
		var upper := maxf(_hud_bounds.end.y+3,margin_t)
		if _instruction_banner.visible:
			upper = maxf(upper,_instruction_banner.get_rect().end.y+3)
		_lens.position = Vector2(left,below_bar)
		for y in [below_bar, upper]:
			var candidate := Rect2(Vector2(left,y),_lens.size)
			if not candidate.intersects(_placement_confirm_bar.get_rect()) and y <= below_bar:
				_lens.position = candidate.position
				break
		_confirm_placement_btn.disabled = not view_state.pending_placement_valid
	else:
		_placement_confirm_bar.visible = false
		_lens.hide()

func _on_confirm_placement() -> void:
	if view_state.has_pending_placement() and view_state.pending_placement_valid:
		var action := {
			"type": "place_tower",
			"tower_type": view_state.pending_placement_type,
			"pos": view_state.pending_placement_pos
		}
		_dispatch(action, Time.get_ticks_msec())
		view_state.clear_pending_placement()

func _on_cancel_placement() -> void:
	view_state.clear_pending_placement()

# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _notification(what: int) -> void:
	# Android system Back: with quit_on_go_back disabled, route it through the
	# same layered dismissal as ui_cancel instead of exiting the app mid-run.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back(Time.get_ticks_msec())
		get_viewport().set_input_as_handled()

func _handle_back(now_ms: int) -> void:
	if has_meta("leaving"):
		return
	if _phase and _phase.armed:
		_phase.cancel()
		return
	if _protocol_modal != null and _protocol_modal.is_open():
		_protocol_modal.modal.visible = false
		_protocol_modal.skipped.emit()
		return
	if _plan_ctrl != null and _plan_ctrl.active:
		_plan_ctrl.exit_mode()
		return
	if _tactical != null:
		_close_tactical()
		return
	if _details.is_open():
		_details.close(game_state)
		return
	if _wave_shop_modal != null and _wave_shop_modal.visible:
		_on_wave_shop_skip(now_ms)
	elif _promotion_modal != null and _promotion_modal.visible:
		_on_promotion_cancel_pressed()
	elif _pause_modal != null and _pause_modal.visible:
		_on_resume_pressed()
	elif _placement_confirm_modal != null and _placement_confirm_modal.visible:
		_on_cancel_placement_pressed()
	elif _placement_confirm_bar != null and _placement_confirm_bar.visible:
		_on_cancel_placement()
	elif view_state.placement_active:
		view_state.exit_placement()
		_dpad_return_focus()
	elif view_state.selected_tower_id >= 0:
		_on_close_panel_pressed()
	elif game_state.game_state == "playing" and not game_state.paused:
		_on_pause_pressed()

func _input(event: InputEvent) -> void:
	if has_meta("leaving"):
		get_viewport().set_input_as_handled()
		return
	if _protocol_modal != null and _protocol_modal.is_open():
		if event.is_action_pressed("ui_cancel"):
			_handle_back(Time.get_ticks_msec())
			get_viewport().set_input_as_handled()
		return
	if _tactical != null:
		if event.is_action_pressed("ui_cancel"):
			_handle_back(Time.get_ticks_msec())
			get_viewport().set_input_as_handled()
		return
	# Let the title's GUI capture handle this gesture, including a release off the panel.
	if _sheet_drag and (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse):
		return
	if event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed and event.keycode == KEY_Z:
		if game_state.can_undo_placement() and not view_state.promotion_pending and not _details.is_open():
			_undo_last()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
		var kc: int = event.keycode
		var proto_open: bool = _protocol_modal != null and _protocol_modal.is_open()
		if game_state.game_state != "playing" or view_state.promotion_pending or proto_open:
			pass
		elif kc >= KEY_1 and kc <= KEY_6:
			var active_types: Array = _TT.CORE_TYPES_LIST if _shop_category == "core" else _TT.TECH_TYPES_LIST
			var idx := kc - KEY_1
			if idx < active_types.size() and not game_state.paused and not game_state.wave_shop_pending and not _details.is_open():
				_on_shop_pressed(str(active_types[idx]))
				get_viewport().set_input_as_handled()
				return
		elif kc == KEY_TAB and not game_state.paused and not game_state.wave_shop_pending and not _details.is_open():
			_toggle_shop_category()
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_SPACE and game_state.wave_ready and not game_state.paused and not game_state.wave_shop_pending and not _details.is_open():
			_on_wave_btn_pressed()
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_P and not game_state.wave_shop_pending and not _details.is_open():
			_on_pause_pressed()
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_B and game_state.wave_ready and not game_state.paused and not game_state.wave_shop_pending and _plan_ctrl != null:
			_plan_ctrl._on_toggle_pressed()
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_T and view_state.selected_tower_id >= 0 and not game_state.paused and not _details.is_open():
			_on_target_pressed()
			get_viewport().set_input_as_handled()
			return
	var now_ms: int = Time.get_ticks_msec()
	var pos: Vector2 = Vector2.ZERO
	var handled: bool = false

	# Godot mirrors touch as an emulated mouse event. Handling both made every
	# world tap execute twice on Android; the real touch event still arrives.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return

	# Dpad / keyboard cancel — layered dismiss (innermost modal first)
	if event.is_action_pressed("ui_cancel"):
		_handle_back(now_ms)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenTouch:
		pos = event.position
		if _hud_captures_point(pos):
			return
		var world_pos: Vector2 = _screen_to_world(pos)
		if event.pressed:
			var action: Dictionary = input_ctrl.handle_press(world_pos, now_ms)
			_dispatch(action, now_ms)
			handled = true
		else:
			var action: Dictionary = input_ctrl.handle_release(world_pos, now_ms)
			_dispatch(action, now_ms)
			handled = true

	elif event is InputEventScreenDrag:
		input_ctrl.handle_drag(_screen_to_world(event.position), now_ms)
		handled = true

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			pos = event.position
			if _hud_captures_point(pos):
				return
			var world_pos: Vector2 = _screen_to_world(pos)
			if event.pressed:
				var action: Dictionary = input_ctrl.handle_press(world_pos, now_ms)
				_dispatch(action, now_ms)
			else:
				var action: Dictionary = input_ctrl.handle_release(world_pos, now_ms)
				_dispatch(action, now_ms)
			handled = true

	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		input_ctrl.handle_drag(_screen_to_world(event.position), now_ms)
		handled = true

	if handled:
		get_viewport().set_input_as_handled()

func _hud_captures_point(pos: Vector2) -> bool:
	return _control_tree_captures_point(hud_layer, pos)

func _control_tree_captures_point(node: Node, pos: Vector2) -> bool:
	for child in node.get_children():
		if child is Control:
			var ctrl: Control = child
			if not ctrl.is_visible_in_tree():
				continue
			if _control_tree_captures_point(child, pos):
				return true
			if ctrl.mouse_filter == Control.MOUSE_FILTER_IGNORE:
				continue
			if Rect2(ctrl.global_position, ctrl.size).has_point(pos):
				return true
		elif _control_tree_captures_point(child, pos):
			return true
	return false

func _dispatch(action: Dictionary, now_ms: int) -> void:
	if action.is_empty():
		return
	# Restart must rebuild the whole screen (fresh ViewState, _prev_* edge
	# trackers, renderer state). Never send it to apply_action(), whose
	# in-place _init() re-run leaves screen-level state stale.
	if action.get("type", "") == "restart_game":
		view_state.confirm_restart = false
		_restart_current_run()
		return
	if action.get("type", "") == "place_tower" and _plan_ctrl != null and _plan_ctrl.active:
		_plan_ctrl.stage_ghost(str(action.get("tower_type", "")), action.get("pos", Vector2.ZERO))
		return
	if action.get("type", "") == "placement_failed":
		view_state.show_toast(_PLACEMENT_HINTS.format_ui_reason(str(action.get("reason", "Cannot place here"))), now_ms, 1200)
		return
	if action.get("type") == "start_wave" and game_state.wave_ready:
		if _plan_ctrl != null and _plan_ctrl.active:
			view_state.show_toast("Deploy or cancel your plan before starting.", now_ms, 1400)
			return
		if _phase and _phase.armed:
			var reason := GameState.Reality.obstruction(game_state)
			if not reason.is_empty():
				view_state.show_toast(reason, now_ms, 2000)
				_phase.cancel()
				return
			action = action.merged({"phase_shift":true}, true)
		_discard_promotion_preview()
		Progression.lab.begin(game_state)
	var result := game_state.apply_action(action, now_ms)
	_handle_action_result(result, action, now_ms)

func _handle_action_result(result: Dictionary, action: Dictionary, now_ms: int) -> void:
	if not result.get("success", false):
		if result.get("reason", "") != "":
			view_state.show_toast(_PLACEMENT_HINTS.format_ui_reason(str(result["reason"])), now_ms, 1000)
			JuiceManager.play(JuiceManager.SFX.ERROR, -6.0)
		return

	var atype: String = action.get("type", "")
	match atype:
		"place_tower":
			JuiceManager.play(JuiceManager.SFX.TOWER_PLACE)
			var joined := PackedStringArray()
			for link in game_state.network_links:
				if result.tower_id == link.a or result.tower_id == link.b:
					joined.append(link.name)
			if joined.is_empty():
				view_state.show_toast("Placed · %d Credits left" % game_state.gold, now_ms, 800)
			else:
				view_state.show_toast("Linked   /   " + " + ".join(joined), now_ms, 1800)
				JuiceManager.play(JuiceManager.SFX.LINK)
			if _onboarding != null:
				_onboarding.notify("place_defender")
				if str(action.get("tower_type", "")) in ["cannon", "mage"]:
					_onboarding.notify("area_damage")
			# Exit placement mode unless continuous placement is enabled and affordable.
			var cont_on: bool = Progression.get_settings().get("continuous_placement", true)
			var can_afford: bool = game_state.gold >= game_state._tower_purchase_cost(action.get("tower_type", ""))
			if not cont_on or not can_afford:
				view_state.exit_placement()
			elif not view_state.placement_active:
				view_state.enter_placement(action.tower_type)
			if view_state.placement_active:
				view_state.waiting_for_move = true
		"undo_placement":
			view_state.deselect_tower()
			view_state.exit_placement()
			view_state.clear_pending_placement()
			view_state.show_toast(result.message,now_ms,1300)
		"upgrade_base":
			JuiceManager.play(JuiceManager.SFX.TOWER_UPGRADE)
			view_state.show_toast(result.get("message",""), now_ms, 800)
			if _onboarding != null:
				_onboarding.notify("purchase_upgrade")
		"upgrade_path":
			if result.get("preview_promotion", false):
				JuiceManager.play(JuiceManager.SFX.TOWER_PROMOTE)
				view_state.promotion_pending = true
				view_state.selected_tower_id = int(result.get("tower_id", view_state.selected_tower_id))
				if Progression.get_settings().get("fast_promotion_enabled", false):
					view_state.show_toast("Tap again to lock the third path.", now_ms, 1600)
				else:
					view_state.show_toast("Confirm promotion?", now_ms, 2000)
			else:
				JuiceManager.play(JuiceManager.SFX.TOWER_UPGRADE)
				view_state.show_toast(result.get("message",""), now_ms, 800)
				if _onboarding != null:
					_onboarding.notify("purchase_upgrade")
		"confirm_promotion":
			JuiceManager.play(JuiceManager.SFX.TOWER_PROMOTE)
			view_state.promotion_pending = false
			view_state.show_toast(result.get("message",""), now_ms, 1200)
		"cancel_promotion":
			view_state.promotion_pending = false
			view_state.show_toast(result.get("message",""), now_ms, 800)
		"sell_tower":
			JuiceManager.play(JuiceManager.SFX.TOWER_SELL)
			view_state.deselect_tower()
			view_state.show_toast(result.get("message",""), now_ms, 900)
			_dpad_return_focus()
		"select_tower":
			_hud_rects_ready = false   # refresh upgrade rect tower_ids
			if _onboarding != null:
				_onboarding.notify("check_coverage")
		"start_wave":
			if view_state.waiting_for_move:
				view_state.exit_placement()
			if _onboarding != null:
				_onboarding.notify("start_wave")
		"toggle_pause":
			_clear_pause_confirmations()
			view_state.show_toast(result.get("message",""), now_ms, 600)
			if not game_state.paused:
				Progression.resume_after_failed_abandonment(game_state.run_id)
				_dpad_return_focus()

# ---------------------------------------------------------------------------
# HUD button signal handlers (delegate to input_ctrl action pattern)
# ---------------------------------------------------------------------------

func _on_wave_btn_pressed() -> void:
	_dispatch({"type": "start_wave"}, Time.get_ticks_msec())

func _on_pause_pressed() -> void:
	# Details already represent a paused, modal surface; and the wave shop must
	# finish before the run can be paused underneath it.
	if _details.is_open():
		_details.close(game_state)
		return
	if game_state.wave_shop_pending:
		return
	_dispatch({"type": "toggle_pause"}, Time.get_ticks_msec())

func _on_resume_pressed() -> void:
	if game_state.paused:
		_dispatch({"type": "toggle_pause"}, Time.get_ticks_msec())

func _on_restart_pressed() -> void:
	var now_ms: int = Time.get_ticks_msec()
	view_state.confirm_quit = false
	_quit_leave_unsaved = false
	if now_ms - _restart_confirm_start_ms >= 4000:
		view_state.confirm_restart = false
	if Progression.get_settings().get("confirm_restart", true) and not view_state.confirm_restart:
		view_state.confirm_restart = true
		_restart_confirm_start_ms = now_ms
		view_state.show_toast("Tap Restart again to confirm.", now_ms, 1200)
		return
	_restart_current_run()

func _on_quit_pressed() -> void:
	var now_ms: int = Time.get_ticks_msec()
	view_state.confirm_restart = false
	if view_state.confirm_quit and now_ms - _quit_confirm_start_ms >= 4000:
		view_state.confirm_quit = false
		_quit_leave_unsaved = false
	if not view_state.confirm_quit:
		view_state.confirm_quit = true
		_quit_leave_unsaved = false
		_quit_confirm_start_ms = now_ms
		view_state.show_toast("Tap Quit again to leave this run.", now_ms, 1600)
		return
	if _quit_leave_unsaved:
		_leave_run_to_menu()
		return
	# Bank a partial run once, and only if at least one wave was survived —
	# otherwise a start-and-quit tap pair would farm RP. The end screen records
	# a completed run separately; never double-record the same run.
	if game_state.exercise.is_empty() and not _run_recorded and game_state.stat_waves_survived > 0:
		var abandon_result: Dictionary = Progression.record_run(game_state, game_state.map_id, true)
		if abandon_result.get("save_failed", false):
			_quit_leave_unsaved = true
			_quit_confirm_start_ms = now_ms
			view_state.show_toast("Rewards were not saved. Tap Quit again to leave anyway.", now_ms, 2200)
			return
		_run_recorded = true
	_leave_run_to_menu()

func _save_and_exit() -> void:
	_discard_promotion_preview()
	if Progression.store_checkpoint(game_state):
		_leave_run_to_menu()
	else:
		_save_btn.text = "Retry save"

func _leave_run_to_menu() -> void:
	view_state.confirm_quit = false
	_quit_leave_unsaved = false
	Progression.pending_story_mission_id = ""
	# A stale result must not leak into a later EndScreen after an abandon.
	# A failed save keeps its pending retry on Progression; it is not a result card.
	if not Progression.has_pending_run():
		Progression.pending_end_stats = {}
	game_state.paused = true
	_fade_to_scene("res://scenes/MenuScreen.tscn")

func _on_placement_mode_toggle() -> void:
	var next_mode: String = "drop" if view_state.placement_mode == "drag" else "drag"
	Progression.set_setting("placement_mode", next_mode)
	view_state.configure_from_settings(Progression.get_settings())
	view_state.show_toast("Placement: %s" % next_mode.capitalize(), Time.get_ticks_msec(), 900)

func _on_placement_confirm_toggle() -> void:
	Progression.set_setting("confirm_placement_enabled", not view_state.confirm_placement_enabled)
	view_state.configure_from_settings(Progression.get_settings())
	var state: String = "on" if view_state.confirm_placement_enabled else "off"
	view_state.show_toast("Placement confirmation %s" % state, Time.get_ticks_msec(), 900)

func _cycle_pace() -> void:
	_on_speed_pressed(float(1 + int(game_state.speed_multiplier) % 3))

func _toggle_tray() -> void:
	_folded = not _folded
	if _folded:
		view_state.exit_placement()
	_hud_rects_ready = false

func _on_speed_pressed(mult: float) -> void:
	if game_state.wave_shop_pending or (_details != null and _details.is_open()):
		return
	_before_boss = 0.
	_dispatch({"type": "set_speed", "multiplier": mult}, Time.get_ticks_msec())

func _on_base_upgrade_pressed() -> void:
	if view_state.selected_tower_id >= 0:
		_dispatch({"type": "upgrade_base", "tower_id": view_state.selected_tower_id},
				  Time.get_ticks_msec())

func _on_path_upgrade_pressed(path_name: String) -> void:
	if view_state.selected_tower_id >= 0:
		var selected: Tower = game_state.get_tower_by_id(view_state.selected_tower_id)
		if (
			selected != null
			and view_state.promotion_pending
			and Progression.get_settings().get("fast_promotion_enabled", false)
			and selected.tracker.pending_promotion_path == path_name
		):
			_dispatch({"type": "confirm_promotion", "tower_id": view_state.selected_tower_id},
					  Time.get_ticks_msec())
			return
		_dispatch({"type": "upgrade_path", "tower_id": view_state.selected_tower_id, "path": path_name},
				  Time.get_ticks_msec())

func _on_sell_pressed() -> void:
	if view_state.selected_tower_id < 0:
		return
	if not Progression.get_settings().get("confirm_sell", true):
		_dispatch({"type": "sell_tower", "tower_id": view_state.selected_tower_id},
				  Time.get_ticks_msec())
		return
	if view_state.confirm_sell and _sell_confirm_tower_id == view_state.selected_tower_id \
			and Time.get_ticks_msec() - _sell_confirm_start_ms < 3000:
		_dispatch({"type": "sell_tower", "tower_id": view_state.selected_tower_id},
				  Time.get_ticks_msec())
		view_state.confirm_sell = false
	else:
		view_state.confirm_sell = true
		_sell_confirm_tower_id = view_state.selected_tower_id
		_sell_confirm_start_ms = Time.get_ticks_msec()
		view_state.show_toast("Tap Sell again to confirm.", _sell_confirm_start_ms, 1200)

func _toggle_shop_category() -> void:
	_shop_category = "tech" if _shop_category == "core" else "core"
	if _shop_cat_btn != null:
		_shop_cat_btn.text = "Core 1/2" if _shop_category == "core" else "Tech 2/2"
		UI.style(_shop_cat_btn, "selected" if _shop_category == "core" else "on", 15)
	_apply_responsive_layout()
	if _shop_scroll != null:
		_shop_scroll.scroll_horizontal = 0
	_hud_rects_ready = false

func _shop_cost(ttype: String) -> int:
	return game_state._tower_purchase_cost(ttype)

func _shop_affordable(ttype: String) -> bool:
	var cost: int = _shop_cost(ttype)
	if game_state.gold >= cost:
		return true
	view_state.show_toast("Need %d more %s" % [cost - game_state.gold, _BRAND.CURRENCY_RUN],
		Time.get_ticks_msec(), 1200)
	return false

func _on_shop_btn_down(ttype: String) -> void:
	# Arm on press so a drag can track the ghost. enter_placement() toggles off
	# when the same type is already armed, and a click also emits pressed, so
	# calling it from both signals cancelled every shop click. A repeat press
	# is remembered and cancelled by pressed instead.
	if not _shop_affordable(ttype):
		_shop_repeat_click = false
		return
	if view_state.placement_active and view_state.placement_tower_type == ttype:
		_shop_repeat_click = true
		return
	_shop_repeat_click = false
	view_state.enter_placement(ttype)
	view_state.placement_ghost_pos = Vector2(_MAPS.WIDTH * 0.5, _MAPS.HEIGHT * 0.5)
	view_state.placement_ghost_valid = false

func _on_shop_pressed(ttype: String) -> void:
	# Clean click (release still over the button). Keyboard accept reaches here
	# without button_down, so it still has to arm placement itself.
	if not _shop_affordable(ttype):
		_shop_repeat_click = false
		return
	if _shop_repeat_click:
		_shop_repeat_click = false
		view_state.exit_placement()
		view_state.show_toast("Placement cancelled.", Time.get_ticks_msec(), 700)
		return
	if not view_state.placement_active or view_state.placement_tower_type != ttype:
		view_state.enter_placement(ttype)
		view_state.placement_ghost_pos = Vector2(_MAPS.WIDTH * 0.5, _MAPS.HEIGHT * 0.5)
		view_state.placement_ghost_valid = false
	var mode_text: String = "Tap the map to place." if view_state.placement_mode == "drop" else "Drag or tap the map to place."
	view_state.show_toast(mode_text, Time.get_ticks_msec(), 1000)

func _on_target_pressed() -> void:
	if view_state.selected_tower_id >= 0:
		_dispatch({"type": "cycle_target_mode", "tower_id": view_state.selected_tower_id},
				  Time.get_ticks_msec())

func _on_confirm_placement_pressed() -> void:
	if not view_state.has_pending_placement() or not view_state.pending_placement_valid:
		return
	var action := {
		"type": "place_tower",
		"tower_type": view_state.pending_placement_type,
		"pos": view_state.pending_placement_pos,
	}
	view_state.clear_pending_placement()
	_dispatch(action, Time.get_ticks_msec())

func _on_cancel_placement_pressed() -> void:
	view_state.clear_pending_placement()
	view_state.show_toast("Placement cancelled.", Time.get_ticks_msec(), 700)

# A promotion preview is unpaid UI state. Clear it in both owners before a
# snapshot so strict checkpoint validation can still reject unresolved builds.
func _discard_promotion_preview() -> void:
	for tower: Tower in game_state.towers:
		if tower.tracker.has_pending_promotion():
			game_state.apply_action({"type":"cancel_promotion","tower_id":tower.id}, Time.get_ticks_msec())
	view_state.promotion_pending = false

func _on_close_panel_pressed() -> void:
	_discard_promotion_preview()
	view_state.deselect_tower()
	_dpad_return_focus()

func _on_info_pressed() -> void:
	if _details.is_open():
		_details.close(game_state)
		return
	var sel_id: int = view_state.selected_tower_id
	if sel_id < 0: return
	var tower := game_state.get_tower_by_id(sel_id)
	if tower == null: return
	_details.open(tower, game_state)

func _on_promotion_confirm_pressed() -> void:
	if view_state.selected_tower_id >= 0:
		_dispatch({"type": "confirm_promotion", "tower_id": view_state.selected_tower_id},
				  Time.get_ticks_msec())

func _on_promotion_cancel_pressed() -> void:
	if view_state.selected_tower_id >= 0:
		_dispatch({"type": "cancel_promotion", "tower_id": view_state.selected_tower_id},
				  Time.get_ticks_msec())

func _restart_current_run() -> void:
	if Progression.has_pending_run():
		view_state.show_toast("Resume this run or retry saving before restarting.", Time.get_ticks_msec(), 1800)
		return
	if not game_state.exercise.is_empty():
		if Progression.lab.queue(Progression.lab.origin,game_state.exercise):
			set_process(false)
			_fade_to_scene("res://scenes/GameScreen.tscn")
		return
	Progression.lab.reset()
	_preview_wave = -1
	_protocols_offered_waves.clear()
	if _protocol_modal != null and _protocol_modal.is_open():
		_protocol_modal.modal.visible = false
	if _plan_ctrl != null:
		_plan_ctrl.exit_mode()
	renderer.plan_entries = []
	var map_id: int = game_state.map_id
	var map_data: Dictionary = _MAPS.MAPS[map_id]
	var run_config: Dictionary = Progression.fresh_config()

	view_state = ViewState.new()
	_configure_view()
	_before_boss = 0.
	input_ctrl.view_state = view_state

	# Break the old simulation graph's circular references before replacing it.
	if game_state != null:
		game_state.dispose()
	game_state = GameState.new(map_data["path"], run_config, map_id)
	_RUN_SETUP.apply_variant_stats(game_state)
	_RUN_SETUP.place_starting_tower(game_state, run_config)
	input_ctrl.game_state = game_state
	renderer.game_state = game_state
	renderer.view_state = view_state
	renderer.rebuild_path_for_map(map_data["path"])

	_prev_lives = game_state.lives
	_integrity_max = game_state.starting_capacity
	_prev_wave = game_state.wave
	_was_in_wave = false
	_prev_kills = game_state.stat_enemies_killed
	_hud_rects_ready = false
	if _onboarding != null:
		_onboarding.maybe_start(not str(game_state._run_config.get("story_mission_id", "")).is_empty(), not game_state.exercise.is_empty())
	set_process(true)
	view_state.show_toast("Game restarted.", Time.get_ticks_msec(), 900)

func _fade_to_scene(path: String) -> void:
	UI.go(self, path)

# ---------------------------------------------------------------------------
# Run end — record to Progression and go to EndScreen
# ---------------------------------------------------------------------------

func _update_virtual_cursor(now_ms: int) -> void:
	if _virtual_cursor == null: return
	
	var is_remote := not Input.get_connected_joypads().is_empty() or Input.is_action_pressed("ui_up") or Input.is_action_pressed("ui_down") or Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right")
	
	if view_state.placement_active and is_remote:
		_virtual_cursor.visible = true
		var move := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		var settings := Progression.get_settings()
		var sensitivity: float = settings.get("cursor_sensitivity", 1.0)
		var use_accel: bool = settings.get("cursor_acceleration", true)
		
		if move.length() > 0.1:
			_cursor_accel_time += get_process_delta_time()
			var accel_mult := 1.0
			if use_accel:
				# Logarithmic acceleration curve: starts at 1x, ramps to 2.5x over 1.2 seconds
				accel_mult = 1.0 + (log(_cursor_accel_time + 1.0) * 1.8)
			
			var base_speed := 450.0 * sensitivity
			var speed := base_speed * accel_mult * (2.0 if Input.is_action_pressed("ui_select") else 1.0)
			
			view_state.placement_ghost_pos += move * speed * get_process_delta_time()
			# Clamp to map
			view_state.placement_ghost_pos.x = clampf(view_state.placement_ghost_pos.x, 0, _MAPS.WIDTH)
			view_state.placement_ghost_pos.y = clampf(view_state.placement_ghost_pos.y, 0, _MAPS.HEIGHT)
		else:
			_cursor_accel_time = 0.0
		
		_virtual_cursor.position = view_state.placement_ghost_pos
		
		if Input.is_action_just_pressed("ui_accept"):
			_on_confirm_placement()
	else:
		_virtual_cursor.visible = false

func _sandbox_report() -> Array:
	var rows := []
	for tower in game_state.towers:
		rows.append({"name": tower.tower_name, "damage": tower.damage_done, "cost": tower.spent_gold})
	rows.sort_custom(func(a,b): return a.damage > b.damage)
	return rows

func _on_run_ended() -> void:
	set_process(false)
	_discard_promotion_preview()
	Progression.lab.finish(game_state)
	if not game_state.exercise.is_empty():
		var result: Dictionary = Progression.lab.outcome
		var compare: Dictionary = {}
		if game_state.exercise == "Practice" and not Progression.lab.original_outcome.is_empty():
			compare = Progression.lab.compare_outcomes(Progression.lab.original_outcome, result)
		Progression.pending_end_stats = {"lab":game_state.exercise,"map_id":game_state.map_id,
			"mode":game_state.mode,"waves":int(result.cleared),"goal":result.wave,
			"won":result.cleared,"lives":game_state.lives,"credits_left":game_state.gold,
			"enemies_killed":result.kills,"towers_placed":game_state.towers.size(),
			"perfect_waves":int(result.cleared and result.leaks.is_empty()),"gold_earned":result.earned,
			"breach_compare": compare, "run_insights": _INSIGHTS.analyze(game_state, Progression.lab.opening_by_type),
			"sandbox_damage": _sandbox_report() if game_state.exercise == "Sandbox" else []}
		get_tree().change_scene_to_file("res://scenes/EndScreen.tscn")
		return
	if game_state.game_state == "won":
		JuiceManager.play(JuiceManager.SFX.WIN)
	else:
		JuiceManager.play(JuiceManager.SFX.GAME_OVER)
	var run_result = Progression.record_run(game_state, game_state.map_id)
	var save_failed: bool = run_result is Dictionary and bool(run_result.get("save_failed", false))
	# Only a committed profile may be treated as recorded. A failed write stays
	# retryable and must not be described as banked.
	_run_recorded = not save_failed
	var rp: int = run_result.get("rp", 0) if run_result is Dictionary else int(run_result)
	var story_id: String = str(game_state._run_config.get("story_mission_id", ""))
	var story_ok: bool = false
	var story_bonus: int = int(run_result.get("story_bonus_shards", 0)) if run_result is Dictionary else 0
	var story_obj: String = ""
	var story_debrief := ""
	var story_next_id: String = ""
	if not story_id.is_empty():
		Progression.pending_story_mission_id = ""
		var all_m := _STORY.all_missions()
		for mi in all_m.size():
			var m: Dictionary = all_m[mi]
			if str(m.id) == story_id:
				story_obj = str(m.objective)
				story_debrief = str(m.get("debrief", ""))
				story_ok = _STORY.mission_complete(m, game_state.stat_waves_survived, game_state.lives, game_state.game_state == "won")
				if mi + 1 < all_m.size():
					story_next_id = str(all_m[mi + 1].id)
				break
	Progression.pending_end_stats = {
		"rp_earned":               rp + story_bonus,
		"run_insights":            _INSIGHTS.analyze(game_state),
		"story_mission_id":        story_id,
		"story_complete":          story_ok,
		"story_bonus_shards":      story_bonus,
		"story_objective":         story_obj,
		"story_debrief":           story_debrief,
		"story_next_id":           story_next_id,
		"waves":                   game_state.stat_waves_survived,
		"goal":                    game_state.goal,
		"endless":                 game_state.endless,
		"mode":                    game_state.mode,
		"run_id":                  game_state.run_id,
		"perfect_waves":           game_state.stat_perfect_waves,
		"lives":                   game_state.lives,
		"won":                     game_state.game_state == "won",
		"map_id":                  game_state.map_id,
		"towers_placed":           game_state.stat_towers_placed,
		"enemies_killed":          game_state.stat_enemies_killed,
		"gold_earned":             game_state.stat_gold_earned,
		"economy":                 game_state.economy_summary(),
		"credits_left":            game_state.gold,
		"newly_unlocked_variants": run_result.get("newly_unlocked_variants", []) if run_result is Dictionary else [],
		"milestone_deltas":        run_result.get("milestone_deltas", []) if run_result is Dictionary else [],
		"save_failed":             save_failed,
		"persisted":               not save_failed,
	}
	get_tree().change_scene_to_file("res://scenes/EndScreen.tscn")
