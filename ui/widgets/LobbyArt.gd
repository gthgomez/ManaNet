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
	draw_rect(Rect2(Vector2.ZERO, size), Color("0b192b"))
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
	draw_texture_rect_region(CITY, dst, src)
	var seam := dst
	var left := side == SIDE_LEFT
	var top := side == SIDE_TOP
	if left or side == SIDE_RIGHT:
		seam.size.x *= .32
		if left:
			seam.position.x = dst.end.x - seam.size.x
		_shade(seam, 0 if left else 1, 1 if left else 0, 1 if left else 0, 0 if left else 1)
	else:
		seam.size.y *= .78
		if top:
			seam.position.y = dst.end.y - seam.size.y
		_shade(seam, 0 if top else 1, 0 if top else 1, 1 if top else 0, 1 if top else 0)
