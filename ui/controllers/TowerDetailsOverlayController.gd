class_name TowerDetailsOverlayController
extends RefCounted

# Owns the "i" tower-details overlay: dim backdrop, styled panel, per-path cards,
# and the auto-pause bookkeeping. Extracted from GameScreen.gd (behavior-preserving).
# The owning screen reads `overlay` so modal z-order raising keeps working on the
# same node, and routes explicit closes through close(game_state) so the live
# simulation instance is used even if the run was restarted mid-session.

const _UP   := preload("res://data/upgrade_paths.gd")
const _MAPS := preload("res://data/maps.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")
const Deck := preload("res://ui/ArcanaDeck.gd")
var close_btn: Button
var _return_to: Control

## Injected by owner: Callable() -> GameState returning the live run state.
var resolve_game_state: Callable = Callable()
## Injected by owner: Callable() raising visible modal controls above the HUD.
var raise_to_top: Callable = Callable()

var overlay: PanelContainer = null
var _auto_paused: bool = false
var _hud_layer: CanvasLayer = null

func _init(hud_layer: CanvasLayer) -> void:
	_hud_layer = hud_layer

func is_open() -> bool:
	return overlay != null

func open(tower: Tower, game_state: GameState) -> void:
	close(game_state)

	# Auto-pause if the setting is enabled and the game is not already paused
	if Progression.get_settings().get("pause_on_tower_info", true) and not game_state.paused:
		game_state.paused = true
		_auto_paused = true

	_return_to = _hud_layer.get_viewport().gui_get_focus_owner()

	# Z values mirror GameScreen._Z_OVERLAY_BACKDROP / _Z_OVERLAY
	var z_backdrop: int = 110
	var z_overlay: int = 120

	# Dim backdrop — click anywhere on it to dismiss
	var backdrop := ColorRect.new()
	backdrop.color = Color("020914a6")
	backdrop.z_index = z_backdrop
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_close_via_resolver()
	)
	_hud_layer.add_child(backdrop)

	overlay = PanelContainer.new()
	overlay.z_index = z_overlay
	UI.modal(overlay, 12)
	overlay.set_meta("backdrop", backdrop)
	_hud_layer.add_child(overlay)
	if raise_to_top.is_valid():
		raise_to_top.call()

	# Keep the close button and defender identity visible when scrolling.
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	overlay.add_child(body)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	body.add_child(header)
	var portrait := Deck.stencil(Deck.HEADS[tower.ttype])
	portrait.custom_minimum_size = Vector2(44,44)
	header.add_child(portrait)
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(labels)
	var caption := UI.section("UPGRADE PATHS")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	labels.add_child(caption)
	var title := UI.label(tower.tower_name, 18, UI.ICE, true, true)
	title.size.x = 170
	labels.add_child(title)
	close_btn = UI.button("×", _close_via_resolver, "nav", 24)
	close_btn.custom_minimum_size.x = 48
	close_btn.tooltip_text = "Close upgrade paths"
	header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	UI.list(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var stats := BrandCopy.tower_stats(tower.get_effective_damage(game_state.sim_now()),
		tower.effective_cooldown(), tower.effective_range())
	list.add_child(UI.label(stats, 14, UI.BODY, true, true))
	var focus_order := [close_btn]
	for path in _MAPS.PATH_KEYS:
		var card := _path_card(tower, path)
		list.add_child(card)
		focus_order.append(card)
	FocusManager.setup_dpad_neighbors(focus_order, true)
	reflow()
	close_btn.grab_focus()

func reflow() -> void:
	if overlay == null:
		return
	var vp := Layout.viewport_size(_hud_layer)
	Layout.apply_modal(overlay, Layout.modal_rect(vp, Vector2(692, 640), _hud_layer))

func _path_card(tower: Tower, path: String) -> PanelContainer:
	var data := _UP.get_path_data(tower.ttype, path)
	var level: int = tower.tracker.path_levels[path]
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.focus_mode = Control.FOCUS_ALL
	card.add_theme_stylebox_override("panel", UI.plate(UI.SURFACE, UI.EDGE, 1, 10))
	card.focus_entered.connect(_highlight.bind(card, UI.CYAN))
	card.focus_exited.connect(_highlight.bind(card, UI.EDGE))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	card.add_child(rows)
	var top := HBoxContainer.new()
	rows.add_child(top)
	var name := UI.label(path + "  ·  " + data["name"], 16, UI.ICE, true, true)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name)
	top.add_child(UI.label("%d / 5" % level, 14, UI.MINT if level else UI.DIM, true))
	rows.add_child(UI.label(data["desc"], 14, UI.BODY, false, true))
	var status := "Maximum level"
	if level < 5:
		var last: float = data["tiers"][level-1] if level else 1.0
		var power := roundi((float(data["tiers"][level])-last)*100)
		status = "Next  +%d%% power  ·  %d Credits" % [power, tower.path_upgrade_cost(path)]
		if not tower.tracker.can_attempt_upgrade(path):
			status = "Path locked"
	rows.add_child(UI.label(status, 14, UI.MINT if level == 5 else UI.SUN, true, true))
	return card

func _highlight(card: Control, edge: Color) -> void:
	card.add_theme_stylebox_override("panel", UI.plate(UI.SURFACE, edge, 1, 10))

func close(game_state: GameState) -> void:
	if overlay == null:
		return
	if overlay.has_meta("backdrop"):
		var bd: Node = overlay.get_meta("backdrop")
		if is_instance_valid(bd):
			bd.queue_free()
	overlay.queue_free()
	overlay = null
	close_btn = null
	if is_instance_valid(_return_to) and _return_to.is_visible_in_tree():
		_return_to.grab_focus()
	_return_to = null
	if _auto_paused:
		_auto_paused = false
		game_state.paused = false

func _close_via_resolver() -> void:
	if resolve_game_state.is_valid():
		close(resolve_game_state.call())
