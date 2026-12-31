extends Control
class_name CyberDeckScreen

const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")
const Towers := preload("res://data/tower_types.gd")
const Explorer := preload("res://ui/MapExplorerData.gd")
const Mastery := preload("res://ui/DefenderProgress.gd")
const Recipes := preload("res://ui/widgets/NetworkRecipes.gd")
const TABS := {"shop":"Starters","perks":"Upgrades","mods":"Challenges","variants":"Variants","links":"Links"}
const SHORT_TABS := {"shop":"Start","perks":"Perks","mods":"Mods","variants":"Variants","links":"Links"}
const HELP := {
	"shop":"Equip one free defender at the start of each run.",
	"perks":"Permanent bonuses use the highest tier owned.",
	"mods":"Select up to two compatible challenges on the map.",
	"variants":"Earn variants in battle. Equip one per defender.",
}
const ROLES := {
	"archer":"Fires quickly at single targets. Good for breaking shields.",
	"frost":"Slows enemies so nearby defenders can fire again. Detects stealth.",
	"mage":"Hits hard at short range. Upgrade for splash damage against groups.",
	"lightning":"Strikes rapidly and detects hidden enemies.",
	"sniper":"Covers distant lanes and spots hidden enemies.",
	"cannon":"Fires heavy shells. Upgrade for splash damage or a stun.",
	"conduit":"Network hub that pulses multiple enemies and accelerates nearby defenders.",
	"prism":"Detects stealth and splits a refracting beam across nearby targets.",
	"foundry":"Launches long-range homing micro-drones to finish escaping packs.",
	"entropy":"Gravity vortex that chills and exposes clusters to bonus damage.",
	"chrono":"Temporal detector that rewinds ground threats and disrupts abilities.",
	"firewall":"Thermal barrier emitting burn DoT, splash and armor melt.",
}
const CHALLENGES := {
	"mod_iron_economy":"Start with 50 fewer Credits and no selling. Earn 15% more per kill.",
	"mod_glass_cannon":"-2 starting Integrity (min 1). Plasma and Rail deal 18% more damage. Wave payouts rise 30%.",
	"mod_blitz":"No Cryo. Enemies move 25% faster. Tesla deals 35% more damage and kills pay 20% more.",
	"mod_hardened":"No Plasma. Enemies have 40% more health. Nova and Flux get wider splash. Wave payouts double.",
	"mod_sudden_death":"Start with 1 Integrity and no selling. A single leak ends the run.",
}

@onready var _back_btn: Button = $TopBar/BackBtn
@onready var _rp_lbl: Label = $TopBar/RPLabel
@onready var _tab_bar: HBoxContainer = $TabBar
@onready var _scroll: ScrollContainer = $Scroll
@onready var _content: VBoxContainer = $Scroll/ContentMargin/Content

var _pill: PanelContainer
var _active_tab := ""
var _tab_btns := {}
var _positions := {}
var _cards := {}
var _bonus := UI.button("", _toggle_bonus, "quiet", 15)
var _goal := ProgressBar.new()
var _hint := UI.label("",15,UI.BODY,false,true)
var _find := UI.button("Find", _find_next, "nav", 14)
var _target := {}
var _recipes := Recipes.new()
var _status_timer := Timer.new()
static var _entry_tab := "shop"

static func open_variants(screen: Control) -> void:
	_entry_tab = "variants"
	UI.go(screen, "res://scenes/CyberDeckScreen.tscn")

func _ready() -> void:
	UI.city(self)
	$TopBar.remove_child(_rp_lbl)
	_rp_lbl.add_theme_color_override("font_color",UI.ICE)
	_rp_lbl.add_theme_font_size_override("font_size",18)
	UI.font(_rp_lbl,true)
	_pill = UI.balance_pill(_rp_lbl)
	$TopBar.add_child(_pill)
	UI.header($TopBar,$TopBar/Title,_back_btn,_pill)
	_back_btn.pressed.connect(_on_back)
	FocusManager.back_pressed.connect(_on_back)
	UI.list(_scroll)
	$Scroll/ContentMargin.add_theme_constant_override("margin_left",3)
	$Scroll/ContentMargin.add_theme_constant_override("margin_right",12)
	_tab_bar.add_theme_constant_override("separation",7)
	for group in TABS:
		var tab := UI.button(TABS[group],_show_tab.bind(group))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tab_bar.add_child(tab)
		_tab_btns[group] = tab
		tab.focus_neighbor_top = _back_btn.get_path()
	FocusManager.setup_dpad_neighbors(_tab_btns.values(),false)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.clip_text = true
	add_child(_hint)
	add_child(_find)
	_goal.show_percentage = false
	_goal.mouse_filter = MOUSE_FILTER_IGNORE
	_goal.add_theme_stylebox_override("fill", UI.plate(UI.MINT, UI.MINT, 0, 0))
	_goal.add_theme_stylebox_override("background", UI.plate(Color("263e56"), UI.EDGE, 0, 0))
	add_child(_goal)
	_status_timer.one_shot = true
	_status_timer.timeout.connect(_restore_help)
	add_child(_status_timer)
	_build_catalogue()
	_bonus.custom_minimum_size.y = 64
	_bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(_bonus)
	_recipes.setting_changed.connect(_status)
	_content.add_child(_recipes)
	_content.draw.connect(_draw_circuits)
	_show_tab(_entry_tab)
	_entry_tab = "shop"
	resized.connect(_apply_layout)
	_apply_layout()
	FocusManager.register_initial_focus(_back_btn)

func _apply_layout() -> void:
	var area := Layout.centered_rect(size,Layout.top_margin(size,self),Layout.bottom_margin(size,self),1000,self)
	var w := area.size.x
	var tight := w < 540
	UI.compact_balance(_pill,tight)
	UI.place_header($TopBar,area)
	_tab_bar.add_theme_constant_override("separation", 3 if w < 385 else 7)
	Layout.apply_rect(_tab_bar,Rect2(area.position.x,area.position.y+52,w,48))
	var help_h := 102 if w < 385 else (64 if w < 710 else 56)
	var show_find := _find.visible
	_hint.add_theme_font_size_override("font_size",13 if w < 710 else 15)
	Layout.apply_rect(_hint,Rect2(area.position.x,area.position.y+102,w-(78 if show_find else 0),help_h))
	Layout.apply_rect(_find,Rect2(area.end.x-72,area.position.y+102+(help_h-48)*.5,72,48))
	Layout.apply_rect(_goal,Rect2(area.position.x,area.position.y+102+help_h,w,5))
	var top := 112+help_h
	Layout.apply_rect(_scroll,Rect2(area.position.x,area.position.y+top,w,area.size.y-top))
	for group in TABS:
		var tab: Button = _tab_btns[group]
		tab.text = TABS[group] if not tight else SHORT_TABS[group]
		tab.add_theme_font_size_override("font_size",11 if w < 385 else (13 if tight else 16))
	for card in _cards.values():
		card.icon.visible = not tight
		card.controls.custom_minimum_size.x = 92 if tight else 153
		card.title.add_theme_font_size_override("font_size",15 if tight else 18)
		card.action.add_theme_font_size_override("font_size",12 if tight else 15)
		card.caption.add_theme_font_size_override("font_size",12 if tight else 13)
		card.description.add_theme_font_size_override("font_size",14 if tight else 16)

func _restore_help() -> void:
	var profile := Progression.get_profile()
	var detail := ""
	_target = {}
	if _active_tab == "links":
		var context := "Choose a defender to see its partners. Enable links for new runs."
		var insights: Dictionary = Progression.pending_end_stats.get("run_insights", {})
		if int(insights.get("link_activations", 0)) > 0:
			context = "Top link last run   /   %s   ·   %d activations" % [insights.active_link, insights.link_activations]
		_hint.text = "%s\nBuild within %d units   ·   %d links per defender   ·   Closest pairs first" % [
			context, int(Recipes.Links.LINK_RANGE), Recipes.Links.MAX_LINKS_PER_TOWER]
	elif _active_tab == "variants":
		_target = Mastery.nearest_variant(profile)
		detail = "All variants earned" if _target.is_empty() else "%s   /   %s   ·   %s" % [
			_target.label, _target.tower, _target.remaining]
	else:
		var goal := Explorer.next_unlock_summary(profile, _active_tab)
		if goal.cost == 0:
			goal = Explorer.next_unlock_summary(profile)
		if goal.cost > 0:
			_target = goal
			var status := "Ready" if goal.ready else "Next"
			detail = "%s   /   %s   ·   %d of %d Shards" % [status, _cards[goal.key].title.text, goal.banked, goal.cost]
		else:
			detail = "All Shard upgrades owned"
	if _active_tab != "links":
		_hint.text = _tab_summary() + "\n" + detail
	_goal.visible = not _target.is_empty()
	_find.visible = _goal.visible
	if _goal.visible:
		_goal.value = float(_target.progress) * 100.
		_find.accessibility_name = "Show %s in %s" % [_target.label, TABS[_target.group]]
	_hint.add_theme_color_override("font_color", UI.BODY)
	_apply_layout()

func _tab_summary() -> String:
	var cfg := Progression.get_run_config()
	if _active_tab == "shop" and Towers.TOWER_TYPES.has(cfg.starting_tower_type):
		var starter: String = Towers.TOWER_TYPES[cfg.starting_tower_type].name
		if cfg.starting_tower_type in cfg.disabled_towers:
			return "%s blocked by an active challenge. Equip another starter." % starter
		return "Free starter   /   " + starter
	if _active_tab == "mods" and not cfg.modifier_ids.is_empty():
		var names := PackedStringArray()
		for key in cfg.modifier_ids:
			if _cards.has(key):
				names.append(_cards[key].title.text)
		return "%s    ·    %.1f× Shards on victory" % [" + ".join(names), cfg.rp_mult]
	return HELP[_active_tab]

func _find_next() -> void:
	if _target.is_empty():
		return
	var key: String = _target.key
	_show_tab(_target.group)
	# Let the group restore its saved offset before jumping to the selected item.
	_jump_to.call_deferred(key)

func _jump_to(key: String) -> void:
	await get_tree().process_frame
	var card: Dictionary = _cards[key]
	if card.group != _active_tab:
		return
	var focus: Control = card.panel if card.action.disabled else card.action
	focus.grab_focus()
	_scroll.ensure_control_visible(card.panel)

func _status(message: String, error := false) -> void:
	_hint.text = message
	_hint.add_theme_color_override("font_color",UI.ROSE if error else UI.MINT)
	_status_timer.start(2.7)

func _show_tab(group: String) -> void:
	if _active_tab == group:
		return
	if _active_tab != "":
		_positions[_active_tab] = _scroll.scroll_vertical
	_active_tab = group
	_status_timer.stop()
	for key in TABS:
		UI.style(_tab_btns[key],"selected" if key == group else "quiet",12 if size.x < 540 else 16)
	_recipes.visible = group == "links"
	for card in _cards.values():
		card.panel.visible = card.group == group
	_restore_help()
	_refresh()
	# Wait for the list to measure the new group before restoring its offset.
	_restore_position.call_deferred(group)

func _restore_position(group: String) -> void:
	if group == _active_tab:
		_scroll.scroll_vertical = _positions.get(group,0)

func _build_catalogue() -> void:
	var previous := ""
	for entry in Progression.STARTING_TOWER_CHAIN:
		var kind: String = entry[2]
		if kind == "choice":
			_card("shop",entry[0],"Choose any defender","Starter selection is unavailable in this build.","",entry[1])
		else:
			_card("shop",entry[0],Towers.TOWER_TYPES[kind].name,ROLES[kind],kind,entry[1],previous)
		previous = entry[0]
	for entry in Progression.CONVENIENCE_UPGRADES:
		var key: String = entry[0]
		var prior: String = {"bonus_gold_25":"bonus_gold_10","bonus_life_2":"bonus_life_1"}.get(key,"")
		var desc: String = entry[3]
		if key == "unlock_geomancer":
			desc = "Earn Geomancer by playing Flux Crucible. See Variants for both goals."
		_card("perks",key,entry[2],desc,"mage" if key == "unlock_geomancer" else "",entry[1],prior)
	for entry in Progression.MAP_MODIFIERS:
		var desc := "%s  •  %.1f× Shards on victory" % [CHALLENGES[entry[0]],Progression.MODIFIER_RP_MULT[entry[0]]]
		_card("mods",entry[0],entry[2],desc,"",entry[1])
	for variant in Progression.TOWER_VARIANTS:
		var kind: String = variant.tower_type
		var key: String = variant.variant_key
		var card := _card("variants",key,variant.label,_variant_stats(variant),kind,0)
		var defender := UI.label(Towers.TOWER_TYPES[kind].name,13,UI.CYAN,true,true)
		card.copy.add_child(defender)
		card.copy.move_child(defender,1)
		var profile := Progression.get_profile()
		if not key in profile.unlocked_variants:
			_meter(card.copy,"Placed",profile.tower_use_counts.get(kind,0),variant.use_threshold,UI.CYAN)
			_meter(card.copy,"Kills",profile.tower_kill_counts.get(kind,0),variant.kill_threshold,UI.SUN)

func _variant_stats(variant: Dictionary) -> String:
	var parts := PackedStringArray()
	for key in ["damage","range","cooldown"]:
		var pct := roundi(100. * float(variant.stat_delta.get(key,0)))
		if pct != 0:
			parts.append("%+d%% %s" % [pct,key])
	for key in ["chill_bonus","splash_bonus","armor_ignore"]:
		if variant.has(key):
			var title: String = {"chill_bonus":"chill duration","splash_bonus":"splash radius","armor_ignore":"armor bypass"}[key]
			parts.append("+%d%% %s" % [roundi(100. * variant[key]),title])
	if variant.stat_delta.cost > 0:
		parts.append("+%d Credits to build" % variant.stat_delta.cost)
	return "   •   ".join(parts)

func _portrait(kind: String, key: String) -> TextureRect:
	var view := TextureRect.new()
	view.custom_minimum_size = Vector2(86,77)
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if kind != "":
		var tex := AtlasTexture.new()
		tex.atlas = load("res://assets/arcana/%s.png" % kind)
		tex.region = Rect2(768,768,256,256) if tex.atlas.get_width() > 256 else Rect2(0,0,256,256)
		tex.filter_clip = true
		view.texture = tex
	else:
		var icon := "patch"
		if key.contains("gold"):
			icon = "credits"
		elif key.contains("life"):
			icon = "integrity"
		elif key.begins_with("mod_"):
			icon = "boss_warning"
		view.texture = load("res://assets/sprites/production/ui/%s.svg" % icon)
		view.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	return view

func _card(group: String, key: String, title: String, description: String, kind: String,
		cost: int, prior := "") -> Dictionary:
	var panel := PanelContainer.new()
	panel.resized.connect(_content.queue_redraw)
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel",UI.plate(UI.SURFACE,Color("344d69"),1,10))
	_content.add_child(panel)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation",12)
	panel.add_child(row)
	var icon := _portrait(kind,key)
	row.add_child(icon)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation",3)
	row.add_child(copy)
	var heading := UI.label(title,18,UI.ICE,true,true)
	copy.add_child(heading)
	var detail := UI.label(description,16,UI.BODY,false,true)
	copy.add_child(detail)
	var stats: Label
	if kind != "" and group in ["shop","variants"]:
		stats = UI.label("",15,UI.MINT,true,true)
		copy.add_child(stats)
	var controls := VBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(controls)
	var caption := UI.label("",13,UI.SUN,true,true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_child(caption)
	var action := UI.button("",_activate.bind(key),"quiet",15)
	action.name = key
	action.custom_minimum_size.y = 56
	controls.add_child(action)
	var card := {"panel":panel,"icon":icon,"copy":copy,"group":group,"title":heading,"kind":kind,
		"controls":controls,"caption":caption,"action":action,"cost":cost,"prior":prior,"stats":stats,"description":detail}
	_cards[key] = card
	return card

func _meter(parent: VBoxContainer, text: String, value: int, goal: int, color: Color) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := UI.label("%s %d / %d" % [text,mini(goal,value),goal],13,UI.BODY)
	label.custom_minimum_size.x = 109
	row.add_child(label)
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.max_value = goal
	bar.value = value
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size.y = 7
	bar.add_theme_stylebox_override("background",UI.plate(Color("2b415a"),UI.EDGE,0,0,2))
	bar.add_theme_stylebox_override("fill",UI.plate(color,color,0,0,2))
	row.add_child(bar)

func _draw_circuits() -> void:
	var owned: Array = Progression.get_profile().unlocked
	for card in _cards.values():
		if card.group != _active_tab or card.prior.is_empty():
			continue
		var a: Control = _cards[card.prior].panel
		var b: Control = card.panel
		var p := Vector2(22,a.position.y+a.size.y)
		var q := Vector2(22,b.position.y)
		var tint := UI.MINT if card.prior in owned else UI.EDGE
		_content.draw_polyline(PackedVector2Array([p,Vector2(5,p.y+2),Vector2(5,q.y-2),q]),tint,2.)
		_content.draw_circle((p+q)*.5,3.,tint)

func _toggle_bonus() -> void:
	var enabled := not bool(Progression.get_settings().gold_efficiency_enabled)
	if not Progression.set_setting("gold_efficiency_enabled", enabled):
		_status("Could not save the spending bonus setting.", true)
		return
	_refresh()
	_status("Spending bonus enabled" if enabled else "Spending bonus disabled")

func _refresh() -> void:
	_content.queue_redraw()
	var profile := Progression.get_profile()
	var bank := Progression.get_banked_rp()
	_rp_lbl.text = str(bank)
	var active: Button = _tab_btns[_active_tab]
	var order := [active]
	if _find.visible:
		order.append(_find)
	if _recipes.visible:
		order.append(_recipes.previous)
		_recipes.following.focus_neighbor_top = active.get_path()
		_recipes.toggle.focus_neighbor_top = active.get_path()
	var build: GameState
	if _active_tab in ["shop","variants"]:
		build = GameState.new([],Progression.get_run_config())
		preload("res://ui/controllers/RunSetup.gd").apply_variant_stats(build)
	for key in _cards:
		var card: Dictionary = _cards[key]
		if card.group != _active_tab:
			continue
		if card.stats != null:
			if card.group == "variants":
				for variant in Progression.TOWER_VARIANTS:
					if variant.variant_key == key:
						build._variant_deltas[card.kind] = variant
						break
			var preview := build.preview_tower(card.kind)
			card.stats.text = "%d damage   /   %d range   /   %.2f s" % [
				preview.get_effective_damage(0),roundi(preview.effective_range()),preview.effective_cooldown()*.001]
		var owned: bool = key in profile.unlocked
		var btn: Button = card.action
		var caption: Label = card.caption
		caption.text = BrandCopy.shards_cost(card.cost)
		if card.cost > 0 and not owned and card.cost <= bank:
			caption.text += "  ·  %d left" % (bank-card.cost)
		var style := "quiet"
		var enabled := false
		var replacement: String = {"bonus_gold_10":"bonus_gold_25","bonus_life_1":"bonus_life_2"}.get(key,"")
		if key == "unlock_geomancer":
			caption.text = "Variants"
			btn.text = "Earned" if "mage_geomancer" in profile.unlocked_variants else "Earn in play"
		elif key == "start_choice":
			caption.text = "Owned" if owned else ""
			btn.text = "Unavailable"
		elif card.group == "variants" or (owned and card.group == "shop"):
			var variant: bool = card.group == "variants"
			var equipped: bool = profile.active_variants.get(card.kind,"") == key if variant else profile.active_starting_tower == key
			enabled = key in profile.unlocked_variants if variant else true
			caption.text = ("Equipped" if equipped else "Unlocked") if enabled else "In progress"
			btn.text = ("Unequip" if equipped else "Equip") if enabled else "Locked"
			style = "on" if equipped else "nav"
		elif owned or replacement in profile.unlocked:
			btn.text = "Replaced" if replacement in profile.unlocked else "Owned"
			if card.group == "mods":
				caption.text = "Active" if key in [profile.get("active_modifier", ""), profile.get("active_modifier_2", "")] else "Select Map"
			else:
				caption.text = ""
		elif card.prior != "" and card.prior not in profile.unlocked:
			caption.text = "Requires " + _cards[card.prior].title.text
			btn.text = "%d Shards" % card.cost
		elif card.cost > bank:
			btn.text = "Need %d more" % (card.cost-bank)
		else:
			btn.text = "Buy"
			style = "gold"
			enabled = true
		caption.visible = not caption.text.is_empty()
		btn.disabled = not enabled
		btn.accessibility_name = "%s, %s, %s" % [card.title.text,caption.text,btn.text]
		if btn.get_meta("finish") != style:
			UI.style(btn,style,12 if size.x < 540 else 15)
		var outlined := UI.MINT if style == "on" else (UI.SUN if style == "gold" else UI.EDGE)
		card.panel.add_theme_stylebox_override("panel",UI.plate(UI.SURFACE,outlined,1,10))
		card.panel.focus_mode = FOCUS_NONE if enabled else FOCUS_ALL
		card.panel.accessibility_name = "%s. %s" % [btn.accessibility_name, card.description.text]
		order.append(btn if enabled else card.panel)
	if build != null:
		build.dispose()
	_bonus.visible = _active_tab == "perks"
	if _bonus.visible:
		var bonus_on := bool(Progression.get_settings().gold_efficiency_enabled)
		_bonus.text = "Spending bonus   /   %s\nSpend Credits in battle to earn up to 20 extra Shards." % ("On" if bonus_on else "Off")
		UI.style(_bonus, "on" if bonus_on else "quiet", 15)
		order.append(_bonus)
	FocusManager.setup_dpad_neighbors(order)
	_back_btn.focus_neighbor_bottom = active.get_path()
	for tab in _tab_btns.values():
		tab.focus_neighbor_bottom = order[1].get_path() if order.size() > 1 else NodePath("")

func _activate(key: String) -> void:
	var card: Dictionary = _cards[key]
	var profile := Progression.get_profile()
	var label: String = card.title.text
	if card.group == "variants":
		var next := "" if profile.active_variants.get(card.kind,"") == key else key
		Progression.set_active_variant(card.kind,next)
		_feedback(label,next,profile.active_variants.get(card.kind,""))
	elif key in profile.unlocked:
		var next := "" if profile.active_starting_tower == key else key
		Progression.set_active_starting_tower(next)
		_feedback(label,next,profile.active_starting_tower)
	else:
		var result := Progression.purchase_upgrade(key)
		if result.success:
			JuiceManager.play(JuiceManager.SFX.PURCHASE)
			_restore_help()
			_status("%s unlocked  •  %d Shards spent" % [label,card.cost])
		else:
			_status("Purchase failed. Your Shards are safe.",true)
	_refresh()

func _feedback(title: String, expected: String, saved: String) -> void:
	if expected != saved:
		_status("Could not save that change.",true)
	else:
		_status(title + (" unequipped" if saved.is_empty() else " equipped"))

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_down",true) or event.is_action_pressed("ui_up",true):
		_scroll.scroll_vertical += 88 if event.is_action_pressed("ui_down",true) else -88
		get_viewport().set_input_as_handled()

func _on_back() -> void:
	UI.go(self,"res://scenes/MenuScreen.tscn")
