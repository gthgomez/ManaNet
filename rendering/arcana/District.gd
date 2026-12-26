extends RefCounted

const PLATE: Texture2D = preload("res://art/references/authoritative/nov-2026/reference_c_gameplay.png")
const PAVING := preload("res://rendering/arcana/Courtyard.gdshader")
const TRACK := preload("res://rendering/arcana/Conduit.gdshader")
const PLAZA := 3
var lane: MeshInstance2D
var metal: ShaderMaterial

func install(screen: Node, renderer: Node2D, path: Array) -> void:
	var walls := TextureRect.new()
	walls.name = "ArcanaCourtyard"
	walls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	walls.texture = PLATE
	walls.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	walls.material = ShaderMaterial.new()
	(walls.material as ShaderMaterial).shader = PAVING
	screen.add_child(walls)
	screen.move_child(walls, 0)
	walls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lane = MeshInstance2D.new()
	lane.name = "Conduit"
	lane.show_behind_parent = true
	metal = ShaderMaterial.new()
	metal.shader = TRACK
	lane.material = metal
	renderer.add_child(lane)
	lane.mesh = _road(path)

# Rounded bends are purely visual. Keep corner error below the lane half-width.
func _road(path: Array) -> ArrayMesh:
	var points := PackedVector2Array([path.front()])
	for i in range(1, path.size()-1):
		var p: Vector2 = path[i]
		var before: Vector2 = path[i-1] - p
		var after: Vector2 = path[i+1] - p
		var radius := minf(34., minf(before.length(), after.length())*.47)
		var a := p + before.normalized()*radius
		var b := p + after.normalized()*radius
		for step in range(11):
			var t := float(step)/10.
			points.append(a.lerp(p, t).lerp(p.lerp(b, t), t))
	points.append(path.back())
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var dist := 0.
	for i in points.size():
		if i > 0:
			dist += points[i].distance_to(points[i-1])
		var axis := (points[mini(points.size()-1,i+1)]-points[maxi(0,i-1)]).normalized()
		var normal := Vector2(-axis.y, axis.x)
		for y: float in [-30.,30.]:
			var p := points[i]+normal*y
			vertices.append(Vector3(p.x,p.y,0.))
			uvs.append(Vector2(dist,y))
	var buffers := []
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX] = vertices
	buffers[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP,buffers)
	return mesh

# Map two hand-traced architectural cutouts to the actual entry and exit.
# The doors are separate from the backdrop so they move with each route.
func _gate(c: Node2D, p: Vector2, anchor: Vector2, silhouette: PackedVector2Array) -> void:
	var uv := PackedVector2Array()
	var pts := PackedVector2Array()
	for v in silhouette:
		uv.append(v/PLATE.get_size())
		pts.append(p+(v-anchor)*.638)
	c.draw_colored_polygon(pts,Color.WHITE,uv,PLATE)

func draw(c: Node2D, state: GameState, shift: Vector2, motion: bool) -> void:
	if not is_instance_valid(lane):
		return
	lane.position = shift
	metal.set_shader_parameter("travel", fmod(float(state.sim_now())*.061,264.) if motion else 0.)
	# Keep the portals in view on 3:2 screens as well as wide displays.
	var margin := maxf(0., c.position.x / c.scale.x)
	var entry: Vector2 = state.path.front()+shift
	var core: Vector2 = state.path.back()+shift
	entry.x = maxf(entry.x, 29.-margin)
	core.x = minf(core.x,871.+margin)
	_gate(c,entry,Vector2(70,490),PackedVector2Array([
		Vector2(0,392),Vector2(55,364),Vector2(97,379),Vector2(122,417),
		Vector2(124,473),Vector2(96,475),Vector2(96,485),Vector2(66,505),
		Vector2(45,518),Vector2(45,568),Vector2(0,601)]))
	_gate(c,core,Vector2(1604,457),PackedVector2Array([
		Vector2(1548,447),Vector2(1561,392),Vector2(1595,350),Vector2(1640,333),
		Vector2(1672,347),Vector2(1672,492),Vector2(1644,505),Vector2(1626,480),
		Vector2(1604,464),Vector2(1580,454)]))
	if state.map_id == PLAZA:
		# Subtle empty pad guides. Actual placement is still free-form.
		for pos: Vector2 in [Vector2(110,233),Vector2(159,380),Vector2(434,129),Vector2(807,196),Vector2(794,399)]:
			var available := true
			for tower in state.towers:
				if tower.pos.distance_to(pos) < 58:
					available = false
					break
			if not available:
				continue
			var q := pos + shift
			var outline := PackedVector2Array()
			for v: Vector2 in [Vector2(-35,-2),Vector2(-3,-17),Vector2(3,-17),Vector2(35,-2),Vector2(35,2),Vector2(3,17),Vector2(-3,17),Vector2(-35,2),Vector2(-35,-2)]:
				outline.append(q+v)
			c.draw_polyline(outline,Color("c1d3ed94"),1.1,true)
			c.draw_line(q-Vector2(5,2),q+Vector2(5,2),Color("e6ecff"),1.6,true)
			c.draw_line(q-Vector2(-5,2),q+Vector2(-5,2),Color("e6ecff"),1.6,true)
