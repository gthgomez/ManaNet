extends Control
const Rig := preload("res://rendering/UpgradeRig.gd")
const Deck := preload("res://ui/ArcanaDeck.gd")
var unit: Tower
var phase := 0.45
var icon: TextureRect

func show_build(t: Tower, animate: bool) -> void:
	unit = t
	if not icon:
		icon = Deck.stencil(Deck.HEADS[t.ttype])
		icon.position = Vector2(9,8)
		icon.size = Vector2(48,48)
		icon.show_behind_parent = true
		add_child(icon)
	(icon.texture as AtlasTexture).region = Deck.HEADS[t.ttype]
	set_process(animate)
	queue_redraw()

func _process(delta: float) -> void:
	phase = fmod(phase + delta * 1000. / maxf(360., unit.effective_cooldown()), 1.)
	queue_redraw()

func _draw() -> void:
	if not unit:
		return
	var a := Vector2(33,32)
	var b := Vector2(size.x-19,32)
	draw_dashed_line(a+Vector2(30,0), b, Color("34617a"), 2., 5.)
	Rig.draw(self,unit,a,phase < .28)
	draw_arc(b,10.,0,TAU,16,Color("ff9879"),2.)
	var tint := unit.color
	if unit.ttype in ["sniper","lightning"]:
		draw_line(a+Vector2(24,0),b,Color(tint,1.-phase),3.)
	else:
		for i in unit.multi_shot():
			var pos := (a+Vector2(24,0)).lerp(b,phase)
			pos.y += sin(phase*PI)*8.*(i-(unit.multi_shot()-1)*.5)
			draw_circle(pos, 3., tint)
	if unit.splash_radius() > 0 and phase > .65:
		draw_arc(b,(phase-.65)*44.,0,TAU,18,tint,2.)
