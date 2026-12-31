extends Control
## Use the same courtyard shader, rounded conduit mesh and portal cutouts as combat.
## No live simulation, per-card viewport or per-frame terrain rebuild.
const District := preload("res://rendering/arcana/District.gd")
const Maps := preload("res://data/maps.gd")
const Rules := preload("res://simulation/core/DistrictMechanics.gd")
const BOARD := Vector2(Maps.WIDTH, Maps.HEIGHT)
var _art := District.new()
var _features := Node2D.new()
var _road := MeshInstance2D.new()
var _map: Dictionary

func _init(definition: Dictionary) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	var floor_art := TextureRect.new()
	floor_art.texture = District.PLATE
	floor_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	floor_art.mouse_filter = MOUSE_FILTER_IGNORE
	floor_art.material = ShaderMaterial.new()
	(floor_art.material as ShaderMaterial).shader = District.PAVING
	add_child(floor_art)
	floor_art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_road.material = ShaderMaterial.new()
	(_road.material as ShaderMaterial).shader = District.TRACK
	add_child(_road)
	add_child(_features)
	_features.draw.connect(_paint)
	resized.connect(_layout)
	set_map(definition)

func set_map(definition: Dictionary) -> void:
	_map = definition
	_road.mesh = _art.road_mesh(_map.path)
	_features.queue_redraw()

func _layout() -> void:
	var ratio := minf(size.x / BOARD.x, size.y / BOARD.y)
	if ratio <= 0:
		return
	for layer in [_features, _road]:
		layer.scale = Vector2.ONE * ratio
		layer.position = (size - BOARD * ratio) * 0.5
	_features.queue_redraw()

func _paint() -> void:
	_art.draw_features(_features, _map.id, _map.path, [], Vector2.ZERO)
	var kind := Rules.mechanic_id(_map.id)
	if kind == "undergrid_tunnel":
		_features.draw_rect(Rules.UNDERGRID_TUNNEL_RECT, Color("ac75ff44"))
		_features.draw_rect(Rules.UNDERGRID_TUNNEL_RECT, Color("ceafff"), false, 4.)
	if kind == "harbor_piers":
		_zone(Rules.HARBOR_DOCK_CENTER, Rules.HARBOR_DOCK_RADIUS, Color("71f9ff"))
	for point in Rules.AMP_NODES.get(_map.id, []):
		_zone(point, 95., Color("ffce6c"))
	for edge in [0, -1]:
		var point: Vector2 = _map.path[edge]
		point.x = clampf(point.x, 28., BOARD.x - 28.)
		_features.draw_circle(point, 20., Color("091526"))
		_features.draw_circle(point, 13., Color("ff627c") if edge == 0 else Color("66ffda"))

func _zone(point: Vector2, radius: float, color: Color) -> void:
	_features.draw_circle(point, radius, Color(color, 0.22))
	_features.draw_arc(point, radius, 0., TAU, 48, color, 5., true)
	_features.draw_circle(point, 12., color)
