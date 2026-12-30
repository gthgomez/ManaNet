extends Control

const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")
const Network := preload("res://ui/widgets/CityNetwork.gd")
const Maps := preload("res://data/maps.gd")
const Types := preload("res://data/tower_types.gd")
var tabs := HBoxContainer.new()
var scroll := ScrollContainer.new()
var body := VBoxContainer.new()
var sections := []
var active := 0
var back := UI.button("Back",_back,"quiet",15)

func _ready() -> void:
	UI.city(self)
	add_child(tabs)
	tabs.add_child(back)
	for title in ["City grid","Records","Challenges"]:
		var btn := UI.button(title,_show_page.bind(sections.size()),"nav",15)
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(btn)
		var section := VBoxContainer.new()
		section.add_theme_constant_override("separation",10)
		body.add_child(section)
		sections.append(section)
	add_child(scroll)
	UI.list(scroll)
	scroll.follow_focus = true
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(body)
	_build_city(sections[0])
	_build_records(sections[1])
	_build_challenges(sections[2])
	resized.connect(_arrange)
	_arrange()
	_show_page(0)
	tabs.get_child(1).grab_focus()

func _arrange() -> void:
	var area := Layout.centered_rect(size,Layout.top_margin(size,self),Layout.bottom_margin(size,self),970,self)
	tabs.position = area.position
	tabs.size = Vector2(area.size.x,48)
	scroll.position = area.position+Vector2(0,59)
	scroll.size = area.size-Vector2(0,59)
	for btn in tabs.get_children():
		btn.add_theme_font_size_override("font_size",12 if area.size.x<510 else 16)

func _show_page(i: int) -> void:
	active = i
	for n in sections.size():
		sections[n].visible = i == n
		UI.style(tabs.get_child(n+1),"selected" if n==i else "quiet",12 if size.x<530 else 16)
	scroll.scroll_vertical = 0

func _build_city(root: VBoxContainer) -> void:
	var grid := Network.new()
	root.add_child(UI.section("SELECT A DISTRICT   /   15   ·   30   ·   45   ·   60",UI.SUN))
	root.add_child(grid)
	for i in Maps.MAPS.size():
		var score: Dictionary = grid.scores[i]
		var status := "Offline" if score.best == 0 else "Best %d" % score.best
		if score.saved > 0:
			status = "Online · %d" % score.saved
		var btn := UI.button("%s\n%s" % [Maps.MAPS[i].name,status],_choose.bind(i),"on" if score.saved else "nav",14)
		grid.add_child(btn)
		grid.routes.append(btn)
	grid._arrange()
	root.add_child(UI.label("Win a chapter to restore its district. Secure wave 60 to light the skyline. Select any district to choose difficulty and modifiers.",15,UI.BODY,false,true))
	root.add_child(UI.section("FIRST DEPLOYMENT"))
	root.add_child(UI.label("Try Spiral. Drag a Rail Ballista toward the inner bends and watch the lane light up. Compare the same spot with Cryo. Pause to inspect targeting or undo a placement before starting the wave.",15,UI.ICE,false,true))

func _choose(i: int) -> void:
	Progression.focus_sector = i
	UI.go(self,"res://scenes/MapSelectScreen.tscn")

func _build_records(root: VBoxContainer) -> void:
	var profile := Progression.get_profile()
	var best := ""
	var count := 0
	for key in Types.TOWER_TYPES:
		var uses := int(profile.tower_use_counts.get(key,0))
		if uses > count:
			best = Types.TOWER_TYPES[key].name
			count = uses
	if count > 0:
		root.add_child(UI.label("Most deployed   /   %s   ×%d" % [best,count],19,UI.MINT,true,true))
	var history: Array = profile.run_history.duplicate()
	history.reverse()
	if history.is_empty():
		root.add_child(UI.label("Finish a run to record your defense here.",16,UI.ICE,false,true))
	for entry in history:
		var id := int(entry.get("map_id",-1))
		if id < 0 or id >= Maps.MAPS.size():
			continue
		var plate := PanelContainer.new()
		plate.focus_mode = FOCUS_ALL
		plate.add_theme_stylebox_override("panel",UI.plate(UI.SURFACE,UI.EDGE,1,12))
		root.add_child(plate)
		var card := VBoxContainer.new()
		plate.add_child(card)
		var label := "Victory" if entry.get("won",false) else ("Retired" if entry.get("abandoned",false) else "Breach")
		var route := str(entry.get("route","")).split("/")
		var mode := route[1].capitalize() if route.size()>1 else "Campaign"
		if "endless" in route:
			mode += " · Endless"
		card.add_child(UI.label("%s   /   %s   ·   %s" % [Maps.MAPS[id].name,mode,label],17,UI.SUN,true,true))
		card.add_child(UI.label("%d cleared   ·   %d perfect   ·   +%d Shards   ·   #%s" % [entry.get("waves",0),entry.get("perfect",0),entry.get("rp_earned",0),entry.get("seed","—")],14,UI.BODY,false,true))
		var lineup := PackedStringArray()
		if entry.get("lineup") is Dictionary:
			for key in entry.lineup:
				if Types.TOWER_TYPES.has(key):
					lineup.append("%s ×%d" % [Types.TOWER_TYPES[key].name,entry.lineup[key]])
		if not lineup.is_empty():
			card.add_child(UI.label("  ·  ".join(lineup),14,UI.ICE,false,true))

const Code := preload("res://simulation/core/ChallengeCode.gd")
var code := LineEdit.new()
var notice := UI.label("",15,UI.ROSE,true,true)
var daily: Dictionary

func _build_challenges(root: VBoxContainer) -> void:
	var date := Time.get_date_string_from_system(true)
	daily = Progression.lab.daily(date)
	root.add_child(UI.section("DAILY DEFENSE   /   "+date+" UTC",UI.SUN))
	root.add_child(UI.label("%s  ·  Wave %d  ·  1 Integrity" % [Maps.MAPS[daily.map].name,daily.wave],20,UI.ICE,true,true))
	root.add_child(UI.label("Three changes. The daily starts everyone with the same equipment. A placement, upgrade, sale or target change spends one move. Undo a fresh placement for a refund.",15,UI.BODY,false,true))
	root.add_child(UI.button("Start daily", _launch.bind(daily,"Daily"), "gold"))
	root.add_child(UI.section("RESCUE A SHARED DEFENSE"))
	code.placeholder_text = "Paste an MN1 challenge code"
	code.custom_minimum_size.y = 48
	code.max_length = Code.MAX_LENGTH+1
	code.virtual_keyboard_enabled = true
	root.add_child(code)
	root.add_child(UI.button("Load challenge", _import_code))
	root.add_child(notice)
	root.add_child(UI.label("One wave only. Challenges never award Shards or overwrite a campaign checkpoint.",14,UI.MINT,false,true))

func _import_code() -> void:
	var record := Code.parse(code.text,Progression)
	if record.is_empty():
		notice.text = "Invalid or incompatible challenge. Copy the entire code."
		return
	_launch(record,"Challenge")

func _launch(record: Dictionary, kind: String) -> void:
	if has_meta("leaving"):
		return
	if Progression.has_pending_run():
		notice.text = "Retry your unsaved run first from the main menu."
	elif Progression.lab.queue(record,kind):
		UI.go(self,"res://scenes/GameScreen.tscn")
	else:
		notice.text = "Unable to restore this exercise."

func _back() -> void:
	UI.go(self,"res://scenes/MenuScreen.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
