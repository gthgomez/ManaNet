class_name BattlefieldIntel
extends RefCounted
## Live, player-facing tactical status readout for HUD / Tactical View.
## Surfaces active district mechanics, Mana Network links, Endless instabilities,
## and upcoming boss warnings from authoritative simulation state.

const DistrictMech := preload("res://simulation/core/DistrictMechanics.gd")
const Brand := preload("res://ui/theme/BrandCopy.gd")

static func status_badges(gs: GameState, sim_ms: int) -> Array[String]:
	var badges: Array[String] = []
	if gs == null:
		return badges
	var mech := DistrictMech.mechanic_id(gs.map_id)
	if mech == "foundry_surge" or mech == "singularity_gate":
		if DistrictMech.is_surge_active(gs.map_id, sim_ms):
			badges.append("SURGE ACTIVE +20% DMG")
		else:
			var remain_s := ceili(float(DistrictMech.SURGE_PERIOD_MS - posmod(sim_ms, DistrictMech.SURGE_PERIOD_MS)) / 1000.0)
			badges.append("SURGE IN %ds" % remain_s)
	elif mech == "harbor_piers":
		badges.append("PIER DOCK +15% RNG")
	elif mech == "blackout_grid":
		badges.append("BLACKOUT: USE DETECTORS")
	elif mech == "fractured_core":
		badges.append("CORE +15%c BONUS" % [])
	elif mech == "amp_nodes":
		badges.append("AMP NODES +20% DMG")
	if gs.mana_network_enabled:
		badges.append("NET %d LINKS" % gs.network_links.size())
	var inst := gs.active_instability()
	if not inst.is_empty():
		badges.append(str(inst.get("name", "")).to_upper())
	if Brand.BOSS_NAMES.has(gs.wave):
		badges.append("BOSS: %s" % str(Brand.BOSS_NAMES[gs.wave]).to_upper())
	return badges
