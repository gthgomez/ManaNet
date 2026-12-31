class_name PlacementAdvisor
extends RefCounted
## Evidence-based placement advice calculated strictly from real map geometry,
## tower range, existing towers, and Mana Network rules. Never fabricates claims.

const ManaNet := preload("res://simulation/core/ManaNetwork.gd")
const Types := preload("res://data/tower_types.gd")
const Maps := preload("res://data/maps.gd")

static func analyze(gs: GameState, pos: Vector2, ttype: String, entries := []) -> Dictionary:
	var preview := gs.preview_tower(ttype)
	var reach := preview.effective_range_at(pos)
	var can_detect := preview.can_see_stealth()
	var path: Array = gs.path
	var covered_len := 0.0
	var hit_segments: Array[int] = []
	var exit_covered := false
	var last_idx := path.size() - 2
	for i in range(path.size() - 1):
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var seg_len := a.distance_to(b)
		var samples := maxi(4, int(ceil(seg_len / 18.0)))
		var seg_hit := false
		for s in range(samples + 1):
			var t := float(s) / float(samples)
			var pt := a.lerp(b, t)
			if pt.distance_to(pos) <= reach:
				seg_hit = true
				covered_len += seg_len / float(samples + 1)
				if i == last_idx and t >= 0.5:
					exit_covered = true
		if seg_hit:
			hit_segments.append(i)
	var multi_bend := false
	if hit_segments.size() >= 2:
		for a_idx in hit_segments:
			for b_idx in hit_segments:
				if absi(a_idx - b_idx) >= 2:
					multi_bend = true
					break
			if multi_bend:
				break
	var links: Array[String] = []
	var forecast := {"gained": [], "lost": []}
	if gs.mana_network_enabled:
		forecast = ManaNet.preview(gs.towers, gs.network_links, gs.tower_id_counter, pos, ttype, entries)
		for link in forecast.gained:
			var id := int(link.a if link.a != gs.tower_id_counter + entries.size() else link.b)
			var kind: String = entries[id - gs.tower_id_counter].tower_type if id >= gs.tower_id_counter else gs.get_tower_by_id(id).ttype
			links.append("%s (%s)" % [Types.TOWER_TYPES[kind].name, str(link.name)])
	var cost := gs._tower_purchase_cost(ttype) if Types.TOWER_TYPES.has(ttype) else 0
	var remaining := gs.gold - cost
	for e in entries:
		remaining -= gs._tower_purchase_cost(e.tower_type)
	var tips := PackedStringArray()
	if multi_bend:
		tips.append("Covers both sides of this bend.")
	elif covered_len < 130.0:
		tips.append("Limited time to attack.")
	else:
		tips.append("Covers %dpx of route." % roundi(covered_len))
	if not links.is_empty():
		tips.append("Connects with %s." % links[0])
	if can_detect and not exit_covered and not _any_exit_detector(gs):
		tips.append("Detection coverage ends before the exit.")
	return {
		"covered_px": roundi(covered_len),
		"multi_bend": multi_bend,
		"links": links,
		"forecast": forecast,
		"remaining_credits": remaining,
		"tips": Array(tips),
		"headline": tips[0] if not tips.is_empty() else "",
	}

static func _any_exit_detector(gs: GameState) -> bool:
	if gs.path.size() < 2:
		return false
	var exit_pt: Vector2 = gs.path[gs.path.size() - 1]
	for t in gs.towers:
		if t.can_see_stealth() and t.pos.distance_to(exit_pt) <= t.effective_range() + 120.0:
			return true
	return false
