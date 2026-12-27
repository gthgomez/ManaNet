extends Control
class_name MenuScreen

const UI := preload("res://ui/theme/MenuTheme.gd")
const Wordmark := preload("res://ui/widgets/Wordmark.gd")
const Maps := preload("res://data/maps.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")

@onready var _actions: VBoxContainer = $Actions
@onready var _play_btn: Button = $Actions/PlayBtn
@onready var _base_btn: Button = $Actions/CyberDeckBtn
@onready var _settings_btn: Button = $Actions/SettingsBtn

var _logo := Wordmark.new()
var _tagline := UI.label(BrandCopy.PRODUCT_TAGLINE, 15, UI.BODY)
var _sentinel := UI.label(BrandCopy.sentinel_status_line(), 14, UI.MINT, true)
var _context := UI.label("", 15, UI.ICE)
var _record := UI.label("", 14, UI.BODY)
var _version := UI.label("v" + str(ProjectSettings.get_setting("application/config/version")), 12, UI.DIM)
var _rp_pill_label := UI.label("0", 18, UI.ICE, true)
var _rp_pill := UI.balance_pill(_rp_pill_label)
var _mute_btn := CheckButton.new()
var _mute_pill := PanelContainer.new()
var _retry: Button

func _ready() -> void:
	UI.city(self, true)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.accessibility_name = BrandCopy.PRODUCT_NAME
	add_child(_logo)
	for item in [_tagline,_sentinel,_context,_record,_version]:
		add_child(item)
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.font(_sentinel, true, 2)
	UI.font(_tagline, false, 2)
	UI.style(_play_btn,"gold",32)
	UI.style(_base_btn,"nav",20)
	UI.style(_settings_btn,"nav",20)
	_base_btn.icon = preload("res://assets/sprites/production/ui/cyber_deck.svg")
	_settings_btn.icon = preload("res://assets/sprites/production/ui/settings.svg")
	for btn in [_base_btn,_settings_btn]:
		btn.expand_icon = true
		for state in ["normal","hover","pressed","disabled"]:
			var surface: StyleBox = btn.get_theme_stylebox(state)
			surface.content_margin_left = 26
			surface.content_margin_right = 26
	_play_btn.pressed.connect(UI.go.bind(self, "res://scenes/MapSelectScreen.tscn"))
	_base_btn.pressed.connect(UI.go.bind(self, "res://scenes/CyberDeckScreen.tscn"))
	_settings_btn.pressed.connect(UI.go.bind(self, "res://scenes/SettingsScreen.tscn"))
	add_child(_rp_pill)
	_mute_pill.add_theme_stylebox_override("panel", UI.plate(Color("0c192bef"), UI.EDGE))
	_mute_btn.text = "Sound"
	_mute_btn.tooltip_text = "Master sound"
	_mute_btn.add_theme_font_size_override("font_size",16)
	_mute_btn.add_theme_color_override("font_color", UI.ICE)
	_mute_btn.add_theme_color_override("font_pressed_color", UI.SUN)
	_mute_btn.set_pressed_no_signal(not Progression.get_settings().get("audio_muted",false))
	_mute_btn.toggled.connect(_toggle_sound)
	_mute_pill.add_child(_mute_btn)
	add_child(_mute_pill)
	_refresh_history()
	var order := [_mute_btn,_play_btn,_base_btn,_settings_btn]
	if Progression.has_pending_run():
		_retry = UI.button(BrandCopy.SAVE_RETRY, _retry_save, "warn")
		_retry.name = "RetrySaveBtn"
		_retry.tooltip_text = BrandCopy.UNSAVED_MENU
		_actions.add_child(_retry)
		order.append(_retry)
	FocusManager.setup_dpad_neighbors(order)
	FocusManager.set_neighbor(_play_btn,"left",_mute_btn)
	FocusManager.set_neighbor(_mute_btn,"right",_play_btn)
	resized.connect(_apply_layout)
	_apply_layout()
	FocusManager.register_initial_focus(_play_btn)

func _toggle_sound(enabled: bool) -> void:
	if not Progression.set_setting("audio_muted", not enabled):
		_mute_btn.set_pressed_no_signal(not enabled)
	JuiceManager.configure_from_progression()

func _retry_save() -> void:
	var result: Dictionary = Progression.retry_pending_run()
	if result.get("save_failed",true):
		_retry.text = "Save failed • Retry"
		return
	_retry.text = BrandCopy.SAVE_OK
	_retry.disabled = true
	_refresh_history()
	_play_btn.grab_focus()

func _refresh_history() -> void:
	_rp_pill_label.text = str(Progression.get_banked_rp())
	var history: Array = Progression.get_profile().get("run_history", [])
	_context.text = "%d maps   •   %d waves per run" % [Maps.MAPS.size(), Maps.MAX_WAVE]
	_record.text = ""
	if history.is_empty():
		return
	var best := 0
	var wins := 0
	for entry in history:
		best = maxi(best, int(entry.get("waves",0)))
		wins += int(entry.get("won",false))
	var last: Dictionary = history.back()
	var id := int(last.get("map_id",-1))
	if id >= 0 and id < Maps.MAPS.size():
		_context.text = "%s  ·  Last reached Wave %d" % [Maps.MAPS[id].name, last.get("waves",0)]
	_record.text = "Best: Wave %d   ·   %dW / %dL" % [best, wins, history.size()-wins]

func _center(item: Control, y: float, w: float, h: float) -> void:
	Layout.apply_rect(item,Rect2(roundf((size.x-w)*.5),roundf(y),roundf(w),roundf(h)))

func _apply_layout() -> void:
	var w := size.x
	var h := size.y
	var margin := Layout.edge_margin(size,self)
	var top := Layout.top_margin(size,self)
	var small := h < 495
	var narrow := w < 520
	var available := w-2*margin
	var logo_w := minf(available, minf(w*(.77 if narrow else .47),h*.93))
	var bw := minf(available,clampf(w*.32,250,430))
	var gap := 6 if small else 12
	var action_h := 48 if small else 53
	var play_h := 50 if small else 70
	var actions_h := play_h+(action_h+gap)*(2+int(_retry != null))
	var footer := 0 if small else 68
	var y := minf(h*.47,h-actions_h-footer-Layout.bottom_margin(size,self))
	_actions.add_theme_constant_override("separation",gap)
	_play_btn.custom_minimum_size.y = play_h
	_play_btn.add_theme_font_size_override("font_size",25 if small else 34)
	for btn in [_base_btn, _settings_btn]:
		btn.custom_minimum_size.y = action_h
		btn.add_theme_font_size_override("font_size",17 if small else 20)
	_center(_actions,y,bw,actions_h)
	_center(_logo,maxf(top+48,y*.39),logo_w,minf(logo_w/8.,minf(y-top-53,y*.31)))
	_tagline.visible = not small and not narrow and y > 215
	_tagline.add_theme_font_size_override("font_size",clampi(int(w*.014),12,18))
	_center(_tagline,y*.69,w,28)
	_sentinel.visible = y > 183
	_center(_sentinel,y-44,w,24)
	_context.visible = not small
	_record.visible = not small
	_center(_context,y+actions_h+13,w,23)
	_center(_record,y+actions_h+37,w,20)
	_version.visible = not small and not narrow
	Layout.apply_rect(_version,Rect2(margin,h-34,68,22))
	UI.compact_balance(_rp_pill,narrow)
	var pw := 94.0 if narrow else 154.0
	Layout.apply_rect(_rp_pill,Rect2(w-margin-pw,top,pw,48))
	Layout.apply_rect(_mute_pill,Rect2(margin,top,118,48))
