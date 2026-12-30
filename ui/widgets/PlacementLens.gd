extends Control
## Magnified schematic avoids a second viewport or GPU readbacks.
const Maps := preload("res://data/maps.gd")
const Lane := preload("res://rendering/LaneGuide.gd")
const Hints := preload("res://ui/controllers/PlacementHints.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")
var state: GameState
var at: Vector2
var valid := false
var label := UI.label("",12,UI.ICE,true,true)
var image := Control.new()
var signature := []
var magnification := 1.35

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(238,92)
	image.size = Vector2(88,88)
	image.position = Vector2(2,2)
	image.clip_contents = true
	image.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(image)
	image.draw.connect(_magnify)
	label.position = Vector2(96,2)
	label.size = Vector2(138,88)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(label)

func refresh(gs: GameState, center: Vector2, preview: Tower, zoom: float) -> bool:
	var reach: float = preview.effective_range_at(center) if preview.has_method("effective_range_at") else preview.effective_range()
	var key := [gs, center, preview, gs.gold, gs.towers.size(), reach, zoom]
	if signature == key:
		return valid
	signature = key
	magnification = maxf(1.35,zoom*2.)
	state = gs
	at = center
	var check := gs.can_place_tower(at,preview.ttype)
	valid = check[0]
	var price := gs._tower_purchase_cost(preview.ttype)
	var detail := Hints.reason_hint(check[1])
	if valid:
		var zones := 0
		var end := Vector2.INF
		for piece in Lane.spans(gs.path,at,reach):
			if not end.is_equal_approx(piece[0]):
				zones += 1
			end = piece[1]
		detail = "%d%% route · %d %s\n%s" % [Lane.reach(gs.path,at,reach),zones,"zone" if zones == 1 else "zones",Lane.role(preview)]
	label.text = "%dc · %dc left\n%s\nDrag to fine-tune" % [price,gs.gold-price,detail]
	image.queue_redraw()
	queue_redraw()
	return valid

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),UI.INK)
	draw_rect(Rect2(Vector2.ZERO,size),UI.MINT if valid else UI.ROSE,false,2.)

func _magnify() -> void:
	if not state:
		return
	var center := image.size*.5
	var scale_factor := magnification
	image.draw_set_transform(center-at*scale_factor,0,Vector2.ONE*scale_factor)
	image.draw_polyline(PackedVector2Array(state.path),Color("375779"),Maps.PATH_RADIUS*2.,true)
	for other in state.towers:
		if at.distance_to(other.pos) < 100:
			image.draw_circle(other.pos,Maps.TOWER_RADIUS,UI.SUN)
	image.draw_arc(at,Maps.TOWER_RADIUS,0,TAU,44,UI.MINT if valid else UI.ROSE,1.5,true)
	image.draw_line(at-Vector2(5,0),at+Vector2(5,0),UI.ICE,1.)
	image.draw_line(at-Vector2(0,5),at+Vector2(0,5),UI.ICE,1.)

static func snap(gs: GameState, start: Vector2, kind: String) -> Vector2:
	if gs.can_place_tower(start,kind)[0]:
		return start
	for radius in range(2,61,2):
		for step in 24:
			var candidate := start + Vector2.from_angle(TAU*step/24.)*radius
			if gs.can_place_tower(candidate,kind)[0]:
				return candidate
	return start
