extends Control
## Shared restoration model from durable campaign records, including old saves.
const Maps := preload("res://data/maps.gd")
const Director := preload("res://simulation/core/WaveDirector.gd")
const ONLINE := Color("64f5d0")
const GOLD := Color("ffce6c")
const IDLE := Color("506885")
const LOCATIONS := [
	Vector2(.14, .34), Vector2(.38, .20), Vector2(.26, .70), Vector2(.56, .62),
	Vector2(.76, .24), Vector2(.86, .56), Vector2(.48, .42), Vector2(.68, .80),
]
const LINKS := [[0,1],[0,2],[2,3],[1,3],[1,2],[1,4],[4,5],[3,6],[6,4],[3,7],[7,5]]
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

func _arrange() -> void:
	for i in routes.size():
		var btn: Button = routes[i]
		var loc: Vector2 = LOCATIONS[i % LOCATIONS.size()]
		var span := minf(138., size.x * .28)
		btn.size = Vector2(span, 44)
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
		if link[0] >= scores.size() or link[1] >= scores.size():
			continue
		var a: Vector2 = size * LOCATIONS[link[0] % LOCATIONS.size()]
		var b: Vector2 = size * LOCATIONS[link[1] % LOCATIONS.size()]
		var color := ONLINE if scores[link[0]].saved > 0 else IDLE
		draw_line(a, b, color, 2., true)
		draw_circle(a.lerp(b, pulse), 4., GOLD)
