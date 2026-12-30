class_name DistrictMechanics
extends RefCounted
## Pure simulation district mechanics for ManaNet's 12 playable sectors.
## No Nodes, no rendering — both GameState and UI previews read this single
## source of truth so described battlefield rules always match actual combat.

const Maps := preload("res://data/maps.gd")

const AMP_NODES: Dictionary = {
	9: [Vector2(330, 260), Vector2(580, 340)],
	11: [Vector2(450, 300)],
}

const SURGE_PERIOD_MS: int = 12000
const SURGE_DURATION_MS: int = 3500

static func mechanic_id(map_id: int) -> String:
	if map_id < 0 or map_id >= Maps.MAPS.size():
		return ""
	return str(Maps.MAPS[map_id].get("mechanic", ""))

static func mechanic_summary(map_id: int) -> String:
	match mechanic_id(map_id):
		"harbor_piers":
			return "Pier Bonus: central dock defenders gain +15% range."
		"foundry_surge":
			return "Energy Surge: +20% defender damage for 3.5s every 12s."
		"blackout_grid":
			return "Blackout: non-detectors lose 12% range outside detector halos."
		"skybridge_deck":
			return "Elevated Deck: +150c deployment bonus; enemies move 8% faster."
		"undergrid_tunnel":
			return "Undergrid: central tunnel conceals unrevealed threats — place detectors at exits."
		"amp_nodes":
			return "Amp Nodes: defenders near sacred nodes deal +20% damage."
		"fractured_core":
			return "Fractured Core: +15% wave-clear Credit bonus."
		"singularity_gate":
			return "Singularity Gate: combines Energy Surge and central Amp Node."
	return ""

static func is_surge_active(map_id: int, sim_ms: int) -> bool:
	var mech := mechanic_id(map_id)
	if mech != "foundry_surge" and mech != "singularity_gate":
		return false
	return posmod(sim_ms, SURGE_PERIOD_MS) < SURGE_DURATION_MS

static func surge_progress(map_id: int, sim_ms: int) -> float:
	var mech := mechanic_id(map_id)
	if mech != "foundry_surge" and mech != "singularity_gate":
		return 0.0
	return float(posmod(sim_ms, SURGE_PERIOD_MS)) / float(SURGE_PERIOD_MS)

const UNDERGRID_TUNNEL_RECT := Rect2(340.0, 140.0, 220.0, 320.0)

static func in_undergrid_tunnel(map_id: int, pos: Vector2) -> bool:
	return mechanic_id(map_id) == "undergrid_tunnel" and UNDERGRID_TUNNEL_RECT.has_point(pos)

static func near_amp_node(map_id: int, pos: Vector2) -> bool:
	var nodes: Array = AMP_NODES.get(map_id, [])
	for n in nodes:
		if pos.distance_to(n as Vector2) <= 95.0:
			return true
	return false

static func damage_multiplier(map_id: int, tower_pos: Vector2, sim_ms: int) -> float:
	var mult := 1.0
	if is_surge_active(map_id, sim_ms):
		mult *= 1.20
	if near_amp_node(map_id, tower_pos):
		mult *= 1.20
	return mult

static func wave_bonus_multiplier(map_id: int) -> float:
	return 1.15 if mechanic_id(map_id) == "fractured_core" else 1.0

static func enemy_speed_multiplier(map_id: int) -> float:
	return 1.08 if mechanic_id(map_id) == "skybridge_deck" else 1.0

const HARBOR_DOCK_CENTER := Vector2(450.0, 320.0)
const HARBOR_DOCK_RADIUS := 140.0

## Authoritative range multiplier for district terrain rules.
## - Neon Harbor (harbor_piers): central dock defenders gain +15% range.
## - Blackout District (blackout_grid): non-detectors lose 12% range outside
##   any stealth-detecting defender's range halo. Uses base_effective_range() on
##   detectors so this check can never recurse.
static func range_multiplier(map_id: int, tower_pos: Vector2, can_detect: bool, towers: Array) -> float:
	var mech := mechanic_id(map_id)
	if mech == "harbor_piers":
		return 1.15 if tower_pos.distance_to(HARBOR_DOCK_CENTER) <= HARBOR_DOCK_RADIUS else 1.0
	if mech == "blackout_grid" and not can_detect:
		for other in towers:
			if other != null and other.can_see_stealth():
				var halo: float = other.base_effective_range() if other.has_method("base_effective_range") else other.effective_range()
				if tower_pos.distance_to(other.pos) <= halo:
					return 1.0
		return 0.88
	return 1.0
