extends SceneTree
## Shares the live menu geometry with both the engine splash and the HTML shell.
## Regenerate the native PNG after a logo change with
## godot --headless --script tools/web/prepare_launch.gd -- native
const Mark := preload("res://ui/widgets/Wordmark.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var polygons := ""
	for i in BrandCopy.PRODUCT_NAME.length():
		var points := PackedStringArray()
		for p in Mark.glyph_at(i):
			points.append("%d,%d" % [Mark.OFFSETS[i]+p[0],p[1]])
		polygons += '<polygon points="%s" fill="url(#ice)"/>' % " ".join(points)
	var logo := '<defs><linearGradient id="ice" x2="0" y2="1"><stop stop-color="#fff"/><stop offset="1" stop-color="#bed6ef"/></linearGradient></defs>' + polygons
	logo += '<path d="M423 60L403 94H443Z" fill="#ffcf68"/>'
	if args.size() == 1 and args[0] == "native":
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="720">'
		svg += '<g transform="translate(240 300)">' + logo + '</g>'
		svg += '<path stroke="#456587" stroke-width="2" d="M315 450H590L602 462H678L690 450H965"/>'
		svg += '<path fill="#66f5d0" d="M640 440L647 447L640 454L633 447Z"/></svg>'
		var splash := Image.new()
		var err := splash.load_svg_from_string(svg)
		if err == OK:
			err = splash.save_png("res://assets/arcana_boot.png")
		quit(err)
		return

	# Only the four scenery strips used by LobbyArt are needed before the pack loads.
	# Store them in one small WebP so the menu illustration itself is never visible.
	var city := Image.new()
	var read_error := city.load_png_from_buffer(FileAccess.get_file_as_bytes(
		"res://art/references/authoritative/nov-2026/reference_a_main_menu.png"))
	if read_error != OK:
		quit(read_error)
		return
	var atlas := Image.create_empty(1080, 1142, false, city.get_format())
	for region in [[0,85,464,799,0,0], [1219,85,453,799,464,0],
			[267,0,1080,208,0,799], [276,806,1080,135,0,1007]]:
		atlas.blit_rect(city, Rect2i(region[0],region[1],region[2],region[3]), Vector2i(region[4],region[5]))
	atlas.resize(864, 914, Image.INTERPOLATE_LANCZOS)
	var error := atlas.save_webp(args[1]+"/district.webp", false, .73)
	if error != OK:
		quit(error)
		return
	var html := FileAccess.get_file_as_string(args[0])
	var shell := FileAccess.open("res://launch.html", FileAccess.WRITE)
	shell.store_string(html.replace("@LOGO@", logo).replace("@TAGLINE@", BrandCopy.PRODUCT_TAGLINE).replace("@ID@", BrandCopy.SENTINEL_ID))
	shell.close()
	quit()
