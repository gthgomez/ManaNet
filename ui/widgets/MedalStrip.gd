extends Control
## Procedural ManaNet completion medal strip.
## Bronze (B) = Beginner, Silver (S) = Standard, Gold (H) = Hard, Platinum (E) = Expert.
## Uses distinct silhouettes and letter glyphs so completion is readable without color alone.

const Data := preload("res://ui/MapExplorerData.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")

const MEDAL_FILL := {
	"beginner": Color("c98448"),
	"standard": Color("b8c9de"),
	"hard": Color("ffce6c"),
	"expert": Color("8cf7f2"),
}
const MEDAL_EDGE := {
	"beginner": Color("f3be87"),
	"standard": Color("edf5ff"),
	"hard": Color("fff1bb"),
	"expert": Color("e9ffff"),
}

var _progress: Dictionary = {}
var _compact := false

func _init(progress: Dictionary = {}, compact := false) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compact = compact
	set_progress(progress)

func set_progress(progress: Dictionary) -> void:
	_progress = progress
	var medals: Dictionary = _progress.get("medals", {})
	var earned := PackedStringArray()
	for m in Data.DIFFICULTY_ORDER:
		if medals.get(m, false):
			earned.append(Data.DIFFICULTY_LABEL[m])
	var desc := "Medals: %d of 4" % int(_progress.get("earned_count", 0))
	if not earned.is_empty():
		desc += " (" + ", ".join(earned) + ")"
	if _progress.get("has_endless", false):
		desc += " · Endless best Wave %d" % int(_progress.get("endless_best", 0))
	if _progress.get("mastered", false):
		desc += " · Mastered"
	accessibility_name = desc
	tooltip_text = desc
	custom_minimum_size = Vector2(118 if _compact else 148, 24 if _compact else 28)
	queue_redraw()

func _draw() -> void:
	var medals: Dictionary = _progress.get("medals", {})
	var radius := 9.5 if _compact else 11.0
	var gap := 23.0 if _compact else 27.0
	var count := 4 + (1 if _progress.get("has_endless", false) else 0)
	var total_w := (count - 1) * gap + radius * 2.0
	var start_x := maxf(radius, (size.x - total_w) * 0.5 + radius)
	var cy := size.y * 0.5
	var font := ThemeDB.fallback_font
	var fsize := 10 if _compact else 11

	for i in Data.DIFFICULTY_ORDER.size():
		var mode: String = Data.DIFFICULTY_ORDER[i]
		var cx := start_x + i * gap
		var center := Vector2(cx, cy)
		var earned := bool(medals.get(mode, false))
		var poly := _badge_poly(center, radius, i)
		if earned:
			draw_colored_polygon(poly, MEDAL_FILL[mode])
			var closed := poly.duplicate()
			closed.append(poly[0])
			draw_polyline(closed, MEDAL_EDGE[mode], 1.6, true)
		else:
			draw_colored_polygon(poly, Color("0b1829"))
			var closed := poly.duplicate()
			closed.append(poly[0])
			draw_polyline(closed, Color("3c5572"), 1.2, true)
		var glyph: String = Data.DIFFICULTY_SHORT[mode]
		var text_size := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var text_col := UI.INK if earned else Color("627d9b")
		draw_string(font, center + Vector2(-text_size.x * 0.5, text_size.y * 0.34), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_col)

	if _progress.get("has_endless", false):
		var cx := start_x + 4 * gap
		var center := Vector2(cx, cy)
		var diamond := PackedVector2Array([
			center + Vector2(0, -radius),
			center + Vector2(radius, 0),
			center + Vector2(0, radius),
			center + Vector2(-radius, 0),
		])
		draw_colored_polygon(diamond, Color("64f5d0"))
		var closed := diamond.duplicate()
		closed.append(diamond[0])
		draw_polyline(closed, Color("eff6ff"), 1.4, true)
		var g := "∞"
		var ts := font.get_string_size(g, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		draw_string(font, center + Vector2(-ts.x * 0.5, ts.y * 0.34), g, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, UI.INK)

static func _badge_poly(center: Vector2, r: float, idx: int) -> PackedVector2Array:
	match idx:
		0: # Beginner: hexagon
			return _ngon(center, r, 6, -PI * 0.5)
		1: # Standard: chamfered square / shield
			return PackedVector2Array([
				center + Vector2(-r * 0.78, -r * 0.85),
				center + Vector2(r * 0.78, -r * 0.85),
				center + Vector2(r * 0.88, r * 0.25),
				center + Vector2(0, r * 0.98),
				center + Vector2(-r * 0.88, r * 0.25),
			])
		2: # Hard: octagon
			return _ngon(center, r, 8, PI / 8.0)
		_: # Expert: star-diamond
			var pts := PackedVector2Array()
			for k in 8:
				var rad := r * (1.04 if k % 2 == 0 else 0.72)
				pts.append(center + Vector2.from_angle(-PI * 0.5 + TAU * k / 8.0) * rad)
			return pts

static func _ngon(center: Vector2, r: float, sides: int, offset: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in sides:
		pts.append(center + Vector2.from_angle(offset + TAU * k / sides) * r)
	return pts
