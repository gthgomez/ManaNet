class_name BuildPlan
extends RefCounted
## Optional build-phase planning mode (pure model, no UI).
## Supports multiple ghost placements, undo/redo, total cost, planned Mana
## Network links, full-plan validation, and atomic commit without partial buys.

const Types := preload("res://data/tower_types.gd")
const Maps := preload("res://data/maps.gd")
const ManaNet := preload("res://simulation/core/ManaNetwork.gd")

var entries: Array = [] # [{tower_type, pos, cost}]
var _undo_stack: Array = []
var _redo_stack: Array = []

func clear() -> void:
	entries.clear()
	_undo_stack.clear()
	_redo_stack.clear()

func total_cost() -> int:
	var sum := 0
	for e in entries:
		sum += int(e.cost)
	return sum

func add_ghost(tower_type: String, pos: Vector2) -> bool:
	if not Types.TOWER_TYPES.has(tower_type) or not pos.is_finite():
		return false
	_undo_stack.append(entries.duplicate(true))
	_redo_stack.clear()
	entries.append({
		"tower_type": tower_type,
		"pos": pos,
		"cost": int(Types.TOWER_TYPES[tower_type].get("cost", 0)),
	})
	return true

func move_ghost(index: int, new_pos: Vector2) -> bool:
	if index < 0 or index >= entries.size() or not new_pos.is_finite():
		return false
	_undo_stack.append(entries.duplicate(true))
	_redo_stack.clear()
	entries[index]["pos"] = new_pos
	return true

func undo() -> bool:
	if _undo_stack.is_empty():
		return false
	_redo_stack.append(entries.duplicate(true))
	entries = _undo_stack.pop_back()
	return true

func redo() -> bool:
	if _redo_stack.is_empty():
		return false
	_undo_stack.append(entries.duplicate(true))
	entries = _redo_stack.pop_back()
	return true

## Validate the entire plan against live GameState without spending Credits.
func validate(gs: GameState) -> Dictionary:
	if entries.is_empty():
		return {"ok": false, "reason": "No planned placements."}
	var cost := total_cost()
	if cost > gs.gold:
		return {"ok": false, "reason": "Need %dc more Credits." % (cost - gs.gold), "cost": cost}
	var min_gap := float(Maps.TOWER_RADIUS * 2)
	for i in entries.size():
		var e: Dictionary = entries[i]
		var check: Array = gs.can_place_tower(e.pos, e.tower_type)
		if not check[0]:
			return {"ok": false, "reason": "Ghost %d invalid: %s" % [i + 1, str(check[1])], "index": i}
		for j in range(i + 1, entries.size()):
			var o: Dictionary = entries[j]
			if (e.pos as Vector2).distance_to(o.pos as Vector2) < min_gap:
				return {"ok": false, "reason": "Ghosts %d and %d overlap." % [i + 1, j + 1], "index": j}
	return {"ok": true, "cost": cost, "remaining": gs.gold - cost}

## Preview planned Mana Network connections including both live and ghost towers.
func preview_links(gs: GameState) -> Array:
	if not gs.mana_network_enabled:
		return []
	var combined: Array = []
	for t in gs.towers:
		combined.append({"id": int(t.id), "ttype": str(t.ttype), "pos": t.pos})
	var next_id := 100000
	for e in entries:
		combined.append({"id": next_id, "ttype": str(e.tower_type), "pos": e.pos})
		next_id += 1
	return ManaNet.compute_links(combined)

## Atomically validate and commit every ghost placement in order.
func commit(gs: GameState) -> Dictionary:
	var v := validate(gs)
	if not bool(v.get("ok", false)):
		return v
	var placed := 0
	for e in entries:
		var res := gs.apply_action({"type": "place_tower", "tower_type": e.tower_type, "pos": e.pos}, gs.sim_now())
		if bool(res.get("success", false)):
			placed += 1
	clear()
	return {"ok": placed > 0, "placed": placed, "cost": int(v.get("cost", 0))}
