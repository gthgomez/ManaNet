extends VBoxContainer
## Browse actual pairs by defender. Selecting a partner pivots the guide
## to that defender, so longer chains can be planned without leaving the page.

const UI := preload("res://ui/theme/MenuTheme.gd")
const Deck := preload("res://ui/ArcanaDeck.gd")
const Towers := preload("res://data/tower_types.gd")
const Links := preload("res://simulation/core/ManaNetwork.gd")

var toggle := UI.button("", _toggle, "quiet", 14)
var previous := UI.button("‹", _step.bind(-1), "nav", 22)
var following := UI.button("›", _step.bind(1), "nav", 22)
var selected := UI.label("", 15, UI.ICE, true, true)
var recipes := VBoxContainer.new()
var current := "frost"

signal setting_changed(message: String, failed: bool)

func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var controls := HBoxContainer.new()
	add_child(controls)
	previous.custom_minimum_size.x = 48
	previous.accessibility_name = "Previous defender"
	following.custom_minimum_size.x = 48
	following.accessibility_name = "Next defender"
	selected.size_flags_horizontal = SIZE_EXPAND_FILL
	selected.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	selected.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(previous)
	controls.add_child(selected)
	controls.add_child(following)
	controls.add_child(toggle)
	FocusManager.setup_dpad_neighbors([previous, following, toggle], false)
	_sync_setting()
	recipes.add_theme_constant_override("separation", 6)
	add_child(recipes)
	_show_defender(current)

func _sync_setting() -> void:
	var enabled := bool(Progression.get_settings().mana_network_enabled)
	toggle.text = "Network  ·  On" if enabled else "Network  ·  Off"
	toggle.accessibility_name = "Mana Network for new runs, " + ("enabled" if enabled else "disabled")
	UI.style(toggle, "on" if enabled else "quiet", 14)

func _toggle() -> void:
	var enable := not bool(Progression.get_settings().mana_network_enabled)
	if not Progression.set_setting("mana_network_enabled", enable):
		setting_changed.emit("Could not save the Mana Network setting.", true)
		return
	_sync_setting()
	setting_changed.emit("Mana Network %s for new runs." % ("enabled" if enable else "disabled"), false)

func _step(delta: int) -> void:
	var roster := Towers.TOWER_TYPES_LIST
	_show_defender(roster[posmod(roster.find(current) + delta, roster.size())])

func _show_defender(kind: String) -> void:
	current = kind
	var title: String = Towers.TOWER_TYPES[kind].name
	selected.text = title
	for child in recipes.get_children():
		recipes.remove_child(child)
		child.queue_free()
	var order := [previous]
	for partner in Towers.TOWER_TYPES_LIST:
		var pair := Links.describe_pair(kind, partner)
		if pair.is_empty():
			continue
		order.append(_recipe(partner, pair))
	FocusManager.setup_dpad_neighbors(order)
	for btn in [following, toggle]:
		btn.focus_neighbor_bottom = order[1].get_path() if order.size() > 1 else NodePath("")

func _recipe(partner: String, pair: Dictionary) -> Button:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation", 9)
	var plate := PanelContainer.new()
	plate.mouse_filter = MOUSE_FILTER_PASS
	plate.add_theme_stylebox_override("panel", UI.plate(UI.SURFACE, UI.EDGE, 1, 8))
	recipes.add_child(plate)
	plate.add_child(row)
	var icon := Deck.tower_icon(partner)
	icon.custom_minimum_size = Vector2(48, 48)
	row.add_child(icon)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(copy)
	var cost := int(Towers.TOWER_TYPES[current].cost) + int(Towers.TOWER_TYPES[partner].cost)
	var partner_name: String = Towers.TOWER_TYPES[partner].name
	copy.add_child(UI.label("+ %s    /    %s" % [partner_name, pair.name], 15, UI.MINT, true, true))
	copy.add_child(UI.label(pair.desc, 14, UI.ICE, false, true))
	copy.add_child(UI.label("Pair base cost   ·   %d Credits" % cost, 13, UI.DIM, false, true))
	var explore := UI.button("Explore", _pivot.bind(partner), "nav", 14)
	explore.custom_minimum_size.x = 78
	explore.size_flags_vertical = SIZE_SHRINK_CENTER
	explore.accessibility_name = "%s. %s Explore links for %s" % [pair.name, pair.desc, partner_name]
	row.add_child(explore)
	return explore

func _pivot(partner: String) -> void:
	previous.grab_focus()
	_show_defender(partner)
