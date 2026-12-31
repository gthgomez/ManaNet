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
var _review: Control
var _lab_btn: Button
var _exercise := ""

func _inspect() -> void:
	if _review != null or Progression.lab.frames.is_empty():
		return
	_panel.hide()
	var review := preload("res://ui/controllers/BreachReview.gd").new()
	_review = review
	add_child(review)
	review.open(_dismiss_review)

func _dismiss_review() -> void:
	if _review == null or _review.has_meta("leaving"):
		return
	_review.queue_free()
	_review = null
	_panel.show()
	_lab_btn.grab_focus()

func _routes(goal: int) -> void:
	var path := HBoxContainer.new()
	path.add_theme_constant_override("separation",5)
	_stats_box.add_child(path)
	for value in GameState.Director.CHAPTERS:
		var done: bool = value <= goal
		var node := UI.label("%d%s" % [value, " clear" if done else ""],15,UI.MINT if done else UI.DIM,true)
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		node.size_flags_horizontal = SIZE_EXPAND_FILL
		node.add_theme_stylebox_override("normal", UI.plate(Color("12323b") if done else UI.INK,UI.MINT if done else UI.EDGE,1,6))
		path.add_child(node)
		if value == goal and not Progression.get_settings().reduce_motion:
			node.modulate.a = .25
			node.create_tween().tween_property(node,"modulate:a",1.,.65)
	var message := "Keep this defense and difficulty. Endless pays 6 Shards per five clears. Generated waves start at 61."
	if _next_btn:
		message = "Continue at wave %d with your defenders, Credits, Integrity and lasting Patches. " % (goal+1) + message
	_stats_box.add_child(UI.label(message,14,UI.BODY,false,true))
	_stats_box.add_child(UI.label("Return later keeps this checkpoint until another save replaces it.",14,UI.MINT,false,true))

func _next_chapter(destination := "next") -> void:
	var saved := Progression.checkpoint()
	if saved.is_empty() or saved.id != Progression.pending_end_stats.get("run_id"):
		return
	Progression.pending_resume = destination
	Progression.pending_map_id = int(saved.map)
	_fade_to("res://scenes/GameScreen.tscn")

func _exit_tree() -> void:
	JuiceManager.set_music_phase(JuiceManager.Music.MENU)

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
	_exercise = stats.get("lab","")
	var won: bool          = stats.get("won", get_meta("won", false))
	JuiceManager.set_music_phase(JuiceManager.Music.WON if won else JuiceManager.Music.LOST)
	var rp_earned: int     = stats.get("rp_earned", get_meta("rp_earned", 0))
	var waves: int         = stats.get("waves", get_meta("waves", 0))
	var perfect_waves: int = stats.get("perfect_waves", get_meta("perfect_waves", 0))
	var lives: int         = stats.get("lives", get_meta("lives", 0))
	var goal: int = stats.get("goal", GameState.Director.GOALS.beginner)
	var map_id: int        = stats.get("map_id", get_meta("map_id", 0))
	var towers: int        = stats.get("towers_placed", get_meta("towers_placed", 0))
	var kills: int         = stats.get("enemies_killed", get_meta("enemies_killed", 0))
	var gold: int          = stats.get("gold_earned", get_meta("gold_earned", 0))

	# Exercise results must leave the live profile alone, including unsaved preferences.
	var profile: Dictionary = Progression.get_profile() if not _exercise.is_empty() else Progression.load_profile()
	var banked_rp: int = profile.get("banked_rp", 0)
	var save_failed: bool = bool(stats.get("save_failed", false)) or Progression.has_pending_run()

	if not save_failed and not Progression.lab.frames.is_empty() and not stats.get("reopened",false) and not won:
		deck_btn.hide()
		_lab_btn = UI.button("Breach Lab",_inspect,"gold",14)
		$Panel/VBox/BtnRow.add_child(_lab_btn)
		UI.style(_retry_btn,"nav",14)
	if won and stats.has("run_id") and str(stats.get("story_mission_id", "")).is_empty():
		deck_btn.hide()
		UI.style(_retry_btn,"quiet",14)
		_menu_btn.text = "Return later" if not save_failed else "Main Menu"
		_endless_btn = UI.button("Endless", _next_chapter.bind("endless"), "nav", 14)
		_endless_btn.tooltip_text = "Keep your defense. Earn 6 Shards per five waves."
		_endless_btn.disabled = save_failed
		$Panel/VBox/BtnRow.add_child(_endless_btn)
		_apply_layout()
	if won and goal < GameState.Director.CHAPTERS.back() and stats.has("run_id") and str(stats.get("story_mission_id", "")).is_empty():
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
		_retry_btn.disabled = true
		_map_btn.disabled = true
		deck_btn.hide()
		_sub_lbl.text = _BRAND.SAVE_FAILED_BODY
		_sub_lbl.add_theme_color_override("font_color", UI.SUN)
		_add_retry_save_button()
	elif stats.get("endless", false):
		_sub_lbl.text = "%s   ·   Endless   ·   %d cleared" % [map_name, waves]
	elif won:
		_sub_lbl.text = "%s   ·   All %d waves cleared" % [map_name, goal]
	else:
		_sub_lbl.text = "%s   ·   Survived %d of %d waves" % [map_name, waves, goal]

	if not _exercise.is_empty():
		_title_lbl.text = "WAVE HELD" if won else "BREACH"
		_sub_lbl.text = "%s  ·  %s  ·  Wave %d" % [_exercise,map_name,goal]
		_retry_btn.text = "Retry wave"
		deck_btn.hide()
		if _exercise == "Sandbox":
			for defender in stats.get("sandbox_damage", []):
				_add_stat(defender.name, "%d damage  /  %dc" % [defender.damage,defender.cost], UI.ICE)
		var cmp = stats.get("breach_compare", {})
		if cmp is Dictionary and not cmp.is_empty():
			var improved := bool(cmp.get("improved", false))
			_stats_box.add_child(UI.label(
				"BREACH LAB COMPARE  ·  %s" % ("IMPROVED" if improved else "NO IMPROVEMENT"),
				14, UI.MINT if improved else UI.SUN, true, true))
			_add_stat("Leaks Delta", "%+d" % int(cmp.get("leak_delta", 0)), UI.MINT if int(cmp.get("leak_delta", 0)) < 0 else UI.ROSE)
			_add_stat("Kills Delta", "%+d" % int(cmp.get("kill_delta", 0)), UI.MINT if int(cmp.get("kill_delta", 0)) > 0 else UI.BODY)
			_add_stat("Credits Delta", "%+d" % int(cmp.get("credit_delta", 0)), UI.SUN)
	elif not save_failed and not str(stats.get("story_mission_id", "")).is_empty():
		var sid := str(stats.get("story_mission_id", ""))
		var sok := bool(stats.get("story_complete", false))
		var sbonus := int(stats.get("story_bonus_shards", 0))
		var snext := str(stats.get("story_next_id", ""))
		_title_lbl.text = "MISSION CLEARED" if sok else "OBJECTIVE FAILED"
		_title_lbl.add_theme_color_override("font_color", UI.MINT if sok else UI.ROSE)
		_sub_lbl.text = "Story %s  ·  %s" % [sid, str(stats.get("story_objective", ""))]
		if sok and not str(stats.get("story_debrief", "")).is_empty():
			_stats_box.add_child(UI.label("SENTINEL-07   /   " + str(stats.story_debrief), 16, UI.ICE, false, true))
		if sbonus > 0:
			_add_stat("First-Clear Bonus", "+%d Shards" % sbonus, UI.SUN)
		_map_btn.text = "Story Campaign"
		if sok and not snext.is_empty() and not save_failed:
			_next_btn = UI.button("Next Mission", _on_next_story.bind(snext), "gold", 13)
			$Panel/VBox/BtnRow.add_child(_next_btn)
			_apply_layout()
	elif won and stats.has("run_id") and not save_failed:
		_sub_lbl.text = "%s  ·  Chapter %d secured" % [map_name,goal]
		_routes(goal)
	if not save_failed:
		_reward_lbl = UI.label("", 17, UI.SUN, true)
		_reward_lbl.text = _BRAND.end_stat_shards(rp_earned, banked_rp)
		if not _exercise.is_empty():
			_reward_lbl.text = "No rewards  ·  Campaign unchanged"
		elif stats.get("reopened",false):
			_reward_lbl.text = "%d Shards banked" % banked_rp
		elif won and stats.has("run_id"):
			_reward_lbl.text = "Saved  ·  " + _reward_lbl.text
		_reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		$Panel/VBox.add_child(_reward_lbl)
		$Panel/VBox.move_child(_reward_lbl, _sub_lbl.get_index() + 1)

	if not won and not Progression.lab.outcome.is_empty() and not Progression.lab.outcome.leaks.is_empty():
		var leak: Dictionary = Progression.lab.outcome.leaks.back()
		var unit: Array = GameState.Director.ROSTER.get(leak.kind,[leak.kind,"Watch the exit"])
		_stats_box.add_child(UI.label("Last leak  /  %s  ·  %d HP  ·  %s" % [unit[0],leak.hp,unit[1]],18,UI.ROSE,true,true))
	var insights = stats.get("run_insights", {})
	if insights is Dictionary and not insights.is_empty():
		var top_def := str(insights.get("top_defender", ""))
		if top_def != "" and top_def != "None":
			_add_stat("Top Defender", "%s (%d kills)" % [top_def, int(insights.get("top_kills", 0))], UI.MINT)
		if int(insights.get("link_activations", 0)) > 0:
			_add_stat("Most active link", "%s  x%d" % [insights.active_link, insights.link_activations], UI.ICE)
			_stats_box.add_child(UI.label("+%d linked attack power before armor this session" % insights.network_power, 14, UI.BODY, false, true))
		var recs: Array = insights.get("recommendations", [])
		for r in recs.slice(0, 2):
			_stats_box.add_child(UI.label("NEXT RUN   /   " + str(r), 16, UI.MINT, false, true))
	_stats_box.add_child(HSeparator.new())
	_add_stat("Defenders Built" if _exercise.is_empty() else "Defenders",   str(towers),                         Color.WHITE)
	_add_stat("Intrusions Cleared", str(kills),                         Color.WHITE)
	if stats.has("economy") and stats["economy"] is Dictionary:
		var eco: Dictionary = stats["economy"]
		_add_stat("Starting %s" % _BRAND.CURRENCY_RUN, str(int(eco.get("starting", 0))), UI.BODY)
		_add_stat("Earned (Combat/Wave/Patch)", "%d (%d / %d / %d)" % [
			int(eco.get("earned", 0)), int(eco.get("combat", 0)),
			int(eco.get("wave_bonus", 0)), int(eco.get("patch", 0))
		], Color(1.0, 0.82, 0.2))
		_add_stat("Spent / Refunded", "%d / %d" % [int(eco.get("spent", 0)), int(eco.get("refunded", 0))], UI.ICE)
	else:
		_add_stat("%s Pool" % _BRAND.CURRENCY_RUN, str(gold), Color(1.0, 0.82, 0.2))
	if stats.has("credits_left"):
		_add_stat("Unspent Credits", str(stats["credits_left"]), UI.SUN)
	_add_stat("%s Remaining" % _BRAND.CORE_RESOURCE, str(lives),        Color.WHITE)
	if _exercise.is_empty():
		_add_stat("Perfect Waves", "%d / %d" % [perfect_waves, waves], Color(0.2, 0.8, 1.0))
	if _exercise.is_empty() and not save_failed:
		var nxt := preload("res://ui/MapExplorerData.gd").next_unlock_summary(profile)
		if int(nxt.get("cost", 0)) > 0:
			var nxt_txt := "READY" if bool(nxt.ready) else "%d / %d Shards" % [int(nxt.banked), int(nxt.cost)]
			_add_stat("Next: %s" % str(nxt.label), nxt_txt, UI.MINT if bool(nxt.ready) else UI.DIM)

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
	var first := _retry_btn
	if _next_btn:
		first = _next_btn
	elif _endless_btn:
		first = _endless_btn
	elif _lab_btn:
		first = _lab_btn
	FocusManager.register_initial_focus($Panel/VBox/RetrySaveBtn if save_failed else first)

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
	if not Progression.pending_matches_run(str(Progression.pending_end_stats.get("run_id", ""))):
		_sub_lbl.text = "Another run needs saving. Return to the main menu to retry."
		return
	var result: Dictionary = Progression.retry_pending_run()
	var retry_save := $Panel/VBox.get_node_or_null("RetrySaveBtn")
	if not result.get("persisted", false):
		_sub_lbl.text = "Still not saved. Your earlier profile is unchanged."
		return
	Progression.pending_end_stats["save_failed"] = false
	Progression.pending_end_stats["persisted"] = true
	var bonus := int(result.get("story_bonus_shards", 0))
	Progression.pending_end_stats["story_bonus_shards"] = bonus
	Progression.pending_end_stats["rp_earned"] = int(result.get("rp", 0)) + bonus
	if retry_save is Button:
		retry_save.disabled = true
	# Rebuild the normal result controls, including replay and saved chapter routes.
	_fade_to("res://scenes/EndScreen.tscn")

func _on_next_story(next_id: String) -> void:
	var all_m := preload("res://simulation/core/StoryCampaign.gd").all_missions()
	for m in all_m:
		if str(m.id) == next_id:
			Progression.pending_resume = ""
			Progression.pending_map_id = int(m.map_id)
			Progression.pending_mode = str(m.mode)
			Progression.pending_story_mission_id = next_id
			_fade_to("res://scenes/GameScreen.tscn")
			return
	_fade_to("res://scenes/StoryCampaignScreen.tscn")

func _on_retry() -> void:
	if Progression.has_pending_run():
		return
	if not _exercise.is_empty():
		if Progression.lab.queue(Progression.lab.origin,_exercise):
			_fade_to("res://scenes/GameScreen.tscn")
		return
	var sid := str(Progression.pending_end_stats.get("story_mission_id", ""))
	Progression.pending_story_mission_id = sid
	if not sid.is_empty():
		var all_m := preload("res://simulation/core/StoryCampaign.gd").all_missions()
		for m in all_m:
			if str(m.id) == sid:
				Progression.pending_map_id = int(m.map_id)
				Progression.pending_mode = str(m.mode)
				_fade_to("res://scenes/GameScreen.tscn")
				return
	var map_id: int = Progression.pending_end_stats.get("map_id", get_meta("map_id", 0))
	Progression.pending_map_id = map_id
	_fade_to("res://scenes/GameScreen.tscn")

func _on_change_map() -> void:
	if Progression.has_pending_run():
		return
	if not str(Progression.pending_end_stats.get("story_mission_id", "")).is_empty():
		_fade_to("res://scenes/StoryCampaignScreen.tscn")
		return
	_fade_to("res://scenes/MapSelectScreen.tscn")

func _on_menu() -> void:
	_fade_to("res://scenes/MenuScreen.tscn")

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _review != null:
			_dismiss_review()
		else:
			_on_menu()
		get_viewport().set_input_as_handled()

func _fade_to(path: String) -> void:
	UI.go(self, path)
