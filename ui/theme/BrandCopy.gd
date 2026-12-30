class_name BrandCopy
extends RefCounted

## Player-facing copy for ManaNet identity (network defense / patches).
## Code may keep gold/lives/rp; UI must use these helpers.

const FANTASY_SUBTITLE := "Choose a sector and a wave goal. Patch between waves."

## Product wordmark. The shipped title_logo.png still reads "Tactical Tower
## Defense" and is asset-locked (AGES: no overwriting shipped sprites without a
## human promote step), so the menu shows the real product name as text.
const PRODUCT_NAME := "MANANET"
const PRODUCT_TAGLINE := "CYBER-ARCANA NETWORK DEFENSE"
const SENTINEL_ID := "SENTINEL-07"
const SENTINEL_MENU_STATUS := "SENTINEL-07 ONLINE"

static func sentinel_status_line() -> String:
	return SENTINEL_MENU_STATUS

static func sentinel_hud_line() -> String:
	return SENTINEL_ID

const CURRENCY_RUN := "Credits"
const CURRENCY_META := "Shards"
const CORE_RESOURCE := "Integrity"
const CORE_SHORT := "INT"
const META_SCREEN := "Cyber-Deck"
const WAVE_SHOP_TITLE := "CHOOSE A PATCH"
const BOSS_NAMES := {5: "Gatekeeper", 10: "Hive Mother", 15: "Regenerator", 20: "Iron Colossus", 25: "Phantom King", 30: "Corrupted Archon",
	35: "Brood Queen", 40: "Null Architect", 45: "Eclipse Dragon", 50: "Time Devourer",
	55: "Void Emperor", 60: "The Singularity"}
const WAVE_SHOP_HELP := "Pick one network bonus, or skip to continue."
const START_WAVE := "Start Wave"
const INSTRUCTION_PICK_TOWER := "Pick a defender to secure the grid"
const INSTRUCTION_CHOOSE_TOWER := "CHOOSE A DEFENDER TO BEGIN"
const INSTRUCTION_START_WAVE := "START WAVE WHEN READY"
const INSTRUCTION_CONFIRM_PLACEMENT := "CHOOSE PLACE TO BUILD OR CANCEL"
const INSTRUCTION_CANCEL_PLACEMENT := "CHOOSE CANCEL TO PICK ANOTHER SPOT"

static func credits(amount: int) -> String:
	return "%s: %d" % [CURRENCY_RUN, amount]

static func credits_hud(amount: int) -> String:
	return "%s %s" % [CURRENCY_RUN, _group_digits(amount)]

static func _group_digits(n: int) -> String:
	var neg: bool = n < 0
	var s: String = str(absi(n))
	var tail: String = ""
	while s.length() > 3:
		tail = "," + s.substr(s.length() - 3, 3) + tail
		s = s.substr(0, s.length() - 3)
	return ("%s%s%s" % ["-" if neg else "", s, tail])

static func integrity(amount: int) -> String:
	return "%s: %d" % [CORE_RESOURCE, amount]

static func integrity_percent(lives: int, capacity: int) -> String:
	var cap: int = maxi(1, capacity)
	if lives > cap:
		return "%s %d/%d" % [CORE_RESOURCE, lives, cap]
	var pct: int = maxi(0, int(round(100.0 * float(lives) / float(cap))))
	return "%s %d%%" % [CORE_RESOURCE, pct]

static func integrity_short(amount: int) -> String:
	return "%s %d" % [CORE_SHORT, amount]

static func shards(amount: int) -> String:
	return "%s: %d" % [CURRENCY_META, amount]

static func shards_cost(cost: int) -> String:
	return "%d %s" % [cost, CURRENCY_META]

static func credits_amount_suffix(amount: int) -> String:
	## Compact shop costs: "45c" reads as credits, not gold.
	return "%dc" % amount

static func skip_bonus_start_wave(wave: int) -> String:
	return "Skip Patch and prepare for wave %d" % wave

static func wave_shop_header(wave: int, is_milestone: bool) -> String:
	if is_milestone:
		return "BOSS INCOMING  /  %d  /  %s" % [wave, str(BOSS_NAMES.get(wave, "")).to_upper()]
	return "%s BEFORE WAVE %d" % [WAVE_SHOP_TITLE, wave]

## Authoritative boss counter briefing sourced from WaveDirector.ROSTER.
static func boss_briefing(wave: int) -> String:
	var boss_id := str(GameState.Director.BOSSES.get(wave, ""))
	if boss_id == "" or not GameState.Director.ROSTER.has(boss_id):
		return wave_briefing(wave)
	var row: Array = GameState.Director.ROSTER[boss_id]
	var desc := str(row[7]) if row.size() >= 8 else ""
	var tip := "Counter: %s." % str(row[1])
	return ("%s — %s" % [desc, tip]) if desc != "" else ("%s: %s" % [str(row[0]), tip])

static func wave_briefing(wave: int) -> String:
	match wave:
		3: return "Stealth incoming. Rail, Cryo and Tesla detect hidden units."
		5: return "Break three shield hits with a fast attacker."
		7: return "Enemies get tougher and faster now. Upgrade your defenders."
		8: return "More stealth units ahead. Cover the exit with a detector."
		10: return "Detect the Carrier, then stop the four units it releases."
		11: return "Reinforce the last bend before the heavier waves."
		13: return "Two heavy waves ahead. Spend spare Credits on upgrades."
		14: return "Fastest spawns yet. Add splash damage at a busy bend."
		15: return "Healing boss. EMP stops healing. Focus fire deals sustained damage."
	return WAVE_SHOP_HELP

## Match the compact tower panel and the expanded upgrade view.
static func tower_stats(damage: int, cooldown_ms: int, reach: float) -> String:
	return "DMG %d   RATE %.1f/s   RANGE %d" % [
		damage, 1000.0 / float(maxi(1, cooldown_ms)), roundi(reach)]

static func pause_status(wave: int, lives: int, gold: int) -> String:
	return "Paused  |  Wave %d  %s %d  %s %d" % [
		wave, CORE_RESOURCE, lives, CURRENCY_RUN, gold
	]

static func life_lost_toast(lost: int) -> String:
	if lost == 1:
		return "Integrity -1"
	return "Integrity -%d" % lost

static func shards_mult(mult: float, stacked: bool = false) -> String:
	if stacked:
		return "  %s ×%.1f  (stacked)" % [CURRENCY_META, mult]
	return "  %s ×%.1f" % [CURRENCY_META, mult]

static func end_stat_shards(earned: int, total: int) -> String:
	## `total` is the spendable banked balance, not lifetime earnings.
	return "+%d Shards  ·  %d available" % [earned, total]

const SAVE_FAILED_BODY := "This run finished, but rewards were not saved. Your earlier profile is unchanged."
const SAVE_RETRY := "Retry Save"
const SAVE_OK := "Run saved."
const UNSAVED_MENU := "Unsaved run rewards"
