class_name PlacementHints
extends RefCounted

# Pure placement-hint text mapping extracted from GameScreen.gd.
# No state, no scene dependencies.

const _ADVISOR := preload("res://ui/controllers/PlacementAdvisor.gd")

static func advice_line(gs: GameState, pos: Vector2, ttype: String, entries := []) -> String:
	var info := _ADVISOR.analyze(gs, pos, ttype, entries)
	var tips: Array = info.get("tips", [])
	return " · ".join(PackedStringArray(tips))

static func format_ui_reason(reason: String) -> String:
	var text: String = reason.strip_edges()
	if text == "":
		return "Cannot place here"
	if "_" in text:
		text = text.replace("_", " ").capitalize()
	return text

static func reason_hint(reason: String) -> String:
	var text: String = format_ui_reason(reason)
	match text:
		"Too close to the path":
			return "MOVE AWAY FROM PATH"
		"Too close to another tower":
			return "TOO CLOSE TO TOWER"
		"Cannot place on shop area":
			return "MOVE ABOVE SHOP"
		"Out of bounds":
			return "STAY INSIDE MAP"
		"Not enough gold":
			return "NOT ENOUGH CREDITS"
	return text.to_upper()
