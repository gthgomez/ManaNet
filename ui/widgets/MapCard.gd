extends PanelContainer

const UI := preload("res://ui/theme/MenuTheme.gd")
const Art := preload("res://rendering/ui/MapScenicThumb.gd")
const MedalStrip := preload("res://ui/widgets/MedalStrip.gd")

var map_id: int
var play := Button.new()
var fav_btn := Button.new()
var thumb: Control
var shade: TextureRect
var title: Label
var medals: MedalStrip
var _tag: Label
var _is_fav := false
var _on_fav: Callable
const Data := preload("res://ui/MapExplorerData.gd")

func _init(map: Dictionary, launch: Callable, progress: Dictionary = {}, favorite := false, saved := {}, on_fav: Callable = Callable()) -> void:
	mouse_filter = MOUSE_FILTER_PASS
	map_id = map.id
	_on_fav = on_fav
	var body := Control.new()
	body.mouse_filter = MOUSE_FILTER_PASS
	add_child(body)
	thumb = Art.new(map)
	set_meta("thumb", thumb)
	body.add_child(thumb)
	# Fade only the lower edge. Keep the circuit visible behind the label.
	shade = TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.fill_to = Vector2.DOWN
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color("030b1600"), Color("030b16fa")])
	shade.texture = fade
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	body.add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.anchor_top = .52
	title = UI.label(str(map.name), 20, UI.ICE, true)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = MOUSE_FILTER_IGNORE
	body.add_child(title)
	medals = MedalStrip.new(progress, true)
	medals.visible = progress.get("earned_count", 0) > 0 or progress.get("has_endless", false)
	body.add_child(medals)
	var label := ""
	if not saved.is_empty():
		label = str(saved.get("label", "Saved")).to_upper()
	elif progress.get("mastered", false):
		label = "MASTERED"
	elif map_id == 2 and progress.get("best_wave", 0) == 0:
		label = "START HERE"
	elif progress.get("best_wave", 0) > 0:
		label = "BEST W%d" % int(progress.best_wave)
	_tag = UI.label(label, 13, UI.INK, true)
	_tag.visible = label != ""
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tag.add_theme_stylebox_override("normal", UI.plate(UI.SUN if saved.is_empty() else UI.MINT, UI.ICE, 0, 3, 4))
	_tag.mouse_filter = MOUSE_FILTER_IGNORE
	body.add_child(_tag)

	# A single focusable target covers the illustration and name. A scroll cancels release.
	play.flat = true
	play.mouse_filter = MOUSE_FILTER_PASS
	play.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	play.accessibility_name = "Explore " + str(map.name)
	play.accessibility_description = str(map.desc) + " " + medals.accessibility_name
	play.tooltip_text = str(map.desc)
	for state in ["normal", "hover", "pressed", "focus"]:
		play.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	play.pressed.connect(launch)
	body.add_child(play)
	play.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	fav_btn.mouse_filter = MOUSE_FILTER_PASS
	fav_btn.flat = true
	fav_btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	fav_btn.pressed.connect(_toggle_fav)
	fav_btn.draw.connect(_star)
	body.add_child(fav_btn)
	set_favorite(favorite)
	for event in [play.focus_entered, play.focus_exited, play.mouse_entered, play.mouse_exited]:
		event.connect(_highlight)
	_highlight()
	resized.connect(_arrange)

func _star() -> void:
	var center := fav_btn.size * .5
	var radius := minf(center.x, center.y)
	var points := PackedVector2Array()
	for i in 10:
		var direction := Vector2.UP.rotated(i * TAU / 10.)
		points.append(center + direction * radius * (.62 if i % 2 == 0 else .30))
	fav_btn.draw_circle(center, radius * .91, Color("081425e8"))
	if _is_fav:
		fav_btn.draw_colored_polygon(points, UI.SUN)
	points.append(points[0])
	fav_btn.draw_polyline(points, UI.SUN if _is_fav else UI.ICE, 1.8, true)

func set_favorite(value: bool) -> void:
	_is_fav = value
	fav_btn.accessibility_name = ("Unfavorite " if value else "Favorite ") + title.text
	fav_btn.tooltip_text = fav_btn.accessibility_name
	fav_btn.queue_redraw()

func _toggle_fav() -> void:
	set_favorite(Data.toggle_favorite(map_id))
	if _on_fav.is_valid():
		_on_fav.call(map_id, _is_fav)

func _highlight() -> void:
	var focus := play.has_focus() or play.is_hovered()
	var edge := UI.CYAN if focus else UI.EDGE
	var rim := UI.plate(Color("071222"), edge, 4 if focus else 2, 0, 14)
	rim.corner_detail = 6
	add_theme_stylebox_override("panel", rim)
	title.add_theme_color_override("font_color", UI.MINT if focus else UI.ICE)

func _arrange() -> void:
	var compact := size.y < 142 or size.x < 215
	var footer := 25. if compact else 42.
	var width := size.x - 12.
	thumb.position = Vector2(4, 4)
	thumb.size = Vector2(size.x - 8., size.y - 10.)
	var side := 36. if compact else 52.
	fav_btn.position = Vector2(size.x - side - 8., 4.)
	fav_btn.size = Vector2.ONE * side
	_tag.position = Vector2(7, 6)
	_tag.add_theme_font_size_override("font_size", 10 if compact else 13)
	_tag.size = Vector2(80 if compact else 108, 18 if compact else 25)
	var inline_medals := width >= 315 and medals.visible
	var title_w := width - (126. if inline_medals else 8.)
	title.position = Vector2(12., size.y - footer - 5.)
	title.add_theme_font_size_override("font_size", clampi(int(title_w / 10.), 11, 16 if compact else 26))
	title.update_minimum_size()
	title.size = Vector2(title_w, footer)
	# Font metrics can settle after the parent resize during rotation.
	title.set_deferred("size", Vector2(title_w, footer))
	medals.position = Vector2(size.x - 130., size.y - footer * .5 - 14.) if inline_medals else Vector2(7., size.y - footer - 26.)
	medals.size = Vector2(118, 24)
