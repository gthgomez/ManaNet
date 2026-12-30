extends RefCounted
## Shared by combat, the build preview and tier emblems.
const COLORS := {"Top":Color("a4f779"), "Middle":Color("58eafb"), "Bottom":Color("e5a2ff")}
const METAL := Color("142643")

static func draw(canvas: CanvasItem, t: Tower, p: Vector2, flash: bool) -> void:
	var main := t.tracker.primary_path
	if main == "":
		main = t.tracker.get_dominant_path()
	if main == "":
		return
	var tier: int = t.tracker.path_levels[main]
	var tint: Color = COLORS[main]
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
