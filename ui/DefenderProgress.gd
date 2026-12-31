extends RefCounted
## Present durable mastery counters. A run's final lineup cannot establish
## lifetime use, kills or the links a player actually activated.
const Catalog := preload("res://autoloads/Progression.gd")
const Towers := preload("res://data/tower_types.gd")

static func variant_goals(profile: Dictionary, kind := "") -> Array:
	var goals := []
	for variant in Catalog.TOWER_VARIANTS:
		var tower: String = variant.tower_type
		if (kind != "" and kind != tower) or variant.variant_key in profile.get("unlocked_variants", []):
			continue
		var uses := int(profile.get("tower_use_counts", {}).get(tower, 0))
		var kills := int(profile.get("tower_kill_counts", {}).get(tower, 0))
		var placements_left := maxi(0, int(variant.use_threshold) - uses)
		var kills_left := maxi(0, int(variant.kill_threshold) - kills)
		var remaining := PackedStringArray()
		if placements_left > 0:
			remaining.append("%d more placement%s" % [placements_left, "" if placements_left == 1 else "s"])
		if kills_left > 0:
			remaining.append("%d more kill%s" % [kills_left, "" if kills_left == 1 else "s"])
		# Both counters must qualify. Show the less complete meter as the
		# limiting factor and use catalog order to break ties.
		var progress := minf(float(uses) / variant.use_threshold, float(kills) / variant.kill_threshold)
		goals.append({
			"key": variant.variant_key, "group": "variants", "label": variant.label,
			"tower": Towers.TOWER_TYPES[tower].name, "progress": clampf(progress, 0., 1.),
			"remaining": " and ".join(remaining) if not remaining.is_empty() else "Finish a run to unlock",
		})
	return goals

static func nearest_variant(profile: Dictionary) -> Dictionary:
	var best := {}
	for goal in variant_goals(profile):
		if best.is_empty() or goal.progress > best.progress:
			best = goal
	return best
