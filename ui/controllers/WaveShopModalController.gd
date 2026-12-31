class_name WaveShopModalController
extends RefCounted

# Owns the between-wave shop modal: chrome build, card grid, layout metrics,
# and dpad focus wiring. Extracted from GameScreen.gd (behavior-preserving).
# The owning screen keeps a reference to `modal` so z-order raising, ui_cancel
# handling, and responsive re-layout continue to operate on the same node.

signal card_picked(card_id: String, now_ms: int)
signal skipped(now_ms: int)

const _LAYOUT := preload("res://ui/layout/ResponsiveLayout.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const _BRAND := preload("res://ui/theme/BrandCopy.gd")

var modal := PanelContainer.new()
var scroll := ScrollContainer.new()
var desired_size := Vector2.ZERO
var _card_btns: Array = []
var _skip_btn: Button
var _grid := GridContainer.new()
var _stack := VBoxContainer.new()
var _heading: Label
var _hint: Label
var _cards: Array = []

func _init(hud_layer: CanvasLayer) -> void:
	modal.visible = false
	modal.z_index = 100
	hud_layer.add_child(modal)
	modal.add_child(_stack)
	_heading = UI.label("", 20, UI.ICE, true, true)
	_hint = UI.label("", 15, UI.BODY, false, true)
	for line in [_heading, _hint]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_stack.add_child(line)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.list(scroll)
	_stack.add_child(scroll)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)
	_skip_btn = UI.button("", _skip, "quiet", 15)
	_stack.add_child(_skip_btn)

func is_open() -> bool:
	return modal.visible

func _skip() -> void:
	skipped.emit(Time.get_ticks_msec())

func _choose(id: String) -> void:
	card_picked.emit(id, Time.get_ticks_msec())

## The run owns the offers. Resizing only changes the layout of the existing controls.
func show_shop(wave: int, offers: Array, _now_ms: int, host: Node, boss_name := "", state: GameState = null) -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_card_btns.clear()
	_cards.clear()
	var boss := not boss_name.is_empty() or _BRAND.BOSS_NAMES.has(wave)
	_heading.text = _BRAND.wave_shop_header(wave, boss) if boss_name.is_empty() else "BOSS INCOMING  /  %d  /  %s" % [wave, boss_name.to_upper()]
	_heading.add_theme_color_override("font_color", UI.SUN if boss else UI.ICE)
	_hint.text = _BRAND.boss_briefing(wave) if boss else _BRAND.wave_briefing(wave)
	if state != null:
		if boss:
			_hint.text = "%s  ·  %d Credits" % [_BRAND.boss_briefing(wave), state.gold]
		else:
			var unit: Array = GameState.Director.ROSTER[state.featured()]
			_hint.text = "%s  /  %s  ·  %d Credits" % [unit[0], unit[1], state.gold]
	_skip_btn.text = _BRAND.skip_bonus_start_wave(wave)
	var recommendation := state.recommended_patch() if state != null else {}
	for offer in offers:
		var option: Dictionary = offer.duplicate()
		if option.id == recommendation.get("id", ""):
			option.recommendation = recommendation.reason
		if state != null:
			option.desc = preload("res://ui/controllers/PatchCopy.gd").describe(state,offer)
		_add_card(option)
	reflow(host)
	scroll.scroll_vertical = 0

func _add_card(offer: Dictionary) -> void:
	var plate := PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_PASS
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.add_child(plate)
	var stack := VBoxContainer.new()
	plate.add_child(stack)
	var tag := str(offer["tag"])
	var accent := _tag_color(tag)
	var category := UI.section("SUGGESTED" if offer.has("recommendation") else tag.to_upper(), accent)
	category.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	stack.add_child(category)
	var name := UI.label(offer["label"], 18, UI.ICE, true, true)
	stack.add_child(name)
	var desc := UI.label(offer["desc"], 15, UI.BODY, false, true)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(desc)
	var action := UI.button("Apply Patch", _choose.bind(offer["id"]), "gold", 15)
	action.tooltip_text = offer["label"] + (" · " + str(offer.recommendation) if offer.has("recommendation") else "")
	stack.add_child(action)
	_card_btns.append(action)
	_cards.append({"plate":plate, "stack":stack, "tag":category, "label":name, "desc":desc, "accent":accent})

func reflow(host: Node) -> void:
	var viewport := _LAYOUT.viewport_size(host)
	desired_size = _LAYOUT.wave_shop_desired_size(viewport, host)
	_grid.columns = _LAYOUT.wave_shop_card_columns(viewport)
	var short := desired_size.y < 380
	var compact := short or (_grid.columns == 3 and desired_size.x < 730)
	var pad := 7 if short else 14
	UI.modal(modal, pad)
	# Give wrapped labels their actual line width before PanelContainer asks
	# for their minimum height. A zero-width label measures one letter per line.
	for line in [_heading, _hint]:
		line.size.x = desired_size.x - 2 * pad
		line.max_lines_visible = 3
	_stack.add_theme_constant_override("separation", 4 if short else 9)
	_heading.add_theme_font_size_override("font_size", 15 if short else 20)
	_hint.add_theme_font_size_override("font_size", 12 if short else 15)
	_skip_btn.add_theme_font_size_override("font_size", 13 if desired_size.x < 400 else 15)
	for card in _cards:
		var accent: Color = card.accent
		card.plate.add_theme_stylebox_override("panel",
			UI.plate(UI.SURFACE, UI.EDGE.lerp(accent,.28), 1, 6 if compact else 12))
		card.stack.add_theme_constant_override("separation", 2 if short else 6)
		card.tag.add_theme_font_size_override("font_size", 11 if short else 12)
		card.label.add_theme_font_size_override("font_size", 14 if short else (16 if compact else 18))
		card.desc.add_theme_font_size_override("font_size", 12 if short else (14 if compact else 15))

	# Reset both axes when the device rotates with a card focused.
	var vertical := _grid.columns == 1
	for btn in _card_btns:
		for direction in ["left", "right", "top", "bottom"]:
			FocusManager.set_neighbor(btn, direction, btn)
		FocusManager.set_neighbor(btn, "bottom", _skip_btn)
	FocusManager.setup_dpad_neighbors(_card_btns, vertical)
	if not _card_btns.is_empty():
		FocusManager.set_neighbor(_card_btns.back(), "bottom", _skip_btn)
		FocusManager.set_neighbor(_skip_btn, "top", _card_btns.back() if vertical else _card_btns[0])
		if modal.visible:
			_reveal_after_layout()

func _reveal_after_layout() -> void:
	# The new card heights and scrollbar range settle after nested containers
	# sort. A deferred call in the resize callback still sees the old range.
	await modal.get_tree().process_frame
	if not is_instance_valid(modal) or not modal.is_visible_in_tree():
		return
	var focus := modal.get_viewport().gui_get_focus_owner()
	if focus in _card_btns:
		scroll.ensure_control_visible(focus)

func finish_open() -> void:
	if _card_btns.is_empty():
		_skip_btn.grab_focus()
	else:
		_card_btns[0].grab_focus()

func _tag_color(tag: String) -> Color:
	match tag:
		"economy": return UI.SUN
		"combat": return UI.ROSE
		"control": return UI.CYAN
		"survival": return UI.MINT
		"permanent": return Color("c5b6ff")
	return UI.BODY
