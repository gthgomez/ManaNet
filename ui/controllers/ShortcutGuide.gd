class_name ShortcutGuide
extends RefCounted
## Accessible quick-reference sheet of keyboard shortcuts for desktop & keyboard players.

const ENTRIES: Array = [
	{"key": "1 – 6", "action": "Select defender to place"},
	{"key": "Space", "action": "Start next wave"},
	{"key": "P", "action": "Pause / Resume"},
	{"key": "Esc", "action": "Cancel placement / Back"},
	{"key": "T", "action": "Cycle targeting mode on selected defender"},
]

static func format_lines() -> Array[String]:
	var out: Array[String] = []
	for e in ENTRIES:
		out.append("[%s]  %s" % [str(e.key), str(e.action)])
	return out
