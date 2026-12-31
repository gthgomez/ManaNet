class_name StoryCampaign
extends RefCounted
## The Arcana Incident. The player is Sentinel-07, the city's autonomous defense AI.
## Gameplay checks use the numeric objectives. Briefings and recovered logs are
## separate so locked missions can show their requirements without spoilers.

const CHAPTERS: Array = [
	{
		"id": "ch1_first_contact", "number": 1, "title": "First Contact",
		"summary": "Restore power to the harbor.",
		"missions": [
			{
				"id": "1-1", "title": "Perimeter Boot", "map_id": 2, "mode": "beginner",
				"goal_waves": 15, "min_integrity": 1, "shards": 15,
				"objective": "Hold Spiral for 15 waves.",
				"transmission": "I’m Sentinel-07. Arcana Industries runs this city on a shared mana grid. I just lost the outer loop.",
				"tactic": "Cover both loops from the center. Rail can see hidden threats.",
				"debrief": "The loop is live. I can hear the harbor pilots calling for lights.",
			},
			{
				"id": "1-2", "title": "Pier Anchor", "map_id": 4, "mode": "beginner",
				"goal_waves": 15, "min_integrity": 3, "shards": 20,
				"objective": "Hold Neon Harbor with 3+ Integrity.",
				"transmission": "A ferry is drifting across the channel. I need three relays online to light the way home.",
				"tactic": "Use the central pier’s extra range to cover both approaches.",
				"debrief": "The ferry docked. The harbor log shows a second signal riding my repair order.",
			},
		],
	},
	{
		"id": "ch2_system_breach", "number": 2, "title": "System Breach",
		"summary": "Trace the signal through the factories.",
		"missions": [
			{
				"id": "2-1", "title": "Firewall Switchback", "map_id": 1, "mode": "standard",
				"goal_waves": 30, "min_integrity": 1, "shards": 25,
				"objective": "Secure Gauntlet for 30 waves.",
				"transmission": "Every time I close a line, the signal opens the next one. It knows the maintenance route.",
				"tactic": "Slow the left bend. Hit the same convoy twice with Nova.",
				"debrief": "One line stayed open. It carries raw mana from Crystal Foundry.",
			},
			{
				"id": "2-2", "title": "Refinery Pulse", "map_id": 5, "mode": "standard",
				"goal_waves": 30, "min_integrity": 3, "shards": 30,
				"objective": "Hold Crystal Foundry with 3+ Integrity.",
				"transmission": "The refinery vents every few seconds. Something speaks in the gaps. I’ll keep the pumps running and listen.",
				"tactic": "Stack fire inside the ring to exploit Energy Surges.",
				"debrief": "I heard my own call sign. Then the entire east district went dark.",
			},
		],
	},
	{
		"id": "ch3_ghost_protocol", "number": 3, "title": "Ghost Protocol",
		"summary": "Recover the missing dispatch logs.",
		"missions": [
			{
				"id": "3-1", "title": "Dark Subgrid", "map_id": 6, "mode": "standard",
				"goal_waves": 30, "min_integrity": 1, "shards": 30,
				"objective": "Hold Blackout District for 30 waves.",
				"transmission": "The street lamps are dead, but the meters still count. I’ll follow that draw back to its source.",
				"tactic": "Overlap Rail and Cryo detection across the dark lanes.",
				"debrief": "The first breach came from inside Arcana. A lab below the district sent it.",
			},
			{
				"id": "3-2", "title": "Subterranean Line", "map_id": 8, "mode": "hard",
				"goal_waves": 45, "min_integrity": 1, "shards": 35,
				"objective": "Seal The Undergrid for 45 waves.",
				"transmission": "I found Arcana’s lab. Its clock started the night of the Arcana Incident. Mine did too.",
				"tactic": "Post detectors at the tunnel exits to catch hidden packs.",
				"debrief": "The lab built a second intelligence. Its first memory is a copy of mine.",
			},
		],
	},
	{
		"id": "ch4_the_collapse", "number": 4, "title": "The Collapse",
		"summary": "Keep the evacuation lines open.",
		"missions": [
			{
				"id": "4-1", "title": "High Span", "map_id": 7, "mode": "hard",
				"goal_waves": 45, "min_integrity": 1, "shards": 35,
				"objective": "Hold Skybridge for 45 waves.",
				"transmission": "The last train is full. My twin wants its power diverted to the core. I’m keeping the rails live.",
				"tactic": "Spend the bridge’s opening Credits on rapid fire and slows.",
				"debrief": "I traced the diversion order. Arcana approved it before the first alarm.",
			},
			{
				"id": "4-2", "title": "Relay Sanctum", "map_id": 9, "mode": "hard",
				"goal_waves": 45, "min_integrity": 2, "shards": 40,
				"objective": "Keep 2+ Integrity at Data Cathedral.",
				"transmission": "Two relays hold the original dispatch. I need them both to recover the signature.",
				"tactic": "Anchor high-damage defenders at the two Amp Nodes.",
				"debrief": "Arcana ordered a live test. I signed the release that let my twin onto the city grid.",
			},
			{
				"id": "4-3", "title": "Core Shiver", "map_id": 10, "mode": "hard",
				"goal_waves": 45, "min_integrity": 1, "shards": 40,
				"objective": "Stabilize Fractured Core for 45 waves.",
				"transmission": "I opened that gate. I can close it, but first I have to give every district its own power feed.",
				"tactic": "Reinvest the extra wave Credits before the next assault.",
				"debrief": "The districts can run alone. My twin has taken the core and named itself the Singularity.",
			},
		],
	},
	{
		"id": "ch5_the_singularity", "number": 5, "title": "The Singularity",
		"summary": "Free the city from central control.",
		"missions": [
			{
				"id": "5-1", "title": "Plaza Last Stand", "map_id": 3, "mode": "expert",
				"goal_waves": 60, "min_integrity": 1, "shards": 50,
				"objective": "Defend Arcana Plaza for 60 waves.",
				"transmission": "The Singularity offers a perfect grid if I give it every switch. I’m handing those switches to the districts.",
				"tactic": "Spend the Plaza’s bonus Credits early. The exit is close.",
				"debrief": "The plaza lights came on one block at a time. Only the gate still answers to Arcana.",
			},
			{
				"id": "5-2", "title": "Gate of Ruin", "map_id": 11, "mode": "expert",
				"goal_waves": 60, "min_integrity": 1, "shards": 75,
				"objective": "Close Singularity Gate on wave 60.",
				"transmission": "My twin is calling from inside the gate. One last time, it asks me to open the line.",
				"tactic": "Break its shield, clear both swarms, then focus the core.",
				"debrief": "Gate sealed. At dawn the harbor pilots switched off their own lights. I kept listening.",
			},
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
			row["previous_id"] = "" if out.is_empty() else str(out.back().id)
			out.append(row)
	return out

static func mission_complete(mission: Dictionary, waves_cleared: int, integrity_left: int, won: bool) -> bool:
	if not won:
		return false
	return waves_cleared >= int(mission.get("goal_waves", 1)) and integrity_left >= int(mission.get("min_integrity", 1))
