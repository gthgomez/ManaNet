extends Node2D
## Static architecture beneath the conduit. Combat bakes this exact painter
## once. Previews draw it directly at card resolution, without a viewport.

const Maps := preload("res://data/maps.gd")
const Rules := preload("res://simulation/core/DistrictMechanics.gd")
const BOARD := Vector2(Maps.WIDTH, Maps.HEIGHT)
const PLATE: Texture2D = preload("res://art/references/authoritative/nov-2026/reference_c_gameplay.png")
const COURTYARD := preload("res://rendering/arcana/Courtyard.gdshader")
const FLOOR := preload("res://rendering/arcana/DistrictFloor.gdshader")
const PLAZA := 3
const INK := Color("050e1d")
const STEEL := Color("2d4059")
const RIM := Color("647d99")
const CYAN := Color("62e4ff")
const GOLD := Color("ffbd61")
const VIOLET := Color("b297ff")

# Alloy diffuse / accent light. Arcana Plaza keeps its painted terraces.
const FINISHES := {
	0: [Color("322536"), Color("ff507d")],
	1: [Color("30303a"), GOLD],
	2: [Color("243952"), CYAN],
	4: [Color("18334b"), Color("38ddf8")],
	5: [Color("352433"), Color("ff8a40")],
	6: [Color("182330"), Color("ff484f")],
	7: [Color("2a415b"), Color("a3edff")],
	8: [Color("162f39"), Color("4adbc1")],
	9: [Color("2a2452"), Color("d0adff")],
	10: [Color("332734"), Color("ff9d50")],
	11: [Color("221e45"), VIOLET],
}

var _id := -1
var _accent: Color
var _floor := TextureRect.new()
var _surface := ShaderMaterial.new()
static var _halo: GradientTexture2D

func _init() -> void:
	_floor.texture = PLATE
	_floor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor.show_behind_parent = true
	_floor.material = _surface
	add_child(_floor)
	if _halo == null:
		_halo = GradientTexture2D.new()
		_halo.width = 96
		_halo.height = 96
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(.5,.5)
		_halo.fill_to = Vector2(1.,.5)
		_halo.gradient = Gradient.new()
		_halo.gradient.offsets = PackedFloat32Array([0.,.26,.57,1.])
		_halo.gradient.colors = PackedColorArray([
			Color.WHITE, Color(1.,1.,1.,.53), Color(1.,1.,1.,.13), Color.TRANSPARENT])

func set_district(map_id: int) -> void:
	if _id == map_id:
		return
	_id = map_id
	_surface.shader = COURTYARD if _id == PLAZA else FLOOR
	if _id != PLAZA:
		var finish: Array = FINISHES.get(_id, FINISHES[2])
		_accent = finish[1]
		_surface.set_shader_parameter("district", _id)
		_surface.set_shader_parameter("glow", _accent)
		_surface.set_shader_parameter("alloy", finish[0])
		_surface.set_shader_parameter("span", _floor.size)
	queue_redraw()

# Allow the fixed-size combat texture to stretch back to viewport aspect.
# The shader and landmarks use exactly the same transform as the 900×600 lane.
func fit(view: Vector2, target: Vector2) -> bool:
	var ratio := minf(view.x / BOARD.x, view.y / BOARD.y)
	if ratio <= 0.:
		return false
	var span := view / ratio
	var projected := target / span
	if _floor.size.is_equal_approx(span) and scale.is_equal_approx(projected):
		return false
	scale = projected
	position = (target - BOARD * projected) * .5
	_floor.position = (BOARD - span) * .5
	_floor.size = span
	if _id != PLAZA:
		_surface.set_shader_parameter("span", span)
	return true

func _draw() -> void:
	match _id:
		0: _breach()
		1: _firewall()
		2: _corporate()
		4: _harbor()
		5: _foundry()
		6: _blackout()
		7: _skybridge()
		8: _undergrid()
		9: _cathedral()
		10: _fracture()
		11: _gate()

func _light(at: Vector2, extent: Vector2, color: Color, alpha: float) -> void:
	draw_texture_rect(_halo, Rect2(at - extent * .5, extent), false, Color(color, alpha))

func _strip(a: Vector2, b: Vector2, color: Color, width := 2.) -> void:
	draw_line(a, b, Color(color,.19), width * 3.6, true)
	draw_line(a, b, color, width, true)

# Chamfered steel casings with a dark return face and top-left specular edge.
func _case(rect: Rect2, face := STEEL, depth := 7.) -> void:
	var a := rect.position
	var b := rect.end
	var cut := minf(7., minf(rect.size.x,rect.size.y)*.18)
	var lip := PackedVector2Array([a + Vector2(0,cut), a + Vector2(cut,0),
		Vector2(b.x-cut,a.y), Vector2(b.x,a.y+cut)])
	var panel := lip.duplicate()
	panel.append_array(PackedVector2Array([b-Vector2(0,cut),b-Vector2(cut,0),
		Vector2(a.x+cut,b.y),Vector2(a.x,b.y-cut)]))
	draw_set_transform(Vector2(3.,depth + 4.))
	draw_colored_polygon(panel, Color("03081488"))
	draw_set_transform(Vector2(0,depth))
	draw_colored_polygon(panel, INK)
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(panel, face)
	panel.append(panel[0])
	draw_polyline(panel, INK, 2.,true)
	draw_polyline(lip, face.lightened(.25),1.4,true)

func _beam(a: Vector2, b: Vector2, width: float, color := STEEL) -> void:
	var edge := (b-a).normalized().orthogonal()
	if edge.x + edge.y > 0.:
		edge *= -1.
	draw_line(a,b,INK,width+3.,true)
	draw_line(a,b,color,width,true)
	var offset := edge * (width*.5-1.)
	draw_line(a+offset,b+offset,color.lightened(.24),1.5,true)

func _cable(a: Vector2, b: Vector2, slack: float, width := 3.) -> void:
	var cable := PackedVector2Array()
	for i in 17:
		var t := i / 16.
		cable.append(a.lerp(b,t) + Vector2(0.,4.*t*(1.-t)*slack))
	draw_polyline(cable, INK, width, true)

func _breach() -> void:
	# Broken intrusion billboard, sheared scan lines and leaking conduits.
	_case(Rect2(-44,53,233,133), Color("222239"),14.)
	_case(Rect2(-23,65,201,108), Color("140f28"),3.)
	_light(Vector2(82,120),Vector2(288,163),_accent,.42)
	var triangle := PackedVector2Array([Vector2(81,79),Vector2(126,153),Vector2(36,153)])
	draw_colored_polygon(triangle,_accent)
	draw_line(Vector2(81,104),Vector2(81,128),INK,9.)
	draw_circle(Vector2(81,139),5.,INK)
	for i in 16:
		var y := 77. + i * 5.6
		draw_line(Vector2(-12,y),Vector2(174,y),Color("200d253b"),1.)
	for i in 7:
		var p := Vector2(109+(i*13)%43, 87+(i*27)%70)
		draw_rect(Rect2(p,Vector2(11+(i*17)%45,3)),_accent)
		_strip(p+Vector2(-80,5),p+Vector2(14,5),Color("731842"),1.)
	for i in 3:
		var x := 716. + i * 51.
		_case(Rect2(x,2,46,118+i*11),Color("252439"))
		_strip(Vector2(x+9,63),Vector2(x+9,104+i*11),_accent,3.)
		_light(Vector2(x+9,104+i*11),Vector2(87,123),_accent,.37)
	_crack(Vector2(41,184),Vector2(192,259),.65)
	_crack(Vector2(858,416),Vector2(603,307),.46)

func _firewall() -> void:
	for offset: float in [0.,719.]:
		_case(Rect2(offset-33,17,209,172), Color("263344"),16.)
		for j in 3:
			var x := offset + 9. + j*27.
			_beam(Vector2(x,0),Vector2(x,149),22.)
			_strip(Vector2(x-2,67),Vector2(x-2,95),GOLD,5.)
		_vent(Vector2(offset+106,121),51.)
		_hazard(Vector2(offset,185),159.)
	for x: float in [216.,428.,640.]:
		_beam(Vector2(x-103,79),Vector2(x+103,79),25.)
		_case(Rect2(x-19,53,38,52),Color("384355"))
		_strip(Vector2(x-8,74),Vector2(x+8,74),GOLD)

func _hazard(at: Vector2, length_px: float) -> void:
	draw_rect(Rect2(at,Vector2(length_px,13)),INK)
	for i in int(length_px / 15.):
		var p := at + Vector2(i*15+2,11)
		draw_line(p,p+Vector2(7,-9),Color("d79045"),6.,true)

func _vent(at: Vector2, radius: float) -> void:
	draw_circle(at,radius+6.,INK)
	draw_arc(at,radius,0.,TAU,48,RIM,5.,true)
	draw_arc(at,radius*.84,0.,TAU,48,_accent,3.,true)
	for i in 10:
		var dir := Vector2.RIGHT.rotated(i*TAU/10.)
		draw_line(at+dir*radius*.26, at+dir.rotated(.31)*radius*.89, STEEL, radius*.22,true)
	draw_circle(at,radius*.27,INK)
	draw_circle(at,radius*.18,RIM)
	_light(at,Vector2.ONE*radius*2.6,_accent,.21)

func _corporate() -> void:
	# Recessed glass atria framing the concentric perimeter road.
	for i in 2:
		var x := -36. if i == 0 else 785.
		_case(Rect2(x-45,14,236,179),Color("2a4157"),17.)
		for j in 4:
			var wall := Vector2(x+j*41,15+absf(j-1.5)*17.)
			_case(Rect2(wall,Vector2(39,99)),Color("162b47"))
			for k in 7:
				var led := wall + Vector2(6,10+k*11)
				var color := Color("427396") if (j+k)%3 != 0 else Color("8ed4fb")
				draw_line(led,led+Vector2(27,0),color,4.)
		_case(Rect2(x-20,109,193,66),Color("12233b"))
		var logo := Vector2(x+77,151)
		for z in 2:
			var base := logo + Vector2(0, z*15)
			var shape := PackedVector2Array([base-Vector2(30,0),base-Vector2(0,29),base+Vector2(30,0)])
			draw_polyline(shape,Color("acdcff"),5.,true)
		_strip(logo-Vector2(71,0),logo-Vector2(39,0),CYAN)
		_strip(logo+Vector2(39,0),logo+Vector2(71,0),CYAN)
		_light(logo,Vector2(213,119),CYAN,.18)
		_light(logo+Vector2(0,49),Vector2(247,38),CYAN,.38)
	# Inlaid corporate crest in the open eye of the spiral.
	for i in 3:
		var p := Vector2(445,233 + i * 14)
		draw_polyline(PackedVector2Array([p+Vector2(-36,27),p,p+Vector2(36,27)]),
			Color("80c9eb57"),5.,true)

func _harbor() -> void:
	# Moored crane, suspended cargo and lit quay edges. Keep the central
	# mooring ring concentric with the actual range bonus.
	_case(Rect2(771,207,165,29),Color("1a3149"))
	_beam(Vector2(796,211),Vector2(823,43),16.)
	_beam(Vector2(859,211),Vector2(830,43),16.)
	_beam(Vector2(804,155),Vector2(849,155),11.)
	_cable(Vector2(825,38),Vector2(633,113),3.)
	_cable(Vector2(825,38),Vector2(895,110),1.)
	_beam(Vector2(606,111),Vector2(905,111),17.)
	_strip(Vector2(606,115),Vector2(818,115),GOLD,3.)
	_case(Rect2(793,84,37,44))
	draw_rect(Rect2(797,90,27,14),CYAN)
	_strip(Vector2(825,40),Vector2(825,61),CYAN,4.)
	_light(Vector2(801,98),Vector2(112,100),CYAN,.46)
	for x: float in [726.,763.]:
		draw_line(Vector2(x,121),Vector2(x,168),INK,3.)
	_container(Vector2(709,165),Color("7360ad"))
	_container(Vector2(815,178),Color("357b95"))
	_hazard(Vector2(780,229),147.)
	for bank in 2:
		var x := 17. if bank == 0 else 789.
		var y := 360. if bank == 0 else 337.
		_case(Rect2(x-57,y-1,199,51),Color("1b3249"),11.)
		_container(Vector2(x,y-28),Color("35507b"))
		_container(Vector2(x+48,y-5),Color("278397"))
		_strip(Vector2(x-36,y+50),Vector2(x+121,y+50),CYAN,3.)
		_light(Vector2(x+36,y+54),Vector2(191,57),CYAN,.43)
	for x: float in [145.,270.,365.,730.]:
		var top := 221. if x == 145. else 177.
		_beam(Vector2(x,top),Vector2(x,354.),8.)
		for i in 4:
			var led := Vector2(x,top + i*34.)
			_strip(led,led+Vector2(0,15),CYAN,3.)
			_light(led,Vector2(44,58),CYAN,.28)
	var dock := Rules.HARBOR_DOCK_CENTER
	for i in 12:
		var a := i * TAU / 12.
		draw_arc(dock,Rules.HARBOR_DOCK_RADIUS-6.,a+.03,a+.32,9,Color("60e8ff6e"),4.,true)

func _container(at: Vector2, color: Color) -> void:
	_case(Rect2(at,Vector2(75,32)),color,5.)
	for i in 8:
		var rib := at + Vector2(8+8*i,6)
		draw_line(rib,rib+Vector2(0,20),color.darkened(.43),3.)
	draw_rect(Rect2(at+Vector2(7,8),Vector2(16,6)),Color("c3d6ec"))

func _foundry() -> void:
	for x: float in [98.,813.]:
		var at := Vector2(x,158.)
		for i in 3:
			var p := at + Vector2(-82+i*68,-62)
			_beam(p-Vector2(0,119),p+Vector2(0,61),26.)
			_strip(p,p+Vector2(0,43),_accent,8.)
		_case(Rect2(at-Vector2(93,17),Vector2(186,83)),Color("482e31"),17.)
		_hazard(at+Vector2(-83,49),168.)
		_light(at,Vector2(324,237),_accent,.68)
		_beam(at-Vector2(70,0),at+Vector2(70,0),19.,Color("8c432b"))
		_strip(at-Vector2(66,0),at+Vector2(66,0),Color("ffdc78"),9.)
		for i in 3:
			var foot := at + Vector2(-37+i*37,-2)
			_crystal(foot,Vector2((i-1)*27,-69-37*(i%2)),Color("79dfff"))
		for i in 6:
			var vent := at + Vector2(-58+22*i,19)
			_strip(vent,vent+Vector2(0,13),_accent,6.)

func _crystal(foot: Vector2, axis: Vector2, color: Color) -> void:
	var side := axis.orthogonal()*.18
	var ridge := foot+axis*.78
	draw_colored_polygon(PackedVector2Array([foot, ridge+side,foot+axis,ridge-side]),color.darkened(.39))
	draw_colored_polygon(PackedVector2Array([foot,ridge+side,foot+axis]),color)
	draw_line(foot+axis,ridge+side,color.lightened(.47),2.,true)
	_light(ridge,Vector2(67,105),color,.31)

func _blackout() -> void:
	# City lights have failed. The remaining emergency buses terminate in
	# snapped feeders and intermittent banks of dark service cells.
	for x: float in [97.,806.]:
		var at := Vector2(x,153.)
		var lean := 27. if x < 450. else -20.
		var top := at+Vector2(lean,-131)
		_beam(at-Vector2(29,0),top,10.)
		_beam(at+Vector2(29,0),top,10.)
		for y in 2:
			var cross := top+Vector2(0,45+31*y)
			_beam(cross-Vector2(72,0),cross+Vector2(71,0),11.)
			for dx: float in [-55.,54.]:
				_strip(cross+Vector2(dx,1),cross+Vector2(dx,15),_accent,4.)
		_case(Rect2(at-Vector2(74,38),Vector2(144,46)),Color("252534"))
		for j in 6:
			var p := at+Vector2(-59+20*j,-26)
			draw_rect(Rect2(p,Vector2(13,22)),INK)
			if j == 0 or j == 4:
				_strip(p+Vector2(4,0),p+Vector2(4,22),_accent,5.)
		_light(at,Vector2(217,119),_accent,.45)
	_cable(Vector2(-152,51),Vector2(70,69),32.)
	_cable(Vector2(840,69),Vector2(1070,27),55.)
	for i in 3:
		_cable(Vector2(176,74+i*7),Vector2(274+i*13,167+i*11),7.+8.*i)
		_cable(Vector2(733,72+i*8),Vector2(657-i*24,113+i*15),18.+i*6.)
	_crack(Vector2(274,167),Vector2(293,238),1.)
	_crack(Vector2(607,143),Vector2(625,206),.94)
	# A bank of failed breakers in the long central service bay.
	for i in 5:
		var at := Vector2(401,180+i*49)
		_case(Rect2(at,Vector2(98,37)),Color("192434"),4.)
		for n in 4:
			var p := at+Vector2(11+n*21,8)
			draw_rect(Rect2(p,Vector2(12,20)),INK)
			if (n+i)%4 == 1:
				_strip(p+Vector2(2,5),p+Vector2(10,5),_accent,3.)
				_light(p,Vector2(69,56),_accent,.38)

func _skybridge() -> void:
	for x: float in [564.,856.]:
		var top := Vector2(x,62.)
		_beam(top+Vector2(-21,200),top,14.)
		_beam(top+Vector2(21,200),top,14.)
		for j in 4:
			var pin := top+Vector2(0,j*23)
			for sign_x: float in [-1.,1.]:
				var anchor := Vector2(x+(141-j*31)*sign_x,231)
				draw_line(pin,anchor,Color("263556"),2.5,true)
		_case(Rect2(top-Vector2(13,7),Vector2(26,34)))
		_strip(top,top+Vector2(0,15),GOLD,6.)
	_beam(Vector2(439,233),Vector2(1330,233),13.)
	_strip(Vector2(439,229),Vector2(1330,229),CYAN,3.)
	for i in 16:
		var p := Vector2(-175+i*82,480)
		_beam(p+Vector2(38,48),p,10.)
		_beam(p+Vector2(38,48),p+Vector2(81,0),10.)
	_beam(Vector2(-220,479),Vector2(1130,479),13.)

func _undergrid() -> void:
	# Exhaust manifolds above the mouth of the veiled tunnel.
	for i in 4:
		var y := 26.+i*30
		_beam(Vector2(-330,y),Vector2(643,y),26.)
		_strip(Vector2(202,y),Vector2(273,y),_accent,5.)
	for x: float in [73.,587.]:
		_case(Rect2(x-70,8,138,154))
		_vent(Vector2(x,94),53.)
	var tunnel := Rules.UNDERGRID_TUNNEL_RECT
	draw_rect(tunnel,Color("061217a6"))
	for x: float in [tunnel.position.x,tunnel.end.x]:
		_beam(Vector2(x,tunnel.position.y),Vector2(x,tunnel.end.y),11.)
		for i in 9:
			var led := Vector2(x,tunnel.position.y+12+i*35)
			_strip(led,led+Vector2(0,17),_accent,4.)
	for i in 16:
		var p := Vector2(tunnel.position.x+11,tunnel.position.y+8+i*20)
		draw_line(p,p+Vector2(tunnel.size.x-22,0),Color("42829e47"),4.)

func _cathedral() -> void:
	# A pair of fluted server banks feeding the two live amplifier nodes.
	var nodes: Array = Rules.AMP_NODES[_id]
	for j in nodes.size():
		var node: Vector2 = nodes[j]
		var at := Vector2(327,118) if j == 0 else Vector2(804,189)
		for i in 7:
			var base := at+Vector2(23*(i-3),-10*absi(i-3))
			_beam(Vector2(base.x,-40),base,17.,Color("393558"))
			_strip(base-Vector2(0,63),base,_accent,5.)
			_light(base,Vector2(74,130),_accent,.31)
		for i in 3:
			var point := at+Vector2(0,3+i*12)
			var v := PackedVector2Array([point-Vector2(87,47),point,point+Vector2(87,-47)])
			draw_polyline(v,INK,11.,true)
			draw_polyline(v,GOLD if i == 1 else RIM,3.,true)
		var feed := at+Vector2(0,29)
		var elbow := Vector2(node.x,feed.y)
		draw_polyline(PackedVector2Array([feed,elbow,node]),Color("ffd27954"),4.,true)
		_light(node,Vector2(231,231),GOLD,.15)
		for i in 8:
			var dir := Vector2.RIGHT.rotated(i*TAU/8.)
			draw_line(node+dir*28.,node+dir*85.,Color("ffd27939"),2.,true)
			draw_line(node+dir*85.,node+dir*96.,GOLD,3.,true)

func _crack(a: Vector2, b: Vector2, alpha: float) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var p := a.lerp(b,i/7.)
		if i > 0 and i < 7:
			p += Vector2((i*11)%21-10,(i*14)%23-11)
		points.append(p)
	draw_polyline(points,INK,9.,true)
	draw_polyline(points,Color(_accent,alpha*.23),14.,true)
	draw_polyline(points,Color(_accent,alpha),2.6,true)
	_light(a,Vector2(91,106),_accent,.45*alpha)
	_light(b,Vector2(98,83),_accent,.42*alpha)

func _fracture() -> void:
	var at := Vector2(430,320)
	for p: Vector2 in [Vector2(70,240),Vector2(330,75),Vector2(730,111),
			Vector2(761,421),Vector2(384,554)]:
		_crack(at,p,.65)
		_crystal(p,Vector2(26,-61),_accent)
	draw_circle(at,68.,INK)
	_light(at,Vector2(287,248),_accent,.47)
	for i in 9:
		var a := i*TAU/9.
		var r := 64.+(i%3)*9.
		draw_arc(at,r,a,a+.58,12,INK,22.,true)
		draw_arc(at,r,a,a+.58,12,STEEL,16.,true)
		draw_arc(at,r-4.,a,a+.58,12,_accent,3.,true)
		if i%2 == 0:
			draw_arc(at,109.,a,a+.41,12,Color("ff9d505e"),5.,true)
	draw_circle(at,43.,Color("a53a21"))
	draw_circle(at,34.,Color("ffc758"))

func _gate() -> void:
	# Orbital shutter leaves surrounding the lens and dark radial coils
	# set into the deck beneath the amplification node.
	var lens := Vector2(744,147)
	for i in 6:
		var a := i*TAU/6.+.06
		draw_arc(lens,92.,a,a+.75,17,INK,13.,true)
		draw_arc(lens,92.,a,a+.75,17,STEEL,9.,true)
		draw_arc(lens,89.,a,a+.71,17,CYAN if i%2 else VIOLET,2.,true)
		var pin := lens+Vector2.RIGHT.rotated(a)*92.
		_light(pin,Vector2(47,47),VIOLET,.54)
	var node: Vector2 = Rules.AMP_NODES[_id][0]
	_light(node,Vector2(370,310),_accent,.22)
	for i in 12:
		var a := i*TAU/12.
		draw_arc(node,127.,a+.03,a+.46,11,Color("050f2985"),12.,true)
		draw_arc(node,124.,a+.03,a+.39,11,Color("ad98ff63"),2.,true)
		var spoke := Vector2.RIGHT.rotated(a)
		draw_line(node+spoke*101.,node+spoke*118.,Color("ad98ff84"),4.,true)
