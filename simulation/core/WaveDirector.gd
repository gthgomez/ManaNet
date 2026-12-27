extends RefCounted
## Authored formations use a separate seed stream. Each row lists the groups
## in travel order. Repeating an ID allocates another share of the wave.
const GOALS := {"beginner": 15}
const BOSSES := {5: "BossShieldBrute", 10: "BossSwarmCarrier", 15: "BossRegenerator"}
const BOSS_GAP := 600
const ROSTER := {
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
	"Enemy ArmoredTank SwarmMinion Enemy FastScout Enemy HeavyBrute Enemy SwarmMinion FlyingDrone Enemy Enemy"
]
const FEATURE := ["Enemy", "SwarmMinion", "Dashling", "ArmoredTank", "BossShieldBrute",
	"FastScout", "FastScout", "FlyingDrone", "FastScout", "BossSwarmCarrier", "HeavyBrute",
	"FlyingDrone", "HeavyBrute", "FlyingDrone", "BossRegenerator"]

static func create(id: String, path: Array) -> Enemy:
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
		var interval: int = maxi(1, roundi(gap * 0.75)) if ids[i] == "SwarmMinion" else gap
		groups.append(group(ids[i], start, interval, n))
		start += interval * n
		remaining -= n
	groups.make_read_only()
	return groups
