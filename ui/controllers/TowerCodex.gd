extends PanelContainer
## Sandbox. Replay purchases in order so primary locks and prices match a real run.
const Guide := preload("res://ui/TowerGuide.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const Types := preload("res://data/tower_types.gd")
const Demo := preload("res://ui/widgets/TowerDemo.gd")
const Up := preload("res://data/upgrade_paths.gd")
const FAVORITES := "user://tower_favorites.json"
var demo := Demo.new()
var title := UI.label("",16,UI.ICE,true)
var stats := UI.label("",14,UI.MINT,true,true)
var notes := UI.label("",14,UI.BODY,false,true)
var tiers := UI.label("",14,UI.BODY,false,true)
var cards := {}
var actions := []
var sample: Tower
var choice := 0
var path := "Top"
var base: Button
var recall: Button
var back: Button
var favorites := {}
var scroll := ScrollContainer.new()

func open(leave: Callable) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.modal(self,10)
	var body := VBoxContainer.new()
	add_child(body)
	var nav := HBoxContainer.new()
	body.add_child(nav)
	back = UI.button("Back",leave,"nav",14)
	nav.add_child(back)
	var previous := UI.button("<",_choose.bind(-1))
	previous.custom_minimum_size.x = 48
	nav.add_child(previous)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.add_theme_font_size_override("font_size",14 if get_viewport_rect().size.x < 620 else 16)
	nav.add_child(title)
	var next := UI.button(">",_choose.bind(1))
	next.custom_minimum_size.x = 48
	nav.add_child(next)
	body.add_child(stats)
	UI.list(scroll)
	scroll.follow_focus = true
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	var info := HBoxContainer.new()
	list.add_child(info)
	demo.custom_minimum_size = Vector2(146,64)
	info.add_child(demo)
	notes.size_flags_horizontal = SIZE_EXPAND_FILL
	info.add_child(notes)
	for key in Guide.PATHS:
		var row := HBoxContainer.new()
		list.add_child(row)
		var emblem := preload("res://ui/widgets/TierBadge.gd").new()
		row.add_child(emblem)
		var inspect := UI.button("",_inspect.bind(key),"nav",13)
		inspect.size_flags_horizontal = SIZE_EXPAND_FILL
		inspect.alignment = HORIZONTAL_ALIGNMENT_LEFT
		inspect.clip_text = true
		row.add_child(inspect)
		var buy := UI.button("",_add.bind(key),"gold",13)
		buy.custom_minimum_size.x = 154
		row.add_child(buy)
		cards[key] = [inspect, buy, emblem]
	var bar := HBoxContainer.new()
	list.add_child(bar)
	base = UI.button("",_add.bind("Base"),"nav",13)
	recall = UI.button("Recall",_recall,"nav",13)
	for btn in [base, UI.button("Undo",_undo,"nav",13), UI.button("Favorite",_save,"nav",13), recall]:
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		bar.add_child(btn)
	list.add_child(tiers)
	if FileAccess.file_exists(FAVORITES):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(FAVORITES))
		if saved is Dictionary:
			favorites = saved
	_choose(0)
	back.grab_focus()

func _choose(step: int) -> void:
	choice = wrapi(choice + step,0,Types.TOWER_TYPES_LIST.size())
	path = "Top"
	actions = []
	_rebuild()
	scroll.scroll_vertical = 0

func _add(key: String) -> void:
	if key != "Base":
		path = key
	actions.append(key)
	_rebuild()

func _undo() -> void:
	if actions.size():
		actions.pop_back()
		_rebuild()

func _save() -> void:
	var file := FileAccess.open(FAVORITES, FileAccess.WRITE)
	if not file:
		notes.text = "Could not save favorite."
		return
	favorites[sample.ttype] = actions.duplicate()
	file.store_string(JSON.stringify(favorites))
	file.flush()
	notes.text = "Favorite saved on this device." if file.get_error() == OK else "Could not save favorite."
	recall.disabled = false

func _recall() -> void:
	actions = favorites[sample.ttype].slice(0,11)
	_rebuild()

func _inspect(key: String) -> void:
	path = key
	_show_tiers()
	scroll.ensure_control_visible(tiers)

func _show_tiers() -> void:
	tiers.text = "%s   /   Single path at base level 1\n%s" % [Up.get_path_data(sample.ttype,path).name,Guide.detail(sample,path)]

func _rebuild() -> void:
	var kind: String = Types.TOWER_TYPES_LIST[choice]
	sample = Tower.new(Vector2.ZERO,kind,0)
	var allowed := []
	for key in actions:
		if not key is String:
			continue
		if key == "Base":
			if sample.upgrade_base(99999,0).success:
				allowed.append(key)
		elif key in Guide.PATHS and sample.tracker.can_attempt_upgrade(key):
			var result := sample.try_path_upgrade(99999,key,0)
			if result.get("preview_promotion",false):
				sample.confirm_promotion(99999,0)
			allowed.append(key)
	actions = allowed
	var profile := Progression.get_profile()
	title.text = "Tower Codex   /   %s   %d/%d" % [sample.tower_name,choice+1,Types.TOWER_TYPES_LIST.size()]
	stats.text = "Practice   ·   %dc total   ·   %s" % [sample.spent_gold, Guide.stats(sample)]
	notes.text = "%s\n%d deployments   ·   %d kills" % [Guide.NOTES[kind],profile.tower_use_counts.get(kind,0),profile.tower_kill_counts.get(kind,0)]
	recall.disabled = not (favorites.get(kind) is Array)
	base.disabled = sample.level >= 5
	base.text = "Base max" if base.disabled else "Base +%dc" % sample.base_upgrade_cost()
	for key in Guide.PATHS:
		var level: int = sample.tracker.path_levels[key]
		cards[key][2].set_tier(kind,key,mini(5,level+1))
		var inspect: Button = cards[key][0]
		var buy: Button = cards[key][1]
		inspect.text = "%s   %d/5   ·   %s\n%s" % [Up.get_path_data(kind,key).name,level,Guide.title(sample,key,mini(level+1,5)),Up.change(sample,key)]
		buy.disabled = not sample.tracker.can_attempt_upgrade(key)
		buy.text = Up.restriction(sample,key) if buy.disabled else "Try +%dc" % sample.path_upgrade_cost(key)
		if not buy.disabled and sample.tracker.would_trigger_promotion_preview(key):
			buy.text += "\nSecondary"
	demo.show_build(sample,not Progression.get_settings().reduce_motion)
	_show_tiers()
