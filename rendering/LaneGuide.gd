extends RefCounted
## Distances are measured along the route, so a crossing counts on each pass.
const MINT := Color("64f5d0")
const SUN := Color("ffce6c")
const ICE := Color("7ecfff")
const PULSE := Color("d4aeff")

static func spans(path: Array, center: Vector2, radius: float) -> Array:
	var pieces := []
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var v: Vector2 = path[i] - a
		var length := v.length()
		if length <= 0:
			continue
		var dir := v / length
		var offset := (center - a).dot(dir)
		var perpendicular := (center - a).cross(dir)
		var chord := radius * radius - perpendicular * perpendicular
		if chord <= 0:
			continue
		var half := sqrt(chord)
		var first := maxf(0.0, offset - half)
		var last := minf(length, offset + half)
		if first < last:
			pieces.append([a + first * dir, a + last * dir])
	return pieces

static func reach(path: Array, at: Vector2, radius: float) -> int:
	var distance := 0.0
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	for pair in spans(path, at, radius):
		distance += pair[0].distance_to(pair[1])
	return roundi(100.0 * distance / maxf(total, 1.0))

static func role(t: Tower) -> String:
	var name: String = {"archer":"Rapid fire", "mage":"Arcane", "cannon":"Heavy shell",
		"lightning":"Chain", "sniper":"Long range", "frost":"Slow",
		"conduit":"Relay + haste", "prism":"Beam + split", "foundry":"Homing drones",
		"entropy":"Vortex + expose", "chrono":"Rewind + stasis", "firewall":"Burn + wall"}.get(t.ttype, "")
	if t.splash_radius() > 0:
		name += " + splash"
	return name + (" + detect" if t.can_see_stealth() else "")

static func trace(canvas: CanvasItem, path: Array, at: Vector2, t: Tower, motion: bool) -> void:
	var color := ICE if t.ttype == "frost" else (SUN if t.splash_radius() > 0 else MINT)
	var reach: float = t.effective_range_at(at) if t.has_method("effective_range_at") else t.effective_range()
	for pair in spans(path, at, reach):
		var a: Vector2 = pair[0]
		var b: Vector2 = pair[1]
		canvas.draw_line(a, b, Color("071a28"), 10.0, true)
		canvas.draw_line(a, b, color, 6.0, true)
		if t.can_see_stealth():
			canvas.draw_dashed_line(a, b, Color("082935"), 2.2, 6.0)
		if t.splash_radius() > 0:
			canvas.draw_arc((a+b)*.5, t.splash_radius(), 0, TAU, 36, Color(SUN,.8), 1.5)
		if t.ttype == "frost":
			canvas.draw_circle((a+b)*.5, 7, ICE, false, 2.)
	if not motion:
		return
	var progress := Time.get_ticks_msec() * .11
	for i in range(1,path.size()):
		var a: Vector2 = path[i-1]
		var b: Vector2 = path[i]
		var dir := a.direction_to(b)
		var length := a.distance_to(b)
		var d := fposmod(progress, 175.)
		while d < length:
			var p := a + dir*d
			var lit := at.distance_to(p) <= reach
			canvas.draw_circle(p, 8, Color("041324"), true)
			canvas.draw_circle(p, 6, Color.WHITE if lit else Color("778197"), lit, -1 if lit else 2)
			canvas.draw_line(p, p+dir*12, color if lit else Color("778197"), 2.)
			d += 175.
		progress -= length

static func tier_color(wave: int) -> Color:
	if wave >= 100:
		return SUN
	if wave >= 61:
		return PULSE
	return ICE

static func endless(canvas: CanvasItem, wave: int, motion: bool) -> void:
	var tint := tier_color(wave)
	var phase := Time.get_ticks_msec()*.001 if motion else 0.0
	var stage := 1 if wave < 61 else (2 if wave < 100 else 3)
	for side in [0., 900.]:
		for i in range(1, stage+1):
			canvas.draw_arc(Vector2(side,300), 64.+i*32., phase+i, phase+i+4.5, 48, Color(tint, .29), 3.)
	for i in range(28*stage):
		var p := Vector2(fposmod(i*79.+phase*(i%3+1)*7.,900.), fposmod(i*113.+phase*9.,600.))
		canvas.draw_rect(Rect2(p,Vector2(2,2+stage)),Color(tint,.5))
