class_name ManaNetwork
extends RefCounted
## Deterministic, bounded tower-linking synergy resolver for ManaNet.
## Pure simulation — no Nodes, no rendering. Both GameState and UI previews
## read this single source of truth so displayed links always match combat.

const LINK_RANGE: float = 135.0
const MAX_LINKS_PER_TOWER: int = 2

## Canonical symmetric synergy pairs (keyed with sorted type names "a+b").
const SYNERGIES: Dictionary = {
	"frost+lightning": {
		"id": "conductive_chill",
		"name": "Conductive Chill",
		"desc": "Tesla Spire deals +15% damage against chilled or frozen enemies.",
	},
	"cannon+frost": {
		"id": "thermal_shock",
		"name": "Thermal Shock",
		"desc": "Nova Bombard deals +12% damage against chilled or frozen enemies.",
	},
	"archer+lightning": {
		"id": "overcharge",
		"name": "Overcharge",
		"desc": "Plasma Repeater gains +10% damage while linked to Tesla Spire; every 4th landed hit deals +15% surge damage.",
	},
	"cannon+mage": {
		"id": "arc_residue",
		"name": "Arc Residue",
		"desc": "Flux Crucible and Nova Bombard ignore +10% enemy armor while linked.",
	},
	"archer+conduit": {"id": "conduit_relay", "name": "Conduit Relay", "desc": "Linked defender gains +12% damage from Mana Conduit relay."},
	"cannon+conduit": {"id": "conduit_relay", "name": "Conduit Relay", "desc": "Linked defender gains +12% damage from Mana Conduit relay."},
	"chrono+conduit": {"id": "conduit_relay", "name": "Conduit Relay", "desc": "Linked defender gains +12% damage from Mana Conduit relay."},
	"conduit+entropy": {"id": "conduit_relay", "name": "Conduit Relay", "desc": "Linked defender gains +12% damage from Mana Conduit relay."},
	"conduit+firewall": {"id": "conduit_relay", "name": "Conduit Relay", "desc": "Linked defender gains +12% damage from Mana Conduit relay."},
	"conduit+foundry": {"id": "conduit_relay", "name": "Conduit Relay", "desc": "Linked defender gains +12% damage from Mana Conduit relay."},
	"conduit+frost": {"id": "conduit_relay", "name": "Conduit Relay", "desc": "Linked defender gains +12% damage from Mana Conduit relay."},
	"conduit+lightning": {"id": "conduit_relay", "name": "Conduit Relay", "desc": "Linked defender gains +12% damage from Mana Conduit relay."},
	"conduit+mage": {"id": "conduit_relay", "name": "Conduit Relay", "desc": "Linked defender gains +12% damage from Mana Conduit relay."},
	"conduit+prism": {"id": "conduit_relay", "name": "Conduit Relay", "desc": "Linked defender gains +12% damage from Mana Conduit relay."},
	"conduit+sniper": {"id": "conduit_relay", "name": "Conduit Relay", "desc": "Linked defender gains +12% damage from Mana Conduit relay."},
	"frost+prism": {"id": "cryo_refract", "name": "Cryo Refraction", "desc": "Prism Array deals +15% damage to chilled or frozen targets."},
	"cannon+entropy": {"id": "gravity_crush", "name": "Gravity Crush", "desc": "Nova Bombard deals +15% damage while linked to Entropy Well."},
	"chrono+sniper": {"id": "stasis_lock", "name": "Stasis Lock", "desc": "Rail Ballista ignores +12% armor while linked to Chrono Anchor."},
	"firewall+frost": {"id": "thermal_shatter", "name": "Thermal Shatter", "desc": "Firewall Gen deals +18% damage to chilled or frozen targets."},
	"foundry+lightning": {"id": "emp_swarm", "name": "EMP Swarm", "desc": "Drone Foundry gains +12% damage and drains shields while linked."},
}

static func pair_key(type_a: String, type_b: String) -> String:
	return "%s+%s" % [type_a, type_b] if type_a <= type_b else "%s+%s" % [type_b, type_a]

static func describe_pair(type_a: String, type_b: String) -> Dictionary:
	return SYNERGIES.get(pair_key(type_a, type_b), {})

## Compute active deterministic links between placed towers.
## Returns Array of {"a": id_a, "b": id_b, "pos_a": Vector2, "pos_b": Vector2,
##                   "synergy": String, "name": String, "desc": String}.
static func compute_links(towers: Array) -> Array:
	var candidates: Array = []
	var count := towers.size()
	for i in range(count):
		var ta = towers[i]
		for j in range(i + 1, count):
			var tb = towers[j]
			var syn := describe_pair(str(ta.ttype), str(tb.ttype))
			if syn.is_empty():
				continue
			var d: float = (ta.pos as Vector2).distance_to(tb.pos as Vector2)
			if d > LINK_RANGE:
				continue
			candidates.append({
				"a": int(ta.id),
				"b": int(tb.id),
				"pos_a": ta.pos,
				"pos_b": tb.pos,
				"dist": d,
				"synergy": str(syn.id),
				"name": str(syn.name),
				"desc": str(syn.desc),
			})
	# Deterministic order: shortest distance first, then tower IDs.
	candidates.sort_custom(func(x, y):
		if not is_equal_approx(float(x.dist), float(y.dist)):
			return float(x.dist) < float(y.dist)
		if int(x.a) != int(y.a):
			return int(x.a) < int(y.a)
		return int(x.b) < int(y.b)
	)
	var degree: Dictionary = {}
	var links: Array = []
	for cand in candidates:
		var da := int(degree.get(cand.a, 0))
		var db := int(degree.get(cand.b, 0))
		if da >= MAX_LINKS_PER_TOWER or db >= MAX_LINKS_PER_TOWER:
			continue
		degree[cand.a] = da + 1
		degree[cand.b] = db + 1
		links.append(cand)
	return links

static func with_plan(towers: Array, next_id: int, entries: Array) -> Array:
	var combined := towers.duplicate()
	for e in entries:
		combined.append({"id": next_id, "ttype": e.tower_type, "pos": e.pos})
		next_id += 1
	return combined

## Use the next real placement ID for tie breaks, including displaced edges
## between older defenders. A ghost never mutates the actual tower list.
static func preview(towers: Array, active: Array, next_id: int, pos: Vector2, kind: String, entries := []) -> Dictionary:
	var combined := with_plan(towers, next_id, entries)
	if not entries.is_empty():
		active = compute_links(combined)
		next_id += entries.size()
	combined.append({"id": next_id, "pos": pos, "ttype": kind})
	var gained: Array = []
	var lost: Array = []
	var retained := {}
	for link in compute_links(combined):
		if link.a == next_id or link.b == next_id:
			gained.append(link)
		else:
			retained[Vector2i(link.a, link.b)] = true
	for old in active:
		if not retained.has(Vector2i(old.a, old.b)):
			lost.append(old)
	return {"gained": gained, "lost": lost}

## Returns active synergy IDs for a specific tower ID from a computed links array.
static func synergies_for_tower(links: Array, tower_id: int) -> Array[String]:
	var out: Array[String] = []
	for link in links:
		if int(link.a) == tower_id or int(link.b) == tower_id:
			var sid := str(link.synergy)
			if sid not in out:
				out.append(sid)
	return out

## Compute damage multiplier from active Mana Network synergies (pure, bounded).
static func damage_multiplier(tower_synergies: Array, target_chilled: bool, attacker_type: String) -> float:
	var mult := 1.0
	if target_chilled and attacker_type == "lightning" and "conductive_chill" in tower_synergies:
		mult *= 1.15
	if target_chilled and attacker_type == "cannon" and "thermal_shock" in tower_synergies:
		mult *= 1.12
	if attacker_type == "archer" and "overcharge" in tower_synergies:
		mult *= 1.10
	if attacker_type != "conduit" and "conduit_relay" in tower_synergies:
		mult *= 1.12
	if target_chilled and attacker_type == "prism" and "cryo_refract" in tower_synergies:
		mult *= 1.15
	if attacker_type == "cannon" and "gravity_crush" in tower_synergies:
		mult *= 1.15
	if target_chilled and attacker_type == "firewall" and "thermal_shatter" in tower_synergies:
		mult *= 1.18
	if attacker_type == "foundry" and "emp_swarm" in tower_synergies:
		mult *= 1.12
	return mult

## Compute bonus armor ignore from active Mana Network synergies (pure, bounded).
static func armor_ignore_bonus(tower_synergies: Array, attacker_type: String) -> float:
	if (attacker_type == "mage" or attacker_type == "cannon") and "arc_residue" in tower_synergies:
		return 0.10
	if attacker_type == "sniper" and "stasis_lock" in tower_synergies:
		return 0.12
	return 0.0
