extends Control
## Only scenery regions of the original illustration are used. The central
## column, corners and bottom containing UI are outside these source rects.
const CITY := preload("res://art/references/authoritative/nov-2026/reference_a_main_menu.png")
var home := false
var _sectors := []
var _online := 0
var _motion := false
var _phase := 0.
var _elapsed := 0.

func _ready() -> void:
	_sectors = preload("res://ui/widgets/CityNetwork.gd").districts(Progression.get_profile())
	for sector in _sectors:
		if sector.saved > 0:
			_online += 1
	_motion = home and not Progression.get_settings().reduce_motion
	set_process(_motion)

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < .1:
		return
	_phase += _elapsed
	_elapsed = 0.
	queue_redraw()

func _grid_lights() -> void:
	# The outer façades belong to the four districts. More successful
	# chapters power additional floors. Expert turns on the skyline.
	var expert := _sectors.any(func(s): return s.saved >= 60)
	var facades := [.045, .185, .815, .955]
	for i in mini(_sectors.size(), facades.size()):
		var sector: Dictionary = _sectors[i]
		var lit: bool = expert or sector.saved > 0
		var hue := Color("ffce6c") if expert else Color("64f5d0")
		var origin := Vector2(size.x * facades[i], size.y * (.52 + .07 * (i % 2)))
		var step := clampf(size.y/105.,3.,9.)
		var levels := 17 if expert else 4+int(sector.saved/5)
		for floor_id in levels:
			for col in range(-2,3):
				if (floor_id*7+col*13+i)%5 == 0:
					continue
				var p := origin+Vector2(col*step*1.2,-floor_id*step*1.65)
				var glow := .4+.14*sin(_phase*1.7+i+floor_id*.37)
				draw_rect(Rect2(p,Vector2(step*.72,step*.48)),Color(hue,glow if lit else .058))
		draw_line(origin+Vector2(-step*3,step),origin+Vector2(step*3,step),Color(hue,.9 if lit else .15),2.)
		if lit:
			draw_circle(origin+Vector2(sin(_phase)*step*3,step),2.,Color.WHITE)
	if not _motion:
		return
	for i in range(30 if _online < 2 else 13):
		var p := Vector2(fposmod(i*151.-_phase*13.,size.x), fposmod(i*79.+_phase*(77. if _online<2 else -12.),size.y))
		if p.x < size.x*.32 or p.x > size.x*.68:
			draw_line(p,p+Vector2(-1,8 if _online < 2 else 2),Color("97e3ff59"),1.2)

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
	if home:
		_grid_lights()
	else:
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
