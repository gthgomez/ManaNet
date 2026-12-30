extends PanelContainer

const UI := preload("res://ui/theme/MenuTheme.gd")
const Art := preload("res://rendering/ui/MapScenicThumb.gd")
const RANK := ["", "EASY", "MEDIUM", "HARD"]
const TONE := [Color.WHITE,UI.MINT,UI.SUN,UI.ROSE]

var play: Button
var thumb: Control
var title: Label
var subtitle: Label
var difficulty: Label
var description: Label
var flag: Label
var _recommended := false

func _init(map: Dictionary, launch: Callable) -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	var body := Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(body)
	var rank: int = map.difficulty
	var district: Dictionary = preload("res://ui/widgets/CityNetwork.gd").districts(Progression.get_profile())[map.id]
	_recommended = map.id == 2
	thumb = Art.new(map)
	set_meta("thumb",thumb)
	title = UI.label(str(map.name).to_upper(),23,UI.ICE,true)
	subtitle = UI.label("ONLINE  /  BEST %d" % district.best if district.saved > 0 else map.subtitle,12,UI.MINT if district.saved > 0 else UI.DIM)
	UI.font(subtitle,false,1)
	description = UI.label(map.desc,15,UI.BODY,false,true)
	description.clip_text = true
	difficulty = UI.label(["CURVES","SWITCHES","LOOPS","SHORT"][map.id],12,TONE[rank],true)
	difficulty.tooltip_text = "Route difficulty · " + RANK[rank]
	difficulty.add_theme_stylebox_override("normal",UI.plate(Color(TONE[rank],.10),Color(TONE[rank],.65),1,3,9))
	play = UI.button("PLAY",launch,"gold",22)
	play.accessibility_name = "Play %s" % map.name
	play.tooltip_text = play.accessibility_name
	for item in [thumb,title,subtitle,difficulty,description,play]:
		body.add_child(item)
		if item is Label:
			item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bonus := int(map.get("deployment_bonus",0))
	if _recommended or bonus > 0:
		flag = UI.label("RECOMMENDED" if _recommended else "+%d CREDITS" % bonus,12,UI.INK,true)
		flag.add_theme_stylebox_override("normal",UI.plate(UI.SUN if _recommended else UI.MINT,UI.ICE,0,4,4))
		flag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(flag)
	play.focus_entered.connect(_highlight)
	play.focus_exited.connect(_highlight)
	play.mouse_entered.connect(_highlight)
	play.mouse_exited.connect(_highlight)
	_highlight()
	resized.connect(_arrange)

func _highlight() -> void:
	var focus := play.has_focus() or play.is_hovered()
	var edge := UI.CYAN if focus else (UI.SUN if _recommended else UI.EDGE)
	var frame := UI.plate(Color("101e30"), edge, 2, 0, 13)
	frame.shadow_size = 5
	frame.shadow_color = Color(edge, .16 if _recommended or focus else .05)
	add_theme_stylebox_override("panel",frame)

func _arrange() -> void:
	var w := size.x
	var h := size.y
	if h < 244:
		_arrange_short(w,h)
		return
	var compact := h < 360
	var detail := h >= 360
	var pad := 10. if compact else 15.
	var width := w-pad*2
	var ph := 48. if compact else 53.
	var title_h := 33.
	var sub_h := 22. if detail else 0.
	var desc_h := 72. if compact else 87.
	var art_h := clampf(h-pad*2-ph-title_h-sub_h-desc_h-49,0,245)
	var y := pad
	thumb.visible = art_h >= 38
	if thumb.visible:
		thumb.position = Vector2(7,7)
		thumb.size = Vector2(w-14,art_h)
		y = art_h+13
	if flag:
		flag.visible = thumb.visible
		flag.position = Vector2(13,14)
		flag.size = Vector2(128,25)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",clampi(int(width/9.),16,23) if not compact else 17)
	title.position = Vector2(pad,y)
	title.size = Vector2(width,title_h)
	y += title_h
	subtitle.visible = detail
	if detail:
		subtitle.add_theme_font_size_override("font_size",10 if w < 265 else 12)
		subtitle.position = Vector2(pad,y)
		subtitle.size = Vector2(width,sub_h)
		y += sub_h
	difficulty.position = Vector2((w-96)*.5,y+4)
	difficulty.size = Vector2(96,26)
	y += 35
	description.add_theme_font_size_override("font_size",13 if compact else (14 if width < 258 else 15))
	description.position = Vector2(pad,y)
	description.size = Vector2(width,h-pad-ph-y-5)
	play.position = Vector2(pad,h-pad-ph)
	play.size = Vector2(width,ph)

# A short landscape window needs the text beside the illustration. On the
# smallest layout, retain the route tip and the full 48 px Play target first.
func _arrange_short(w: float, h: float) -> void:
	thumb.visible = w > 465 and h >= 150
	var left := floorf(w*.38) if thumb.visible else 10.
	var width := w-left-10
	subtitle.visible = false
	if thumb.visible:
		thumb.position = Vector2(7,7)
		thumb.size = Vector2(left-17,h-14)
	if flag:
		flag.visible = thumb.visible
		flag.position = Vector2(12,12)
		flag.size = Vector2(128,25)
	title.add_theme_font_size_override("font_size",16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.position = Vector2(left,6)
	title.size = Vector2(width-90,25)
	difficulty.position = Vector2(w-98,6)
	difficulty.size = Vector2(87,25)
	description.add_theme_font_size_override("font_size",12 if h < 150 else 14)
	description.position = Vector2(left,33)
	description.size = Vector2(width,h-93)
	play.position = Vector2(left,h-55)
	play.size = Vector2(width,48)
