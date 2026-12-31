extends RefCounted

const Terrain := preload("res://rendering/arcana/DistrictTerrain.gd")
const PLATE := Terrain.PLATE
const TRACK := preload("res://rendering/arcana/Conduit.gdshader")
const PLAZA := Terrain.PLAZA
var walls: TextureRect
var lane: MeshInstance2D
var metal: ShaderMaterial

func install(screen: Node, renderer: Node2D, path: Array, map_id: int) -> void:
	# Cache the static scenery at a bounded resolution, also on software WebGL.
	# Only changing the viewport aspect requires a fresh projection.
	var bake := SubViewport.new()
	bake.size = Vector2i(PLATE.get_size())
	bake.disable_3d = true
	bake.render_target_update_mode = SubViewport.UPDATE_ONCE
	var paint := Terrain.new()
	paint.set_district(map_id)
	bake.add_child(paint)
	screen.add_child(bake)
	walls = TextureRect.new()
	walls.name = "ArcanaCourtyard"
	walls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	walls.texture = bake.get_texture()
	walls.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	walls.size = renderer.get_viewport_rect().size
	paint.fit(walls.size, Vector2(bake.size))
	walls.resized.connect(func() -> void:
		if paint.fit(walls.size, Vector2(bake.size)):
			bake.render_target_update_mode = SubViewport.UPDATE_ONCE
	)
	screen.add_child(walls)
	screen.move_child(walls, 0)
	lane = MeshInstance2D.new()
	lane.name = "Conduit"
	lane.show_behind_parent = true
	metal = ShaderMaterial.new()
	metal.shader = TRACK
	lane.material = metal
	renderer.add_child(lane)
	lane.mesh = road_mesh(path)
	# Cache the door and terrace commands on a child of the lane. It follows
	# screen shake automatically, and only needs rebuilding on layout changes.
	var features := Node2D.new()
	features.name = "Gatehouses"
	lane.add_child(features)
	features.draw.connect(draw_features.bind(features, map_id, path, renderer, false))
	walls.resized.connect(features.queue_redraw)

# Rounded bends are purely visual. Keep corner error below the lane half-width.
func road_mesh(path: Array) -> ArrayMesh:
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
func _cutout(c: Node2D, p: Vector2, anchor: Vector2, silhouette: PackedVector2Array) -> void:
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
	if state.map_id == PLAZA:
		_draw_guides(c,state.towers,shift)

# Inset gates along the actual route, including the diagonal approaches on
# Fractured Core and Singularity Gate. The plaza has curved, painted ramps.
func _gate(map_id: int, path: Array, margin: float, entrance: bool) -> Vector2:
	var p: Vector2 = path.front() if entrance else path.back()
	var x := maxf(p.x+6.,29.-margin) if entrance else minf(p.x-8.,871.+margin)
	if map_id == PLAZA:
		var inset := clampf((63.-margin)/63.,0.,1.)
		return Vector2(x,p.y+(29. if entrance else 8.)*inset)
	var neighbor: Vector2 = path[1] if entrance else path[-2]
	if is_equal_approx(neighbor.x,p.x):
		return Vector2(x,p.y)
	return p.lerp(neighbor,clampf((x-p.x)/(neighbor.x-p.x),0.,1.))

# The illuminated gate throats retain their hostile/allied colors. Surrounds
# belong to the district and sit behind the painted moving doors.
func _mount(c: Node2D, map_id: int, p: Vector2, side: float) -> void:
	var finish: Array = Terrain.FINISHES.get(map_id,Terrain.FINISHES[2])
	var light: Color = finish[1]
	var base := p + Vector2(-side*9.,-15)
	var rail := Color("334862")
	match map_id:
		0, 6: # Severed power feeds and emergency lights.
			for i in 3:
				var end := base+Vector2(side*(38+i*10),-48+i*24)
				var run := PackedVector2Array([base-Vector2(0,51),end-Vector2(side*8,8),end])
				c.draw_polyline(run,Terrain.INK,7.,true)
				c.draw_line(end-Vector2(side*5,5),end,light,4.,true)
		1, 5, 8: # Ducted industrial airlocks.
			for i in 3:
				var end := base+Vector2(side*(34+i*11),-53)
				c.draw_line(end,end+Vector2(0,37),Terrain.INK,13.,true)
				c.draw_line(end,end+Vector2(0,37),rail,9.,true)
				c.draw_line(end+Vector2(0,10),end+Vector2(0,19),light,5.,true)
		2, 7, 9: # Layered canopy over the public transit terminal.
			for i in 2:
				var top := base-Vector2(0,73+i*12)
				var rim := PackedVector2Array([top-Vector2(45,-29),top,top+Vector2(45,29)])
				c.draw_polyline(rim,Terrain.INK,12.,true)
				c.draw_polyline(rim,rail,9.,true)
				c.draw_polyline(rim,light if i == 0 else Terrain.RIM,2.,true)
		4: # Paired lock arms and mooring lights.
			for offset: float in [-24.,24.]:
				var a := p+Vector2(0,offset)
				var b := a+Vector2(side*77,0)
				c.draw_line(a,b,Terrain.INK,13.,true)
				c.draw_line(a,b,rail,9.,true)
				c.draw_line(a,b,light,2.,true)
				c.draw_circle(b,7.,Terrain.INK)
				c.draw_circle(b,4.,Terrain.GOLD)
		10, 11: # Broken containment bands or complete orbital iris.
			var sweep := .48 if map_id == 10 else .94
			for i in 6:
				var a := i*TAU/6.
				c.draw_arc(base,63.,a,a+sweep,10,Terrain.INK,12.,true)
				c.draw_arc(base,63.,a,a+sweep,10,rail,9.,true)
				c.draw_arc(base,60.,a,a+sweep,10,light,2.,true)

func draw_features(c: Node2D, map_id: int, path: Array, world: Node2D, preview: bool) -> void:
	var margin := maxf(0., world.position.x / world.scale.x)
	var entry := _gate(map_id,path,margin,true)
	var core := _gate(map_id,path,margin,false)
	if map_id != PLAZA:
		_mount(c,map_id,entry,1.)
		_mount(c,map_id,core,-1.)
	_cutout(c,entry,Vector2(70,490),PackedVector2Array([
		Vector2(0,392),Vector2(55,364),Vector2(97,379),Vector2(122,417),
		Vector2(124,473),Vector2(96,475),Vector2(96,485),Vector2(66,505),
		Vector2(45,518),Vector2(45,568),Vector2(0,601)]))
	_cutout(c,core,Vector2(1604,457),PackedVector2Array([
		Vector2(1548,447),Vector2(1561,392),Vector2(1595,350),Vector2(1640,333),
		Vector2(1672,347),Vector2(1672,492),Vector2(1644,505),Vector2(1626,480),
		Vector2(1604,464),Vector2(1580,454)]))
	if preview:
		c.draw_circle(entry,20.,Color("091526"))
		c.draw_circle(entry,13.,Color("ff627c"))
		c.draw_circle(core,20.,Color("091526"))
		c.draw_circle(core,13.,Color("66ffda"))
	# The terrace plants are movable scenery, independent of the road.
	if map_id == PLAZA:
		_cutout(c,Vector2(543,138),Vector2(980,218),PackedVector2Array([
			Vector2(915,216),Vector2(939,207),Vector2(951,190),Vector2(968,188),
			Vector2(977,166),Vector2(1002,176),Vector2(1021,199),Vector2(1050,210),
			Vector2(1050,228),Vector2(944,247),Vector2(915,234)]))
		if margin>52.:
			_cutout(c,Vector2(34,271),Vector2(188,425),PackedVector2Array([
				Vector2(124,409),Vector2(149,394),Vector2(155,379),Vector2(184,389),
				Vector2(213,374),Vector2(222,400),Vector2(249,412),Vector2(249,435),Vector2(174,458),Vector2(132,437)]))
		_cutout(c,Vector2(867,230),Vector2(1495,362),PackedVector2Array([
			Vector2(1424,365),Vector2(1450,346),Vector2(1474,342),Vector2(1487,309),
			Vector2(1510,317),Vector2(1530,340),Vector2(1551,354),Vector2(1551,378),Vector2(1466,408),Vector2(1424,390)]))
		# Keep the planting beds off the other maps' routes.
		_cutout(c,Vector2(546,296),Vector2(976,465),PackedVector2Array([
			Vector2(917,448),Vector2(947,431),Vector2(961,411),Vector2(987,417),
			Vector2(1010,432),Vector2(1037,446),Vector2(1037,471),Vector2(959,487),Vector2(917,472)]))
		_cutout(c,Vector2(216,207),Vector2(464,324),PackedVector2Array([
			Vector2(404,309),Vector2(441,296),Vector2(453,274),Vector2(479,264),
			Vector2(498,288),Vector2(532,308),Vector2(532,334),Vector2(476,342),Vector2(434,351),Vector2(404,336)]))
		_cutout(c,Vector2(215,441),Vector2(466,691),PackedVector2Array([
			Vector2(391,675),Vector2(410,658),Vector2(425,632),Vector2(458,622),
			Vector2(498,640),Vector2(547,673),Vector2(547,698),Vector2(462,741),Vector2(391,708)]))
		if preview:
			_draw_guides(c,[],Vector2.ZERO)

# Subtle empty pad guides. Actual placement is still free-form.
func _draw_guides(c: Node2D, towers: Array, shift: Vector2) -> void:
	for pos: Vector2 in [Vector2(110,233),Vector2(159,380),Vector2(434,129),Vector2(807,196),Vector2(794,399)]:
		var available := true
		for tower in towers:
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
