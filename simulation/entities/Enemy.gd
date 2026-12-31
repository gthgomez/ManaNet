class_name Enemy

# Port of Enemy base class + subclasses from core.py (lines 295-426).
# Plain GDScript class — no Node, no scene. GameState owns arrays of these.

var path: Array          # Array[Vector2]
var path_index: int
var pos: Vector2
var speed: float
var health: int
var max_health: int
var radius: int
var reward: int
var flying: bool
var shields: int
var max_shields: int
var armor: float         # fraction damage reduction (0.0–1.0)
var chilled_until: int   # ms timestamp
var frozen_until: int
var revealed_until: int
var stealthed: bool
var tunnel_veiled: bool = false
var burn_until: int
var burn_dps: int
var last_flame_burst_ms: int = -999999  # timer-based flame VFX gate (250 ms)
var last_teleport_time: int
var last_contact := Vector2.INF
var last_damage_time: int
var flash_until: int
var rooted_until: int = 0
var transmute_until: int = 0
var disrupt_until: int = 0
var modifiers := []
var haste_until := 0
var resist_type := ""
var resist_until := 0
var stage := 1
var last_radar := -500
var plates := 0
var phase_until := 0
var pulses := 0
var summoned := false
var pulse_due := 0
var cue_start := 0
var link_target: Enemy
var link_until := 0
var ward_until := 0
var ward_hp := 0
var supported_until := 0
var rewind_count: int = 0
var facing_right: bool = true
var marked_until: int = 0   # Longshot Sniper variant — all towers deal +15% to marked targets
var vulnerable_until: int = 0  # Mage Vulnerability Exploit — bonus damage from all towers
var vulnerable_mult: float = 1.0
var burn_accum: float = 0.0    # fractional DoT carry so damage is frame-rate independent
var regen_accum: float = 0.0   # fractional regen carry (boss regenerator)

# Damage attribution — who last hurt this enemy, and who owns the burn DoT.
# Kills are credited to the actual damage source (direct hit, splash, chain, or
# burn), not merely to whatever tower's attack happened to notice the death.
var last_damage_type: String = ""
var burn_source_type: String = ""
var burn_tower_id := -1
## Set once when this enemy's death has been processed, so death effects,
## rewards, and killed-counts can never double-apply in one run.
var death_processed: bool = false

# String tag used for death-rattle particle dispatch
var type_name: String = "Enemy"

# Legacy px-per-frame@60fps speed units (Kivy port); canonical value mirrors
# GameState.SIM_REFERENCE_FRAME_MS (kept local to avoid class_name cycles).
const SIM_REFERENCE_FRAME_MS: float = 1000.0 / 60.0

func _init(p_path: Array) -> void:
	path = p_path
	path_index = 0
	pos = Vector2(p_path[0])
	speed = 2.0
	health = 100
	max_health = 100
	radius = 15
	reward = 20
	flying = false
	shields = 0
	max_shields = 0
	armor = 0.0
	chilled_until = 0
	frozen_until = 0
	revealed_until = 0
	stealthed = false
	last_teleport_time = -999999

func get_remaining_path_distance() -> float:
	if path_index >= path.size() - 1:
		return 0.0
	var total: float = pos.distance_to(path[path_index + 1])
	for i in range(path_index + 1, path.size() - 1):
		total += path[i].distance_to(path[i + 1])
	return total

func rewind_by_distance(fraction: float, now_ms: int) -> bool:
	if flying:
		return false
	if now_ms - last_teleport_time < 3000:
		return false
	last_teleport_time = now_ms
	rewind_count += 1

	var travelled: float = 0.0
	for i in range(path_index):
		travelled += path[i].distance_to(path[i + 1])
	travelled += path[path_index].distance_to(pos)
	
	# Rewind Resistance: each subsequent rewind is 33% less effective
	var effectiveness: float = pow(0.66, float(rewind_count - 1))
	var target_travelled: float = maxf(0.0, travelled * (1.0 - fraction * effectiveness))

	var remaining: float = target_travelled
	path_index = 0
	pos = Vector2(path[0])
	for i in range(path.size() - 1):
		var seg_len: float = path[i].distance_to(path[i + 1])
		if remaining <= seg_len:
			var t: float = 0.0 if seg_len == 0.0 else remaining / seg_len
			pos = path[i].lerp(path[i + 1], t)
			path_index = i
			return true
		remaining -= seg_len
		path_index = i + 1
		pos = Vector2(path[i + 1])
	return true

func current_speed(now_ms: int) -> float:
	if now_ms < frozen_until or now_ms < rooted_until:
		return 0.0
	if now_ms < chilled_until:
		return speed * 0.6
	return minf(4.6, speed * 1.18) if now_ms < haste_until else speed

func move(now_ms: int, sim_dt_ms: float) -> bool:
	if path_index >= path.size() - 1:
		return true
	var target: Vector2 = path[path_index + 1]
	var diff: Vector2 = target - pos
	var dist: float = diff.length()
	# speed is legacy px-per-frame@60fps; scale by the clamped sim delta.
	var step: float = current_speed(now_ms) * sim_dt_ms / SIM_REFERENCE_FRAME_MS
	if dist <= step:
		pos = target
		path_index += 1
	elif dist > 0.0:
		var move_vec: Vector2 = diff.normalized() * step
		pos += move_vec
		if abs(move_vec.x) > 0.1:
			facing_right = move_vec.x > 0
	return path_index >= path.size() - 1

func durability() -> int:
	return maxi(health, 0) + shields + ward_hp

func take_damage(dmg: int) -> bool:
	if plates > 0 and dmg > 0:
		plates -= 1
		armor = 0.05 * plates
	var rem: int = dmg
	if ward_hp > 0:
		var absorbed := mini(rem, ward_hp)
		ward_hp -= absorbed
		rem -= absorbed
	if shields > 0:
		var s_dmg: int = mini(shields, rem)
		shields -= s_dmg
		rem -= s_dmg
		
	if rem > 0:
		var effective: int = maxi(1, int(round(float(rem) * (1.0 - armor))))
		health -= effective
		if type_name == "BossSingularity" and stage < 3:
			health = maxi(health, ceili(max_health * (0.66 if stage == 1 else 0.33)))
	return health <= 0


# ---------------------------------------------------------------------------
# Subclasses
# ---------------------------------------------------------------------------

class FastScout extends Enemy:
	func _init(p_path: Array) -> void:
		super._init(p_path)
		speed = 3.5
		health = 60
		max_health = 60
		reward = 15
		radius = 12
		type_name = "FastScout"
		stealthed = true

class ArmoredTank extends Enemy:
	func _init(p_path: Array) -> void:
		super._init(p_path)
		speed = 1.25
		health = 250
		max_health = 250
		reward = 35
		armor = 0.18
		radius = 18
		type_name = "ArmoredTank"
		shields = 50
		max_shields = 50

class FlyingDrone extends Enemy:
	func _init(p_path: Array) -> void:
		super._init(p_path)
		speed = 2.9
		health = 82
		max_health = 82
		reward = 24
		flying = true
		radius = 13
		type_name = "FlyingDrone"
		stealthed = true

class SwarmMinion extends Enemy:
	func _init(p_path: Array) -> void:
		super._init(p_path)
		speed = 2.4
		health = 44
		max_health = 44
		reward = 9
		radius = 10
		type_name = "SwarmMinion"

class HeavyBrute extends Enemy:
	func _init(p_path: Array) -> void:
		super._init(p_path)
		speed = 1.7
		health = 190
		max_health = 190
		reward = 40
		radius = 17
		type_name = "HeavyBrute"
		shields = 120
		max_shields = 120


# ---------------------------------------------------------------------------
# Boss subclasses (waves 5, 10, 15)
# ---------------------------------------------------------------------------

class BossShieldBrute extends Enemy:
	# Absorbs the first 3 hits entirely via shield_hp (checked in GameState.apply_hit).
	# Split into 2 ArmoredTanks on shield break is not implemented (not in Kivy original; Godot-only addition planned but deferred).
	var shield_hp: int = 3

	func _init(p_path: Array) -> void:
		super._init(p_path)
		speed   = 1.0
		health  = 900
		max_health = 900
		reward  = 120
		armor   = 0.22
		radius  = 23
		type_name = "BossShieldBrute"

class BossSwarmCarrier extends Enemy:
	# Spawns 4 SwarmMinions at its position on death (handled in GameState dead-enemy loop).
	var spawned_swarm: bool = false

	func _init(p_path: Array) -> void:
		super._init(p_path)
		speed   = 2.4
		health  = 700
		max_health = 700
		reward  = 100
		flying  = true
		radius  = 20
		type_name = "BossSwarmCarrier"
		stealthed = true   # enters stealthed; Sniper/Lightning can reveal

class BossRegenerator extends Enemy:
	# Regenerates regen_dps HP per second (applied in GameState movement step).
	var regen_dps: float = 45.0

	func _init(p_path: Array) -> void:
		super._init(p_path)
		speed   = 1.5
		health  = 1000
		max_health = 1000
		reward  = 110
		armor   = 0.15
		radius  = 21
		type_name = "BossRegenerator"
		shields = 80
		max_shields = 80
