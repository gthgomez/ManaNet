extends PanelContainer
class_name TDWaveBanner
## A brief, non-interactive cue in the HUD's instruction slot.
const UI := preload("res://ui/theme/MenuTheme.gd")
var _caption: Label
var _until := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption = UI.section("")
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_caption)
	hide()

func announce(wave: int, now_ms: int, scheduled := "") -> void:
	var boss: String = scheduled if scheduled else BrandCopy.BOSS_NAMES.get(wave, "")
	var accent := UI.SUN if boss else UI.MINT
	_caption.text = "WAVE %02d   /   %s" % [wave, boss.to_upper() if boss else "INBOUND"]
	_caption.add_theme_color_override("font_color", accent)
	add_theme_stylebox_override("panel", UI.plate(UI.INK, accent, 1))
	_until = now_ms + 1450

func update_cue(now_ms: int, slot: Control, available: bool) -> void:
	visible = available and now_ms < _until
	if visible and get_rect() != slot.get_rect():
		position = slot.position
		size = slot.size
