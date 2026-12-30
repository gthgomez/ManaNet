extends Control
## Accurate interactive battlefield schematic reusing canonical Maps geometry.
## Renders playable 900x600 coordinate space, road corridor (PATH_RADIUS),
## start/exit nodes, directional chevrons, optional buildable overlay, and
## optional animated route pulse (disabled when reduce_motion is enabled).

const Maps := preload("res://data/maps.gd")
const UI := preload("res://ui/theme/MenuTheme.gd")

var _map_def: Dictionary = {}
var _show_overlays := true
var _pulse := 0.0
var _total_len := 1.0
var _cum_len: PackedFloat32Array = PackedFloat32Array()
var _elapsed := 0.0
var _animate := true

func _init(map_def: Dictionary = {}) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if not map_def.is_empty():
		set_map(map_def)

func set_map(map_def: Dictionary) -> void:
	_map_def = map_def
	_cum_len = PackedFloat32Array([0.0])
	_total_len = 0.0
	var path: Array = _map_def.get("path", [])
	for i in range(1, path.size()):
		_total_len += Vector2(path[i - 1]).distance_to(Vector2(path[i]))
		_cum_len.append(_total_len)
	_total_len = maxf(_total_len, 1.0)
	_animate = not Progression.get_settings().get("reduce_motion", false)
	set_process(_animate and visible)
	queue_redraw()

func set_overlays(enabled: bool) -> void:
	if _show_overlays == enabled:
		return
	_show_overlays = enabled
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(_animate and is_visible_in_tree())

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 0.05:
		return
	_pulse = fposmod(_pulse + _elapsed * 0.14, 1.0)
	_elapsed = 0.0
	queue_redraw()

func _sample(t: float) -> Vector2:
	var path: Array = _map_def.get("path", [])
	if path.is_empty():
		return Vector2.ZERO
	if path.size() == 1:
		return Vector2(path[0])
	var dist := clampf(t, 0.0, 1.0) * _total_len
	for i in range(1, _cum_len.size()):
		if dist <= _cum_len[i]:
			var seg := maxf(_cum_len[i] - _cum_len[i - 1], 0.001)
			var u := (dist - _cum_len[i - 1]) / seg
			return Vector2(path[i - 1]).lerp(Vector2(path[i]), u)
	return Vector2(path[-1])

func _draw() -> void:
	if size.x < 8 or size.y < 8 or _map_def.is_empty():
		return
	var map_size := Vector2(Maps.WIDTH, Maps.HEIGHT)
	var s := minf(size.x / map_size.x, size.y / map_size.y)
	var draw_size := map_size * s
	var offset := (size - draw_size) * 0.5

	# Background field
	draw_rect(Rect2(Vector2.ZERO, size), Color("071322"))
	draw_rect(Rect2(offset, draw_size), Color("0c1d31"))

	# Grid representing buildable terrain space
	var step := 60.0 * s
	if step >= 12.0:
		var gx := offset.x + step
		while gx < offset.x + draw_size.x - 1.0:
			draw_line(Vector2(gx, offset.y), Vector2(gx, offset.y + draw_size.y), Color("162b44"), 1.0)
			gx += step
		var gy := offset.y + step
		while gy < offset.y + draw_size.y - 1.0:
			draw_line(Vector2(offset.x, gy), Vector2(offset.x + draw_size.x, gy), Color("162b44"), 1.0)
			gy += step

	var path: Array = _map_def.get("path", [])
	if path.size() < 2:
		return

	var pts := PackedVector2Array()
	for p in path:
		var v := Vector2(p).clamp(Vector2(-20, 0), map_size + Vector2(20, 0))
		pts.append(offset + v * s)

	var road_w := Maps.PATH_RADIUS * 2.0 * s
	if _show_overlays:
		# Restricted placement margin (road + tower radius)
		var margin_w := (Maps.PATH_RADIUS + Maps.TOWER_RADIUS * 0.85) * 2.0 * s
		draw_polyline(pts, Color("ff678022"), margin_w, true)
	draw_polyline(pts, Color("203854"), road_w + 3.0, true)
	draw_polyline(pts, Color("315173"), road_w, true)
	draw_polyline(pts, Color("7ee8ff"), maxf(1.8, 2.5 * s), true)

	if _show_overlays:
		# Directional chevrons along the route
		var chevrons := 6
		for k in range(1, chevrons):
			var t := float(k) / float(chevrons)
			var p0 := offset + _sample(t) * s
			var p1 := offset + _sample(minf(1.0, t + 0.015)) * s
			var dir := (p1 - p0).normalized()
			if dir.length_squared() < 0.01:
				continue
			var side := Vector2(-dir.y, dir.x)
			var tip := p0 + dir * 6.0
			draw_line(tip - dir * 6.0 + side * 4.5, tip, Color("eff6ffaa"), 1.5, true)
			draw_line(tip - dir * 6.0 - side * 4.5, tip, Color("eff6ffaa"), 1.5, true)

	# Animated pulse dots (only when motion allowed)
	if _animate and _show_overlays:
		for k in 3:
			var t := fposmod(_pulse + float(k) / 3.0, 1.0)
			var p := offset + _sample(t) * s
			draw_circle(p, maxf(3.0, 5.0 * s), Color("64f5d0"))

	# Entry (breach) & exit (Cyber-Deck) nodes
	var entry_p := offset + _sample(0.02) * s
	var exit_p := offset + _sample(0.98) * s
	var marker_r := maxf(5.5, 9.0 * s)
	draw_circle(entry_p, marker_r + 2.0, Color("071322"))
	draw_circle(entry_p, marker_r, Color("ff6780"))
	draw_circle(exit_p, marker_r + 2.0, Color("071322"))
	draw_circle(exit_p, marker_r, Color("ffce6c"))

	if size.y >= 110 and _show_overlays:
		var font := ThemeDB.fallback_font
		var fsize := 11 if size.x < 360 else 12
		draw_string(font, offset + Vector2(8, 16), "IN", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("ff8fa3"))
		draw_string(font, offset + Vector2(draw_size.x - 44, 16), "DECK", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("ffce6c"))
		draw_string(font, offset + Vector2(8, draw_size.y - 8), "GRID: BUILDABLE", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize - 1, Color("64f5d0bb"))

	# Frame border
	draw_rect(Rect2(offset, draw_size), Color("506885"), false, 1.2)
