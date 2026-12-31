extends PanelContainer
## Dedicated Map Detail & Campaign Preparation view.
## Keeps the selected battlefield prominent and lets
## a single difficulty choice lead straight to a named Start action.
## Handles save-overwrite confirmation inline and never overwrites progress
## merely by inspecting a map, difficulty, or modifier.

const Maps := preload("res://data/maps.gd")
const Director := preload("res://simulation/core/WaveDirector.gd")
const Data := preload("res://ui/MapExplorerData.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")
const Preview := preload("res://ui/widgets/MapPreviewCanvas.gd")

const DIFFICULTY_TONE := {
	"beginner": UI.MINT,
	"standard": Color("8ac6ff"),
	"hard": UI.SUN,
	"expert": UI.ROSE,
}

var map_id := 0
var selected_mode := "beginner"
var _on_back: Callable
var _on_start: Callable
var _on_resume: Callable
var _on_favorite_changed: Callable
var _on_open_codex: Callable

var _progress: Dictionary = {}
var _prefs: Dictionary = {}
var _saved_info: Dictionary = {}
var _confirming_overwrite := false

var _root_vbox: VBoxContainer
var _back_btn: Button
var _title_lbl: Label
var _fav_btn: Button
var _split: BoxContainer
var _left_col: VBoxContainer
var _right_scroll: ScrollContainer
var _right_col: VBoxContainer

var _preview: Preview
var _overlay_btn: Button
var _meta_lbl: Label
var _desc_lbl: Label
var _stats_lbl: Label

var _credits: Label
var _diff_hdr: Label
var _rules: Button
var _intel_row: HBoxContainer
var _diff_grid: GridContainer
var _diff_btns: Dictionary = {}
var _detail_panel: PanelContainer
var _detail_lbl: Label

var _mode_row: HBoxContainer
var _endless_btn: Button
var _network_btn: Button
var _mode_hint: Label

var _customize: Button
var _mod_wrap: HFlowContainer
var _mod_btns: Dictionary = {}
var _mod_note: Label

var _intel_toggle: Button
var _intel_box: VBoxContainer
var _codex_btn: Button

var _footer: PanelContainer
var _footer_vbox: VBoxContainer
var _summary_lbl: Label
var _cta_row: HBoxContainer
var _resume_btn: Button
var _start_btn: Button
var _confirm_row: HBoxContainer
var _confirm_lbl: Label
var _confirm_cancel_btn: Button
var _confirm_go_btn: Button

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var frame := UI.plate(Color("0a1728f8"), UI.EDGE, 2, 10, 12)
	add_theme_stylebox_override("panel", frame)

func open(p_map_id: int, p_mode: String, callbacks: Dictionary) -> void:
	map_id = clampi(p_map_id, 0, Maps.MAPS.size() - 1)
	selected_mode = p_mode if Director.GOALS.has(p_mode) else "beginner"
	_on_back = callbacks.get("back", Callable())
	_on_start = callbacks.get("start", Callable())
	_on_resume = callbacks.get("resume", Callable())
	_on_favorite_changed = callbacks.get("favorite", Callable())
	_on_open_codex = callbacks.get("codex", Callable())
	_confirming_overwrite = false
	_prefs = Data.load_prefs()
	_progress = Data.map_progress(Progression.get_profile(), map_id)
	_saved_info = Data.checkpoint_info(Progression.checkpoint())
	_build_ui()
	_refresh_all()
	resized.connect(_apply_layout)
	_apply_layout()
	if _diff_btns.has(selected_mode):
		(_diff_btns[selected_mode] as Button).grab_focus()
	elif _start_btn != null:
		_start_btn.grab_focus()

func _build_ui() -> void:
	var map_def: Dictionary = Maps.MAPS[map_id]
	_root_vbox = VBoxContainer.new()
	_root_vbox.add_theme_constant_override("separation", 6)
	add_child(_root_vbox)

	# --- Header ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	_root_vbox.add_child(header)

	_back_btn = UI.button("‹  Maps", _handle_back, "nav", 14)
	_back_btn.custom_minimum_size = Vector2(92, Layout.MIN_TOUCH_HEIGHT)
	_back_btn.accessibility_name = "Back to Map Explorer"
	header.add_child(_back_btn)

	_title_lbl = UI.label(str(map_def.name).to_upper(), 22, UI.ICE, true)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.clip_text = true
	header.add_child(_title_lbl)

	_credits = UI.label("", 17, UI.MINT, true)
	_credits.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_credits)

	_fav_btn = UI.button("", _toggle_favorite, "quiet", 15)
	_fav_btn.custom_minimum_size = Vector2(Layout.MIN_TOUCH_HEIGHT, Layout.MIN_TOUCH_HEIGHT)
	header.add_child(_fav_btn)

	# --- Main split (HBox wide, VBox narrow/tiny) ---
	_split = BoxContainer.new()
	_split.vertical = false
	_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_split.add_theme_constant_override("separation", 12)
	_root_vbox.add_child(_split)

	# Left column: Large map preview + metadata + medals
	_left_col = VBoxContainer.new()
	_left_col.add_theme_constant_override("separation", 5)
	_split.add_child(_left_col)

	var preview_frame := PanelContainer.new()
	preview_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_frame.add_theme_stylebox_override("panel", UI.plate(Color("071322"), UI.EDGE, 1, 2, 8))
	_left_col.add_child(preview_frame)

	_preview = Preview.new(map_def)
	_preview.set_overlays(bool(_prefs.get("show_overlays", false)))
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_frame.add_child(_preview)

	_desc_lbl = UI.label(str(map_def.desc), 16, UI.BODY, false, true)
	_desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_col.add_child(_desc_lbl)

	_stats_lbl = UI.label("", 12, UI.MINT, true, true)
	_left_col.add_child(_stats_lbl)

	# Right column: Scrollable difficulty / mode / modifiers / intel
	_right_scroll = ScrollContainer.new()
	_right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.list(_right_scroll)
	_split.add_child(_right_scroll)

	_right_col = VBoxContainer.new()
	_right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_col.add_theme_constant_override("separation", 7)
	_right_scroll.add_child(_right_col)

	_diff_hdr = UI.label("Difficulty", 21, UI.ICE, true)
	_right_col.add_child(_diff_hdr)

	_diff_grid = GridContainer.new()
	_diff_grid.columns = 2
	_diff_grid.add_theme_constant_override("h_separation", 6)
	_diff_grid.add_theme_constant_override("v_separation", 6)
	_right_col.add_child(_diff_grid)

	_diff_btns.clear()
	for mode in Data.DIFFICULTY_ORDER:
		var btn := UI.button("", _select_mode.bind(mode), "nav", 13)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 56)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.toggle_mode = true
		btn.draw.connect(_draw_selection.bind(btn, DIFFICULTY_TONE[mode]))
		btn.clip_text = true
		_diff_grid.add_child(btn)
		_diff_btns[mode] = btn

	_rules = UI.button("Boss and special rules  +", _toggle_rules, "quiet", 15)
	_rules.custom_minimum_size.y = 46
	_right_col.add_child(_rules)
	_detail_panel = PanelContainer.new()
	_detail_panel.hide()
	_detail_panel.add_theme_stylebox_override("panel", UI.plate(Color("0e2035"), Color("354d67"), 1, 8, 8))
	_right_col.add_child(_detail_panel)

	_detail_lbl = UI.label("", 16, UI.BODY, false, true)
	_detail_panel.add_child(_detail_lbl)

	_mode_row = HBoxContainer.new()
	_mode_row.add_theme_constant_override("separation", 6)
	_right_col.add_child(_mode_row)

	_mode_row.hide()
	_overlay_btn = UI.button("", _toggle_overlays, "quiet", 14)
	_overlay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_btn.custom_minimum_size.y = 46
	_mode_row.add_child(_overlay_btn)

	_endless_btn = UI.button("Endless", _on_endless_pressed, "quiet", 12)
	_endless_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_endless_btn.clip_text = true
	_endless_btn.custom_minimum_size = Vector2(0, 40)
	_mode_row.add_child(_endless_btn)

	_network_btn = UI.button("Links off", _on_toggle_network, "quiet", 12)
	_network_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_network_btn.clip_text = true
	_network_btn.custom_minimum_size = Vector2(0, 40)
	_network_btn.tooltip_text = "Opt-in ruleset: nearby compatible defenders link (max 2 links) for mechanical synergies."
	_network_btn.accessibility_description = "Mana Network. Link compatible defenders for bonuses. Classic rules when off."

	_mode_hint = UI.label("", 15, UI.DIM, false, true)
	_right_col.add_child(_mode_hint)

	# --- Modifiers / Challenges ---
	var unlocked: Array = Progression.get_profile().get("unlocked", [])
	_mod_wrap = HFlowContainer.new()
	_mod_wrap.add_theme_constant_override("h_separation", 6)
	_mod_wrap.add_theme_constant_override("v_separation", 6)
	_right_col.add_child(_mod_wrap)

	_mod_btns.clear()
	for entry in Progression.MAP_MODIFIERS:
		var mid: String = entry[0]
		if mid not in unlocked:
			continue
		var mbtn := UI.button(str(entry[2]), _toggle_modifier.bind(mid), "quiet", 12)
		mbtn.toggle_mode = true
		mbtn.custom_minimum_size = Vector2(114, 38)
		mbtn.tooltip_text = str(entry[3]).replace(" RP", " Shards")
		_mod_wrap.add_child(mbtn)
		_mod_btns[mid] = mbtn

	_mod_note = UI.label("", 15, UI.DIM, false, true)
	_right_col.add_child(_mod_note)
	if _mod_btns.is_empty():
		_mod_note.text = "No challenge modifiers unlocked yet. Earn Shards to unlock modifiers in Cyber-Deck."
		_mod_wrap.hide()

	_mod_note.hide()
	_mod_wrap.hide()
	_mode_hint.hide()
	# --- Optional Strategic Intel & Tower Codex ---
	_intel_row = HBoxContainer.new()
	_intel_row.add_theme_constant_override("separation", 6)
	_right_col.add_child(_intel_row)
	_intel_row.hide()

	_intel_toggle = UI.button("Strategic Intel  +", _toggle_intel, "quiet", 12)
	_intel_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_intel_toggle.custom_minimum_size.y = 38
	_intel_row.add_child(_intel_toggle)

	if _on_open_codex.is_valid():
		_codex_btn = UI.button("Tower Codex", _on_open_codex, "on", 12)
		_codex_btn.custom_minimum_size = Vector2(110, 38)
		_intel_row.add_child(_codex_btn)

	_intel_box = VBoxContainer.new()
	_intel_box.add_theme_constant_override("separation", 3)
	_intel_box.visible = false
	_right_col.add_child(_intel_box)
	var metrics := Data.route_metrics(map_def)
	_meta_lbl = UI.label("%s complexity  /  %s route  /  %d turns" % [
		Data.COMPLEXITY_LABEL[int(map_def.difficulty)], metrics.length_label, metrics.turns], 14, UI.DIM, true, true)
	_intel_box.add_child(_meta_lbl)
	for tip in Data.recommended_intel(map_id):
		_intel_box.add_child(UI.label("• " + tip, 12, UI.BODY, false, true))

	# --- Footer: Configuration Summary + Primary Action / Overwrite Confirm ---
	_footer = PanelContainer.new()
	_footer.add_theme_stylebox_override("panel", UI.plate(Color("0e1f33"), UI.EDGE, 1, 8, 8))
	_root_vbox.add_child(_footer)

	_footer_vbox = VBoxContainer.new()
	_footer_vbox.add_theme_constant_override("separation", 5)
	_footer.add_child(_footer_vbox)

	_summary_lbl = UI.label("", 15, UI.ICE, true, true)
	_footer_vbox.add_child(_summary_lbl)

	_cta_row = HBoxContainer.new()
	_cta_row.add_theme_constant_override("separation", 8)
	_footer_vbox.add_child(_cta_row)

	_customize = UI.button("Customize", _toggle_options, "nav", 16)
	_customize.custom_minimum_size.x = 158
	_cta_row.add_child(_customize)
	_network_btn.custom_minimum_size.x = 106
	_network_btn.size_flags_horizontal = Control.SIZE_FILL
	_cta_row.add_child(_network_btn)

	_resume_btn = UI.button("Resume Saved", _handle_resume, "on", 14)
	_resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resume_btn.custom_minimum_size.y = Layout.MIN_TOUCH_HEIGHT
	_cta_row.add_child(_resume_btn)

	_start_btn = UI.button("Start", _handle_start_pressed, "gold", 16)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.custom_minimum_size.y = Layout.MIN_TOUCH_HEIGHT
	_cta_row.add_child(_start_btn)

	_confirm_row = HBoxContainer.new()
	_confirm_row.add_theme_constant_override("separation", 8)
	_confirm_row.visible = false
	_footer_vbox.add_child(_confirm_row)

	_confirm_lbl = UI.label("", 12, UI.SUN, true, true)
	_confirm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_row.add_child(_confirm_lbl)

	_confirm_cancel_btn = UI.button("Cancel", _cancel_overwrite, "quiet", 13)
	_confirm_cancel_btn.custom_minimum_size = Vector2(88, Layout.MIN_TOUCH_HEIGHT)
	_confirm_row.add_child(_confirm_cancel_btn)

	_confirm_go_btn = UI.button("Replace Save", _confirm_overwrite, "warn", 13)
	_confirm_go_btn.custom_minimum_size = Vector2(126, Layout.MIN_TOUCH_HEIGHT)
	_confirm_row.add_child(_confirm_go_btn)

	_wire_focus()

func _wire_focus() -> void:
	var diff_list: Array[Button] = []
	for m in Data.DIFFICULTY_ORDER:
		diff_list.append(_diff_btns[m])
	var stride := _diff_grid.columns
	for i in diff_list.size():
		var b := diff_list[i]
		b.focus_neighbor_top = _back_btn.get_path() if i < stride else diff_list[i - stride].get_path()
		b.focus_neighbor_bottom = diff_list[i + stride].get_path() if i + stride < diff_list.size() else _rules.get_path()
	_back_btn.focus_neighbor_right = _fav_btn.get_path()
	_fav_btn.focus_neighbor_left = _back_btn.get_path()
	_resume_btn.focus_neighbor_right = _start_btn.get_path()

func _apply_layout() -> void:
	var w := size.x
	var h := size.y
	var tiny := h < 390
	var stack := w < 500 or h > w
	var rows := w >= 840 and h >= 526 and not stack
	_split.vertical = stack
	_diff_grid.columns = 1 if rows else 2
	_wire_focus()
	_title_lbl.add_theme_font_size_override("font_size", 15 if tiny else 22)
	_back_btn.custom_minimum_size = Vector2(78 if tiny else 92, 34 if tiny else Layout.MIN_TOUCH_HEIGHT)
	_fav_btn.custom_minimum_size = Vector2(54 if tiny else 60, 34 if tiny else Layout.MIN_TOUCH_HEIGHT)
	if stack:
		_left_col.custom_minimum_size = Vector2(0, clampf(h * 0.28, 95, 190))
		_left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_left_col.size_flags_vertical = Control.SIZE_FILL
	else:
		var lw := floorf(w * (0.565 if rows else 0.47))
		_left_col.custom_minimum_size = Vector2(lw, 0)
		_left_col.size_flags_horizontal = Control.SIZE_FILL
		_left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_credits.add_theme_font_size_override("font_size", 13 if w < 650 else 18)
	_customize.custom_minimum_size.x = 104 if w < 650 else 165
	_rules.custom_minimum_size.y = 36 if tiny else 52
	_right_col.add_theme_constant_override("separation", 3 if tiny else 7)
	_footer.get_theme_stylebox("panel").content_margin_top = 3 if tiny else 8
	_footer.get_theme_stylebox("panel").content_margin_bottom = 3 if tiny else 8
	_desc_lbl.add_theme_font_size_override("font_size", 15 if w < 960 else 18)
	_diff_grid.add_theme_constant_override("v_separation", 7 if h < 540 else 12)
	for m in _diff_btns:
		var b: Button = _diff_btns[m]
		b.custom_minimum_size.y = floorf((h - 316.) / 4.) if rows else clampf(h * 0.12 if stack else (h - 211.) * 0.45, 48, 146)
		b.add_theme_font_size_override("font_size", _card_font())
		b.text = _format_difficulty(b.get_meta("summary", b.text))
	_start_btn.custom_minimum_size.y = 48 if tiny else 70
	_resume_btn.custom_minimum_size.y = 48 if tiny else 70

func _draw_selection(button: Button, tone: Color) -> void:
	if not button.button_pressed:
		return
	var center := Vector2(button.size.x - 15, 13)
	button.draw_circle(center, 9, tone, true, -1, true)
	button.draw_polyline(PackedVector2Array([
		center + Vector2(-5, 0), center + Vector2(-1, 4), center + Vector2(5, -4)
	]), UI.INK, 2.5, true)

func _format_difficulty(summary: String) -> String:
	return summary.replace("\n", "     ") if _diff_grid.columns == 1 else summary

func _card_font() -> int:
	if _diff_grid.columns == 1:
		return clampi(int(size.x / 56.), 14, 21)
	return clampi(int((size.x if _split.vertical else size.x * 0.51) / 27.), 10, 21)

func _select_mode(mode: String) -> void:
	selected_mode = mode
	_confirming_overwrite = false
	_refresh_all()

func _toggle_favorite() -> void:
	Data.toggle_favorite(map_id)
	_prefs = Data.load_prefs()
	_refresh_favorite()
	if _on_favorite_changed.is_valid():
		_on_favorite_changed.call(map_id)

func _toggle_overlays() -> void:
	var next := not bool(_prefs.get("show_overlays", false))
	_prefs.show_overlays = next
	Data.set_overlay_pref(next)
	_preview.set_overlays(next)
	_refresh_overlay_btn()

func _toggle_rules() -> void:
	_detail_panel.visible = not _detail_panel.visible
	_rules.text = "Boss and special rules  -" if _detail_panel.visible else "Boss and special rules  +"
	if _detail_panel.visible:
		_reveal_with_header(_rules)
	else:
		_right_scroll.scroll_vertical = 0

func _reveal_with_header(control: Control) -> void:
	await get_tree().process_frame
	if is_inside_tree() and control.is_visible_in_tree():
		_right_scroll.scroll_vertical = int(control.position.y)

func _toggle_options() -> void:
	var expanded := not _mode_row.visible
	if _detail_panel.visible:
		_toggle_rules()
	if _intel_box.visible:
		_toggle_intel()
	_diff_hdr.text = "CUSTOMIZE" if expanded else "CHOOSE DIFFICULTY"
	_diff_grid.visible = not expanded
	_rules.visible = not expanded
	_mode_row.visible = expanded
	_intel_row.visible = expanded
	_mod_note.visible = expanded
	_mod_wrap.visible = expanded and not _mod_btns.is_empty()
	_mode_hint.visible = expanded
	_network_btn.reparent(_mode_row if expanded else _cta_row, false)
	if not expanded:
		_cta_row.move_child(_network_btn, 1)
	_network_btn.visible = expanded or not _resume_btn.visible
	_update_start_neighbor()
	_customize.text = "Done" if expanded else "Customize"
	_right_scroll.scroll_vertical = 0
	if expanded:
		_overlay_btn.grab_focus()
	else:
		_diff_btns[selected_mode].grab_focus()

func _toggle_intel() -> void:
	_intel_box.visible = not _intel_box.visible
	if _intel_box.visible:
		_reveal_with_header(_intel_row)
	_intel_toggle.text = "Strategic Intel  -" if _intel_box.visible else "Strategic Intel  +"

func _toggle_modifier(mod_id: String) -> void:
	if mod_id == Progression.get_active_modifier():
		Progression.set_active_modifier("")
	elif mod_id == Progression.get_active_modifier_2():
		Progression.set_active_modifier_2("")
	elif Progression.get_active_modifier() == "":
		Progression.set_active_modifier(mod_id)
	else:
		Progression.set_active_modifier_2(mod_id)
	_confirming_overwrite = false
	_refresh_all()

func _on_endless_pressed() -> void:
	# Existing simulation unlocks Endless only after securing a campaign victory checkpoint.
	if _can_resume_endless():
		_handle_resume()

func _on_toggle_network() -> void:
	var cur := bool(Progression.get_settings().get("mana_network_enabled", false))
	Progression.set_setting("mana_network_enabled", not cur)
	_confirming_overwrite = false
	_refresh_all()

func _can_resume_endless() -> bool:
	return not _saved_info.is_empty() and int(_saved_info.map_id) == map_id and _saved_info.resume_kind == "endless"

func _refresh_favorite() -> void:
	var fav := Data.is_favorite(map_id, _prefs)
	_fav_btn.text = "Fav" if fav else "+ Fav"
	_fav_btn.tooltip_text = "Remove from favorites" if fav else "Add to favorites"
	_fav_btn.accessibility_name = _fav_btn.tooltip_text
	UI.style(_fav_btn, "gold" if fav else "quiet", 12)

func _refresh_overlay_btn() -> void:
	var on := bool(_prefs.get("show_overlays", false))
	_overlay_btn.text = "Grid On" if on else "Grid Off"
	UI.style(_overlay_btn, "selected" if on else "quiet", 14)

func _refresh_all() -> void:
	_saved_info = Data.checkpoint_info(Progression.checkpoint())
	var cfg := Progression.get_run_config()
	var medals: Dictionary = _progress.get("medals", {})
	var best_by_mode: Dictionary = _progress.get("best_by_mode", {})

	_refresh_favorite()
	_refresh_overlay_btn()

	_stats_lbl.visible = int(_progress.get("best_wave", 0)) > 0 or _progress.get("has_endless", false)
	# Personal record summary line
	var parts := PackedStringArray()
	if int(_progress.get("best_wave", 0)) > 0:
		parts.append("Best wave %d" % int(_progress.best_wave))
	if _progress.get("has_endless", false):
		parts.append("Endless W%d" % int(_progress.endless_best))
	if _progress.get("mastered", false):
		parts.append("MASTERED")
	else:
		parts.append("%d/4 medals" % int(_progress.get("earned_count", 0)))
	_stats_lbl.text = " · ".join(parts)

	# Difficulty cards with distinct ManaNet accents per tier
	for mode in Data.DIFFICULTY_ORDER:
		var btn: Button = _diff_btns[mode]
		var s := Data.starting_summary(map_id, mode, cfg)
		var earned := bool(medals.get(mode, false))
		var status: String = str(Data.DIFFICULTY_RANK[mode]) + " Won" if earned else ("Best W%d" % int(best_by_mode.get(mode, 0)) if int(best_by_mode.get(mode, 0)) > 0 else "Unplayed")
		var record := "  /  Won" if earned else ""
		btn.text = "%s%s\n%d waves · %d Integrity" % [Data.DIFFICULTY_LABEL[mode], record, s.waves, s.lives]
		btn.set_meta("summary", btn.text)
		btn.text = _format_difficulty(btn.text)
		btn.set_pressed_no_signal(mode == selected_mode)
		btn.tooltip_text = "%s  /  %s" % [Data.DIFFICULTY_DESC[mode], status]
		btn.accessibility_name = "%s difficulty, %d waves, %d integrity, %s" % [Data.DIFFICULTY_LABEL[mode], s.waves, s.lives, status]
		var accent: Color = DIFFICULTY_TONE.get(mode, UI.CYAN)
		var is_sel: bool = mode == selected_mode
		var fsize := _card_font()
		UI.style(btn, "selected" if is_sel else "nav", fsize)
		var bg := Color("102034").lerp(accent, 0.16) if is_sel else Color("0d1c30")
		var border := accent if is_sel else Color(accent, 0.55)
		var inset := 4 if size.x < 650 else 8
		var plate := UI.plate(bg, border, 3 if is_sel else 1, inset, inset)
		plate.corner_detail = 6
		btn.add_theme_stylebox_override("normal", plate)
		btn.add_theme_stylebox_override("pressed", plate)
		btn.add_theme_stylebox_override("hover_pressed", plate)
		btn.add_theme_stylebox_override("hover", UI.plate(Color(accent, 0.24), accent, 2, inset, inset))
		btn.add_theme_stylebox_override("focus", UI.plate(Color.TRANSPARENT, UI.ICE, 2, inset, inset))

	# Progressive disclosure detail for selected difficulty
	var sel := Data.starting_summary(map_id, selected_mode, cfg)
	var final_boss_id := str(Director.BOSSES.get(int(sel.waves), ""))
	var final_boss_name := str(Director.ROSTER.get(final_boss_id, [final_boss_id])[0]) if final_boss_id != "" else ""
	_credits.text = "%d starting Credits" % sel.gold
	_start_btn.text = "Start " + str(Data.DIFFICULTY_LABEL[selected_mode])
	var detail_lines := PackedStringArray(["%.1fx Shards on victory" % sel.rp_mult])
	if final_boss_name != "":
		detail_lines.append("Wave %d boss  /  %s" % [int(sel.waves), final_boss_name])
	var district := preload("res://simulation/core/DistrictMechanics.gd").mechanic_summary(map_id)
	if district != "":
		_desc_lbl.text = district
	if sel.sell_disabled:
		detail_lines.append("Modifier rule: selling disabled.")
	if not (sel.disabled_towers as Array).is_empty():
		var dis_names := PackedStringArray()
		for dt in sel.disabled_towers:
			dis_names.append(str(Data.Towers.TOWER_TYPES.get(dt, {}).get("name", str(dt).capitalize())))
		detail_lines.append("Disabled defenders: " + ", ".join(dis_names))
	if sel.starting_tower != "":
		var st_name := str(Data.Towers.TOWER_TYPES.get(sel.starting_tower, {}).get("name", sel.starting_tower.capitalize()))
		detail_lines.append("Starting perk: free %s" % st_name)
	if int(best_by_mode.get(selected_mode, 0)) > 0:
		detail_lines.append("Personal best on %s  /  Wave %d" % [selected_mode.capitalize(), int(best_by_mode[selected_mode])])
	_detail_lbl.text = "\n".join(detail_lines)

	# Endless mode state (reflects actual simulation unlock rules)
	var endless_ready := _can_resume_endless()
	_endless_btn.disabled = not endless_ready
	if endless_ready:
		_endless_btn.text = "Endless W%d" % int(_saved_info.wave)
		UI.style(_endless_btn, "gold", 15)
		_mode_hint.text = "Your saved Wave 60 victory on this map can enter Endless (6 Shards per 5 clears)."
	else:
		_endless_btn.text = "Endless"
		UI.style(_endless_btn, "quiet", 14)
		_mode_hint.text = "Endless opens at a saved wave 60 victory. Links pair nearby defenders for bonuses."
	var net_on := bool(Progression.get_settings().get("mana_network_enabled", false))
	if _network_btn:
		_network_btn.text = "Links ON" if net_on else "Links OFF"
		UI.style(_network_btn, "selected" if net_on else "quiet", 15)
		if net_on:
			_mode_hint.text += " Mana Network active (Cryo+Tesla, Cryo+Nova, Tesla+Plasma, Flux+Nova)."

	# Modifiers
	var active: Array = Progression.get_active_modifier_ids()
	var mod1 := str(active[0]) if not active.is_empty() else ""
	for mid in _mod_btns:
		var mbtn: Button = _mod_btns[mid]
		var is_on: bool = mid in active
		mbtn.set_pressed_no_signal(is_on)
		UI.style(mbtn, "selected" if is_on else "quiet", 12)
		if active.size() == 1 and not is_on:
			var compat := Progression._modifiers_compatible(mod1, mid)
			mbtn.disabled = not compat
			mbtn.modulate.a = 1.0 if compat else 0.4
		else:
			mbtn.disabled = false
			mbtn.modulate.a = 1.0
	if not _mod_btns.is_empty():
		if active.is_empty():
			_mod_note.text = "Optional: select up to 2 compatible modifiers for higher Shard rewards."
		else:
			_mod_note.text = "Active Shards multiplier: %.1fx (applied on victory)." % sel.rp_mult

	# Configuration summary & Save continuity
	var mod_names := PackedStringArray()
	for entry in Progression.MAP_MODIFIERS:
		if entry[0] in active:
			mod_names.append(str(entry[2]))
	if net_on and not mod_names.is_empty():
		mod_names.append("Links on")
	_summary_lbl.visible = not mod_names.is_empty()
	_summary_lbl.text = "Active  /  " + "  +  ".join(mod_names)
	var has_save := not _saved_info.is_empty()
	var same_map_save := has_save and int(_saved_info.map_id) == map_id
	_resume_btn.visible = same_map_save
	_network_btn.visible = _mode_row.visible or not same_map_save
	if same_map_save:
		_resume_btn.text = "Resume %s" % _saved_info.label if not endless_ready else "Enter Endless"
		_resume_btn.tooltip_text = str(_saved_info.mode).capitalize()
	UI.style(_resume_btn, "gold", 16)
	UI.style(_start_btn, "nav" if same_map_save else "gold", 17)
	_update_start_neighbor()

	_cta_row.visible = not _confirming_overwrite
	_confirm_row.visible = _confirming_overwrite
	if _confirming_overwrite and has_save:
		_confirm_lbl.text = "Replace saved %s on %s (%s)?" % [_saved_info.label, _saved_info.map_name, str(_saved_info.mode).capitalize()]

func _update_start_neighbor() -> void:
	var adjacent := _resume_btn if _resume_btn.visible else (_customize if _mode_row.visible else _network_btn)
	_start_btn.focus_neighbor_left = adjacent.get_path()

func _handle_start_pressed() -> void:
	if not _saved_info.is_empty() and not _confirming_overwrite:
		_confirming_overwrite = true
		_refresh_all()
		_confirm_cancel_btn.grab_focus()
		return
	_confirm_overwrite()

func _cancel_overwrite() -> void:
	_confirming_overwrite = false
	_refresh_all()
	_start_btn.grab_focus()

func _confirm_overwrite() -> void:
	_confirming_overwrite = false
	if _on_start.is_valid():
		_on_start.call(map_id, selected_mode)

func _handle_resume() -> void:
	if _on_resume.is_valid():
		_on_resume.call()

func _handle_back() -> void:
	if _confirming_overwrite:
		_cancel_overwrite()
		return
	if _on_back.is_valid():
		_on_back.call()

func handle_cancel() -> bool:
	if _confirming_overwrite:
		_cancel_overwrite()
		return true
	if _mode_row.visible:
		_toggle_options()
	elif _detail_panel.visible:
		_toggle_rules()
	else:
		_handle_back()
	return true
