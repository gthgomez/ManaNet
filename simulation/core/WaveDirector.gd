extends RefCounted
## Authored formations use a separate seed stream. Each row lists the groups
## in travel order. Repeating an ID allocates another share of the wave.
const GOALS := {"beginner": 15, "standard": 30, "hard": 45, "expert": 60}
const LIVES := {"beginner": 10, "standard": 8, "hard": 6, "expert": 4}
const CHAPTERS := [15, 30, 45, 60]
const BOSSES := {5: "BossShieldBrute", 10: "BossSwarmCarrier", 15: "BossRegenerator", 20: "BossColossus", 25: "BossPhantom", 30: "BossArchon",
	35:"BossBrood", 40:"BossNull", 45:"BossDragon", 50:"BossTime", 55:"BossEmperor", 60:"BossSingularity"}
const BOSS_GAP := 600
const ROSTER := {
	"PrismGuardian": ["Prism Guardian","Mix tower types",6,"ArmoredTank","PrismGuardian",210,1.5,"Resists repeated hits from one defender type for a second."],
	"Nullcaster": ["Nullcaster","Space towers or EMP",6,"Enemy","Nullcaster",132,1.65,"Marks a circle before suppressing nearby defenders."],
	"Ghostblade": ["Ghostblade","Detect and pierce",6,"FastScout","Ghostblade",124,2.85,"Combines stealth and armor on a fast chassis."],
	"BroodEngine": ["Brood Engine","Burst or splash",6,"HeavyBrute","BroodEngine",180,1.28,"Launches two pairs of Fragments unless interrupted."],
	"Chronophage": ["Chronophage","Slow escorts or EMP",6,"FlyingDrone","Chronophage",138,1.74,"Pulses haste to nearby escorts. Haste never stacks."],
	"VoidSentinel": ["Void Sentinel","Pierce and EMP",6,"ArmoredTank","VoidSentinel",194,1.45,"Alternates plated and shielded stances."],
	"BossBrood": ["Brood Queen","Splash or EMP",36,"BossSwarmCarrier","BossBrood",1390,1.14,"Unpacks up to three pods of four Fragments."],
	"BossNull": ["Null Architect","Spread or EMP",36,"BossShieldBrute","BossNull",1520,1.1,"Marks a wide suppression zone before briefly disabling defenders."],
	"BossDragon": ["Eclipse Dragon","Reveal on takeoff",36,"BossSwarmCarrier","BossDragon",1400,1.28,"Folds armored wings on landing and veils in flight."],
	"BossTime": ["Time Devourer","Slow or disrupt",36,"BossRegenerator","BossTime",1510,1.13,"Speeds nearby escorts with a broad clock pulse."],
	"BossEmperor": ["Void Emperor","EMP and pierce",36,"BossShieldBrute","BossEmperor",1670,1.08,"Rotates between heavy plating and shields."],
	"BossSingularity": ["The Singularity","Break · splash · focus",36,"BossRegenerator","BossSingularity",1700,1,"Break its shield, clear two swarms, then focus the exposed core."],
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
	"Enemy ArmoredTank Enemy PhaseRunner Enemy ManaLeech Enemy Dashling",
	"PrismGuardian Enemy ArmoredTank Enemy SwarmMinion Enemy FastScout Enemy",
	"Enemy HeavyBrute Dashling Enemy PrismGuardian Enemy SwarmMinion",
	"ArmoredTank Enemy Restorer Enemy PhaseRunner Enemy SwarmMinion Enemy",
	"Enemy Nullcaster ArmoredTank Enemy Dashling Enemy FastScout Enemy",
	"Enemy Splitter Enemy ArmoredTank Enemy SwarmMinion Enemy",
	"Enemy SwarmMinion WardWeaver Enemy Dashling Enemy PhaseRunner Enemy",
	"Enemy Ghostblade Enemy Dashling ArmoredTank Enemy SwarmMinion Enemy",
	"SwarmMinion Enemy Splitter Enemy HeavyBrute Enemy Dashling Enemy",
	"ArmoredTank Ghostblade Enemy Enemy ArmoredTank Ghostblade Enemy Dashling Enemy",
	"Enemy Nullcaster Enemy PhaseRunner Enemy ArmoredTank SwarmMinion Enemy",
	"Enemy BroodEngine SwarmMinion Enemy Dashling Enemy HeavyBrute Enemy",
	"Dashling Enemy FlyingDrone Enemy SwarmMinion Enemy PhaseRunner Enemy",
	"PrismGuardian Enemy Restorer ArmoredTank Enemy Ghostblade Enemy Enemy",
	"HeavyBrute WardWeaver Enemy ManaLeech Enemy Dashling Enemy",
	"Enemy FlyingDrone Enemy Ghostblade Enemy ArmoredTank Enemy SwarmMinion Enemy",
	"Enemy Chronophage Dashling Enemy ArmoredTank Enemy SwarmMinion Enemy",
	"ArmoredTank Enemy Restorer Enemy Ghostblade Enemy PrismGuardian Enemy",
	"Enemy SwarmMinion Enemy Dashling Enemy Splitter Enemy",
	"HeavyBrute Enemy ManaLeech Enemy PhaseRunner Enemy Chronophage Enemy",
	"Enemy ArmoredTank Enemy Dashling Enemy Ghostblade SwarmMinion Enemy",
	"Enemy VoidSentinel Enemy HeavyBrute Enemy SwarmMinion Dashling Enemy",
	"Dashling Enemy SwarmMinion Enemy FastScout Enemy PhaseRunner Enemy",
	"PrismGuardian Enemy WardWeaver Enemy VoidSentinel Enemy Dashling Enemy",
	"ArmoredTank Enemy Ghostblade Enemy Nullcaster Enemy BroodEngine Enemy",
	"Enemy VoidSentinel Enemy Dashling Enemy FlyingDrone Enemy SwarmMinion Enemy",
	"Enemy SwarmMinion Enemy Dashling Enemy Splitter Enemy",
	"ArmoredTank Chronophage Enemy PhaseRunner Enemy Ghostblade Enemy",
	"PrismGuardian Restorer Enemy HeavyBrute Enemy WardWeaver Enemy",
	"ArmoredTank Ghostblade Enemy Nullcaster Enemy BroodEngine Enemy VoidSentinel Enemy Chronophage Enemy",
	"Enemy Dashling Enemy SwarmMinion Enemy ArmoredTank Enemy Ghostblade Enemy"
]
const FEATURE := ["Enemy", "SwarmMinion", "Dashling", "ArmoredTank", "BossShieldBrute",
	"FastScout", "FastScout", "FlyingDrone", "FastScout", "BossSwarmCarrier", "HeavyBrute",
	"FlyingDrone", "HeavyBrute", "FlyingDrone", "BossRegenerator",
	"Splitter", "FastScout", "Restorer", "Dashling", "BossColossus",
	"WardWeaver", "Restorer", "FastScout", "PhaseRunner", "BossPhantom",
	"WardWeaver", "ManaLeech", "Splitter", "WardWeaver", "BossArchon",
	"PrismGuardian", "PrismGuardian", "Restorer", "Nullcaster", "BossBrood", "PhaseRunner", "Ghostblade", "Splitter", "Ghostblade", "BossNull", "BroodEngine", "FlyingDrone", "Restorer", "ManaLeech", "BossDragon", "Chronophage", "Ghostblade", "Splitter", "Chronophage", "BossTime", "VoidSentinel", "FastScout", "VoidSentinel", "Nullcaster", "BossEmperor", "Splitter", "Chronophage", "WardWeaver", "VoidSentinel", "BossSingularity"]

static func create(id: String, path: Array) -> Enemy:
	if ROSTER.has(id) and ROSTER[id].size() >= 8:
		var actor := Enemy.new(path)
		actor.type_name = id
		actor.max_health = ROSTER[id][5]
		actor.health = actor.max_health
		actor.speed = ROSTER[id][6]
		actor.reward = 130 if id.begins_with("Boss") else 27
		actor.radius = 23 if id.begins_with("Boss") else 16
		if id == "Ghostblade":
			actor.stealthed = true
			actor.armor = 0.22
		if id in ["VoidSentinel", "BossDragon", "BossEmperor"]:
			actor.armor = 0.32
		if id == "BossSingularity":
			actor.shields = 2600
			actor.max_shields = actor.shields
		return actor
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

const MODIFIERS := ["Veiled", "Fortified", "Regenerating", "Overclocked", "Barrier", "Volatile"]

static func compatible(id: String, mods: Array) -> bool:
	if not ROSTER.has(id) or mods.size() > 2:
		return false
	if not mods.is_empty() and id not in ["Enemy", "SwarmMinion", "ArmoredTank", "Dashling"]:
		return false
	for tag in mods:
		if tag not in MODIFIERS or mods.count(tag) != 1:
			return false
	if "Veiled" in mods and ("Overclocked" in mods or "Volatile" in mods):
		return false
	if "Volatile" in mods and id != "Enemy":
		return false
	return not ("Fortified" in mods and "Barrier" in mods)

static func group(id: String, start: int, interval: int, count: int, boss := false, mods: Array = []) -> Dictionary:
	if not compatible(id, mods) or start < 0 or interval <= 0 or count <= 0:
		return {}
	var entry := {"id": id, "start": start, "interval": interval, "count": count,
		"boss": boss, "modifiers": mods.duplicate(), "conditional": 4 if id == "BossSwarmCarrier" else (3 if id == "Splitter" else (2 if "Volatile" in mods else 0))}
	entry.modifiers.make_read_only()
	entry.make_read_only()
	return entry

static func build(run_seed: int, map_id: int, mode: String, wave: int, count: int, gap: int) -> Array:
	if wave < 1 or not GOALS.has(mode) or count < 1 or gap < 1:
		return []
	if wave > 60:
		return generate(run_seed, map_id, mode, wave)
	var stream := RandomNumberGenerator.new()
	stream.seed = hash([run_seed, map_id, mode, wave])
	var groups := []
	var start := 0
	if BOSSES.has(wave):
		groups.append(group(BOSSES[wave], 0, gap + BOSS_GAP, 1, true))
		start = gap + BOSS_GAP
	var ids: PackedStringArray = FORMATIONS[wave - 1].split(" ")
	var remaining := count
	var modified := false
	for i in ids.size():
		if remaining <= 0:
			break
		var n := ceili(float(remaining) / (ids.size() - i))
		if i + 1 < ids.size() and n > 2:
			n = clampi(n + stream.randi_range(-1, 1), 1, remaining - (ids.size() - i - 1))
		if ids[i] in ["Restorer", "WardWeaver", "ManaLeech", "BroodEngine", "Nullcaster", "Chronophage"]:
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
		var tags := []
		if wave >= 31 and not modified and ids[i] == "Enemy" and i + 1 < ids.size():
			modified = true
			tags.append(MODIFIERS[(wave - 31) % 6])
			if "Volatile" in tags:
				n = mini(3, n)
			if wave >= 39 and mode != "standard":
				for extra in MODIFIERS:
					if compatible(ids[i], tags + [extra]):
						tags.append(extra)
						break
		groups.append(group(ids[i], start, interval, n, false, tags))
		start += interval * n
		remaining -= n
	groups.make_read_only()
	return groups

# Rules version participates in replay identity. A wave is an independent draw.
const RULES := 1
const LIMIT := 80
const SUMMON_LIMIT := 24
const LIBRARY := [
	[61, "ArmoredTank Enemy Restorer Dashling SwarmMinion PrismGuardian Enemy"],
	[61, "Ghostblade Enemy Nullcaster Enemy FlyingDrone ArmoredTank Enemy"],
	[61, "PrismGuardian Enemy Chronophage SwarmMinion Dashling HeavyBrute Enemy"],
	[66, "VoidSentinel WardWeaver Enemy Ghostblade ArmoredTank SwarmMinion Enemy"],
	[71, "HeavyBrute Enemy BroodEngine Enemy VoidSentinel Dashling Enemy"],
	[81, "ArmoredTank ManaLeech Enemy PhaseRunner Enemy PrismGuardian Ghostblade"]
]
const REST := ["Enemy SwarmMinion Enemy Dashling Enemy", "Dashling Enemy Enemy SwarmMinion Enemy"]
const ELITES := ["BossDragon", "BossTime", "BossEmperor", "BossBrood", "BossNull", "BossSingularity"]
const SUPPORT := ["Restorer","Nullcaster","Chronophage","WardWeaver","ManaLeech","BroodEngine"]
const INSTABILITIES := [
	{"id": "mana_storm", "name": "Mana Storm", "desc": "Denser corrupted packs push the grid harder; periodic link disturbance.", "speed_mult": 1.0, "interval_mult": 0.92, "reward_mult": 1.0, "debt_advance": 0, "bonus_mult": 1.0},
	{"id": "ghost_signal", "name": "Ghost Signal", "desc": "Stealth units surge through the lane — verify detection coverage.", "speed_mult": 1.0, "interval_mult": 1.0, "reward_mult": 1.0, "debt_advance": 0, "bonus_mult": 1.0},
	{"id": "overclock", "name": "Overclock", "desc": "Enemies accelerate (+12% speed) under unstable network current.", "speed_mult": 1.12, "interval_mult": 0.88, "reward_mult": 1.0, "debt_advance": 0, "bonus_mult": 1.0},
	{"id": "corrupted_economy", "name": "Corrupted Economy", "desc": "Heavy elites yield +20% kill Credits with tougher waves.", "speed_mult": 1.0, "interval_mult": 1.0, "reward_mult": 1.20, "debt_advance": 0, "bonus_mult": 0.85},
	{"id": "fracture", "name": "Fracture", "desc": "Mixed elite pressure adds extra Armored Tank escorts.", "speed_mult": 1.04, "interval_mult": 0.95, "reward_mult": 1.05, "debt_advance": 0, "bonus_mult": 1.0},
	{"id": "energy_debt", "name": "Energy Debt", "desc": "Instant +120 Credit advance at block start; wave-clear bonus -25%.", "speed_mult": 1.0, "interval_mult": 1.0, "reward_mult": 1.0, "debt_advance": 120, "bonus_mult": 0.75},
]

static func instability_for_wave(wave: int) -> Dictionary:
	if wave <= 60:
		return {}
	var block := int((wave - 61) / 10)
	return INSTABILITIES[posmod(block, INSTABILITIES.size())]

static func pressure(wave: int) -> float:
	return pow(1.08, clampi((wave - 61) / 5, 0, 60)) if wave > 60 else 1.0

static func budget(wave: int) -> int:
	# Past the density cap extra pressure goes to durability.
	var base := 82 if wave % 5 == 4 else (194 if wave % 5 == 0 else 155)
	return roundi(base * minf(1.2, pressure(wave)))

static func spend(groups: Array) -> int:
	var cost := 0
	for entry in groups:
		cost += entry.count * (int(ROSTER[entry.id][2]) + entry.modifiers.size())
	return cost

static func generate(run_seed: int, map_id: int, mode: String, wave: int) -> Array:
	if wave <= 60 or not GOALS.has(mode):
		return []
	var stream := RandomNumberGenerator.new()
	stream.seed = hash([RULES,run_seed,map_id,mode,wave])
	var rest := wave % 5 == 4
	var boss := wave % 5 == 0
	var inst := instability_for_wave(wave)
	var inst_id := str(inst.get("id", ""))
	var inst_interval_mult := float(inst.get("interval_mult", 1.0))
	var choices := []
	for row in LIBRARY:
		if row[0] <= wave:
			choices.append(row[1])
	if rest:
		choices = REST.duplicate()
	var pattern: String = choices[stream.randi_range(0,choices.size()-1)] if not choices.is_empty() else "Enemy"
	var groups := []
	var start := 0
	var left := budget(wave)
	if inst_id == "mana_storm":
		left = roundi(left * 1.15)
	if boss:
		var id: String = ELITES[stream.randi_range(0,ELITES.size()-1)]
		groups.append(group(id,0,1000,1,true))
		left -= int(ROSTER[id][2])
		start = 1000
	# Instability-driven deterministic encounter mutations
	if not rest and inst_id == "ghost_signal":
		var g_count := 3 if left >= 12 else 1
		groups.append(group("FastScout", start, maxi(180, roundi(360 * inst_interval_mult)), g_count, false, []))
		start += g_count * maxi(180, roundi(360 * inst_interval_mult))
		left = maxi(0, left - g_count * int(ROSTER["FastScout"][2]))
	elif not rest and inst_id == "corrupted_economy":
		var e_count := 2 if left >= 12 else 1
		groups.append(group("ArmoredTank", start, maxi(220, roundi(440 * inst_interval_mult)), e_count, false, []))
		start += e_count * maxi(220, roundi(440 * inst_interval_mult))
		left = maxi(0, left - e_count * int(ROSTER["ArmoredTank"][2]))
	elif not rest and inst_id == "fracture":
		var f_count := 2 if left >= 16 else 1
		groups.append(group("HeavyBrute", start, maxi(240, roundi(460 * inst_interval_mult)), f_count, false, []))
		start += f_count * maxi(240, roundi(460 * inst_interval_mult))
		left = maxi(0, left - f_count * int(ROSTER["HeavyBrute"][2]))
	var tagged := false
	var ids := pattern.split(" ")
	for i in ids.size():
		var unit := ids[i]
		var tags := []
		if unit == "Enemy" and not rest and not tagged:
			tagged = true
			var first := stream.randi_range(0,MODIFIERS.size()-1)
			tags.append(MODIFIERS[first])
			for j in MODIFIERS.size():
				var second: String = MODIFIERS[(first+j+wave%6)%6]
				if compatible(unit,tags+[second]):
					tags.append(second)
					break
		var cost := int(ROSTER[unit][2]) + tags.size()
		var cap := 2 if unit in SUPPORT else (3 if "Volatile" in tags else (11 if inst_id == "mana_storm" else 9))
		var amount := mini(cap, mini(left / cost, stream.randi_range(6,9)))
		if amount < 1:
			break
		var base_interval := 460 if rest else (310 if unit == "SwarmMinion" else 395)
		var interval := maxi(160, roundi(base_interval * inst_interval_mult))
		groups.append(group(unit,start,interval,amount,false,tags))
		start += interval * amount
		left -= amount * cost
	if groups.is_empty():
		groups.append(group("Enemy",0,420,8))
	groups.make_read_only()
	return groups
