extends Control
class_name SettingsScreen

const UI := preload("res://ui/theme/MenuTheme.gd")
const Layout := preload("res://ui/layout/ResponsiveLayout.gd")
# Key, title, help, then optional display labels and persisted values.
const GROUPS := {
	"Gameplay": [
		["default_speed","Starting speed","Choose the pace of the first wave.",["1×","2×","3×"],[1.,2.,3.]],
		["default_target_mode","Target priority","New defenders aim at this enemy first.",["First","Strongest","Closest"],["first","strong","close"]],
		["fast_promotion_enabled","Fast Promotion","Double-tap a branch to promote without opening a confirmation."],
		["pause_on_tower_info","Pause for details","Pause combat while you read upgrade details."],
		["boss_slowdown","Boss slowdown","Switch to 1× for a boss wave. Restore your pace on clear."],
		["smart_auto_patch","Smart Auto Patch","Every 5 waves, pick from the offers based on Integrity, Credits and defender strength. Off lets you choose."],
		["show_upgrade_tutorial","Interactive tutorial","Show guided first-run steps during your opening defense."],
	],
	"Controls": [
		["placement_mode","Placement style","Choose how you put defenders on the map.",["Drag & release","Tap to drop"],["drag","drop"]],
		["continuous_placement","Repeat placement","Keep the same defender selected after you build."],
		["confirm_placement_enabled","Confirm placement","Review a placement before spending Credits."],
		["confirm_sell","Confirm sale","Ask again before selling a defender."],
		["confirm_restart","Confirm restart","Ask again before starting a run over."],
		["cursor_acceleration","Cursor acceleration","Hold a direction to move the virtual cursor faster."],
		["cursor_sensitivity","Cursor speed","Set how quickly the virtual cursor moves.",["Low","Normal","High","Ultra"],[.6,1.,1.6,2.5]],
	],
	"Audio & motion": [
		["audio_muted","Mute all sound","Also controls the Sound switch on the main menu."],
		["music_enabled","Music","Layer in percussion during combat and bring out the melody on boss waves."],
		["music_volume_db","Music volume","Balance the soundtrack against battle sounds.",["−24 dB","−12 dB","−6 dB","Full"],[-24.,-12.,-6.,0.]],
		["sfx_enabled","Sound effects","Play menu clicks and battle sounds when sound is on."],
		["sfx_volume_db","Effect volume","Set the volume of menu and battle sounds.",["−24 dB","−12 dB","−6 dB","Full"],[-24.,-12.,-6.,0.]],
		["haptics_enabled","Vibration","Feel heavy impacts and Integrity loss on Android."],
	],
	"Interface": [
		["hud_scale","HUD size","Scale battle controls and labels to fit the screen.",["Compact","Standard","Large"],[0.9,1.0,1.15]],
		["left_handed","Left-handed layout","Mirror the defender tray and favor the left side for upgrades."],
		["lane_preview","Lane preview","Highlight reachable stretches while building."],
		["mastery_style","Mastery crests","Light up defenders that have earned a variant."],
		["combat_view","Combat view","Tactical hides minor effects and numbers. Cinematic adds weapon trails and debris.",["Balanced","Cinematic","Tactical"],["balanced","cinematic","tactical"]],
		["particles","Particles","Show sparks and debris during combat."],
		["damage_numbers","Damage numbers","Show floating combat text."],
		["reduce_motion","Reduce motion","Skip menu transitions and reduce camera movement in combat."],
	],
}

@onready var _back_btn: Button = $TopBar/BackBtn
@onready var _scroll: ScrollContainer = $Scroll
@onready var _rows_box: VBoxContainer = $Scroll/Content/RowsBox
var _tabs := HBoxContainer.new()
var _tab_buttons := {}
var _buttons := {}
var _reset: Button
var _status := UI.label("",14,UI.MINT)
var _confirming := false
var _expiry := Timer.new()

func _ready() -> void:
	UI.city(self)
	UI.header($TopBar,$TopBar/Title,_back_btn)
	_back_btn.pressed.connect(_on_back)
	FocusManager.back_pressed.connect(_on_back)
	UI.list(_scroll)
	_rows_box.add_theme_constant_override("separation",7)
	_tabs.add_theme_constant_override("separation",8)
	add_child(_tabs)
	for group in GROUPS:
		var tab := UI.button(group,_show_group.bind(group))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.add_child(tab)
		_tab_buttons[group] = tab
		tab.focus_neighbor_top = _back_btn.get_path()
		for row in GROUPS[group]:
			_add_row(row,group)
	FocusManager.setup_dpad_neighbors(_tab_buttons.values(),false)
	_reset = UI.button("Reset Settings",_on_reset_settings,"quiet",15)
	_reset.custom_minimum_size.x = 160
	_reset.size_flags_horizontal = Control.SIZE_SHRINK_END
	_rows_box.add_child(_reset)
	_expiry.one_shot = true
	_expiry.timeout.connect(_cancel_reset)
	add_child(_expiry)
	add_child(_status)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_refresh()
	_show_group("Gameplay")
	resized.connect(_apply_layout)
	_apply_layout()
	FocusManager.register_initial_focus(_back_btn)

func _apply_layout() -> void:
	var area := Layout.centered_rect(size,Layout.top_margin(size,self),Layout.bottom_margin(size,self),990,self)
	UI.place_header($TopBar,area)
	var width := area.size.x
	var compact := width < 530
	Layout.apply_rect(_tabs,Rect2(area.position.x,area.position.y+59,width,48))
	Layout.apply_rect(_scroll,Rect2(area.position.x,area.position.y+117,width,area.size.y-117))
	_status.visible = not compact
	Layout.apply_rect(_status,Rect2(area.end.x-164,area.position.y,160,48))
	for group in _tab_buttons:
		var tab: Button = _tab_buttons[group]
		var short_names := {"Gameplay":"Play", "Controls":"Input", "Interface":"Display"}
		tab.text = "Audio" if group == "Audio & motion" else str(short_names.get(group, group) if compact else group)
		tab.add_theme_font_size_override("font_size",12 if compact else 16)
	for btn in _buttons.values():
		btn.custom_minimum_size.x = 121 if compact else 167
		btn.add_theme_font_size_override("font_size",12 if compact else 16)

func _add_row(spec: Array, group: String) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.custom_minimum_size.y = 84
	row.add_theme_constant_override("separation",14)
	row.set_meta("group",group)
	_rows_box.add_child(row)
	var panel := UI.plate(UI.SURFACE,Color("304965"))
	row.draw.connect(func(): row.draw_style_box(panel,Rect2(Vector2.ZERO,row.size)))
	var inset := Control.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(inset)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.add_theme_constant_override("separation",1)
	copy.add_child(UI.label(spec[1],19,UI.ICE,true,true))
	copy.add_child(UI.label(spec[2],16,UI.BODY,false,true))
	row.add_child(copy)
	var btn := UI.button("",_change.bind(spec))
	btn.name = spec[0]
	btn.custom_minimum_size.y = 62
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.accessibility_description = spec[2]
	btn.set_meta("spec",spec)
	if spec.size() > 3:
		btn.tooltip_text = "Cycle through " + " / ".join(spec[3])
		btn.gui_input.connect(_cycle_key.bind(btn,spec))
	row.add_child(btn)
	row.add_child(inset.duplicate())
	_buttons[spec[0]] = btn

func _cycle_key(event: InputEvent, btn: Button, spec: Array) -> void:
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		btn.accept_event()
		_change(spec,-1 if event.is_action_pressed("ui_left") else 1)

func _show_group(group: String) -> void:
	_cancel_reset()
	var active: Button = _tab_buttons[group]
	var order := [active]
	for key in _tab_buttons:
		UI.style(_tab_buttons[key],"selected" if group == key else "quiet",12 if size.x < 540 else 16)
	for btn in _buttons.values():
		var row: Control = btn.get_parent()
		row.visible = row.get_meta("group") == group
		if row.visible:
			order.append(btn)
	order.append(_reset)
	FocusManager.setup_dpad_neighbors(order)
	for tab in _tab_buttons.values():
		tab.focus_neighbor_bottom = order[1].get_path()
	_back_btn.focus_neighbor_bottom = active.get_path()
	_scroll.scroll_vertical = 0

func _refresh() -> void:
	var settings: Dictionary = Progression.get_settings()
	for key in _buttons:
		var btn: Button = _buttons[key]
		var row: Array = btn.get_meta("spec")
		var value = settings[key]
		var kind := "nav"
		if key == "placement_mode":
			var help := btn.get_parent().get_child(1).get_child(1) as Label
			help.text = "Hold a defender, drag it onto the field, then release." if value == "drag" else "Tap a defender, then tap a clear spot beside the lane."
		if row.size() > 3:
			var index: int = maxi(0, row[4].find(value))
			btn.text = row[3][index] + "  ›"
		else:
			btn.text = "On" if value else "Off"
			kind = "on" if value else "quiet"
		btn.accessibility_name = "%s, %s" % [row[1],btn.text]
		if btn.get_meta("finish") != kind:
			UI.style(btn,kind,12 if size.x < 540 else 16)

func _change(row: Array, step := 1) -> void:
	_cancel_reset()
	var key: String = row[0]
	var current = Progression.get_settings()[key]
	var value
	if row.size() > 3:
		var values: Array = row[4]
		value = values[posmod(values.find(current)+step,values.size())]
	else:
		value = not current
	var saved := Progression.set_setting(key,value)
	_status.text = "Saved" if saved else "Save failed"
	if saved and key in ["music_enabled","music_volume_db","sfx_enabled","audio_muted","sfx_volume_db","haptics_enabled"]:
		JuiceManager.configure_from_progression()
	_refresh()

func _cancel_reset() -> void:
	if _confirming:
		_reset.text = "Reset Settings"
		UI.style(_reset,"quiet",15)
		_confirming = false
		_expiry.stop()
		_status.text = ""

func _on_reset_settings() -> void:
	if not _confirming:
		_confirming = true
		_reset.text = "Confirm reset"
		UI.style(_reset,"warn",15)
		_expiry.start(4.)
		_status.text = "Reset all tabs?"
		return
	_cancel_reset()
	Progression.reset_settings()
	JuiceManager.configure_from_progression()
	_refresh()

func _on_back() -> void:
	UI.go(self,"res://scenes/MenuScreen.tscn")
