class_name LegendaryProtocols
extends RefCounted
## Bounded, deterministic late-run strategic protocols for Endless mode.
## Pure simulation — no Nodes, no UI coupling.

const PROTOCOLS: Array = [
	{
		"id": "ricochet_matrix",
		"name": "Ricochet Matrix",
		"desc": "Direct-hit towers bounce 1 reduced-damage shot (45%) to a nearby enemy.",
		"tag": "OFFENSE",
		"damage_ratio": 0.45,
		"range_px": 110.0,
	},
	{
		"id": "cryo_shatter",
		"name": "Cryo Shatter",
		"desc": "Enemies defeated while chilled release a frost burst damaging nearby targets.",
		"tag": "CONTROL",
		"burst_radius": 72.0,
		"burst_ratio": 0.25,
	},
	{
		"id": "network_amp",
		"name": "Network Amplifier",
		"desc": "Active Mana Network synergies gain +35% bonus effectiveness (bounded).",
		"tag": "NETWORK",
		"synergy_scale": 1.35,
	},
	{
		"id": "echo_strike",
		"name": "Echo Strike",
		"desc": "Every 5th shot from any defender triggers a 50% damage resonance echo.",
		"tag": "BURST",
		"cadence": 5,
		"echo_ratio": 0.50,
	},
]

const MAX_ACTIVE: int = 2

static func get_by_id(protocol_id: String) -> Dictionary:
	for p in PROTOCOLS:
		if str(p.id) == protocol_id:
			return p
	return {}

static func is_valid_id(protocol_id: String) -> bool:
	return not get_by_id(protocol_id).is_empty()

static func can_add(active_ids: Array, protocol_id: String) -> bool:
	if not is_valid_id(protocol_id):
		return false
	if protocol_id in active_ids:
		return false
	return active_ids.size() < MAX_ACTIVE

static func synergy_scale(active_ids: Array) -> float:
	return 1.35 if "network_amp" in active_ids else 1.0
