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

func total_cost_for(gs: GameState) -> int:
	if gs == null:
		return total_cost()
	var sum := 0
	for e in entries:
		sum += gs._tower_purchase_cost(str(e.tower_type))
	return sum

func remove_ghost(index: int) -> bool:
	if index < 0 or index >= entries.size():
		return false
	_undo_stack.append(entries.duplicate(true))
	_redo_stack.clear()
	entries.remove_at(index)
	return true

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
	var cost := total_cost_for(gs)
	if cost > gs.gold:
		return {"ok": false, "reason": "Need %dc more Credits." % (cost - gs.gold), "cost": cost}
	var min_gap := float(Maps.TOWER_RADIUS * 2 + 4)
	for i in entries.size():
		var e: Dictionary = entries[i]
		if not Types.TOWER_TYPES.has(str(e.tower_type)):
			return {"ok": false, "reason": "Ghost %d has unknown defender type." % (i + 1), "index": i}
		var check: Array = gs.can_place_tower(e.pos, e.tower_type)
		if not check[0]:
			return {"ok": false, "reason": "Ghost %d invalid: %s" % [i + 1, str(check[1])], "index": i}
		for j in range(i + 1, entries.size()):
			var o: Dictionary = entries[j]
			if (e.pos as Vector2).distance_to(o.pos as Vector2) <= min_gap:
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
## Optional `fail_at_index` supports isolated failure-injection testing.
## If any placement fails, the entire transaction rolls back cleanly and `entries`
## is preserved so the player can repair the plan.
func commit(gs: GameState, fail_at_index: int = -1) -> Dictionary:
	var v := validate(gs)
	if not bool(v.get("ok", false)):
		return v
	# Snapshot rollback state so partial purchases are impossible.
	var prev_gold: int = gs.gold
	var prev_spent: int = gs.stat_gold_spent
	var prev_placed: int = gs.stat_towers_placed
	var prev_id_counter: int = gs.tower_id_counter
	var prev_use: Dictionary = gs.stat_tower_use_by_type.duplicate(true)
	var prev_towers: Array = gs.towers.duplicate()
	var prev_stack: Array[int] = gs._placement_stack.duplicate()
	var prev_msg: String = gs.last_message
	var prev_effects_size: int = gs.effects.size()
	var prev_changes_left: int = gs.changes_left
	var placed := 0
	var spent := 0
	var failed_reason := ""
	var failed_index := -1
	for i in entries.size():
		var e: Dictionary = entries[i]
		if fail_at_index >= 0 and i == fail_at_index:
			failed_reason = "Injected placement failure at ghost %d." % (i + 1)
			failed_index = i
			break
		var gold_before: int = gs.gold
		var res := gs.apply_action({"type": "place_tower", "tower_type": e.tower_type, "pos": e.pos}, gs.sim_now())
		if not bool(res.get("success", false)):
			failed_reason = "Ghost %d failed: %s" % [i + 1, str(res.get("reason", "unknown"))]
			failed_index = i
			break
		placed += 1
		spent += gold_before - gs.gold
	if failed_index >= 0:
		# Detach back-references on any newly constructed towers before rollback.
		for t in gs.towers:
			if t not in prev_towers and t is Object and "game_state" in t:
				t.game_state = null
		gs.towers = prev_towers
		gs.gold = prev_gold
		gs.stat_gold_spent = prev_spent
		gs.stat_towers_placed = prev_placed
		gs.tower_id_counter = prev_id_counter
		gs.stat_tower_use_by_type = prev_use
		gs._placement_stack = prev_stack
		gs.last_message = prev_msg
		gs.changes_left = prev_changes_left
		if gs.effects.size() > prev_effects_size:
			gs.effects.resize(prev_effects_size)
		gs.recompute_network_links()
		return {"ok": false, "rolled_back": true, "index": failed_index, "reason": failed_reason, "placed": 0, "cost": 0}
	clear()
	return {"ok": true, "rolled_back": false, "placed": placed, "cost": spent, "remaining": gs.gold}
