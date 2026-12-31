extends RefCounted
## Shared by combat, the build preview and tier emblems.
const COLORS := {"Top":Color("a4f779"), "Middle":Color("58eafb"), "Bottom":Color("e5a2ff")}
const METAL := Color("142643")

# Profile-specific hardpoints. Spread increases with the path tier while
# sockets stay clear of health bars and the targeting indicator.
static func _hardpoints(canvas: CanvasItem, t: Tower, p: Vector2, main: String, tier: int, flash: bool) -> void:
	if tier < 2:
		return
	var ink: Color = Color.WHITE if flash else COLORS[main]
	var size := float(tier)
	var hull := Color("263d55")
	var edge := Color("7597ae")
	for sign in [-1., 1.]:
		var base := p + Vector2(15. * sign, 4.)
		var rail := Vector2(sign * (size + 2.), -5. - 2. * size)
		var outward := Vector2(sign, 0.)
		match t.ttype:
			"archer", "sniper", "prism":
				# Braced accelerator rails with tier-scaled heat sinks.
				var end := base + rail + Vector2.UP * (5. if t.ttype == "sniper" else 1.)
				canvas.draw_line(base, end, hull, 8., true)
				canvas.draw_line(base + outward * 3., end + outward * 3., edge, 1.4, true)
				for i in tier - 1:
					var fin := base.lerp(end, float(i + 1) / tier)
					canvas.draw_line(fin, fin + outward * 5., ink, 1.5, true)
			"mage", "entropy", "chrono":
				# Gimballed containment vanes around a suspended core.
				var heading := 0. if sign > 0. else PI
				canvas.draw_arc(p, 18.+size, heading-.57, heading+.57, 12, hull, 7., true)
				canvas.draw_arc(p, 19.+size, heading-.47, heading+.47, 12, ink, 2., true)
				canvas.draw_circle(base + outward * (4.+size), 2.5, edge)
			"cannon", "foundry", "firewall":
				# Armored side pods and launch shutters.
				var a := base + outward * 4.
				var shell := PackedVector2Array([a-Vector2(4,9),a+Vector2(4,-9),a+Vector2(6,5),a+Vector2(2,9),a+Vector2(-5,7)])
				canvas.draw_colored_polygon(shell, hull)
				canvas.draw_polyline(shell, edge, 1.2, true)
				for i in tier:
					var slit := a + Vector2(-2.5, 5.-i*2.8)
					canvas.draw_line(slit, slit + Vector2(5.,0), ink, 1.4)
			_:
				# Insulator stacks on the three field and power towers.
				for i in tier:
					var cell := base + rail * float(i+1) / tier + outward*3.
					canvas.draw_line(cell-outward*3., cell+outward*4., METAL, 4., true)
					canvas.draw_line(cell-outward*2., cell+outward*4., ink, 1.5, true)

static func draw(canvas: CanvasItem, t: Tower, p: Vector2, flash: bool) -> void:
	var main := t.tracker.primary_path
	if main == "":
		main = t.tracker.get_dominant_path()
	if main == "":
		return
	var tier: int = t.tracker.path_levels[main]
	var tint: Color = COLORS[main]
	_hardpoints(canvas, t, p, main, tier, flash)
	for side in [-1, 1]:
		var mount := p + Vector2(side*16, 3)
		var tip := mount + Vector2(side*(tier+1), -4-tier*3)
		canvas.draw_line(mount, tip, METAL, 7., true)
		canvas.draw_line(mount, tip, tint, 2., true)
		match main:
			"Top":
				canvas.draw_circle(tip, 3.+tier*.45, METAL)
				canvas.draw_circle(tip, 2.+tier*.4, tint, tier < 3, -1. if tier < 3 else 1.5)
			"Middle":
				canvas.draw_line(tip, tip+Vector2.UP*(3+tier), tint, 3., true)
				if tier >= 2:
					canvas.draw_line(tip+Vector2(side*4,4), tip+Vector2(side*4,-3), tint, 2., true)
			"Bottom":
				canvas.draw_arc(tip, 4., 0., TAU, 14, tint, 1.6, true)
				canvas.draw_line(tip-Vector2(6,0),tip+Vector2(6,0),tint,1.)
		if tier >= 3:
			canvas.draw_line(mount, p+Vector2(side*7,13), tint, 2., true)
		if tier >= 4:
			canvas.draw_arc(p, 25., -PI*.5+side*.52-.36,-PI*.5+side*.52+.36,14,tint,2.,true)
		if tier == 5 and flash:
			canvas.draw_line(tip, tip+Vector2(-side*10,-14), Color(tint,.8), 3., true)
	if tier == 5:
		canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(-7,-20),p+Vector2(0,-29),p+Vector2(7,-20)]),tint)
	var secondary := t.tracker.secondary_path
	if secondary != "":
		for i in t.tracker.path_levels[secondary]:
			canvas.draw_rect(Rect2(p+Vector2(-5+i*6,9), Vector2(4,4)), COLORS[secondary])
