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
	return mult

## Compute bonus armor ignore from active Mana Network synergies (pure, bounded).
static func armor_ignore_bonus(tower_synergies: Array, attacker_type: String) -> float:
	if (attacker_type == "mage" or attacker_type == "cannon") and "arc_residue" in tower_synergies:
		return 0.10
	return 0.0
