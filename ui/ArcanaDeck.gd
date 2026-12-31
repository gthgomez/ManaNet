extends Control
## Angular bezels and cutouts shared by the live HUD controls. Art-only child
## controls always ignore input. Real Buttons retain focus, labels and shortcuts.
const PLATE: Texture2D = preload("res://art/references/authoritative/nov-2026/reference_c_gameplay.png")
const STENCIL := preload("res://rendering/arcana/Stencil.gdshader")
const HEADS := {
	"archer":Rect2(345,815,76,81), "mage":Rect2(565,814,77,80),
	"cannon":Rect2(784,814,86,80), "sniper":Rect2(1015,814,85,80),
	"frost":Rect2(1238,812,81,84), "lightning":Rect2(1464,811,79,84)
}
const TechArt := preload("res://rendering/TechArt.gd")
const SVG_ICONS := {
	"conduit": "res://assets/sprites/production/towers/mana_conduit.svg",
	"prism": "res://assets/sprites/production/towers/prism_array.svg",
	"foundry": "res://assets/sprites/production/towers/drone_foundry.svg",
	"entropy": "res://assets/sprites/production/towers/entropy_well.svg",
	"chrono": "res://assets/sprites/production/towers/chrono_anchor.svg",
	"firewall": "res://assets/sprites/production/towers/firewall_generator.svg",
}

static func tower_icon(ttype: String) -> TextureRect:
	if HEADS.has(ttype):
		return stencil(HEADS[ttype])
	var node := TextureRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if SVG_ICONS.has(ttype) and ResourceLoader.exists(SVG_ICONS[ttype]):
		node.texture = load(TechArt.resolve(SVG_ICONS[ttype], true))
	return node

static func apply_tower_icon(node: TextureRect, ttype: String) -> void:
	if HEADS.has(ttype):
		if not (node.texture is AtlasTexture):
			var image := AtlasTexture.new()
			image.atlas = PLATE
			image.filter_clip = true
			node.texture = image
		(node.texture as AtlasTexture).region = HEADS[ttype]
		if node.material == null:
			var mat := ShaderMaterial.new()
			mat.shader = STENCIL
			node.material = mat
	elif SVG_ICONS.has(ttype) and ResourceLoader.exists(SVG_ICONS[ttype]):
		node.texture = load(TechArt.resolve(SVG_ICONS[ttype], true))
		node.material = null
var gold := false
var active := false
var dim := false
var hot := false

static func stencil(rect: Rect2) -> TextureRect:
	var image := AtlasTexture.new()
	image.atlas = PLATE
	image.region = rect
	image.filter_clip = true
	var node := TextureRect.new()
	node.texture = image
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.material = ShaderMaterial.new()
	(node.material as ShaderMaterial).shader = STENCIL
	return node

static func card_layout(icon: TextureRect, title: Label, price: Label, w: float, h: float) -> void:
	var horizontal := w>=112.
	var font_px := clampi(int(w*.102),11,16)
	title.add_theme_font_size_override("font_size",font_px)
	price.add_theme_font_size_override("font_size",font_px+1)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if horizontal else HORIZONTAL_ALIGNMENT_CENTER
	price.horizontal_alignment = title.horizontal_alignment
	var coin: TextureRect = price.get_node("Coin")
	coin.visible = horizontal
	# On roomy landscape docks the weapon silhouette is the touch target.
	# The accessible name stays on the button, including for keyboard users.
	title.visible = w < 128. or h < 66.
	if not title.visible:
		var diameter := minf(h * .68, w * .8)
		icon.position = Vector2((w-diameter)*.5, 0.)
		icon.size = Vector2.ONE * diameter
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price.position = Vector2(10., h*.64)
		price.size = Vector2(w-10.,h*.34)
		price.add_theme_font_size_override("font_size",clampi(int(h*.235),14,21))
		coin.position = Vector2(price.size.x*.5 - 42., h*.055)
		coin.size = Vector2.ONE * (h*.222)
		return
	if horizontal:
		var edge := minf(h*.79,w*.39)
		var x := edge + 10.
		icon.position = Vector2(5,(h-edge)*.5)
		icon.size = Vector2(edge,edge)
		title.text = title.text.replace(" ","\n")
		title.position = Vector2(x,h*.065)
		title.size = Vector2(w-x-2.,h*.565)
		price.position = Vector2(x+font_px+4.,h*.615)
		price.size = Vector2(w-price.position.x-2.,h*.31)
		coin.position = Vector2(-font_px-4.,1.)
		coin.size = Vector2(font_px+1,h*.27)
	else:
		var small_px := clampi(int(w * .115), 9, 11)
		title.add_theme_font_size_override("font_size", small_px)
		icon.position = Vector2(w*.29,3.)
		icon.size = Vector2(w*.42,h*.37)
		title.text = title.text.replace("\n"," ")
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.position = Vector2(2.,h*.39)
		title.size = Vector2(w-4.,h*.37)
		price.position = Vector2(0,h*.732)
		price.size = Vector2(w,h*.25)

func fit(parent: Control) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	parent.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func frame(b: Button, is_gold := false) -> void:
	fit(b)
	var empty := StyleBoxEmpty.new()
	for state in ["normal","hover","pressed","disabled","hover_pressed","focus"]:
		b.add_theme_stylebox_override(state,empty)
	b.add_theme_color_override("font_color",Color("f4f6ff"))
	b.add_theme_color_override("font_pressed_color",Color.WHITE)
	b.add_theme_color_override("font_hover_color",Color.WHITE)
	b.mouse_entered.connect(_on_hot.bind(true))
	b.mouse_exited.connect(_on_hot.bind(false))
	b.focus_entered.connect(queue_redraw)
	b.focus_exited.connect(queue_redraw)
	b.button_down.connect(queue_redraw)
	b.button_up.connect(queue_redraw)
	if b.toggle_mode:
		b.toggled.connect(_toggle)
	gold = is_gold
	active = b.button_pressed

func _on_hot(value: bool) -> void:
	hot = value
	queue_redraw()

func _toggle(value: bool) -> void:
	active = value
	queue_redraw()

func _draw() -> void:
	var btn := get_parent() as Button
	var focus := btn != null and btn.has_focus()
	var highlight := btn != null and (hot or focus) and not btn.disabled
	var use_gold := (gold or active) and (btn == null or not btn.disabled)
	var edge := Color("95a9c4") if not dim else Color("586b85")
	var a := Color("1c2b40")
	var b := Color("0b1321")
	if use_gold:
		edge = Color("ffdd85")
		a = Color("795620")
		b = Color("493117")
	if highlight:
		edge = Color("fff1be") if use_gold else Color("65efff")
		a = a.lightened(.12)
		b = b.lightened(.07)
	var w := size.x
	var h := size.y
	if w < 4. or h < 4.:
		return
	var bezel := StyleBoxFlat.new()
	bezel.bg_color = a.lerp(b,.52) if (highlight or use_gold) else Color("0b1a2be8")
	bezel.set_corner_radius_all(14)
	bezel.border_color = edge if (highlight or use_gold) else Color("294057")
	bezel.set_border_width_all(2 if (focus or use_gold) else 1)
	draw_style_box(bezel,Rect2(Vector2.ONE,size-Vector2.ONE*2.))
