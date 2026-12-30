class_name ShortcutGuide
extends RefCounted
## Accessible quick-reference sheet of keyboard shortcuts for desktop & keyboard players.

const ENTRIES: Array = [
	{"key": "1 – 6", "action": "Select defender in current tab"},
	{"key": "Tab", "action": "Switch Core / Tech defenders"},
	{"key": "Space", "action": "Start next wave"},
	{"key": "P", "action": "Pause / Resume"},
	{"key": "B", "action": "Toggle Planning Mode"},
	{"key": "T", "action": "Cycle targeting on selected defender"},
	{"key": "Ctrl+Z", "action": "Undo last fresh placement"},
	{"key": "Esc", "action": "Cancel / Close / Back"},
]

static func format_lines() -> Array[String]:
	var out: Array[String] = []
	for e in ENTRIES:
		out.append("[%s]  %s" % [str(e.key), str(e.action)])
	return out
