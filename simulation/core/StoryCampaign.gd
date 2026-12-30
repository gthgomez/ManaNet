class_name StoryCampaign
extends RefCounted
## Five-chapter authored story campaign for ManaNet (separate from Classic Defense).
## Player is Sentinel-07 protecting the interconnected Arcana Industries mana grid.
## Pure data & objective evaluation — no Nodes, no UI coupling.

const CHAPTERS: Array = [
	{
		"id": "ch1_first_contact",
		"number": 1,
		"title": "First Contact",
		"summary": "Restore the outer loop and learn placement, coverage, and core defenses.",
		"missions": [
			{"id": "1-1", "title": "Perimeter Boot", "map_id": 2, "mode": "beginner", "goal_waves": 15, "min_integrity": 1, "shards": 15, "objective": "Clear Spiral on Beginner."},
			{"id": "1-2", "title": "Pier Anchor", "map_id": 4, "mode": "beginner", "goal_waves": 15, "min_integrity": 3, "shards": 20, "objective": "Hold Neon Harbor with 3+ Integrity."},
		],
	},
	{
		"id": "ch2_system_breach",
		"number": 2,
		"title": "System Breach",
		"summary": "Support enemies and armored convoys test coordinated defense lines.",
		"missions": [
			{"id": "2-1", "title": "Firewall Switchback", "map_id": 1, "mode": "standard", "goal_waves": 30, "min_integrity": 1, "shards": 25, "objective": "Secure Gauntlet on Standard."},
			{"id": "2-2", "title": "Refinery Pulse", "map_id": 5, "mode": "standard", "goal_waves": 30, "min_integrity": 3, "shards": 30, "objective": "Ride Energy Surges in Crystal Foundry."},
		],
	},
	{
		"id": "ch3_ghost_protocol",
		"number": 3,
		"title": "Ghost Protocol",
		"summary": "Stealth corruption and blind corridors demand overlapping detection.",
		"missions": [
			{"id": "3-1", "title": "Dark Subgrid", "map_id": 6, "mode": "standard", "goal_waves": 30, "min_integrity": 1, "shards": 30, "objective": "Detect threats in Blackout District."},
			{"id": "3-2", "title": "Subterranean Line", "map_id": 8, "mode": "hard", "goal_waves": 45, "min_integrity": 1, "shards": 35, "objective": "Seal The Undergrid on Hard."},
		],
	},
	{
		"id": "ch4_the_collapse",
		"number": 4,
		"title": "The Collapse",
		"summary": "High-speed transit, sacred nodes, and unstable cores push every role.",
		"missions": [
			{"id": "4-1", "title": "High Span", "map_id": 7, "mode": "hard", "goal_waves": 45, "min_integrity": 1, "shards": 35, "objective": "Intercept fast packs on Skybridge."},
			{"id": "4-2", "title": "Relay Sanctum", "map_id": 9, "mode": "hard", "goal_waves": 45, "min_integrity": 2, "shards": 40, "objective": "Anchor Amp Nodes in Data Cathedral."},
			{"id": "4-3", "title": "Core Shiver", "map_id": 10, "mode": "hard", "goal_waves": 45, "min_integrity": 1, "shards": 40, "objective": "Survive Fractured Core on Hard."},
		],
	},
	{
		"id": "ch5_the_singularity",
		"number": 5,
		"title": "The Singularity",
		"summary": "Confront the apex corruption at the heart of Arcana Industries.",
		"missions": [
			{"id": "5-1", "title": "Plaza Last Stand", "map_id": 3, "mode": "expert", "goal_waves": 60, "min_integrity": 1, "shards": 50, "objective": "Defend Arcana Plaza to Wave 60."},
			{"id": "5-2", "title": "Gate of Ruin", "map_id": 11, "mode": "expert", "goal_waves": 60, "min_integrity": 1, "shards": 75, "objective": "Close the Singularity Gate on Expert."},
		],
	},
]

static func all_missions() -> Array:
	var out: Array = []
	for ch in CHAPTERS:
		for m in ch.missions:
			var row: Dictionary = m.duplicate()
			row["chapter"] = int(ch.number)
			row["chapter_title"] = str(ch.title)
			out.append(row)
	return out

static func mission_complete(mission: Dictionary, waves_cleared: int, integrity_left: int, won: bool) -> bool:
	if not won:
		return false
	return waves_cleared >= int(mission.get("goal_waves", 1)) and integrity_left >= int(mission.get("min_integrity", 1))
