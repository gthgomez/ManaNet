extends Control
## Shared restoration model from durable campaign records, including old saves.
const Maps := preload("res://data/maps.gd")
const Director := preload("res://simulation/core/WaveDirector.gd")
const ONLINE := Color("64f5d0")
const GOLD := Color("ffce6c")
const IDLE := Color("506885")
const LOCATIONS := [
	Vector2(.12, .22), Vector2(.37, .16), Vector2(.22, .68), Vector2(.50, .58),
	Vector2(.70, .18), Vector2(.88, .44), Vector2(.50, .28), Vector2(.76, .78),
	Vector2(.12, .86), Vector2(.38, .86), Vector2(.88, .18), Vector2(.88, .84),
]
const LINKS := [[0,1],[0,2],[2,3],[1,3],[1,2],[1,4],[4,5],[3,6],[6,4],[3,7],[7,5],[2,8],[8,9],[9,7],[4,10],[10,5],[5,11],[7,11]]
var scores: Array = []
var routes := []
var pulse := 0.0
var elapsed := 0.0

static func districts(profile: Dictionary) -> Array:
	var out := []
	for id in Maps.MAPS.size():
		var best := 0
		var secured := 0
		for key in profile.get("records",{}):
			var bits := str(key).split("/")
			if bits.size() < 3 or bits[0] != str(id) or not Director.GOALS.has(bits[1]):
				continue
			var waves := int(profile.records[key])
			best = maxi(best,waves)
			if waves >= Director.GOALS[bits[1]]:
				for chapter in Director.CHAPTERS:
					if waves >= chapter:
						secured = maxi(secured,chapter)
		out.append({"best":best,"saved":secured})
	return out

func _ready() -> void:
	scores = districts(Progression.get_profile())
	custom_minimum_size.y = 215
	set_process(not Progression.get_settings().reduce_motion)
	resized.connect(_arrange)

func _node_center(i: int) -> Vector2:
	var count := maxi(1, routes.size())
	if size.x < 560.0 or count > LOCATIONS.size():
		var cols := 2 if size.x < 340.0 else (3 if size.x < 500.0 else 4)
		var rows := ceili(float(count) / float(cols))
		var col := i % cols
		var row := floori(float(i) / float(cols))
		var cw := size.x / float(cols)
		var ch := size.y / float(maxi(1, rows))
		return Vector2((float(col) + 0.5) * cw, (float(row) + 0.5) * ch)
	return size * LOCATIONS[i]

func _arrange() -> void:
	var count := maxi(1, routes.size())
	var use_grid := size.x < 560.0 or count > LOCATIONS.size()
	if use_grid:
		var cols := 2 if size.x < 340.0 else (3 if size.x < 500.0 else 4)
		var rows := ceili(float(count) / float(cols))
		var pad := 6.0
		var bw := maxf(76.0, (size.x - pad * float(cols + 1)) / float(cols))
		var bh := clampf((size.y - pad * float(rows + 1)) / float(maxi(1, rows)), 34.0, 44.0)
		for i in routes.size():
			var btn: Button = routes[i]
			var col := i % cols
			var row := floori(float(i) / float(cols))
			btn.size = Vector2(bw, bh)
			btn.position = Vector2(pad + float(col) * (bw + pad), pad + float(row) * (bh + pad))
		return
	for i in routes.size():
		var btn: Button = routes[i]
		var loc: Vector2 = LOCATIONS[i]
		var span := minf(138., size.x * .20)
		btn.size = Vector2(span, 42)
		btn.position = (size * loc - btn.size * .5).clamp(Vector2.ZERO, size - btn.size)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed < .08:
		return
	pulse = fposmod(pulse+elapsed*.32,1.0)
	elapsed = 0
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("091727"))
	for i in range(0,int(size.x),28):
		draw_line(Vector2(i,0),Vector2(i,size.y),Color("17293c"))
	for i in range(0,int(size.y),28):
		draw_line(Vector2(0,i),Vector2(size.x,i),Color("17293c"))
	for link in LINKS:
		if link[0] >= scores.size() or link[1] >= scores.size() or link[0] >= routes.size() or link[1] >= routes.size():
			continue
		var a: Vector2 = _node_center(int(link[0]))
		var b: Vector2 = _node_center(int(link[1]))
		var color := ONLINE if scores[link[0]].saved > 0 else IDLE
		draw_line(a, b, color, 2., true)
		draw_circle(a.lerp(b, pulse), 4., GOLD)
