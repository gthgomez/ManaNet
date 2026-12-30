extends Control
const Rig := preload("res://rendering/UpgradeRig.gd")
const Types := preload("res://data/tower_types.gd")
var path: String
var kind: String
var rank: int

func _init() -> void:
	custom_minimum_size = Vector2(34,42)
	mouse_filter = MOUSE_FILTER_IGNORE

func set_tier(type: String, branch: String, level: int) -> void:
	kind = type
	path = branch
	rank = level
	queue_redraw()

func _draw() -> void:
	if path.is_empty():
		return
	var p := size*.5 - Vector2(0,4)
	var ink: Color = Rig.COLORS[path]
	var sides := mini(10, maxi(3, Types.TOWER_TYPES_LIST.find(kind)+3))
	var rim := PackedVector2Array()
	for i in sides+1:
		rim.append(p+Vector2.UP.rotated(TAU*i/sides)*14.)
	draw_polyline(rim,ink,1.8,true)
	match path:
		"Top": draw_circle(p,3.5,ink)
		"Middle":
			for x in [-2.,2.]:
				draw_line(p+Vector2(x,-4),p+Vector2(x,4),ink,2.)
		"Bottom": draw_arc(p,4.,0.,TAU,16,ink,1.7,true)
	for i in 5:
		draw_rect(Rect2(p+Vector2(i*6-14,17),Vector2(4,3)),ink if i<rank else Color("36516b"))
