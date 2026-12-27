extends Control
class_name MapScenicThumb

## Environment cutouts contain no UI. The inset uses the very same waypoints
## as combat, including the distinct, much shorter Plaza approach.
const SECTORS := "res://art/references/authoritative/nov-2026/reference_b_map_select.png"
const PLAZA := "res://art/references/authoritative/nov-2026/reference_c_gameplay.png"
const REGIONS := {
	0: Rect2(1133,201,477,260),
	1: Rect2(608,198,480,263),
	2: Rect2(74,188,490,270),
	3: Rect2(30,78,845,413),
}

var _path: Array
var _map_id: int
var _env_tex: Texture2D

func _init(map_def: Dictionary) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_id = int(map_def.id)
	_path = map_def.path
	_env_tex = load(PLAZA if _map_id == 3 else SECTORS)

func _draw() -> void:
	if size.x < 2 or size.y < 2:
		return
	var crop: Rect2 = REGIONS.get(_map_id, REGIONS[2])
	var fit := maxf(size.x/crop.size.x,size.y/crop.size.y)
	draw_texture_rect_region(_env_tex,Rect2(Vector2.ZERO,size),Rect2(crop.get_center()-size/fit*.5,size/fit))
	if size.y >= 90:
		var pad := Vector2(7,7)
		var dims := Vector2(minf(size.x*.41,140.), minf(size.y*.35,65.))
		var pos := size-dims-pad
		draw_rect(Rect2(pos,dims),Color("061426e8"))
		draw_rect(Rect2(pos,dims),Color("7c9cbfb3"),false,1.)
		draw_set_transform(pos)
		_draw_path_overlay(dims)

func _draw_path_overlay(draw_size: Vector2) -> void:
	if _path.size() < 2:
		return
	var min_x: float = INF
	var max_x: float = -INF
	var min_y: float = INF
	var max_y: float = -INF
	for p_variant in _path:
		var p: Vector2 = p_variant
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)

	var span_x: float = maxf(max_x - min_x, 1.0)
	var span_y: float = maxf(max_y - min_y, 1.0)
	var pad := 7.0
	var s: float = minf((draw_size.x - pad * 2.0) / span_x, (draw_size.y - pad * 2.0) / span_y)
	var off_x: float = pad + ((draw_size.x - pad * 2.0) - span_x * s) / 2.0
	var off_y: float = pad + ((draw_size.y - pad * 2.0) - span_y * s) / 2.0

	var pts: PackedVector2Array = []
	for p_variant in _path:
		var p: Vector2 = p_variant
		pts.append(Vector2(off_x + (p.x - min_x) * s, off_y + (p.y - min_y) * s))

	draw_polyline(pts, Color("81e5fc"), 1.7, true)
	draw_circle(pts[0], 3.6, Color("ff6780"), true, -1., true)
	draw_circle(pts[-1], 3.6, Color("ffcf63"), true, -1., true)
