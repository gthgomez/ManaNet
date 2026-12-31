class_name RunInsights
extends RefCounted
## Evidence-based post-run analytics derived strictly from real GameState telemetry.
## Never fabricates stats or awards.

const Types := preload("res://data/tower_types.gd")

static func analyze(gs: GameState) -> Dictionary:
	if gs == null:
		return {"top_defender": "", "top_kills": 0, "unspent_credits": 0, "recommendations": []}
	var top_type := ""
	var top_kills := 0
	for ttype in gs.stat_tower_kills_by_type:
		var k := int(gs.stat_tower_kills_by_type[ttype])
		if k > top_kills:
			top_kills = k
			top_type = str(ttype)
	var top_name := str(Types.TOWER_TYPES.get(top_type, {}).get("name", top_type.capitalize())) if top_type != "" else "None"
	var eco := gs.economy_summary()
	var unspent := int(eco.get("remaining", gs.gold))
	var recs: Array[String] = []
	if gs.game_state != "won" and unspent >= 100:
		recs.append("%d Credits left. Spend them on a defender or upgrade before the next wave." % unspent)
	if gs.first_leak > 0:
		recs.append("First leak on wave %d. Cover the exit before it starts." % gs.first_leak)
	if gs.mana_network_enabled and gs.network_links.is_empty() and gs.towers.size() >= 2:
		recs.append("Mana Network was active with 0 links — place compatible defenders closer together.")
	if recs.is_empty():
		if gs.game_state == "won":
			recs.append("Try a higher difficulty or add a Challenge modifier for more Shards.")
		else:
			recs.append("Review the last wave in the Breach Lab to find gaps in coverage.")
	return {
		"top_defender": top_name,
		"top_kills": top_kills,
		"unspent_credits": unspent,
		"recommendations": recs,
	}
