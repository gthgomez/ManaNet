extends RefCounted
## Authored formations use a separate seed stream. Each row lists the groups
## in travel order. Repeating an ID allocates another share of the wave.
const GOALS := {"beginner": 15, "standard": 30}
const LIVES := {"beginner": 10, "standard": 8}
const CHAPTERS := [15, 30]
const BOSSES := {5: "BossShieldBrute", 10: "BossSwarmCarrier", 15: "BossRegenerator", 20: "BossColossus", 25: "BossPhantom", 30: "BossArchon"}
const BOSS_GAP := 600
const ROSTER := {
	"PhaseRunner": ["Phase Runner", "Slow before phase", 4, "FastScout", "phase"],
	"ManaLeech": ["Mana Leech", "Range or EMP", 5, "FlyingDrone", "drain"],
	"BossColossus": ["Iron Colossus", "Break plates with hits", 25, "BossShieldBrute", "plates"],
	"BossPhantom": ["Phantom King", "Overlap detectors", 28, "BossSwarmCarrier", "cloak"],
	"BossArchon": ["Corrupted Archon", "EMP stops summons", 32, "BossRegenerator", "support"],
	"Enemy": ["Bitling", "Cover a bend", 1, "Enemy", "walk"],
	"SwarmMinion": ["Fragment", "Use splash", 1, "SwarmMinion", "pack"],
	"Dashling": ["Dashling", "Slow or rapid fire", 2, "FastScout", "rush"],
	"ArmoredTank": ["Ironclad", "Use Kernel Pierce", 4, "ArmoredTank", "armor"],
	"FastScout": ["Specter", "Detect with Laser Focus", 3, "FastScout", "veil"],
	"FlyingDrone": ["Sky Wraith", "Overlap detectors", 3, "FlyingDrone", "flight"],
	"HeavyBrute": ["Aegis Brute", "Strip shields with EMP", 5, "HeavyBrute", "shield"],
	"Splitter": ["Splitter", "Splash or EMP", 4, "HeavyBrute", "split"],
	"Restorer": ["Restorer", "Target rear or EMP", 5, "Enemy", "heal"],
	"WardWeaver": ["Ward Weaver", "Burst or EMP", 5, "ArmoredTank", "ward"],
	"BossShieldBrute": ["Gatekeeper", "Rapid hits break guard", 12, "BossShieldBrute", "guard"],
	"BossSwarmCarrier": ["Hive Mother", "Detect · may split", 15, "BossSwarmCarrier", "swarm"],
	"BossRegenerator": ["Regenerator", "EMP stops healing", 20, "BossRegenerator", "regen"]
}
const FORMATIONS := [
	"Enemy",
	"Enemy SwarmMinion Enemy",
	"Enemy Dashling Enemy SwarmMinion",
	"ArmoredTank Enemy SwarmMinion Enemy Dashling",
	"Enemy SwarmMinion Enemy ArmoredTank Enemy",
	"Enemy FastScout Enemy SwarmMinion Enemy",
	"ArmoredTank Enemy Dashling SwarmMinion Enemy FastScout",
	"Enemy FlyingDrone Enemy SwarmMinion ArmoredTank Enemy",
	"Dashling SwarmMinion Enemy SwarmMinion Enemy FastScout",
	"Enemy SwarmMinion ArmoredTank Enemy FlyingDrone Enemy",
	"HeavyBrute Enemy Enemy Dashling SwarmMinion Enemy FastScout",
	"Enemy FastScout Enemy ArmoredTank FlyingDrone SwarmMinion Enemy Dashling Enemy",
	"ArmoredTank Enemy HeavyBrute SwarmMinion Enemy Dashling Enemy",
	"Dashling Enemy SwarmMinion Enemy FastScout Enemy ArmoredTank Enemy FlyingDrone Enemy SwarmMinion Enemy",
	"Enemy ArmoredTank SwarmMinion Enemy FastScout Enemy HeavyBrute Enemy SwarmMinion FlyingDrone Enemy Enemy",
	"Enemy Splitter Enemy SwarmMinion Enemy Dashling Enemy",
	"ArmoredTank Enemy FastScout Enemy Enemy SwarmMinion Dashling",
	"ArmoredTank Restorer Dashling Enemy ArmoredTank Restorer Dashling Enemy",
	"Enemy SwarmMinion Enemy Dashling Enemy FastScout Enemy",
	"ArmoredTank Enemy Dashling Enemy Splitter SwarmMinion Enemy",
	"Enemy WardWeaver ArmoredTank Enemy Dashling SwarmMinion Enemy",
	"Enemy HeavyBrute Enemy Restorer Dashling Enemy FlyingDrone",
	"Enemy SwarmMinion Enemy ArmoredTank Enemy FastScout Enemy",
	"Enemy PhaseRunner Enemy ArmoredTank Enemy Dashling Enemy",
	"Enemy FastScout Enemy FlyingDrone Enemy PhaseRunner Enemy",
	"Enemy WardWeaver HeavyBrute Enemy Dashling Enemy ArmoredTank",
	"ArmoredTank ManaLeech Enemy Dashling SwarmMinion Enemy Enemy",
	"Splitter SwarmMinion Enemy Splitter Dashling Enemy Splitter Enemy",
	"Enemy SwarmMinion Enemy Enemy Dashling WardWeaver Enemy",
	"Enemy ArmoredTank Enemy PhaseRunner Enemy ManaLeech Enemy Dashling"
]
const FEATURE := ["Enemy", "SwarmMinion", "Dashling", "ArmoredTank", "BossShieldBrute",
	"FastScout", "FastScout", "FlyingDrone", "FastScout", "BossSwarmCarrier", "HeavyBrute",
	"FlyingDrone", "HeavyBrute", "FlyingDrone", "BossRegenerator",
	"Splitter", "FastScout", "Restorer", "Dashling", "BossColossus",
	"WardWeaver", "Restorer", "FastScout", "PhaseRunner", "BossPhantom",
	"WardWeaver", "ManaLeech", "Splitter", "WardWeaver", "BossArchon"]

static func create(id: String, path: Array) -> Enemy:
	if id in ["PhaseRunner", "ManaLeech", "BossColossus", "BossPhantom", "BossArchon"]:
		var special := Enemy.new(path)
		special.type_name = id
		special.speed = {"PhaseRunner": 3.1, "ManaLeech": 1.65, "BossColossus": 1.0, "BossPhantom": 1.7, "BossArchon": 1.2}[id]
		special.health = {"PhaseRunner": 95, "ManaLeech": 165, "BossColossus": 1450, "BossPhantom": 1350, "BossArchon": 1800}[id]
		special.max_health = special.health
		if id.begins_with("Boss"):
			special.radius = 23
			special.reward = 140
		if id == "BossColossus":
			special.plates = 12
			special.armor = 0.6
		return special
	match id:
		"Enemy": return Enemy.new(path)
		"SwarmMinion": return Enemy.SwarmMinion.new(path)
		"ArmoredTank":
			var plate := Enemy.ArmoredTank.new(path)
			plate.max_shields = 0
			plate.shields = 0
			return plate
		"FastScout", "Dashling":
			var scout := Enemy.FastScout.new(path)
			scout.stealthed = id == "FastScout"
			scout.type_name = id
			return scout
		"FlyingDrone": return Enemy.FlyingDrone.new(path)
		"HeavyBrute": return Enemy.HeavyBrute.new(path)
		"BossShieldBrute": return Enemy.BossShieldBrute.new(path)
		"BossSwarmCarrier": return Enemy.BossSwarmCarrier.new(path)
		"BossRegenerator": return Enemy.BossRegenerator.new(path)
		"Splitter", "Restorer", "WardWeaver":
			var unit := Enemy.new(path)
			unit.type_name = id
			unit.speed = 1.65
			unit.health = 140 if id == "Splitter" else 110
			unit.max_health = unit.health
			unit.reward = 24
			return unit
	return null

static func group(id: String, start: int, interval: int, count: int, boss := false) -> Dictionary:
	if not ROSTER.has(id) or start < 0 or interval <= 0 or count <= 0:
		return {}
	var entry := {"id": id, "start": start, "interval": interval, "count": count,
		"boss": boss, "modifiers": [], "conditional": 4 if id == "BossSwarmCarrier" else (3 if id == "Splitter" else 0)}
	entry.modifiers.make_read_only()
	entry.make_read_only()
	return entry

static func build(run_seed: int, map_id: int, mode: String, wave: int, count: int, gap: int) -> Array:
	if wave < 1 or wave > FORMATIONS.size() or not GOALS.has(mode) or count < 1 or gap < 1:
		return []
	var stream := RandomNumberGenerator.new()
	stream.seed = hash([run_seed, map_id, mode, wave])
	var groups := []
	var start := 0
	if BOSSES.has(wave):
		groups.append(group(BOSSES[wave], 0, gap + BOSS_GAP, 1, true))
		start = gap + BOSS_GAP
	var ids: PackedStringArray = FORMATIONS[wave - 1].split(" ")
	var remaining := count
	for i in ids.size():
		if remaining <= 0:
			break
		var n := ceili(float(remaining) / (ids.size() - i))
		if i + 1 < ids.size() and n > 2:
			n = clampi(n + stream.randi_range(-1, 1), 1, remaining - (ids.size() - i - 1))
		if ids[i] in ["Restorer", "WardWeaver", "ManaLeech"]:
			n = mini(n, 2)
		if ids[i] == "Splitter":
			n = mini(n, 3 if wave == 28 else 4)
		var interval: int = maxi(1, roundi(gap * 0.75)) if ids[i] == "SwarmMinion" else gap
		if wave == 18 and ids[i] in ["ArmoredTank", "Restorer"]:
			interval = 280
		if wave == 28 and ids[i] == "Splitter":
			interval = 210
		if wave == 28 and ids[i] == "Enemy":
			interval += 180
		groups.append(group(ids[i], start, interval, n))
		start += interval * n
		remaining -= n
	groups.make_read_only()
	return groups
