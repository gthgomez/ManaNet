extends PanelContainer

const UI := preload("res://ui/theme/MenuTheme.gd")
const Art := preload("res://rendering/ui/MapScenicThumb.gd")
const Data := preload("res://ui/MapExplorerData.gd")
const MedalStrip := preload("res://ui/widgets/MedalStrip.gd")
const RANK := ["", "LOW", "MODERATE", "HIGH"]
const TONE := [Color.WHITE, UI.MINT, UI.SUN, UI.ROSE]

var map_id: int = 0
var play: Button
var fav_btn: Button
var thumb: Control
var title: Label
var subtitle: Label
var difficulty: Label
var medals: MedalStrip
var description: Label
var flag: Label
var save_badge: Label
var _progress: Dictionary = {}
var _is_fav := false
var _has_save := false
var _recommended := false
var _on_fav: Callable

func _init(map: Dictionary, launch: Callable, p_progress: Dictionary = {}, p_fav := false, p_saved := {}, on_fav: Callable = Callable()) -> void:
	map_id = int(map.id)
	_progress = p_progress
	_is_fav = p_fav
	_has_save = not p_saved.is_empty()
	_on_fav = on_fav
	mouse_filter = Control.MOUSE_FILTER_PASS
	var body := Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(body)
	var rank: int = int(map.difficulty)
	_recommended = map.id == 2
	thumb = Art.new(map)
	set_meta("thumb", thumb)
	title = UI.label(str(map.name).to_upper(), 21, UI.ICE, true)
	var best_w := int(_progress.get("best_wave", 0))
	var sub_txt := str(Data.MAP_TAGS.get(map.id, map.subtitle))
	if _progress.get("mastered", false):
		sub_txt = "MASTERED · BEST W%d" % best_w
	elif best_w > 0:
		sub_txt = "BEST W%d · %s" % [best_w, sub_txt]
	subtitle = UI.label(sub_txt, 11, UI.MINT if best_w > 0 else UI.DIM, true)
	UI.font(subtitle, best_w > 0, 1)
	description = UI.label(str(map.desc), 16, UI.BODY, false, true)
	description.clip_text = true
	difficulty = UI.label(RANK[rank], 11, TONE[rank], true)
	difficulty.tooltip_text = "Map complexity (independent of campaign difficulty): %s" % Data.MAP_RECOMMEND_REASON.get(map.id, Data.COMPLEXITY_HINT.get(rank, ""))
	difficulty.add_theme_stylebox_override("normal", UI.plate(Color(TONE[rank], 0.12), Color(TONE[rank], 0.7), 1, 3, 7))
	medals = MedalStrip.new(_progress, true)
	play = UI.button("SELECT", launch, "gold", 18)
	play.accessibility_name = "Select %s" % map.name
	play.tooltip_text = "Explore %s and choose difficulty" % map.name
	fav_btn = UI.button("Fav" if _is_fav else "+ Fav", _toggle_fav, "gold" if _is_fav else "quiet", 14)
	fav_btn.accessibility_name = "Remove %s from favorites" % map.name if _is_fav else "Favorite %s" % map.name
	fav_btn.tooltip_text = fav_btn.accessibility_name
	for item in [thumb, title, subtitle, difficulty, medals, description, play, fav_btn]:
		body.add_child(item)
		if item != play and item != fav_btn:
			item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if item is Label:
			item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bonus := int(map.get("deployment_bonus", 0))
	if _progress.get("mastered", false) or _recommended or bonus > 0:
		var flag_txt := "MASTERED" if _progress.get("mastered", false) else ("RECOMMENDED" if _recommended else "+%d CREDITS" % bonus)
		var flag_bg := UI.MINT if _progress.get("mastered", false) else (UI.SUN if _recommended else UI.MINT)
		flag = UI.label(flag_txt, 11, UI.INK, true)
		flag.add_theme_stylebox_override("normal", UI.plate(flag_bg, UI.ICE, 0, 3, 4))
		flag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(flag)
	if _has_save:
		save_badge = UI.label(str(p_saved.get("label", "SAVED")).to_upper(), 11, UI.INK, true)
		save_badge.add_theme_stylebox_override("normal", UI.plate(UI.SUN, UI.ICE, 0, 3, 4))
		save_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		save_badge.tooltip_text = "Saved %s · %s" % [p_saved.get("label", ""), str(p_saved.get("mode", "")).capitalize()]
		body.add_child(save_badge)
	# Use button release semantics so a swipe through the gallery never opens a map.
	var inspect := Button.new()
	inspect.flat = true
	inspect.focus_mode = Control.FOCUS_NONE
	inspect.mouse_filter = Control.MOUSE_FILTER_PASS
	inspect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	inspect.accessibility_name = play.accessibility_name
	inspect.pressed.connect(launch)
	body.add_child(inspect)
	body.move_child(inspect, 0)
	inspect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	play.focus_entered.connect(_highlight)
	play.focus_exited.connect(_highlight)
	play.mouse_entered.connect(_highlight)
	play.mouse_exited.connect(_highlight)
	_highlight()
	resized.connect(_arrange)

func set_favorite(fav: bool) -> void:
	_is_fav = fav
	fav_btn.text = "Fav" if fav else "+ Fav"
	UI.style(fav_btn, "gold" if fav else "quiet", 14)
	fav_btn.tooltip_text = "Remove from favorites" if fav else "Add to favorites"
	fav_btn.accessibility_name = fav_btn.tooltip_text

func _toggle_fav() -> void:
	var now_fav := Data.toggle_favorite(map_id)
	set_favorite(now_fav)
	if _on_fav.is_valid():
		_on_fav.call(map_id, now_fav)

func _highlight() -> void:
	var focus := play.has_focus() or play.is_hovered()
	var mastered := bool(_progress.get("mastered", false))
	var edge := UI.CYAN if focus else (UI.MINT if mastered else (UI.SUN if _recommended else UI.EDGE))
	var frame := UI.plate(Color("101e30"), edge, 3 if mastered else 2, 0, 12)
	frame.shadow_size = 6 if mastered or focus else 4
	frame.shadow_color = Color(edge, 0.24 if mastered or focus else (0.14 if _recommended else 0.05))
	add_theme_stylebox_override("panel", frame)

func _arrange() -> void:
	var w := size.x
	var h := size.y
	if h < 244:
		_arrange_short(w, h)
		return
	var compact := h < 360
	var detail := h >= 360
	var pad := 10.0 if compact else 14.0
	var width := w - pad * 2.0
	var ph := 48.0 if compact else 50.0
	var title_h := 30.0
	var sub_h := 24.0 if detail else 0.0
	var medal_h := 24.0
	var desc_h := 36.0 if compact else 48.0
	var art_h := clampf(h - pad * 2.0 - ph - title_h - sub_h - medal_h - desc_h - 42.0, 0.0, 220.0)
	var y := pad
	thumb.visible = art_h >= 40.0
	if thumb.visible:
		thumb.position = Vector2(7, 7)
		thumb.size = Vector2(w - 14.0, art_h)
		y = art_h + 12.0
	if flag:
		flag.visible = thumb.visible
		flag.position = Vector2(12, 12)
		flag.size = Vector2(116, 23)
	if save_badge:
		save_badge.visible = true
		save_badge.position = Vector2(12, (40.0 if flag and flag.visible else 12.0)) if thumb.visible else Vector2(pad, 6)
		save_badge.size = Vector2(116, 23)
	fav_btn.position = Vector2(w - 82.0, 10)
	fav_btn.size = Vector2(72, 46)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", clampi(int(width / 10.0), 15, 22) if not compact else 16)
	title.position = Vector2(pad, y)
	title.size = Vector2(width, title_h)
	y += title_h
	subtitle.visible = detail
	if detail:
		subtitle.add_theme_font_size_override("font_size", 12 if w < 265 else 14)
		subtitle.position = Vector2(pad, y)
		subtitle.size = Vector2(width, sub_h)
		y += sub_h
	# Complexity badge + medal strip row
	difficulty.position = Vector2(pad, y + 3)
	difficulty.size = Vector2(82, 23)
	medals.position = Vector2(w - pad - 122.0, y + 2)
	medals.size = Vector2(122, 24)
	y += 30.0
	description.add_theme_font_size_override("font_size", 12 if compact else (13 if width < 258 else 14))
	description.position = Vector2(pad, y)
	description.size = Vector2(width, maxf(0.0, h - pad - ph - y - 4.0))
	play.position = Vector2(pad, h - pad - ph)
	play.size = Vector2(width, ph)

func _arrange_short(w: float, h: float) -> void:
	thumb.visible = w > 455 and h >= 120
	var left := floorf(w * 0.37) if thumb.visible else 10.0
	var width := w - left - 10.0
	subtitle.visible = false
	if thumb.visible:
		thumb.position = Vector2(7, 7)
		thumb.size = Vector2(left - 17.0, h - 14.0)
	if flag:
		flag.visible = thumb.visible
		flag.position = Vector2(12, 12)
		flag.size = Vector2(108, 22)
	if save_badge:
		save_badge.visible = true
		save_badge.position = Vector2(12, 38) if thumb.visible and flag else Vector2(12, 12)
		save_badge.size = Vector2(108, 22)
	fav_btn.position = Vector2(w - 58.0, 2)
	fav_btn.size = Vector2(50, 24)
	title.add_theme_font_size_override("font_size", 14 if h < 130 else 15)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.position = Vector2(left, 2)
	title.size = Vector2(maxf(40.0, width - 140.0), 23)
	difficulty.position = Vector2(w - 140.0, 3)
	difficulty.size = Vector2(78, 21)
	if thumb.visible:
		medals.position = Vector2(10, h - 26.0)
		medals.size = Vector2(left - 24.0, 22)
	else:
		medals.position = Vector2(left, h - 48.0 - 22.0)
		medals.size = Vector2(118, 22)
	var desc_top := 25.0
	var desc_bottom := h - 49.0 if thumb.visible else h - 72.0
	description.add_theme_font_size_override("font_size", 11 if h < 135 else (12 if h < 165 else 13))
	description.position = Vector2(left, desc_top)
	description.size = Vector2(width, maxf(0.0, desc_bottom - desc_top))
	play.position = Vector2(left, h - 48.0)
	play.size = Vector2(width, 48.0)
