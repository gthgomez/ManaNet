extends RefCounted

static func describe(gs: GameState, offer: Dictionary) -> String:
	var id := str(offer.id)
	var values := gs.patch_preview(id)
	match id:
		"windfall", "war_chest":
			return "+%d Credits now\n%d to %d available" % [values.gain, gs.gold, values.balance]
		"life_recover", "emergency_protocol":
			return "Integrity now\n%d to %d" % [gs.lives, values.integrity]
		"rapid_spawn":
			return "40% more time between spawns this wave."
		"gold_wave", "bounty_contract":
			var gain := "+%d" % values.high if values.low == values.high else "%d–%d" % [values.low, values.high]
			if id == "bounty_contract":
				return "+%d base Credits per eligible kill this run. %s this wave." % [values.bonus, gain]
			return "%s Credits per eligible kill this wave%s" % [gain, " after scaling." if gs.wave > 15 else "."]
		"adrenaline":
			return "Run cooldown\n%.1f%% to %.1f%% of base" % [gs._perm_cd_mult*100, values.cooldown*100]
		"targeting_matrix":
			return "Run range\n%.1f%% to %.1f%% of base" % [gs._perm_range_mult*100, values.range*100]
	return offer.desc
