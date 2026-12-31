class_name TowerDetailsOverlayController
extends RefCounted

# Owns the "i" tower-details overlay: dim backdrop, styled panel, per-path cards,
# and the auto-pause bookkeeping. Extracted from GameScreen.gd (behavior-preserving).
# The owning screen reads `overlay` so modal z-order raising keeps working on the
# same node, and routes explicit closes through close(game_state) so the live
# simulation instance is used even if the run was restarted mid-session.

const Guide := preload("res://ui/TowerGuide.gd")
const _UP   := preload("res://data/upgrade_paths.gd")
const _MAPS := preload("res://data/maps.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")
const Deck := preload("res://ui/ArcanaDeck.gd")
var buy_path: Callable
var _purchases := {}
var _tier_text: Label
var _demo: Control
var _overview := ""
var _expanded := ""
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
	body.add_theme_constant_override("separation", 3)
	overlay.add_child(body)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	body.add_child(header)
	var portrait := Deck.tower_icon(tower.ttype)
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
	close_btn.custom_minimum_size = Vector2(64, 56)
	close_btn.tooltip_text = "Close upgrade paths"
	header.add_child(close_btn)

	var roomy := Layout.viewport_size(_hud_layer).y >= 500
	var focus_order := [close_btn]
	for path in _MAPS.PATH_KEYS:
		var row := HBoxContainer.new()
		body.add_child(row)
		var data := _UP.get_path_data(tower.ttype, path)
		var level: int = tower.tracker.path_levels[path]
		var emblem := preload("res://ui/widgets/TierBadge.gd").new()
		emblem.set_tier(tower.ttype,path,mini(5,level+1))
		var tier := "%d to %d" % [level, level + 1] if level < 5 else "MAX"
		var is_locked := not tower.tracker.can_attempt_upgrade(path) and level < 5
		var state_tag := "LOCKED" if is_locked else tier
		var summary := "%s  [%s]  ·  %s\n%s" % [data.name, state_tag, Guide.title(tower, path, mini(5, level + 1)), _UP.change(tower, path).replace("→", "to")]
		var expand := UI.button(summary, _expand.bind(tower, path), "quiet" if is_locked else "nav", 17 if roomy else 13)
		expand.custom_minimum_size.y = 72 if roomy else 48
		expand.alignment = HORIZONTAL_ALIGNMENT_LEFT
		expand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		expand.clip_text = true
		row.add_child(expand)
		row.add_child(emblem)
		var buy := UI.button("", _buy.bind(path), "gold", 14)
		buy.custom_minimum_size.x = 182 if roomy else 152
		buy.add_theme_font_size_override("font_size", 17 if roomy else 14)
		row.add_child(buy)
		_purchases[path] = buy
		focus_order.append_array([expand, buy])
	refresh_prices(tower, game_state.gold)
	var scroll := ScrollContainer.new()
	UI.list(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_overview = "Select a path to compare tiers\n" + Guide.NOTES[tower.ttype] + "\n" + Guide.report(tower)
	_tier_text = UI.label(_overview, 18 if roomy else 15, UI.BODY, false, true)
	_tier_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var preview := VBoxContainer.new()
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(preview)
	_demo = preload("res://ui/widgets/TowerDemo.gd").new()
	_demo.custom_minimum_size = Vector2(132, 55)
	_demo.set_process(false)
	_demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo.hide()
	preview.add_child(_tier_text)
	header.add_child(_demo)
	header.move_child(_demo, close_btn.get_index())
	FocusManager.setup_dpad_neighbors(focus_order, true)
	reflow()
	close_btn.grab_focus()

func refresh_prices(tower: Tower, credits: int) -> void:
	for path in _purchases:
		var button: Button = _purchases[path]
		var reason := _UP.restriction(tower, path)
		# Disabling an affordable button mid-press cancels its release.
		if reason != "":
			button.disabled = true
			button.text = reason
			continue
		var price := tower.path_upgrade_cost(path)
		button.disabled = credits < price
		button.text = "%d Credits\nNeed %d more" % [price, price - credits] if button.disabled else "Buy · %d Credits" % price

func _expand(tower: Tower, path: String) -> void:
	_expanded = "" if _expanded == path else path
	if _expanded == "":
		_tier_text.text = _overview
		_demo.hide()
		_demo.set_process(false)
		return
	var projected := tower.preview_copy()
	var allowed := tower.tracker.can_attempt_upgrade(path)
	if allowed:
		projected.tracker.path_levels[path] += 1
	# The visual is illustrative, while the adjacent stats use the real build.
	_tier_text.text = Guide.detail(tower, path)
	if not allowed:
		_tier_text.text = _UP.restriction(tower, path) + "  /  Current build  /  " + Guide.stats(projected) + "\n" + _tier_text.text
	_demo.show_build(projected, not Progression.get_settings().get("reduce_motion",false))
	_demo.visible = Layout.viewport_size(_hud_layer).x >= 520.
	(_tier_text.get_parent().get_parent() as ScrollContainer).scroll_vertical = 0

func _buy(path: String) -> void:
	if buy_path.is_valid() and resolve_game_state.is_valid():
		close(resolve_game_state.call())
		buy_path.call(path)

func reflow() -> void:
	if overlay == null:
		return
	var vp := Layout.viewport_size(_hud_layer)
	Layout.apply_modal(overlay, Layout.modal_rect(vp, Vector2(840, 640), _hud_layer))

func close(game_state: GameState) -> void:
	if overlay == null:
		return
	if overlay.has_meta("backdrop"):
		var bd: Node = overlay.get_meta("backdrop")
		if is_instance_valid(bd):
			bd.queue_free()
	_purchases.clear()
	_expanded = ""
	_tier_text = null
	_demo = null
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
