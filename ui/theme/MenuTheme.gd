extends "res://ui/theme/GameTheme.gd"
## Front-end styles use fixed geometry. Focus, hover and press never move a hit target.
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")
const City := preload("res://ui/widgets/LobbyArt.gd")
const INK := Color("091423")
const ICE := Color("eff6ff")
const BODY := Color("c5d6eb")
const MINT := Color("64f5d0")
const SUN := Color("ffce6c")
const EDGE := Color("506885")
const DIM := Color("96b1cc")
const ROSE := Color("ff8799")
const SURFACE := Color("102035f7")
const SHARD := preload("res://assets/sprites/production/ui/shards.svg")

static func city(parent: Control, home := false) -> void:
	var art := City.new()
	art.home = home
	art.name = "Arcana"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	parent.move_child(art, 1)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func plate(bg: Color, line: Color, width := 1, pad := 0, cut := 8) -> StyleBoxFlat:
	var box := style_box(bg, line, width, cut)
	box.corner_detail = 1
	box.set_content_margin_all(pad)
	return box

## Shared frame for battle overlays. The thin inner keyline leaves focus rings clear.
static func modal(panel: PanelContainer, pad := 14) -> void:
	var box := plate(Color("0b192bfc"), EDGE, 2, pad, 14)
	box.shadow_size = 14
	box.shadow_color = Color("01071188")
	panel.add_theme_stylebox_override("panel", box)
	panel.clip_contents = true
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

static func section(title: String, tint := MINT) -> Label:
	var node := label(title, 12, tint)
	font(node, true, 2)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return node

static func font(ctrl: Control, bold := false, tracking := 0) -> void:
	var face := FontVariation.new()
	face.base_font = ThemeDB.fallback_font
	face.variation_embolden = 0.78 if bold else 0.0
	face.spacing_glyph = tracking
	ctrl.add_theme_font_override("font", face)

static func label(value: String, px := 16, color := ICE, bold := false, wrap := false) -> Label:
	var node := Label.new()
	node.text = value
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_size_override("font_size", px)
	node.add_theme_color_override("font_color", color)
	if bold:
		font(node, true)
	if wrap:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return node

static func button(value: String, action: Callable, kind := "nav", px := 16) -> Button:
	var btn := Button.new()
	btn.text = value
	btn.custom_minimum_size.y = Layout.MIN_TOUCH_HEIGHT
	style(btn, kind, px)
	btn.pressed.connect(action)
	return btn

static func style(btn: Button, kind := "nav", px := 16) -> void:
	if not btn.has_meta("menu_style"):
		btn.set_meta("menu_style", true)
		btn.pressed.connect(_on_button_pressed.bind(btn))
		btn.draw.connect(_trim.bind(btn))
		btn.add_theme_constant_override("icon_max_width", 26)
		btn.add_theme_constant_override("h_separation", 12)
		font(btn, true)
	btn.set_meta("finish", kind)
	var base := Color("15273eef")
	var line := EDGE
	var fg := ICE
	match kind:
		"gold":
			base = SUN
			line = Color("fff1bb")
			fg = INK
		"selected":
			base = Color("12374b")
			line = CYAN
			fg = Color("93f4ff")
		"on":
			base = Color("0d3739")
			line = Color("318b85")
			fg = MINT
		"warn":
			base = Color("382333")
			line = Color("a65769")
			fg = ROSE
		"quiet":
			base = Color("0b182bcc")
			line = Color("354d67")
			fg = BODY
	var edge := 2 if kind == "gold" else 1
	var normal := plate(base, line, edge, 5)
	if kind == "gold":
		normal.shadow_size = 8
		normal.shadow_color = Color("ed9e2836")
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", plate(base.lightened(.14), line.lightened(.46), 2, 5))
	btn.add_theme_stylebox_override("pressed", plate(base.darkened(.17), line, 2, 5))
	btn.add_theme_stylebox_override("disabled", plate(Color("0c192a"), Color("34475c"), 1, 5))
	var focus := plate(Color.TRANSPARENT, Color.WHITE, 2, 0)
	focus.draw_center = false
	focus.set_expand_margin_all(2)
	btn.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(state, fg)
	btn.add_theme_color_override("font_disabled_color", DIM)
	btn.add_theme_font_size_override("font_size", px)

static func _trim(btn: Button) -> void:
	if btn.get_meta("finish") != "gold" or btn.disabled:
		return
	var w := btn.size.x
	var h := btn.size.y
	var light := Color("fffff454")
	var clear := Color("ffffff00")
	btn.draw_polygon(PackedVector2Array([Vector2(9,3),Vector2(w-9,3),Vector2(w-3,h*.24),Vector2(3,h*.24)]),
		PackedColorArray([light,light,clear,clear]))
	var bronze := Color("b760144a")
	btn.draw_polygon(PackedVector2Array([Vector2(3,h*.76),Vector2(w-3,h*.76),Vector2(w-9,h-4),Vector2(9,h-4)]),
		PackedColorArray([clear,clear,bronze,bronze]))
	btn.draw_line(Vector2(10, 3), Vector2(w-10, 3), Color("fff5c8bd"), 2)
	btn.draw_line(Vector2(10, h-4), Vector2(w-10, h-4), Color("c7792699"), 3)
	if w < 190:
		return
	for x in [w*.12, w*.88]:
		var a := Vector2(x-h*.27, h-6)
		var b := Vector2(x+h*.27, 5)
		btn.draw_line(a, b, Color("99521872"), 1.4, true)
		btn.draw_line(a+Vector2.RIGHT, b+Vector2.RIGHT, Color("fff7c496"), 1.2, true)

static func header(bar: HBoxContainer, title: Label, back: Button, balance: Control = null) -> void:
	style(back)
	back.text = "‹  Back"
	bar.add_theme_constant_override("separation", 5)
	title.add_theme_color_override("font_color", ICE)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	font(title, true, 2)
	if not balance:
		balance = Control.new()
		bar.add_child(balance)
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE

static func place_header(bar: HBoxContainer, rect: Rect2) -> void:
	var compact := rect.size.x < 540
	var side := 68.0 if compact else 148.0
	var back: Button = bar.get_child(0)
	var title: Label = bar.get_child(1)
	var end: Control = bar.get_child(2)
	back.custom_minimum_size = Vector2(side, 48)
	end.custom_minimum_size.x = side
	back.text = "‹" if compact else "‹  Back"
	back.tooltip_text = "Back to menu"
	back.add_theme_font_size_override("font_size", 25 if compact else 17)
	title.add_theme_font_size_override("font_size", 15 if compact else (22 if rect.size.x < 660 else 29))
	Layout.apply_rect(bar, Rect2(rect.position, Vector2(rect.size.x, 48)))

static func balance_pill(amount: Label) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", plate(Color("091422ee"), EDGE, 1, 5))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	pill.add_child(row)
	var icon := TextureRect.new()
	icon.texture = SHARD
	icon.custom_minimum_size.x = 22
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var caption := label("Shards", 15, BODY)
	row.add_child(caption)
	row.add_child(amount)
	return pill

static func compact_balance(pill: PanelContainer, compact: bool) -> void:
	pill.get_child(0).get_child(1).visible = not compact

static func list(scroll: ScrollContainer) -> void:
	scroll.scroll_deadzone = 10
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var rail := scroll.get_v_scroll_bar()
	rail.add_theme_stylebox_override("scroll", plate(Color("0a1725"), INK, 0, 4, 3))
	for key in ["grabber", "grabber_highlight", "grabber_pressed"]:
		rail.add_theme_stylebox_override(key, plate(EDGE if key == "grabber" else CYAN, EDGE, 0, 4, 3))

static func go(screen: CanvasItem, path: String) -> void:
	if screen.has_meta("leaving"):
		return
	screen.set_meta("leaving", true)
	if not Progression.get_settings().get("reduce_motion", false):
		var fade := screen.create_tween()
		fade.tween_property(screen, "modulate:a", .35, .09)
		# The scene can close while fading. A callback bound to its tween
		# does not leave a suspended coroutine holding that tween alive.
		fade.tween_callback(_finish_transition.bind(screen, path))
	else:
		_finish_transition(screen, path)

static func _finish_transition(screen: CanvasItem, path: String) -> void:
	var err := screen.get_tree().change_scene_to_file(path)
	if err != OK:
		screen.remove_meta("leaving")
		screen.modulate.a = 1
		push_error("Cannot open %s (%s)" % [path, err])
