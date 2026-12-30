extends TextureRect
## Animate the actual atlas at a modest cadence only while the row is visible.
var frame := 0
var delay := 0.
var step := 256

func play(id: String, discovered: bool) -> void:
	var atlas := texture as AtlasTexture
	step = int(atlas.region.size.x)
	set_process(discovered and not Progression.get_settings().reduce_motion and atlas.atlas.get_height() >= step*3)
	if discovered:
		tooltip_text = GameState.Director.ROSTER[id][1]

func _process(delta: float) -> void:
	delay += delta
	if delay < .13:
		return
	delay = 0
	if not is_visible_in_tree() or not get_global_rect().intersects(get_viewport_rect()):
		return
	frame = (frame+1)%12
	(texture as AtlasTexture).region = Rect2((frame%4)*step, (frame/4)*step, step, step)
