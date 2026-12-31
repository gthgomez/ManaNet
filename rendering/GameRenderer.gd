extends Node2D
class_name GameRenderer

# Phase 3 renderer — port of draw_kivy.py (2224 lines) to Godot 4.6.
#
# Performance strategy vs Kivy:
#   Kivy: ~930 individual canvas instructions per frame (no batching)
#   Godot: MultiMeshInstance2D per entity type → ~30-40 draw calls per frame
#
# Draw order (matches draw_kivy.py exactly):
#   1. Background (map texture or starfield)
#   2. Path terrain (baked to SubViewport texture at load — not per-frame)
#   3. Selected tower range circle
#   4. Effects (flash, ring, explosion, lightning, sniper, ice, damage numbers, etc.)
#   5. Enemies   (MultiMeshInstance2D, one per enemy type = 9 draw calls)
#   6. Towers    (MultiMeshInstance2D, one per tower type = 6 draw calls)
#   7. Projectiles (MultiMeshInstance2D, one readable VFX pool per tower family)
#   8. Particles (custom _draw loop, ~200 max)
#   9. HUD       (Control nodes in GameScreen scene — not drawn here)

const _MAPS := preload("res://data/maps.gd")
const _TT   := preload("res://data/tower_types.gd")
const _THEME := preload("res://ui/theme/GameTheme.gd")
const _CORP_SCENERY := preload("res://rendering/environment/CorporateSceneryDraw.gd")
const _TOWER_FIDELITY_SHADER := preload("res://assets/shaders/TowerFidelity.gdshader")
const _TOWER_CUTOUT_SHADER := preload("res://assets/shaders/tower_cutout.gdshader")
const TechArt := preload("res://rendering/TechArt.gd")
const TOWER_SPRITE_PATHS: Dictionary = {
	"archer": "res://assets/sprites/production/towers/plasma_repeater.svg",
	"mage": "res://assets/sprites/production/towers/flux_crucible.svg",
	"cannon": "res://assets/sprites/production/towers/nova_bombard.svg",
	"sniper": "res://assets/sprites/production/towers/rail_ballista.svg",
	"frost": "res://assets/sprites/production/towers/cryo_obelisk.svg",
	"lightning": "res://assets/sprites/production/towers/tesla_spire.svg",
	"conduit": "res://assets/sprites/production/towers/mana_conduit.svg",
	"prism": "res://assets/sprites/production/towers/prism_array.svg",
	"foundry": "res://assets/sprites/production/towers/drone_foundry.svg",
	"entropy": "res://assets/sprites/production/towers/entropy_well.svg",
	"chrono": "res://assets/sprites/production/towers/chrono_anchor.svg",
	"firewall": "res://assets/sprites/production/towers/firewall_generator.svg",
}
const _CORE_ARCANA_TOWERS: Array = ["archer", "mage", "cannon", "sniper", "frost", "lightning"]
const ENEMY_SPRITE_PATHS: Dictionary = {
	"Enemy": "res://assets/sprites/production/enemies/intrusion.svg",
	"FastScout": "res://assets/sprites/production/enemies/fast_scout.svg",
	"ArmoredTank": "res://assets/sprites/production/enemies/armored_firewall.svg",
	"FlyingDrone": "res://assets/sprites/production/enemies/flying_drone.svg",
	"SwarmMinion": "res://assets/sprites/production/enemies/swarm_minion.svg",
	"HeavyBrute": "res://assets/sprites/production/enemies/heavy_brute.svg",
	"BossShieldBrute": "res://assets/sprites/production/enemies/shielded_brute.svg",
	"BossSwarmCarrier": "res://assets/sprites/production/enemies/swarm_carrier.svg",
	"BossRegenerator": "res://assets/sprites/production/enemies/regenerator.svg",
}
const MAP_BG_PATHS: Dictionary = {
	0: "res://assets/sprites/production/environment/s_curve.svg",
	1: "res://assets/sprites/production/environment/gauntlet.svg",
	2: "res://assets/sprites/production/environment/spiral.svg",
}

const PROJECTILE_SPRITE_PATHS: Dictionary = {
	"archer": "res://assets/sprites/production/vfx/plasma_bolt.svg",
	"mage": "res://assets/sprites/production/vfx/flux_burst.svg",
	"cannon": "res://assets/sprites/production/vfx/nova_bomb.svg",
	"sniper": "res://assets/sprites/production/vfx/rail_lance.svg",
	"frost": "res://assets/sprites/production/vfx/cryo_pulse.svg",
	"lightning": "res://assets/sprites/production/vfx/tesla_arc.svg",
}

# References set by GameScreen after scene is ready
var district := preload("res://rendering/arcana/District.gd").new()
var units := preload("res://rendering/arcana/Units.gd").new()
const Lane := preload("res://rendering/LaneGuide.gd")
var _ghost: Tower

func placement_tower(kind: String) -> Tower:
	if _ghost == null or _ghost.ttype != kind or _ghost.game_state != game_state or _ghost.perm_range_mult != game_state._perm_range_mult:
		_ghost = game_state.preview_tower(kind)
	return _ghost
var arcana := false
var game_state: GameState = null
var view_state: Object = null
var plan_entries: Array = []
var _overlay_node: Node2D = null

# --- Path bake ---
var _path_viewport: SubViewport = null
var _path_texture: ViewportTexture = null
var _path_baked: bool = false
var _path_bake_size: Vector2 = Vector2.ZERO

# --- MultiMesh pools ---
# Enemies: 9 types, pre-allocated to MAX_ENEMIES instances each
const MAX_ENEMIES: int = 120
const MAX_TOWERS: int = 60
const MAX_PROJECTILES: int = 100

# One MultiMeshInstance2D per enemy type (index matches ENEMY_TYPE_ORDER)
const ENEMY_TYPE_ORDER: Array = ["Enemy","FastScout","ArmoredTank","FlyingDrone","SwarmMinion","HeavyBrute","BossShieldBrute","BossSwarmCarrier","BossRegenerator"]
var _enemy_mmis: Array = []   # Array[MultiMeshInstance2D]

# One MultiMeshInstance2D per tower type
const TOWER_TYPE_ORDER: Array = ["archer","mage","cannon","sniper","frost","lightning"]
var _tower_mmis: Array = []   # Array[MultiMeshInstance2D]

# Projectile pools — one MultiMeshInstance2D per tower family, each with its own VFX cutout
var _proj_mmis: Array = []   # One textured pool per tower family for readable projectiles

# Enemy colours per type (used for tinting the quad mesh)
const ENEMY_COLORS: Dictionary = {
	"Enemy":       Color(0.82, 0.20, 0.20),
	"FastScout":   Color(0.96, 0.55, 0.10),
	"ArmoredTank": Color(0.45, 0.45, 0.55),
	"FlyingDrone": Color(0.20, 0.75, 0.90),
	"SwarmMinion": Color(0.70, 0.85, 0.20),
	"HeavyBrute":  Color(0.60, 0.25, 0.70),
	"BossShieldBrute": Color(0.30, 0.85, 1.0),
	"BossSwarmCarrier": Color(0.72, 0.42, 1.0),
	"BossRegenerator": Color(0.35, 1.0, 0.62),
}

# Cache for baked path draw — rebuild when viewport size changes
var _last_viewport_size: Vector2 = Vector2.ZERO

# Starfield (pre-generated positions, drawn as circles in _draw)
var _stars: Array = []   # Array[Vector3] — x,y,radius
var _tower_cutout_material: ShaderMaterial = null
var _map_bg_textures: Dictionary = {}

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

var _tech_textures: Dictionary = {}

func _ready() -> void:
	arcana = units.provision(_CORE_ARCANA_TOWERS+ENEMY_SPRITE_PATHS.keys())
	for k in TOWER_SPRITE_PATHS:
		if k not in _CORE_ARCANA_TOWERS and ResourceLoader.exists(TOWER_SPRITE_PATHS[k]):
			_tech_textures[k] = load(TechArt.resolve(TOWER_SPRITE_PATHS[k]))
	z_index = 0
	if _THEME.shader_effects_enabled():
		_tower_cutout_material = ShaderMaterial.new()
		_tower_cutout_material.shader = _TOWER_CUTOUT_SHADER
	_load_map_backgrounds()
	_generate_starfield()
	_build_multimesh_pools()
	_build_path_viewport()

func _load_map_backgrounds() -> void:
	_map_bg_textures.clear()
	for map_id in MAP_BG_PATHS:
		var tex: Texture2D = load(MAP_BG_PATHS[map_id])
		if tex:
			_map_bg_textures[map_id] = tex

func _generate_starfield() -> void:
	_stars.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xDEADBEEF   # deterministic — same field every run
	for _i in range(80):
		_stars.append(Vector3(
			rng.randf_range(0, _MAPS.WIDTH),
			rng.randf_range(0, _MAPS.HEIGHT),
			rng.randf_range(1.0, 2.5)
		))

# ---------------------------------------------------------------------------
# MultiMesh pool construction
# ---------------------------------------------------------------------------

func _build_multimesh_pools() -> void:
	# Enemy MMIs
	_enemy_mmis.clear()
	var use_shaders := _THEME.shader_effects_enabled()
	var entity_mat: ShaderMaterial = null
	if use_shaders:
		entity_mat = ShaderMaterial.new()
		entity_mat.shader = preload("res://assets/shaders/EntityFidelity.gdshader")

	for etype in ENEMY_TYPE_ORDER:
		var mmi := _make_mmi(MAX_ENEMIES, _enemy_color(etype), true)
		var tex: Texture2D = load(ENEMY_SPRITE_PATHS[etype])
		if tex:
			mmi.texture = tex
			if use_shaders and entity_mat:
				var mat := entity_mat.duplicate()
				mat.set_shader_parameter("outline_color", Color(1.0, 1.0, 1.0, 0.35))
				mat.set_shader_parameter("outline_width", 1.8)
				mmi.material = mat
		add_child(mmi)
		_enemy_mmis.append(mmi)

	# Tower MMIs
	_tower_mmis.clear()
	for ttype in TOWER_TYPE_ORDER:
		var col: Color = _TT.TOWER_TYPES[ttype]["color"]
		var mmi := _make_mmi(MAX_TOWERS, col)
		var tex: Texture2D = load(TechArt.resolve(TOWER_SPRITE_PATHS[ttype]))
		if tex:
			mmi.texture = tex
			if use_shaders:
				var mat := ShaderMaterial.new()
				mat.shader = _TOWER_FIDELITY_SHADER

				var glow_col := _THEME.CYAN
				match ttype:
					"mage", "lightning": glow_col = _THEME.VIOLET
					"cannon": glow_col = _THEME.ORANGE
					"sniper": glow_col = _THEME.GOLD

				mat.set_shader_parameter("glow_color", glow_col)
				mat.set_shader_parameter("glow_intensity", 3.5)
				mmi.material = mat
		add_child(mmi)
		_tower_mmis.append(mmi)

	# Projectile pools are split by tower family so each attack reads at a glance.
	_proj_mmis.clear()
	for ttype in TOWER_TYPE_ORDER:
		var proj_mmi := _make_mmi(MAX_PROJECTILES, Color.WHITE)
		var proj_tex: Texture2D = load(PROJECTILE_SPRITE_PATHS[ttype])
		if proj_tex:
			proj_mmi.texture = proj_tex
		add_child(proj_mmi)
		_proj_mmis.append(proj_mmi)

	# Overlay for Health Bars/Badges (must be last in tree to be on top)
	var overlay := _OverlayDrawNode.new()
	overlay.renderer_ref = self
	overlay.name = "Overlay"
	add_child(overlay)
	_overlay_node = overlay

func _make_mmi(max_count: int, base_color: Color, use_custom_data: bool = false) -> MultiMeshInstance2D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = use_custom_data
	mm.instance_count = max_count
	mm.visible_instance_count = 0

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)   # scaled per instance via Transform2D
	mm.mesh = quad

	var mmi := MultiMeshInstance2D.new()
	mmi.multimesh = mm
	return mmi

func _enemy_color(etype: String) -> Color:
	return ENEMY_COLORS.get(etype, Color.WHITE)

# ---------------------------------------------------------------------------
# Path baking into SubViewport
# ---------------------------------------------------------------------------

func _build_path_viewport() -> void:
	_path_viewport = SubViewport.new()
	_path_viewport.size = Vector2i(_MAPS.WIDTH, _MAPS.HEIGHT)
	_path_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_path_viewport.transparent_bg = true

	var path_draw := _PathDrawNode.new()
	path_draw.maps_ref = _MAPS
	_path_viewport.add_child(path_draw)
	add_child(_path_viewport)

	_path_texture = _path_viewport.get_texture()
	_path_baked = true
	_path_bake_size = Vector2(_MAPS.WIDTH, _MAPS.HEIGHT)

# ---------------------------------------------------------------------------
# Per-frame update — called by GameScreen
# ---------------------------------------------------------------------------

var battlefield_frames := 0
var battlefield_draws := 0
var _still: SubViewport
var _snapshot: Sprite2D
var _world_parent: Node
var _world_index: int

# Only the battlefield changes viewport. Menus and the already baked district
# stay on the main canvas. No GPU readback or extra active-play render pass.
func freeze_world(size_px: Vector2i) -> void:
	if _still == null:
		_world_parent = get_parent()
		_world_index = get_index()
		_still = SubViewport.new()
		_still.disable_3d = true
		_still.transparent_bg = true
		_still.gui_disable_input = true
		_world_parent.add_child(_still)
		_snapshot = Sprite2D.new()
		_snapshot.centered = false
		_snapshot.texture = _still.get_texture()
		_world_parent.add_child(_snapshot)
		_world_parent.move_child(_snapshot, _world_index)
		reparent(_still, false)
	_still.size = size_px.max(Vector2i(2, 2))
	_still.render_target_update_mode = SubViewport.UPDATE_ONCE

func thaw_world() -> void:
	if _still == null:
		return
	reparent(_world_parent, false)
	_world_parent.move_child(self, _world_index)
	_snapshot.hide()
	_snapshot.queue_free()
	_still.queue_free()
	_snapshot = null
	_still = null
	_world_parent = null

func render_frame(now_ms: int) -> void:
	battlefield_frames += 1
	_consume_simulation_events()
	queue_redraw()
	_update_multimeshes(now_ms)

func _consume_simulation_events() -> void:
	if game_state == null or view_state == null:
		return
	for event in game_state.drain_events():
		var event_type: String = str(event.get("type", ""))
		if event_type == "screen_shake":
			view_state.start_screen_shake(
				int(event.get("ms", Time.get_ticks_msec())),
				float(event.get("intensity", 6.0)),
				int(event.get("duration_ms", 380))
			)

# ---------------------------------------------------------------------------
# MultiMesh updates (enemies, towers, projectiles)
# ---------------------------------------------------------------------------

func _update_multimeshes(now_ms: int) -> void:
	if game_state == null:
		return

	if not arcana:
		_update_enemy_meshes(now_ms)
		_update_tower_meshes(now_ms)
	_update_projectile_meshes()

func _update_enemy_meshes(now_ms: int) -> void:
	# Activity timestamps (flash, statuses, damage age) are simulation-clock
	# values; only decorative pulses use the wall clock.
	var sim_ms: int = game_state.sim_now()
	# Compute shake once per pass, not once per instance.
	var shake: Vector2 = view_state.get_screen_shake_offset(now_ms) if view_state else Vector2.ZERO
	# Bucket enemies by type index
	var buckets: Array = []
	for _i in ENEMY_TYPE_ORDER.size():
		buckets.append([])
	for enemy in game_state.enemies:
		var idx: int = ENEMY_TYPE_ORDER.find(enemy.type_name)
		if idx < 0:
			idx = 0
		buckets[idx].append(enemy)

	for i in ENEMY_TYPE_ORDER.size():
		var mmi: MultiMeshInstance2D = _enemy_mmis[i]
		var bucket: Array = buckets[i]
		var count: int = mini(bucket.size(), MAX_ENEMIES)
		mmi.multimesh.visible_instance_count = count
		for j in range(count):
			var enemy: Enemy = bucket[j]
			var draw_pos: Vector2 = enemy.pos + shake
			# Bosses must read as a distinct threat at world scale.
			var sz: float = float(enemy.radius) * (3.2 if enemy.type_name.begins_with("Boss") else 2.35)
			var scale_x: float = sz if enemy.facing_right else -sz
			var xform := Transform2D(0.0, Vector2(scale_x, sz), 0.0, draw_pos)
			mmi.multimesh.set_instance_transform_2d(j, xform)
			# Flash: set custom data x to 1.0 if flashing
			var flash: float = 1.0 if sim_ms < enemy.flash_until else 0.0
			mmi.multimesh.set_instance_custom_data(j, Color(flash, 0, 0, 0))

			# Tint: chilled = blue tint, frozen = white
			var col: Color = _enemy_base_color(enemy, sim_ms, now_ms)
			mmi.multimesh.set_instance_color(j, col)

func _enemy_base_color(enemy: Enemy, sim_ms: int, wall_ms: int) -> Color:
	var base: Color = Color.WHITE
	# Boss stealth: dim until revealed (Swarm Carrier / stealthed types)
	if sim_ms < enemy.phase_until:
		return Color(.72, .89, 1., .36)
	if enemy.stealthed and sim_ms >= enemy.revealed_until:
		return Color(0.45, 0.55, 0.70, 0.55)
	if sim_ms < enemy.frozen_until:
		return base.lerp(Color.WHITE, 0.65)
	if sim_ms < enemy.chilled_until:
		return base.lerp(Color(0.5, 0.8, 1.0), 0.45)
	if sim_ms < enemy.revealed_until:
		return base.lerp(Color(1.0, 1.0, 0.4), 0.35)
	# Boss regenerator: soft green pulse while healing below max HP
	if enemy is Enemy.BossRegenerator and sim_ms >= enemy.disrupt_until and enemy.health > 0 and enemy.health < enemy.max_health:
		var pulse: float = 0.35 + 0.25 * (0.5 + 0.5 * sin(float(wall_ms) * 0.008))
		return base.lerp(Color(0.35, 1.0, 0.55), pulse)
	# Damage-over-time / debuff readability.
	if sim_ms < enemy.burn_until:
		base = base.lerp(Color(1.0, 0.45, 0.15), 0.30)
	if sim_ms < enemy.marked_until:
		base = base.lerp(Color(0.90, 0.50, 1.0), 0.30)
	if sim_ms < enemy.transmute_until:
		base = base.lerp(Color(1.0, 0.85, 0.25), 0.25)
	if sim_ms < enemy.rooted_until:
		base = base.lerp(Color(0.40, 0.90, 0.40), 0.30)
	return base

func _update_tower_meshes(now_ms: int) -> void:
	var sim_ms: int = game_state.sim_now()
	var shake: Vector2 = view_state.get_screen_shake_offset(now_ms) if view_state else Vector2.ZERO
	# Bucket towers by type
	var buckets: Array = []
	for _i in TOWER_TYPE_ORDER.size():
		buckets.append([])
	for tower in game_state.towers:
		var idx: int = TOWER_TYPE_ORDER.find(tower.ttype)
		if idx >= 0:
			buckets[idx].append(tower)

	for i in TOWER_TYPE_ORDER.size():
		var mmi: MultiMeshInstance2D = _tower_mmis[i]
		var bucket: Array = buckets[i]
		var count: int = mini(bucket.size(), MAX_TOWERS)
		mmi.multimesh.visible_instance_count = count
		for j in range(count):
			var tower: Tower = bucket[j]
			var draw_pos: Vector2 = tower.pos + shake
			var sz: float = float(tower.radius) * 2.2
			var xform := Transform2D(0.0, Vector2(sz, sz), 0.0, draw_pos)
			mmi.multimesh.set_instance_transform_2d(j, xform)
			# Flash: brighten during flash_until, gold during burst_until, white during muzzle flash
			var col: Color
			if view_state and view_state.selected_tower_id == tower.id:
				col = Color.WHITE.lerp(tower.color, 0.25)
			elif sim_ms < tower.muzzle_flash_until:
				col = Color(2.5, 2.5, 2.5) # Over-bright white fire
			elif sim_ms < tower.burst_until:
				col = Color.WHITE.lerp(Color(1.0, 0.9, 0.2), 0.45)
			elif sim_ms < tower.flash_until:
				col = Color(1.25, 1.25, 1.25)
			elif tower.variant_tint.a > 0.0:
				col = Color.WHITE.lerp(tower.variant_tint, 0.4)
			else:
				var path_tint := tower.get_dominant_path_tint()
				if path_tint.a > 0.0:
					col = Color.WHITE.lerp(path_tint, 0.45)
				else:
					col = Color.WHITE
			mmi.multimesh.set_instance_color(j, col)

func _update_projectile_meshes() -> void:
	var buckets: Array = []
	for _i in TOWER_TYPE_ORDER.size():
		buckets.append([])
	for proj in game_state.projectiles:
		var ttype: String = proj.tower.ttype if proj.tower else "archer"
		var idx: int = TOWER_TYPE_ORDER.find(ttype)
		if idx < 0:
			idx = 0
		buckets[idx].append(proj)
	for i in TOWER_TYPE_ORDER.size():
		var mmi: MultiMeshInstance2D = _proj_mmis[i]
		var bucket: Array = buckets[i]
		var count: int = mini(bucket.size(), MAX_PROJECTILES)
		mmi.multimesh.visible_instance_count = count
		for j in range(count):
			var proj: Projectile = bucket[j]
			var sz: float = float(proj.radius) * 2.0
			var position_now := units.shot_position(proj,proj.pos) if arcana else proj.pos
			var last := units.shot_position(proj,proj.prev_pos) if arcana else proj.prev_pos
			var rotation := last.angle_to_point(position_now)
			var xform := Transform2D(rotation, Vector2(sz, sz), 0.0, position_now)
			mmi.multimesh.set_instance_transform_2d(j, xform)
			var col: Color = proj.tower.color if proj.tower else Color.YELLOW
			mmi.multimesh.set_instance_color(j, col.lightened(0.2))

func _draw_mana_network(now_ms: int, shake: Vector2, motion: bool) -> void:
	if game_state == null:
		return
	var dist_mech := preload("res://simulation/core/DistrictMechanics.gd")
	var amp_nodes: Array = dist_mech.AMP_NODES.get(game_state.map_id, [])
	if not amp_nodes.is_empty():
		var npulse := (0.65 + 0.35 * sin(float(now_ms) * 0.003)) if motion else 0.85
		for n in amp_nodes:
			var np := (n as Vector2) + shake
			draw_circle(np, 95.0, Color(0.95, 0.78, 0.28, 0.06 * npulse))
			draw_arc(np, 95.0, 0.0, TAU, 36, Color(0.95, 0.78, 0.28, 0.35 * npulse), 1.5, true)
			draw_circle(np, 8.0, Color(1.0, 0.86, 0.36, 0.85))
	if dist_mech.is_surge_active(game_state.map_id, game_state.sim_now()):
		draw_rect(Rect2(shake, Vector2(900, 600)), Color(0.32, 0.90, 1.0, 0.04))
	var d_mech := dist_mech.mechanic_id(game_state.map_id)
	if d_mech == "harbor_piers":
		var dc: Vector2 = dist_mech.HARBOR_DOCK_CENTER + shake
		var dr: float = dist_mech.HARBOR_DOCK_RADIUS
		draw_circle(dc, dr, Color(0.28, 0.88, 1.0, 0.05))
		draw_arc(dc, dr, 0.0, TAU, 48, Color(0.35, 0.92, 1.0, 0.42), 2.0, true)
	elif d_mech == "blackout_grid":
		draw_rect(Rect2(shake, Vector2(900, 600)), Color(0.02, 0.04, 0.08, 0.16))
		for t in game_state.towers:
			if t.can_see_stealth():
				var dp: Vector2 = t.pos + shake
				draw_circle(dp, t.base_effective_range(), Color(0.45, 0.94, 1.0, 0.05))
				draw_arc(dp, t.base_effective_range(), 0.0, TAU, 36, Color(0.45, 0.94, 1.0, 0.30), 1.4, true)
	elif d_mech == "undergrid_tunnel":
		var tr := Rect2(dist_mech.UNDERGRID_TUNNEL_RECT.position + shake, dist_mech.UNDERGRID_TUNNEL_RECT.size)
		draw_rect(tr, Color(0.03, 0.06, 0.12, 0.42))
		draw_rect(tr, Color(0.42, 0.62, 0.92, 0.45), false, 2.0)
		_draw_text_centered("TUNNEL · VEILED", Vector2(tr.get_center().x, tr.position.y + 14.0), Color(0.70, 0.85, 1.0, 0.82), 11, self)
	elif d_mech == "skybridge_deck":
		draw_dashed_line(Vector2(0, 110) + shake, Vector2(900, 110) + shake, Color(0.65, 0.90, 1.0, 0.25), 2.0, 12.0)
		draw_dashed_line(Vector2(0, 460) + shake, Vector2(900, 460) + shake, Color(0.65, 0.90, 1.0, 0.25), 2.0, 12.0)
	elif d_mech == "fractured_core":
		var fc := Vector2(430, 320) + shake
		var fp := (0.65 + 0.35 * sin(float(now_ms) * 0.004)) if motion else 0.8
		draw_arc(fc, 68.0, 0.0, TAU, 24, Color(1.0, 0.58, 0.22, 0.38 * fp), 2.2, true)
	elif d_mech == "singularity_gate":
		var gate_pt := Vector2(880, 300) + shake
		var gp := (0.7 + 0.3 * sin(float(now_ms) * 0.005)) if motion else 0.85
		draw_arc(gate_pt, 46.0, 0.0, TAU, 36, Color(0.85, 0.45, 1.0, 0.45 * gp), 3.0, true)
		draw_arc(gate_pt, 62.0, 0.0, TAU, 36, Color(0.35, 0.92, 1.0, 0.32 * gp), 2.0, true)
	if d_mech == "foundry_surge" or d_mech == "singularity_gate":
		var sp := dist_mech.surge_progress(game_state.map_id, game_state.sim_now())
		var s_col := Color(0.32, 0.95, 1.0, 0.85) if dist_mech.is_surge_active(game_state.map_id, game_state.sim_now()) else Color(0.95, 0.72, 0.28, 0.55)
		draw_arc(Vector2(450, 300) + shake, 28.0, -PI * 0.5, -PI * 0.5 + TAU * sp, 24, s_col, 2.5, true)
	if not game_state.mana_network_enabled:
		return
	var mana_net := preload("res://simulation/core/ManaNetwork.gd")
	var storm_off := game_state.is_mana_storm_disturbed(game_state.sim_now())
	var pulse := (0.65 + 0.35 * sin(float(now_ms) * 0.005)) if motion else 0.85
	for link in game_state.network_links:
		var a: Vector2 = (link.pos_a as Vector2) + shake
		var b: Vector2 = (link.pos_b as Vector2) + shake
		var syn := str(link.synergy)
		var col := Color(0.32, 0.90, 1.0, 0.55 * pulse)
		if storm_off:
			col = Color(1.0, 0.45, 0.25, 0.48 * pulse)
		elif syn == "thermal_shock":
			col = Color(1.0, 0.65, 0.28, 0.60 * pulse)
		elif syn == "arc_residue":
			col = Color(0.76, 0.52, 1.0, 0.60 * pulse)
		elif syn == "overcharge":
			col = Color(1.0, 0.88, 0.34, 0.60 * pulse)
		draw_line(a, b, Color(col.r, col.g, col.b, col.a * 0.35), 6.0, true)
		if storm_off:
			draw_dashed_line(a, b, col, 2.0, 5.0)
		elif motion:
			draw_line(a, b, col, 2.0, true)
			var hit_a := int(game_state.network_pulses.get(link.a, {}).get(syn, -9999))
			var hit_b := int(game_state.network_pulses.get(link.b, {}).get(syn, -9999))
			var t := float(now_ms - maxi(hit_a, hit_b)) / 320.
			if t >= 0. and t < 1.:
				var packet := b.lerp(a, t) if hit_a >= hit_b else a.lerp(b, t)
				draw_circle(packet, 6., Color(col, .42))
				draw_circle(packet, 2.6, Color.WHITE)
		else:
			draw_dashed_line(a, b, col, 2.2, 8.0)
	if not view_state:
		return
	var pinned: bool = view_state.has_pending_placement()
	if not pinned and (not view_state.placement_active or view_state.waiting_for_move):
		return
	var gpos: Vector2 = view_state.pending_placement_pos if pinned else view_state.placement_ghost_pos
	var gtype: String = view_state.pending_placement_type if pinned else view_state.placement_tower_type
	if gtype == "":
		return
	var future := mana_net.preview(game_state.towers, game_state.network_links, game_state.tower_id_counter, gpos, gtype, plan_entries)
	for edge in future.lost:
		var mid: Vector2 = edge.pos_a.lerp(edge.pos_b, .5) + shake
		for v in [Vector2(5,5), Vector2(-5,5)]:
			draw_line(mid - v, mid + v, Color("ff8068"), 2.8, true)
	for edge in future.gained:
		var partner: Vector2 = edge.pos_a if edge.a != game_state.tower_id_counter + plan_entries.size() else edge.pos_b
		draw_dashed_line(gpos + shake, partner + shake, Color("72ffe2"), 2.6, 6.)
		draw_arc(partner + shake, 22., 0, TAU, 24, Color("72ffe2"), 1.8, true)

func _draw_projectile_trails(shake: Vector2) -> void:
	if game_state == null:
		return
	for proj in game_state.projectiles:
		var col: Color = proj.tower.color if proj.tower else Color.YELLOW
		if view_state and view_state.combat_view == "cinematic" and not view_state.reduce_motion and proj.tower:
			var to: Vector2 = units.shot_position(proj, proj.pos) if arcana else proj.pos
			var dir: Vector2 = (proj.pos - proj.prev_pos).normalized()
			var length := 36. if proj.tower.ttype in ["sniper", "prism"] else 16.
			var tail_glow := to - dir * length + shake
			draw_line(tail_glow, to + shake, Color(col, .19), 7., true)
			draw_line(tail_glow, to + shake, Color(col, .75), 1.5, true)
		col.a = 0.52
		if arcana:
			var tip := units.shot_position(proj,proj.pos)+shake
			var tail := units.shot_position(proj,proj.prev_pos)+shake
			units.glow(self,tip,Vector2(27,27),col)
			draw_line(tail,tip,col,3.,true)
			draw_line(tail,tip,Color(1,1,1,.85),1.,true)
		else:
			draw_line(proj.prev_pos + shake, proj.pos + shake, col, 3.25)

# ---------------------------------------------------------------------------
# _draw  — background, path, effects, particles (not batched via MultiMesh)
# ---------------------------------------------------------------------------

func _draw() -> void:
	battlefield_draws += 1
	if game_state == null:
		return
	var now_ms: int = Time.get_ticks_msec()
	var shake: Vector2 = view_state.get_screen_shake_offset(now_ms) if view_state else Vector2.ZERO

	var motion := not bool(Progression.get_settings().get("reduce_motion",false))
	if arcana:
		district.draw(self,game_state,shake,motion)
	else:
		_draw_background(shake)
		_CORP_SCENERY.draw_playfield_decor(self,shake,now_ms,not motion)
		_draw_path(shake)
	if game_state.endless:
		Lane.endless(self, game_state.wave, motion)
	_draw_range_circle(now_ms, shake)
	if view_state and view_state.lanes and view_state.selected_tower_id >= 0:
		var selected := game_state.get_tower_by_id(view_state.selected_tower_id)
		if selected:
			Lane.trace(self, game_state.path, selected.pos, selected, false)
			if view_state.projected_range > selected.effective_range():
				draw_arc(selected.pos,view_state.projected_range,0,TAU,96,Lane.SUN,2.5,true)
				for span in Lane.spans(game_state.path, selected.pos, view_state.projected_range):
					draw_dashed_line(span[0],span[1],Lane.SUN,2.5,9.)
	if arcana:
		units.draw(self,game_state,shake,motion,_enemy_base_color)
	else:
		_draw_tower_base_glow(shake)
		_draw_portals(now_ms, shake)
	_draw_tech_defenders(shake, now_ms, motion)
	var tactical: bool = view_state != null and view_state.combat_view == "tactical"
	_draw_tower_evolution(shake, game_state.sim_now(), motion and not tactical)
	_draw_mana_network(game_state.sim_now(), shake, motion and not tactical)
	if not tactical:
		_draw_projectile_trails(shake)
	_draw_effects(now_ms, shake)
	if view_state == null or view_state.particles:
		_draw_particles(now_ms, shake)
	if view_state and view_state.placement_active and not view_state.waiting_for_move and view_state.placement_tower_type != "":
		draw_placement_ghost(
			view_state.placement_ghost_pos,
			view_state.placement_tower_type,
			view_state.placement_ghost_valid,
			now_ms
		)
	if view_state and view_state.has_pending_placement():
		draw_placement_ghost(
			view_state.pending_placement_pos,
			view_state.pending_placement_type,
			view_state.pending_placement_valid,
			now_ms
		)
	if not plan_entries.is_empty():
		_draw_planned_ghosts(now_ms, shake)

	# Health bars and badges moved to _on_overlay_draw to stay on top of sprites
	_overlay_node.queue_redraw()

# --- 1. Background ---

func _draw_background(shake: Vector2) -> void:
	draw_rect(Rect2(shake, Vector2(_MAPS.WIDTH, _MAPS.HEIGHT)), Color(0.045, 0.055, 0.075))
	# The production environment SVGs are schematic overlays. The live path bake
	# and corporate scenery own the battlefield so the plaza is not double-drawn.
	var drift := Vector2(sin(float(Time.get_ticks_msec()) * 0.0001) * 15.0, cos(float(Time.get_ticks_msec()) * 0.00012) * 10.0)
	for star in _stars:
		# Parallax effect: larger (closer) stars move more
		var star_parallax: float = star.z * 0.5
		var spos: Vector2 = Vector2(star.x, star.y) + shake * 0.15 + drift * star_parallax
		draw_circle(spos, star.z, Color(0.9, 0.9, 1.0, 0.55))

# --- 2. Path terrain ---

func _draw_path(shake: Vector2) -> void:
	if _path_texture != null:
		# Draw the pre-baked path texture
		draw_texture(_path_texture, shake)
		return
	# Fallback: draw path directly if viewport not ready
	_draw_path_direct(shake)

func _draw_path_direct(shake: Vector2) -> void:
	var map_path: Array = game_state.path
	if map_path.size() < 2:
		return

	# Layer 1: thick shadow
	for i in range(map_path.size() - 1):
		draw_line(map_path[i] + shake + Vector2(3, 3),
				  map_path[i+1] + shake + Vector2(3, 3),
				  Color(0, 0, 0, 0.35), 58.0)

	# Layer 2: outer border
	for i in range(map_path.size() - 1):
		draw_line(map_path[i] + shake, map_path[i+1] + shake,
				  Color(0.22, 0.18, 0.12), 56.0)

	# Layer 3: main surface
	for i in range(map_path.size() - 1):
		draw_line(map_path[i] + shake, map_path[i+1] + shake,
				  Color(0.30, 0.25, 0.18), 48.0)

	# Layer 4: inner highlight
	for i in range(map_path.size() - 1):
		draw_line(map_path[i] + shake, map_path[i+1] + shake,
				  Color(0.38, 0.32, 0.22, 0.7), 36.0)

	# Layer 5: centre groove
	for i in range(map_path.size() - 1):
		draw_line(map_path[i] + shake, map_path[i+1] + shake,
				  Color(0.26, 0.22, 0.15), 8.0)


func _draw_portals(now_ms: int, shake: Vector2) -> void:
	var map_path: Array = game_state.path
	if map_path.size() < 2: return
	# Spawn breach (red) and grid exit (cyan) — matches Nov 2026 reference C.
	_draw_vortex(map_path[0] + shake, _THEME.RED, now_ms)
	_draw_vortex(map_path[-1] + shake, _THEME.CYAN, now_ms)

func _draw_vortex(p: Vector2, color: Color, now_ms: int) -> void:
	var t := float(now_ms) * 0.003
	for i in range(3):
		var r := 15.0 + i * 6.0
		var rot := t * (1.0 if i % 2 == 0 else -1.0) * (i + 1)
		draw_arc(p, r, rot, rot + PI * 1.2, 16, Color(color.r, color.g, color.b, 0.4 - i * 0.1), 2.0)
		draw_arc(p, r, rot + PI, rot + PI * 1.5, 12, Color(color.r, color.g, color.b, 0.6), 1.0)

# --- 3. Selected tower range circle ---

func _draw_range_circle(now_ms: int, shake: Vector2) -> void:
	if view_state == null or view_state.selected_tower_id < 0:
		return
	var tower: Tower = game_state.get_tower_by_id(view_state.selected_tower_id)
	if tower == null:
		return
	var p: Vector2 = tower.pos + shake
	var r: float = tower.effective_range()
	if arcana:
		units.highlight(self,p,r)
		return
	var col := tower.color

	# Premium Pulsing Glow
	var pulse := (sin(float(now_ms) * 0.004) + 1.0) * 0.5
	draw_circle(p, r, Color(col.r, col.g, col.b, 0.05 + pulse * 0.02))

	# Outer segmented ring (Rotating)
	var segments := 4
	var segment_len := TAU / float(segments) * 0.45
	var rotation_offset := float(now_ms) * 0.001
	for i in range(segments):
		var start_angle := i * (TAU / segments) + rotation_offset
		draw_arc(p, r, start_angle, start_angle + segment_len, 32, col, 2.5)
		draw_arc(p, r, start_angle, start_angle + segment_len, 32, Color.WHITE, 0.5)

	# Inner thin pulsing ring
	draw_arc(p, r - 4.0, 0, TAU, 64, Color(col.r, col.g, col.b, 0.2 + pulse * 0.2), 1.0)

	# Scoped crosshair dots
	for i in range(4):
		var angle := i * PI * 0.5
		var dot_p := p + Vector2(cos(angle), sin(angle)) * r
		draw_circle(dot_p, 3.0, Color.WHITE)
		draw_circle(dot_p, 2.0, col)

# --- 3b. Tower base glow (readability) ---

## Tower chassis art is dark navy (#15263b / #1a3148) on a #0c0e1f field, so a
## placed tower was nearly invisible at its ~48px draw size. This paints a soft
## faction-coloured pad beneath each tower's base, giving the silhouette a
## readable edge without altering or replacing the shipped art.
func _draw_tech_defenders(shake: Vector2, now_ms: int, motion: bool) -> void:
	if game_state == null:
		return
	for tower in game_state.towers:
		if units.textures.has(tower.ttype) and arcana:
			continue
		if not _tech_textures.has(tower.ttype):
			continue
		var p: Vector2 = tower.pos + shake
		var pulse := (0.72 + 0.28 * sin(float(now_ms) * 0.004 + p.x)) if motion else 0.85
		var tint: Color = tower.color
		draw_circle(p, float(tower.radius) * 1.15, Color(0.02, 0.04, 0.09, 0.65))
		draw_arc(p, float(tower.radius) + 2.0, 0.0, TAU, 28, Color(tint.r, tint.g, tint.b, 0.55 * pulse), 2.0, true)
		if tower.ttype == "conduit":
			draw_arc(p, 135.0, 0.0, TAU, 48, Color(tint.r, tint.g, tint.b, 0.14 * pulse), 1.2, true)
		var tex: Texture2D = _tech_textures[tower.ttype]
		var sim_t: int = tower.game_state.sim_now() if tower.game_state != null else now_ms
		var sz := 48.0 if sim_t >= tower.muzzle_flash_until else 52.0
		draw_texture_rect(tex, Rect2(p - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), false,
			Color(1.3, 1.3, 1.3) if sim_t < tower.muzzle_flash_until else Color.WHITE)

func _draw_tower_evolution(shake: Vector2, now_ms: int, motion: bool) -> void:
	if game_state == null:
		return
	for tower in game_state.towers:
		var tier := 0
		if tower.tracker != null:
			for lvl in tower.tracker.path_levels.values():
				tier = maxi(tier, int(lvl))
		if tier < 2:
			continue
		var c: Vector2 = tower.pos + shake
		var r: float = float(tower.radius) + 6.0
		var tint: Color = tower.variant_tint if tower.variant_tint.a > 0.0 else tower.color
		if tier >= 5:
			var gold := Color(1.0, 0.84, 0.34, 0.90)
			var pulse := (1.0 + 0.08 * sin(float(now_ms) * 0.004)) if motion else 1.0
			draw_arc(c, (r + 5.0) * pulse, 0.0, TAU, 32, Color(gold.r, gold.g, gold.b, 0.30), 4.0, true)
			draw_arc(c, r + 3.0, 0.0, TAU, 32, gold, 2.0, true)
			for i in range(4):
				var ang := float(i) * (TAU * 0.25) + (float(now_ms) * 0.0008 if motion else 0.0)
				var p1 := c + Vector2(cos(ang), sin(ang)) * (r + 1.0)
				var p2 := c + Vector2(cos(ang), sin(ang)) * (r + 9.0)
				draw_line(p1, p2, gold, 2.2, true)
		elif tier >= 4:
			draw_arc(c, r + 2.0, 0.0, TAU, 28, Color(tint.r, tint.g, tint.b, 0.85), 2.2, true)
			draw_arc(c, r + 5.0, -0.5, 0.5, 10, Color(1.0, 0.92, 0.55, 0.80), 2.0, true)
			draw_arc(c, r + 5.0, PI - 0.5, PI + 0.5, 10, Color(1.0, 0.92, 0.55, 0.80), 2.0, true)
		elif tier >= 3:
			draw_arc(c, r + 1.5, 0.0, TAU, 24, Color(tint.r, tint.g, tint.b, 0.65), 1.8, true)
		else:
			draw_dashed_line(c + Vector2(-r, r + 1.0), c + Vector2(r, r + 1.0), Color(tint.r, tint.g, tint.b, 0.55), 1.8, 5.0)

func _draw_tower_base_glow(shake: Vector2) -> void:
	if game_state == null:
		return
	for tower in game_state.towers:
		var c: Vector2 = tower.pos + shake
		var r: float = float(tower.radius) + 3.0
		var tint: Color = tower.variant_tint if tower.variant_tint.a > 0.0 else tower.color
		# Soft outer halo, then a brighter inner ring at the chassis edge.
		draw_circle(c, r * 1.45, Color(tint.r, tint.g, tint.b, 0.10))
		draw_circle(c, r * 1.05, Color(tint.r, tint.g, tint.b, 0.16))
		draw_arc(c, r + 1.0, 0.0, TAU, 28, Color(tint.r, tint.g, tint.b, 0.55), 1.5, true)

# --- 4. Effects ---

## Kinds that are combat CALL-OUTS (damage numbers, KO markers, banners). These
## must read above sprites; ground/impact effects stay below them.
const TEXT_EFFECT_KINDS: Array = ["dmg_num", "banner"]

func _draw_effects(now_ms: int, shake: Vector2) -> void:
	if game_state == null:
		return
	for effect in game_state.effects:
		if effect.kind in TEXT_EFFECT_KINDS:
			continue   # drawn by _draw_text_effects in the overlay pass
		if view_state and view_state.combat_view == "tactical" and effect.kind in ["hit", "hit_flash", "packet"]:
			continue
		_draw_single_effect(effect, now_ms, shake)

## Draw the call-out layer on the overlay canvas, which sits above enemy and
## tower sprites. Previously damage numbers and KO text were drawn in the base
## layer and were visually buried by enemy sprites.
func _draw_text_effects(canvas: CanvasItem, now_ms: int, shake: Vector2) -> void:
	if game_state == null:
		return
	for effect in game_state.effects:
		if view_state and view_state.combat_view == "tactical" and effect.kind == "banner" and effect.text.begins_with("+"):
			continue
		if effect.kind == "dmg_num" and view_state and not view_state.numbers:
			continue
		if not effect.kind in TEXT_EFFECT_KINDS:
			continue
		_draw_text_effect(canvas, effect, now_ms, shake)

func _draw_text_effect(canvas: CanvasItem, effect: Effect, now_ms: int, shake: Vector2) -> void:
	var age: float = float(now_ms - effect.start_ms)
	var duration: float = float(effect.until_ms - effect.start_ms)
	var t: float = clampf(age / maxf(1.0, duration), 0.0, 1.0)
	var alpha: float = clampf(1.0 - t, 0.0, 1.0)
	var p: Vector2 = effect.pos + shake
	if effect.text == "":
		return
	if effect.kind == "banner":
		var drift: float = age * effect.dy
		var text_pos: Vector2 = p + Vector2(0.0, -drift - 14.0)
		_draw_text_centered(effect.text, text_pos,
							Color(effect.color.r, effect.color.g, effect.color.b, alpha),
							14, canvas)
	elif effect.kind == "dmg_num":
		var drift: float = age * effect.dy * 60.0
		var text_pos: Vector2 = p + Vector2(0.0, -drift)
		_draw_text_centered(effect.text, text_pos + Vector2(1.0, 1.0),
							Color(0.0, 0.0, 0.0, alpha * 0.65), 13, canvas)
		_draw_text_centered(effect.text, text_pos,
							Color(effect.color.r, effect.color.g, effect.color.b, alpha),
							13, canvas)

func _draw_single_effect(effect: Effect, now_ms: int, shake: Vector2) -> void:
	var age: float = float(now_ms - effect.start_ms)
	var duration: float = float(effect.until_ms - effect.start_ms)
	var t: float = clampf(age / maxf(1.0, duration), 0.0, 1.0)  # 0=start, 1=end
	var alpha: float = clampf(1.0 - t, 0.0, 1.0)
	var p: Vector2 = effect.pos + shake

	match effect.kind:
		"collapse", "packet":
			var boss := effect.kind == "collapse"
			if view_state and (view_state.reduce_motion or not view_state.particles):
				return
			var cinematic: bool = view_state != null and view_state.combat_view == "cinematic"
			var pieces := 14 if boss else (7 if cinematic else 3)
			var ink := Color(effect.color, alpha)
			var expansion := effect.radius * (1. - pow(1. - t, 3.))
			if boss:
				draw_arc(p, expansion, 0, TAU, 32, ink, 2.4, true)
				draw_arc(p, (1.-t) * 30., 0, TAU, 24, Color.WHITE * alpha, 1.8, true)
			for i in pieces:
				var ray := Vector2.RIGHT.rotated(i * TAU / pieces + .025 * p.x + .24 * t)
				var tip := p + ray * expansion * (.7 if i % 2 else 1.)
				draw_line(tip - ray * (7. if boss else 3.), tip, ink, 2.3, true)
		"flash":
			draw_circle(p, effect.radius * (1.0 + t * 0.5),
						Color(effect.color.r, effect.color.g, effect.color.b, alpha * 0.6))

		"ring":
			draw_arc(p, effect.radius * (1.0 + t * 0.8), 0.0, TAU, 32,
					 Color(effect.color.r, effect.color.g, effect.color.b, alpha), 2.5)

		"hit":
			draw_arc(p, effect.radius * (1.0 + t), 0.0, TAU, 20,
					 Color(effect.color.r, effect.color.g, effect.color.b, alpha * 0.8), 2.0)

		"hit_flash":
			draw_circle(p, effect.radius,
						Color(1.0, 1.0, 1.0, alpha * 0.75))

		"explosion":
			var er: float = float(effect.radius) * (0.5 + t * 0.8)
			draw_circle(p, er,
						Color(effect.color.r, effect.color.g, effect.color.b, alpha * 0.45))
			draw_arc(p, er, 0.0, TAU, 48,
					 Color(effect.color.r, effect.color.g, effect.color.b, alpha), 3.0)

		"siege_shockwave":
			var er: float = float(effect.radius) * (0.3 + t * 1.1)
			draw_arc(p, er, 0.0, TAU, 48,
					 Color(1.0, 0.6, 0.2, alpha * 0.9), 4.0)
			draw_arc(p, er * 0.7, 0.0, TAU, 32,
					 Color(1.0, 0.85, 0.4, alpha * 0.5), 2.0)

		"vortex":
			var vr: float = float(effect.radius) * (1.2 - t * 0.8)
			for k in range(3):
				var rot: float = t * TAU * 1.5 + float(k) * (TAU / 3.0)
				draw_arc(p, vr, rot, rot + 1.2, 16,
						 Color(effect.color.r, effect.color.g, effect.color.b, alpha), 3.0)
			draw_circle(p, vr * 0.5, Color(effect.color.r, effect.color.g, effect.color.b, alpha * 0.4))

		"death_pop":
			draw_circle(p, effect.radius * (1.0 + t * 1.5),
						Color(1.0, 1.0, 1.0, alpha * 0.5))

		"shards":
			for k in range(8):
				var angle: float = TAU / 8.0 * float(k) + t * 0.8
				var dist: float = float(effect.radius) * t * 1.4
				var sp: Vector2 = p + Vector2(cos(angle), sin(angle)) * dist
				draw_circle(sp, 3.5 * (1.0 - t),
							Color(effect.color.r, effect.color.g, effect.color.b, alpha))

		"lightning_bolt":
			if effect.has_target_pos:
				var tp: Vector2 = effect.target_pos + shake
				if arcana:
					p.y -= units.extent_at("lightning", effect.pos.y)*.56
					tp.y -= 10.
					units.glow(self,tp,Vector2(40,40),Color(.18,.6,1.,alpha*.76))
				_draw_lightning_bolt(p,tp,Color("5599ff") if arcana else effect.color,alpha,now_ms)

		"sniper_shot":
			if effect.has_target_pos:
				var tp: Vector2 = effect.target_pos + shake
				if arcana:
					p += units.muzzle("sniper",tp-p,effect.pos.y)
					tp.y -= 10.
					draw_line(p,tp,Color(1.,.65,.21,alpha*.28),5.,true)
					units.glow(self,tp,Vector2(46.,46.),Color(1.,.56,.15,alpha))
				draw_line(p,tp,Color(1.,.87,.61,alpha),1.5,true)
				draw_circle(tp, 5.0 * alpha, Color(1.0, 1.0, 1.0, alpha * 0.8))

		"radar_pulse":
			var rr: float = float(effect.radius) * t
			draw_arc(p, rr, 0.0, TAU, 48,
					 Color(effect.color.r, effect.color.g, effect.color.b, alpha * 0.7), 2.5)

		"ice_spikes":
			var num_spikes: int = 6
			for k in range(num_spikes):
				var angle: float = TAU / float(num_spikes) * float(k)
				var spike_len: float = float(effect.radius) * (0.4 + t * 0.6)
				var spike_end: Vector2 = p + Vector2(cos(angle), sin(angle)) * spike_len
				draw_line(p, spike_end,
						  Color(effect.color.r, effect.color.g, effect.color.b, alpha), 3.0)

		"ice_rewind":
			draw_arc(p, float(effect.radius) * (1.0 + t * 0.5), 0.0, TAU, 24,
					 Color(0.6, 0.9, 1.0, alpha), 3.0)

		# "banner" and "dmg_num" are drawn on the overlay layer (see
		# _draw_text_effects) so combat text always reads above sprites.

func _draw_lightning_bolt(a: Vector2, b: Vector2, color: Color, alpha: float, now_ms: int) -> void:
	# Jittered multi-segment bolt
	var segments: int = 6
	var points: Array = [a]
	var perp: Vector2 = (b - a).orthogonal().normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = now_ms % 997
	for i in range(1, segments):
		var t: float = float(i) / float(segments)
		var mid: Vector2 = a.lerp(b, t)
		var jitter: float = rng.randf_range(-12.0, 12.0)
		points.append(mid + perp * jitter)
	points.append(b)
	if arcana:
		draw_polyline(PackedVector2Array(points),Color(.14,.44,1.,alpha*.23),8.,true)
		draw_polyline(PackedVector2Array(points),Color(.23,.54,1.,alpha*.4),4.,true)
	for i in range(points.size() - 1):
		draw_line(points[i], points[i+1],
				  Color(color.r, color.g, color.b, alpha), 2.0)
	# Bright core
	for i in range(points.size() - 1):
		draw_line(points[i], points[i+1],
				  Color(1.0, 1.0, 1.0, alpha * 0.5), 1.0)

# --- 5. Particles ---

func _draw_particles(now_ms: int, shake: Vector2) -> void:
	if game_state == null:
		return
	# Particles live on the simulation clock, so their age must be measured
	# against that clock (not the wall clock passed in for effects).
	var sim_now: int = game_state.sim_now()
	for p in game_state.particles:
		var age: float = float(sim_now - p.start_ms)
		var life_frac: float = clampf(age / float(p.lifespan_ms), 0.0, 1.0)
		var alpha: float = 1.0 - life_frac
		var draw_pos: Vector2 = p.pos + shake
		var sz: float = p.size * (1.0 - life_frac * 0.5)
		match p.kind:
			"spark":
				draw_rect(Rect2(draw_pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)),
						  Color(p.color.r, p.color.g, p.color.b, alpha))
			"smoke":
				draw_circle(draw_pos, sz,
							Color(p.color.r, p.color.g, p.color.b, alpha * 0.35))
			"flame":
				var flame_w: float = sz * 0.8
				var flame_h: float = sz * 1.4
				var flame_rect := Rect2(draw_pos - Vector2(flame_w * 0.5, flame_h), Vector2(flame_w, flame_h))
				draw_rect(flame_rect, Color(p.color.r, p.color.g, p.color.b, alpha * 0.8))
				draw_rect(Rect2(draw_pos - Vector2(flame_w * 0.3, flame_h * 0.7), Vector2(flame_w * 0.6, flame_h * 0.6)), Color(1.0, 1.0, 0.4, alpha))
			"debris":
				draw_rect(Rect2(draw_pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)),
						  Color(p.color.r, p.color.g, p.color.b, alpha * 0.85))

# --- 6. Health bars (drawn in _draw, over enemies) ---

func _draw_health_bars(canvas: CanvasItem, shake: Vector2) -> void:
	if game_state == null:
		return
	const BAR_W: float = 29.0
	const BAR_H: float = 3.4
	# Health-bar visibility depends on sim-time activity (damage age, statuses),
	# so it reads the simulation clock rather than wall time.
	var now_ms: int = game_state.sim_now()
	for enemy in game_state.enemies:
		var has_status: bool = _enemy_has_visible_status(enemy, now_ms)
		var has_shield: bool = enemy.shields > 0
		var hit_shield: int = _boss_hit_shield_hp(enemy)
		var is_boss: bool = enemy.type_name.begins_with("Boss")
		if enemy.health >= enemy.max_health and not has_status and not has_shield and not is_boss:
			continue
		if now_ms - enemy.last_damage_time > 5500 and not has_status and not has_shield and not is_boss:
			continue

		var hp_frac: float = clampf(float(enemy.health) / float(enemy.max_health), 0.0, 1.0)
		var bar_x: float = enemy.pos.x - BAR_W * 0.5 + shake.x
		var lift: float = float(enemy.radius)*(2.28 if is_boss else 1.48)
		var bar_y: float = enemy.pos.y - lift - (16.0 if enemy.flying else 6.0) + shake.y

		# High-contrast background container
		canvas.draw_rect(Rect2(bar_x - 2, bar_y - 2, BAR_W + 4, BAR_H + 4), Color(0.01, 0.02, 0.04, 0.82))
		canvas.draw_rect(Rect2(bar_x, bar_y, BAR_W, BAR_H), Color(0.05, 0.08, 0.12, 0.9))

		# Dynamic health color based on thresholds
		var fill_color: Color = Color("f75476")
		if hp_frac <= 0.35:
			fill_color = _THEME.RED
		elif hp_frac <= 0.65:
			fill_color = Color("ff8055")
		if enemy is Enemy.BossRegenerator and now_ms >= enemy.disrupt_until and enemy.health < enemy.max_health:
			fill_color = fill_color.lerp(Color(0.4, 1.0, 0.55), 0.35)

		canvas.draw_rect(Rect2(bar_x, bar_y, BAR_W * hp_frac, BAR_H), fill_color)

		for tick in [0.25, 0.5, 0.75]:
			var tick_x: float = bar_x + BAR_W * tick
			canvas.draw_line(Vector2(tick_x, bar_y + 1.0), Vector2(tick_x, bar_y + BAR_H - 1.0), Color(0.0, 0.0, 0.0, 0.45), 1.0)

		canvas.draw_line(Vector2(bar_x, bar_y + 1), Vector2(bar_x + BAR_W * hp_frac, bar_y + 1), fill_color.lightened(0.4), 1.0)

		if has_shield:
			var s_frac: float = clampf(float(enemy.shields) / maxf(1.0, float(enemy.max_shields)), 0.0, 1.0)
			var s_y: float = bar_y - 4.5
			canvas.draw_rect(Rect2(bar_x - 1.0, s_y - 1.0, BAR_W + 2.0, 3.0), Color(0.01, 0.02, 0.04, 0.70))
			canvas.draw_rect(Rect2(bar_x, s_y, BAR_W * s_frac, 2.5), _THEME.CYAN)
			canvas.draw_line(Vector2(bar_x, s_y), Vector2(bar_x + BAR_W * s_frac, s_y), Color.WHITE, 0.5)

		# Boss hit-shield charges (BossShieldBrute): pips above HP bar
		if enemy.plates > 0:
			for i in ceili(enemy.plates / 3.0):
				canvas.draw_rect(Rect2(bar_x + i*8, bar_y - 6, 6, 3), _THEME.GOLD)
		if hit_shield > 0:
			var pip_y: float = bar_y - 10.0
			for i in range(3):
				var px: float = bar_x + 4.0 + float(i) * 10.0
				var on: bool = i < hit_shield
				canvas.draw_circle(Vector2(px, pip_y), 3.6, Color(0.0, 0.0, 0.0, 0.75))
				canvas.draw_circle(
					Vector2(px, pip_y),
					2.6,
					Color(0.55, 0.85, 1.0, 1.0) if on else Color(0.25, 0.30, 0.38, 0.85)
				)

		_draw_enemy_status_pips(canvas, enemy, now_ms, Vector2(bar_x + BAR_W + 5.0, bar_y + BAR_H * 0.5))

func _boss_hit_shield_hp(enemy: Enemy) -> int:
	if enemy is Enemy.BossShieldBrute:
		return int(enemy.shield_hp)
	return -1

func _enemy_has_visible_status(enemy: Enemy, now_ms: int) -> bool:
	if enemy.stealthed and now_ms >= enemy.revealed_until:
		return true
	if enemy is Enemy.BossRegenerator and now_ms >= enemy.disrupt_until and enemy.health < enemy.max_health:
		return true
	if _boss_hit_shield_hp(enemy) > 0:
		return true
	if now_ms < enemy.burn_until or now_ms < enemy.marked_until:
		return true
	if now_ms < enemy.transmute_until or now_ms < enemy.disrupt_until or now_ms < enemy.rooted_until:
		return true
	return now_ms < enemy.chilled_until or now_ms < enemy.frozen_until or now_ms < enemy.revealed_until

func _draw_enemy_status_pips(canvas: CanvasItem, enemy: Enemy, now_ms: int, start_pos: Vector2) -> void:
	var colors: Array = []
	if now_ms < enemy.frozen_until:
		colors.append(Color(0.90, 0.98, 1.0, 1.0))
	elif now_ms < enemy.chilled_until:
		colors.append(_THEME.CYAN)
	if now_ms < enemy.revealed_until:
		colors.append(_THEME.GOLD)
	if enemy.stealthed and now_ms >= enemy.revealed_until:
		colors.append(Color(0.55, 0.65, 0.85, 0.95))  # stealth
	if enemy is Enemy.BossRegenerator and now_ms >= enemy.disrupt_until and enemy.health < enemy.max_health:
		colors.append(Color(0.35, 1.0, 0.55, 1.0))  # regen
	# Previously-invisible statuses: burn, mark, transmute, disrupt, root.
	if now_ms < enemy.burn_until:
		colors.append(Color(1.0, 0.45, 0.15, 1.0))
	if now_ms < enemy.marked_until:
		colors.append(Color(0.90, 0.50, 1.0, 1.0))
	if now_ms < enemy.transmute_until:
		colors.append(Color(1.0, 0.85, 0.25, 1.0))
	if now_ms < enemy.disrupt_until:
		colors.append(Color(0.47, 1.0, 1.0, 1.0))
	if now_ms < enemy.rooted_until:
		colors.append(Color(0.40, 0.90, 0.40, 1.0))
	for i in range(colors.size()):
		var p: Vector2 = start_pos + Vector2(float(i) * 7.0, 0.0)
		canvas.draw_circle(p, 3.5, Color(0.0, 0.0, 0.0, 0.72))
		canvas.draw_circle(p, 2.4, colors[i])

func _draw_boss_telegraphs(canvas: CanvasItem, shake: Vector2, now_ms: int, wall_ms: int = -1) -> void:
	## Identity / UX: boss states must be readable without a wiki (W1 contracts).
	if game_state == null:
		return
	# Pulse phases animate on the wall clock; state checks use sim time.
	var pulse_ms: int = wall_ms if wall_ms >= 0 else now_ms
	for enemy in game_state.enemies:
		var pos: Vector2 = enemy.pos + shake
		var r: float = float(enemy.radius) + 6.0
		var hit_shield: int = _boss_hit_shield_hp(enemy)
		if hit_shield > 0:
			var pulse: float = 0.55 + 0.25 * (0.5 + 0.5 * sin(float(pulse_ms) * 0.006))
			var col := Color(0.45, 0.82, 1.0, pulse)
			canvas.draw_arc(pos, r + 2.0, 0.0, TAU, 40, col, 2.5, true)
			# Remaining hit charges as arc segments
			var segs: int = mini(3, hit_shield)
			for i in range(segs):
				var a0: float = -PI * 0.5 + float(i) * TAU / 3.0
				var a1: float = a0 + TAU / 3.0 - 0.25
				canvas.draw_arc(pos, r + 7.0, a0, a1, 12, Color(0.7, 0.95, 1.0, 0.9), 3.0, true)
		elif enemy is Enemy.BossSwarmCarrier and enemy.stealthed and now_ms >= enemy.revealed_until:
			canvas.draw_arc(pos, r, 0.0, TAU, 32, Color(0.5, 0.6, 0.85, 0.35), 1.5, true)
		elif enemy is Enemy.BossRegenerator and now_ms >= enemy.disrupt_until and enemy.health > 0 and enemy.health < enemy.max_health:
			var gpulse: float = 0.4 + 0.35 * (0.5 + 0.5 * sin(float(pulse_ms) * 0.01))
			canvas.draw_arc(pos, r + 3.0, 0.0, TAU, 36, Color(0.3, 1.0, 0.5, gpulse), 2.0, true)

func _draw_overlay_on(canvas: CanvasItem) -> void:
	if game_state == null: return
	# Status/telegraph timestamps are sim-clock values; the pulse phases are
	# decorative and use wall time so they still animate between gameplay ticks.
	var sim_ms: int = game_state.sim_now()
	var wall_ms: int = Time.get_ticks_msec()
	var shake: Vector2 = view_state.get_screen_shake_offset(wall_ms) if view_state else Vector2.ZERO

	_draw_boss_telegraphs(canvas, shake, sim_ms, wall_ms)
	_draw_health_bars(canvas, shake)
	_draw_tower_badges(canvas, sim_ms, shake)
	if view_state and not view_state.mastered.is_empty():
		for tower: Tower in game_state.towers:
			if view_state.mastered.has(tower.ttype):
				var p := tower.pos + shake + Vector2(0,10)
				canvas.draw_polyline(PackedVector2Array([p+Vector2(-12,0),p+Vector2(0,5),p+Vector2(12,0)]),Lane.PULSE,3.)
				canvas.draw_circle(p+Vector2(0,5),3.,Lane.SUN)
	# Combat call-outs last so they are never occluded by sprites or bars.
	_draw_text_effects(canvas, wall_ms, shake)

# --- 7. Tower badges (level dot + variant badge letter) ---

func _draw_tower_badges(canvas: CanvasItem, now_ms: int, shake: Vector2) -> void:
	if game_state == null:
		return
	for tower in game_state.towers:
		var p: Vector2 = tower.pos + shake
		# Level pip dots below the tower
		preload("res://rendering/UpgradeRig.gd").draw(canvas,tower,p,now_ms < tower.muzzle_flash_until and not view_state.reduce_motion)
		var pip_color: Color = Color(1.0, 0.9, 0.3) if tower.level >= 5 else Color(0.8, 0.8, 0.8)
		for lvl in range(tower.level if tower.level > 1 else 0):
			var pip_x: float = p.x - float(tower.level - 1) * 3.5 + float(lvl) * 7.0
			canvas.draw_circle(Vector2(pip_x, p.y + 17.0), 1.8, pip_color)
		# Variant badge
		if tower.variant_badge != "":
			_draw_text_centered(tower.variant_badge,
								Vector2(p.x + float(tower.radius) - 2.0, p.y - float(tower.radius) + 2.0),
								Color(1.0, 1.0, 1.0, 0.9), 9, canvas)

# ---------------------------------------------------------------------------
# Text helper — draws a string centered at pos using draw_string
# ---------------------------------------------------------------------------

func _draw_text_centered(text: String, pos: Vector2, color: Color, size: int, canvas: CanvasItem = null) -> void:
	# SystemFont fallback — no asset dependency required
	var target: CanvasItem = canvas if canvas != null else self
	var font := ThemeDB.fallback_font
	var font_size: int = size
	var str_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var draw_pos := Vector2(pos.x - str_size.x * 0.5, pos.y + str_size.y * 0.5)
	target.draw_string(font, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

# ---------------------------------------------------------------------------
# Ghost placement overlay (called by GameScreen during placement mode)
# ---------------------------------------------------------------------------

func draw_placement_ghost(pos: Vector2, tower_type: String, valid: bool, now_ms: int) -> void:
	var col: Color = _TT.TOWER_TYPES[tower_type]["color"] if tower_type in _TT.TOWER_TYPES else Color.WHITE
	var preview := placement_tower(tower_type)
	preview.pos = pos
	if valid and view_state.lanes:
		Lane.trace(self, game_state.path, pos, preview, not view_state.reduce_motion)
	if arcana and units.textures.has(tower_type):
		units.ghost(self,tower_type,pos,preview.effective_range_at(pos),valid)
		return
	if not units.textures.has(tower_type) and _tech_textures.has(tower_type):
		var col_t: Color = preview.color if valid else _THEME.RED
		draw_circle(pos, preview.effective_range_at(pos), Color(col_t.r, col_t.g, col_t.b, 0.06))
		draw_arc(pos, preview.effective_range_at(pos), 0.0, TAU, 48, Color(col_t.r, col_t.g, col_t.b, 0.45), 1.5, true)
		var gtex: Texture2D = _tech_textures[tower_type]
		draw_texture_rect(gtex, Rect2(pos - Vector2(24, 24), Vector2(48, 48)), false, Color(1, 1, 1, 0.78) if valid else Color(1, 0.4, 0.4, 0.65))
		return
	var ghost_color: Color = col if valid else _THEME.RED
	var pulse := (sin(float(now_ms) * 0.008) + 1.0) * 0.5
	ghost_color.a = 0.45 + pulse * 0.15

	# Draw background circle
	draw_circle(pos, float(_MAPS.TOWER_RADIUS), Color(ghost_color.r, ghost_color.g, ghost_color.b, 0.2))
	# Draw animated border
	draw_arc(pos, float(_MAPS.TOWER_RADIUS), 0.0, TAU, 32, ghost_color, 2.0)

	# Range preview
	if game_state:
		var dummy_range: float = 110.0
		if tower_type in _TT.TOWER_TYPES:
			dummy_range = preview.effective_range_at(pos)

		var r_col := col if valid else _THEME.RED
		r_col.a = 0.25 + pulse * 0.1
		var fill_alpha: float = 0.05 if valid else 0.035
		var line_width: float = 1.5 if valid else 1.2
		draw_circle(pos, dummy_range, Color(r_col.r, r_col.g, r_col.b, fill_alpha))
		draw_arc(pos, dummy_range, 0.0, TAU, 64, r_col, line_width)

	if valid:
		# Draw crosshair line to cursor
		draw_line(pos + Vector2(-10, 0), pos + Vector2(10, 0), Color.WHITE, 1.0)
		draw_line(pos + Vector2(0, -10), pos + Vector2(0, 10), Color.WHITE, 1.0)
	else:
		# Draw "X" for invalid
		var x_sz := 8.0
		draw_line(pos + Vector2(-x_sz, -x_sz), pos + Vector2(x_sz, x_sz), _THEME.RED, 2.5)
		draw_line(pos + Vector2(x_sz, -x_sz), pos + Vector2(-x_sz, x_sz), _THEME.RED, 2.5)

func _draw_planned_ghosts(now_ms: int, shake: Vector2) -> void:
	if game_state == null:
		return
	var mana_net := preload("res://simulation/core/ManaNetwork.gd")
	var pulse := 0.72 + 0.28 * sin(float(now_ms) * 0.006)
	for i in plan_entries.size():
		var e: Dictionary = plan_entries[i]
		var gpos: Vector2 = (e.pos as Vector2) + shake
		var gtype: String = str(e.tower_type)
		var ok: bool = bool(game_state.can_place_tower(e.pos, gtype)[0])
		var col := Color(0.32, 0.94, 0.86, 0.75 * pulse) if ok else Color(1.0, 0.35, 0.38, 0.80)
		var preview := placement_tower(gtype)
		var reach := preview.effective_range_at(e.pos)
		draw_circle(gpos, reach, Color(col.r, col.g, col.b, 0.05))
		draw_arc(gpos, reach, 0.0, TAU, 40, Color(col.r, col.g, col.b, 0.35), 1.2, true)
		draw_arc(gpos, float(_MAPS.TOWER_RADIUS), 0.0, TAU, 24, col, 2.2, true)
		_draw_text_centered("P%d" % (i + 1), gpos, Color.WHITE, 11, self)
	if game_state.mana_network_enabled:
		var combined := mana_net.with_plan(game_state.towers, game_state.tower_id_counter, plan_entries)
		for link in mana_net.compute_links(combined):
			if int(link.a) >= game_state.tower_id_counter or int(link.b) >= game_state.tower_id_counter:
				draw_dashed_line((link.pos_a as Vector2) + shake, (link.pos_b as Vector2) + shake, Color(0.45, 0.96, 1.0, 0.85), 2.0, 6.0)

# ---------------------------------------------------------------------------
# Inner class: draws the path terrain into the SubViewport once at startup
# ---------------------------------------------------------------------------

class _PathDrawNode extends Node2D:
	var maps_ref = null

	func _draw() -> void:
		if maps_ref == null:
			return
		# We use MAPS[0] path as placeholder; GameScreen rebakes when map changes.
		# The viewport is rebuilt via _rebuild_path_viewport(map_path).
		pass   # actual draw happens via _draw_path_direct in parent for now

class _OverlayDrawNode extends Node2D:
	var renderer_ref: GameRenderer = null

	func _draw() -> void:
		if renderer_ref != null:
			renderer_ref._draw_overlay_on(self)

# ---------------------------------------------------------------------------
# API for GameScreen to trigger a path rebake when map changes
# ---------------------------------------------------------------------------

func rebuild_path_for_map(map_path: Array) -> void:
	# Remove old viewport
	if _path_viewport != null:
		_path_viewport.queue_free()
		_path_viewport = null
		_path_texture = null
		_path_baked = false

	_path_viewport = SubViewport.new()
	_path_viewport.size = Vector2i(_MAPS.WIDTH, _MAPS.HEIGHT)
	_path_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_path_viewport.transparent_bg = true

	var path_node := _BakedPathDraw.new()
	path_node.map_path = map_path
	path_node.maps_ref = _MAPS
	_path_viewport.add_child(path_node)
	add_child(_path_viewport)
	# Insert the terrain directly after the base layer (index 0) so it stays
	# behind entities — and behind the Overlay node, which must remain last so
	# health bars, status pips and combat call-outs paint above everything.
	move_child(_path_viewport, 1)
	_path_texture = _path_viewport.get_texture()
	_path_baked = true

class _BakedPathDraw extends Node2D:
	var map_path: Array = []
	var maps_ref = null

	func _draw() -> void:
		if map_path.size() < 2:
			return
		var pts := PackedVector2Array()
		for p in map_path:
			pts.append(p)
		# Concrete lane wide enough for the simulation path radius, with round
		# joints so axis-aligned segments read as one road.
		for p in map_path:
			draw_circle(p, 27.0, Color(0.10, 0.09, 0.08, 0.9))
		draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.35), 56.0, true)
		draw_polyline(pts, Color(0.45, 0.38, 0.28, 1.0), 48.0, true)
		draw_polyline(pts, Color(0.16, 0.15, 0.14, 1.0), 40.0, true)
		for p in map_path:
			draw_circle(p, 20.0, Color(0.16, 0.15, 0.14, 1.0))
		_draw_lane_dashes(pts, Color(0.15, 0.85, 0.95, 0.9), 3.0, 16.0, 12.0)

	func _draw_lane_dashes(pts: PackedVector2Array, color: Color, width: float, dash: float, gap: float) -> void:
		var drawing := true
		var remain := dash
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var span: float = a.distance_to(b)
			if span < 0.5:
				continue
			var dir: Vector2 = (b - a) / span
			var walked := 0.0
			while walked < span:
				var step: float = minf(remain, span - walked)
				var p0: Vector2 = a + dir * walked
				var p1: Vector2 = a + dir * (walked + step)
				if drawing:
					draw_line(p0, p1, color, width)
				walked += step
				remain -= step
				if remain <= 0.01:
					drawing = not drawing
					remain = dash if drawing else gap
