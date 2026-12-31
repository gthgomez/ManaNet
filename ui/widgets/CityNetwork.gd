extends Control
## Shared restoration model from durable campaign records, including old saves.
const Maps := preload("res://data/maps.gd")
const Director := preload("res://simulation/core/WaveDirector.gd")
const ONLINE := Color("64f5d0")
const GOLD := Color("ffce6c")
const IDLE := Color("506885")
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
	var button: Button = routes[i]
	return button.position + button.size * 0.5

func _arrange() -> void:
	# Size the network around actual hit targets, including wrapped district names.
	var cols := clampi(floori(size.x / 156.), 2, 4)
	var rows := maxi(1, ceili(float(routes.size()) / cols))
	var cell_h := 68.
	for button: Button in routes:
		cell_h = maxf(cell_h, button.get_combined_minimum_size().y + 14.)
	custom_minimum_size.y = rows * cell_h
	var cell := Vector2(size.x / cols, maxf(cell_h, size.y / rows))
	for i in routes.size():
		var button: Button = routes[i]
		button.size = Vector2(minf(192., cell.x - 12.), cell_h - 12.)
		button.position = Vector2(i % cols + .5, floorf(float(i) / cols) + .5) * cell - button.size * .5
	queue_redraw()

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
