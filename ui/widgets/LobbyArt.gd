extends Control
## Only scenery regions of the original illustration are used. The central
## column, corners and bottom containing UI are outside these source rects.
const CITY := preload("res://art/references/authoritative/nov-2026/reference_a_main_menu.png")
var home := false

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 1 or h < 1:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("081323"))
	# Sky behind the wordmark, pavement below the actions, façades either side.
	_slice(Rect2(267, 0, 1080, 208), Rect2(.12*w, 0, .76*w, .39*h), SIDE_TOP)
	_slice(Rect2(276, 806, 1080, 135), Rect2(.12*w, .78*h, .76*w, .22*h), SIDE_BOTTOM)
	var edge := clampf(h*.51, w*.25, w*.34)
	_slice(Rect2(0, 85, 464, 799), Rect2(0, 0, edge, h), SIDE_LEFT)
	_slice(Rect2(1219, 85, 453, 799), Rect2(w-edge, 0, edge, h), SIDE_RIGHT)
	# Fade from the district into a quiet reading surface.
	_shade(Rect2(0, 0, w, h*.22), .65, .65, 0, 0)
	_shade(Rect2(0, h*.72, w, h*.28), 0, 0, .77, .77)
	if not home:
		draw_rect(Rect2(Vector2.ZERO, size), Color("051020cb"))

func _quad(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x,r.position.y), r.end, Vector2(r.position.x,r.end.y)])

func _shade(rect: Rect2, a: float, b: float, c: float, d: float) -> void:
	var tint := Color("081323")
	draw_polygon(_quad(rect), PackedColorArray([Color(tint,a),Color(tint,b),Color(tint,c),Color(tint,d)]))

func _slice(src: Rect2, dst: Rect2, side: Side) -> void:
	var horizontal := side in [SIDE_LEFT, SIDE_RIGHT]
	var start := side in [SIDE_TOP, SIDE_LEFT]
	var span := .31 if horizontal else .82
	var a := 1. - span if start else span
	var t := Vector2(a,1) if horizontal else Vector2(1,a)
	var corner := Vector2(a,0) if horizontal else Vector2(0,a)
	var portions := [Rect2(Vector2.ZERO,t),Rect2(corner,Vector2.ONE-corner)]
	for i in 2:
		var part: Rect2 = portions[i]
		var rect := Rect2(dst.position+dst.size*part.position,dst.size*part.size)
		var area := Rect2(src.position+src.size*part.position,src.size*part.size)
		if i == int(not start):
			draw_texture_rect_region(CITY,rect,area)
		else:
			var uv := Rect2(area.position/CITY.get_size(),area.size/CITY.get_size())
			var clear := Color(Color.WHITE,0)
			var first := Color.WHITE if start else clear
			var last := clear if start else Color.WHITE
			var gradient := [first,last,last,first] if horizontal else [first,first,last,last]
			draw_polygon(_quad(rect),PackedColorArray(gradient),_quad(uv),CITY)
