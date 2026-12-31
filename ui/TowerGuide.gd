extends RefCounted
## Names and tactical advice are editorial. Numbers come from Tower.
const Up := preload("res://data/upgrade_paths.gd")
const Types := preload("res://data/tower_types.gd")
const PATHS := ["Top", "Middle", "Bottom"]
const NOTES := {
	"archer": "Fast single-target fire. Struggles with crowds. Pair with Nova Bombard.",
	"mage": "Hits expose groups with the right path. Short reach. Pair with Plasma Repeater.",
	"cannon": "High impact, slow reload. Pair with Cryo Obelisk to bunch up enemies.",
	"sniper": "Long sightlines and stealth detection. Pair with Tesla Spire against packs.",
	"frost": "Slows targets but lacks raw power. Pair with Rail Ballista for shatters.",
	"lightning": "Fast instant hits at short range. Pair with Rail Ballista to reveal targets."
	,"conduit": "Network hub that hits multiple targets and accelerates nearby allies."
	,"prism": "Detects stealth and splits a refracting beam across nearby enemies."
	,"foundry": "Launches long-range homing micro-drones to finish escaping packs."
	,"entropy": "Gravity vortex that chills and exposes clusters to bonus team damage."
	,"chrono": "Temporal detector that rewinds ground threats and interrupts abilities."
	,"firewall": "Anti-swarm thermal barrier inflicting burn DoT and armor melt."
}
const TIERS := {
	"root": ["Binding Charge","Neural Snare","Static Prison","System Arrest","Absolute Lockdown"],
	"multi": ["Twin Discharge","Triple Discharge","Parallel Processing","Overclock Array","Infinite Throughput"],
	"focus": ["Spectral Lens","Precision Optics","Target Analysis","Hunter Protocol","Perfect Focus"],
	"burn": ["Spark Pool","Hot Cache","Burn Loop","Solar Furnace","Crown Fire"],
	"transmute": ["Salvage","Extractor","Credit Relay","Mint Circuit","Golden Core"],
	"mana_leak": ["Hairline Crack","Fault Line","Breach","Open Circuit","Total Exposure"],
	"aoe": ["Blast Ring","Shock Front","Blast Cone","Nova Shell","Supernova"],
	"rapid": ["Quick Loader","Cycle Assist","Twin Feed","Auto Loader","Rapid Barrage"],
	"shock": ["Impact Brake","Stagger","Concussion","Stasis Field","Time Stop"],
	"crit": ["Fine Point","True Aim","Vital Strike","Dead Center","Execution"],
	"reveal": ["Scope","Beacon","Relay Scan","Sky Watch","All Sight"],
	"armor": ["Hard Tip","Plate Cutter","Core Drill","Armor Rift","Deep Strike"],
	"fragile": ["Ice Splinters","Cold Front","Rime Field","Polar Vortex","Deep Winter"],
	"shatter": ["Cold Start","Ice Lock","Permafrost","Glacier","Absolute Zero"],
	"rewind": ["Echo","Rollback","Backtrack","Time Slip","Full Recall"],
	"voltage": ["Charge Cell","Capacitor","Arc Bank","High Voltage","Storm Core"],
	"flare": ["Flash","Signal Flare","Arc Light","Pulse Scan","Daybreak"],
	"disrupt": ["Interference","Jammer","Blackout","Null Field","Shutdown"]
	,"relay": ["Bridge Node","Dual Relay","Triad Link","Mesh Hub","Arc Backbone"]
	,"haste": ["Pulse Sync","Clock Share","Phase Boost","Overclock Bus","Sync Matrix"]
	,"refract": ["Split Lens","Twin Prism","Tri-Beam","Spectrum Web","Starlight"]
	,"beam_lock": ["Target Lock","Heat Trace","Focus Ramp","Core Burn","Solar Lance"]
}
const TIPS := {
	"root": "Stop movement on hit. Give slow weapons another shot.",
	"multi": "Concentrate extra bolts on one target and shorten the firing interval.",
	"focus": "Detect stealth and boost hit damage. Cover a blind spot.",
	"burn": "Ignite the target and splash nearby enemies. Aim into groups.",
	"transmute": "Tag targets for bonus Credits. Finish them quickly.",
	"mana_leak": "Expose a target to extra damage from the whole defense.",
	"aoe": "Widen the blast to hit more enemies around the impact.",
	"rapid": "Reload faster to catch gaps between groups.",
	"shock": "Stun the main target so allies can keep firing.",
	"crit": "Chance to deal a critical hit. Aim at high-health targets.",
	"reveal": "Extend range. From tier 2, reveal targets to allies.",
	"armor": "Bypass armor. At the cap, higher tiers still increase damage.",
	"fragile": "Extend chill and scatter ice spikes into nearby enemies.",
	"shatter": "Boost power. From tier 2, freeze targets for shatter combos.",
	"rewind": "Chance to push enemies back along the route. Add a second rewind from tier 2.",
	"voltage": "Extend range and build charge on repeated hits. Keep one target in sight.",
	"flare": "Reveal the target to allies and fire faster.",
	"disrupt": "Interrupt abilities, strip wards and damage shields. Prioritize support units."
	,"relay": "Pulse extra targets inside range and widen network relay reach."
	,"haste": "Accelerate attack rate of nearby allied defenders."
	,"refract": "Split beam damage across additional nearby threats."
	,"beam_lock": "Keep the beam locked on one target to stack +6% damage per hit."
}

static func title(t: Tower, path: String, tier: int) -> String:
	return TIERS[Up.get_path_data(t.ttype, path).special][tier - 1]

static func stats(t: Tower) -> String:
	# Ignore temporary promotion bursts for durable comparisons.
	return "%d power  ·  %d ms  ·  %d range  ·  %s" % [t.get_effective_damage(t.burst_until),
		t.effective_cooldown(), roundi(t.effective_range()), "Detects stealth" if t.can_see_stealth() else "No detection"]

static func detail(t: Tower, path: String) -> String:
	var data := Up.get_path_data(t.ttype, path)
	var lines := PackedStringArray()
	var sample := t.preview_copy()
	sample.burst_until = 0
	var level: int = t.tracker.path_levels[path]
	# Layer 1 — Immediate: what next tier does and what it costs.
	if t.tracker.can_attempt_upgrade(path):
		var next_tier := level + 1
		var next_cost: int = Types.PATH_UPGRADE_COSTS[next_tier - 1]
		lines.append("NEXT · %s (%dc): %s" % [title(t, path, next_tier), next_cost, Up.change(sample, path).replace("→", "to")])
		sample.tracker.path_levels[path] = next_tier
		lines.append(stats(sample))
	# Layer 2 — Strategic: purpose and crosspath commitment consequence.
	lines.append("WHY: " + TIPS[data.special])
	if level == 0 and t.tracker.active_paths().is_empty():
		lines.append("First path can reach tier 5. A second stops at tier 2 and locks the third.")
	if t.tracker.active_paths().size() == 1 and level == 0:
		lines.append("CROSSPATH: " + commitment(t, path).replace("\n", " · "))
	# Layer 3 — Advanced: full standalone path tiers for comparison.
	sample = Tower.new(Vector2.ZERO, t.ttype, 0)
	for tier in range(1, 6):
		sample.tracker.path_levels[path] = tier
		var effect := Up.effect_value(sample, data.special)
		var line := "T%d · %s · %dc · %s %s · %d PWR" % [tier, title(t, path, tier),
			Types.PATH_UPGRADE_COSTS[tier - 1], Up.EFFECT_NAMES[data.special], effect, sample.get_effective_damage(0)]
		if data.special in ["multi", "flare"]:
			line += " · %dms" % sample.effective_cooldown()
		if data.special == "burn":
			line += " · %d burn/s" % sample.burn_dps(sample.get_effective_damage(0))
		lines.append(line)
	return "\n".join(lines)

static func report(t: Tower) -> String:
	if t.volleys == 0 and t.damage_done == 0:
		return "No combat data yet · %d Credits invested" % t.spent_gold
	var duty := roundi(100.0 * t.active_ms / maxf(1.0, t.combat_ms))
	var last := str(t.previous_damage) if t.previous_damage >= 0 else "-"
	var note := "\nLow firing time. Check range or targeting." if t.combat_ms > 12000 and duty < 15 else ""
	return ("Since load   ·   %d damage   ·   %s last wave   ·   %d kills\n" +
		"%d volleys   ·   ~%d%% firing   ·   %d Credits invested   ·   %.1f damage/Credit\n" +
		"Applications   ·   %d stops   ·   %d slows   ·   %d EMP   ·   %d reveals%s") % [
		t.damage_done, last, t.kills, t.volleys, duty, t.spent_gold, float(t.damage_done) / maxi(t.spent_gold,1),
		t.stops, t.slows, t.interrupts, t.reveals, note]

static func commitment(t: Tower, path: String) -> String:
	var primary: String = t.tracker.active_paths()[0]
	var locked := PATHS.duplicate()
	locked.erase(primary)
	locked.erase(path)
	var loss: String = Up.get_path_data(t.ttype, locked[0]).name
	if t.ttype == "archer" and locked[0] == "Bottom":
		loss += " (stealth detection)"
	return "%s to tier 5  ·  %s to tier 2\nPermanently locks %s" % [
		Up.get_path_data(t.ttype, primary).name, Up.get_path_data(t.ttype, path).name, loss]
