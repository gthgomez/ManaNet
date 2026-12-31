extends RefCounted
## Phase Shift is a single-wave transaction, never a change to the map catalog.
## Previewing is free. Commit only at wave launch, when the road is empty.
const Maps := preload("res://data/maps.gd")
const SPIRAL := 2
const SOUTH := [Vector2(80, 300), Vector2(80, 420), Vector2(200, 420), Vector2(200, 300)]

static func available(gs: GameState) -> bool:
	return gs.map_id == SPIRAL and gs.exercise in ["", "Sandbox", "Practice"] \
		and str(gs._run_config.get("story_mission_id", "")).is_empty() \
		and gs.game_state == "playing" and gs.wave_ready and not gs.paused \
		and not gs.wave_shop_pending and gs.enemies.is_empty() and gs.path == Maps.MAPS[SPIRAL].path

static func obstruction(gs: GameState) -> String:
	if not available(gs):
		return "Phase Shift needs an empty Spiral lane before a wave."
	for tower in gs.towers:
		for i in range(SOUTH.size() - 1):
			if gs._point_to_segment_distance(tower.pos, SOUTH[i], SOUTH[i+1]) <= Maps.LANE_CLEARANCE:
				return "A defender blocks the south detour."
	return ""

static func route() -> Array:
	var base: Array = Maps.MAPS[SPIRAL].path
	return [base[0]] + SOUTH + base.slice(2)
