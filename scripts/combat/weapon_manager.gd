extends Node3D
## Central auto-attack weapon & evolution manager (Phase 5).
## Manages 4 base weapons (PulseCaster, Thunder Core, Orbit Disc, Light Beacon)
## and 2 evolutions (Solar Focus, Aurora Field) with mobile-friendly MultiMesh / pooled meshes.

signal loadout_changed(summary: String)
signal weapon_evolved(evo_id: String)

const WEAPON_PULSE_CASTER: String = "pulse_caster"
const WEAPON_THUNDER_CORE: String = "thunder_core"
const WEAPON_ORBIT_DISC: String = "orbit_disc"
const WEAPON_LIGHT_BEACON: String = "light_beacon"
const WEAPON_GREATSWORD: String = "greatsword"
const EVO_SOLAR_FOCUS: String = "solar_focus"
const EVO_AURORA_FIELD: String = "aurora_field"

const MAX_WEAPON_LEVEL: int = 5
const MAX_PASSIVE_LEVEL: int = 5
const MAX_BOLTS: int = 48
const MAX_DISCS: int = 6
const MAX_BEACONS: int = 3
const MAX_BEAMS: int = 28

const PASSIVE_SWIFT_STEP: String = "swift_step"
const PASSIVE_BRIGHT_LUMEN: String = "bright_lumen"
const PASSIVE_OVERCLOCK: String = "overclock"

const WEAPON_CATALOG: Dictionary = {
	WEAPON_PULSE_CASTER: {
		"name": "PulseCaster",
		"role": "Sürətli tək-hədəf enerji impulsu və knockback.",
		"synergy": "Light Beacon → Solar Focus",
	},
	WEAPON_THUNDER_CORE: {
		"name": "Thunder Core",
		"role": "Düşmənlər arasında zəncirvari elektrik zərbəsi.",
		"synergy": "Light Beacon → Aurora Field",
	},
	WEAPON_ORBIT_DISC: {
		"name": "Orbit Disc",
		"role": "Oyunçu ətrafında fırlanan müdafiə diskləri.",
		"synergy": "Yaxın məsafə nəzarəti",
	},
	WEAPON_LIGHT_BEACON: {
		"name": "Light Beacon",
		"role": "İşıq zonası · Davamlı zədə + Hound/Stalker yavaşlatma.",
		"synergy": "PulseCaster / Thunder Core",
	},
	WEAPON_GREATSWORD: {
		"name": "Iron Cleaver",
		"role": "Nəhəng Berserk qılıncı · 140° qövs, güclü knockback və 0.045s hitstop.",
		"synergy": "Ağır kütlə nəzarəti",
	},
	EVO_SOLAR_FOCUS: {
		"name": "Solar Focus",
		"role": "Deşici qızılı işıq şüası + 45% crit şansı!",
		"synergy": "PulseCaster + Light Beacon",
	},
	EVO_AURORA_FIELD: {
		"name": "Aurora Field",
		"role": "İşıq zonasında kütləvi zəncirvari elektrik partlayışı!",
		"synergy": "Thunder Core + Light Beacon",
	},
}

const PASSIVE_CATALOG: Dictionary = {
	PASSIVE_SWIFT_STEP: {
		"name": "Swift Step",
		"desc": "Hərəkət sürəti +12% · Dash cooldown -0.25s.",
	},
	PASSIVE_BRIGHT_LUMEN: {
		"name": "Bright Lumen",
		"desc": "Fənər məsafəsi və partlayış radiusu + XP maqnit.",
	},
	PASSIVE_OVERCLOCK: {
		"name": "Overclock",
		"desc": "Bütün silahlarda +10% zədə və +12% atəş sürəti.",
	},
}

@export var evolution_min_level: int = 1
@export var arena_half_size: float = 25.5

# Active weapon levels (weapon_id -> int level) and passive levels.
var weapons: Dictionary = {}
var passive_levels: Dictionary = {}
var damage_multiplier: float = 1.0
var cooldown_multiplier: float = 1.0
var _base_damage_mult: float = 1.0

var _player: Node3D = null
var _horde: Node3D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Cooldown timers.
var _pulse_cd: float = 0.2
var _thunder_cd: float = 1.0
var _beacon_cd: float = 1.2
var _cleaver_cd: float = 0.65
var _solar_cd: float = 0.8
var _aurora_cd: float = 1.1
var _orbit_angle: float = 0.0
var _orbit_hit_cd: float = 0.0

# Iron Cleaver (Berserk-style greatsword) swing rig.
var _cleaver_pivot: Node3D = null
var _cleaver_trail_mat: StandardMaterial3D = null
var _cleaver_swing_time: float = 0.0
var _cleaver_swing_duration: float = 0.24
var _cleaver_base_yaw: float = 0.0
var _cleaver_reach: float = 4.6

# PulseCaster projectile pool (data-oriented + 1 MultiMeshInstance3D).
var _bolt_count: int = 0
var _bolt_pos: PackedVector3Array = PackedVector3Array()
var _bolt_vel: PackedVector3Array = PackedVector3Array()
var _bolt_life: PackedFloat32Array = PackedFloat32Array()
var _bolt_damage: PackedFloat32Array = PackedFloat32Array()
var _bolt_multimesh: MultiMesh = null

# Orbit Disc MultiMeshInstance3D.
var _disc_multimesh: MultiMesh = null

# Pooled temporary Light Beacons.
var _beacon_nodes: Array[Node3D] = []
var _beacon_lights: Array[OmniLight3D] = []
var _beacon_rings: Array[MeshInstance3D] = []
var _beacon_active: PackedByteArray = PackedByteArray()
var _beacon_pos: PackedVector3Array = PackedVector3Array()
var _beacon_life: PackedFloat32Array = PackedFloat32Array()
var _beacon_tick: PackedFloat32Array = PackedFloat32Array()
var _beacon_radius: PackedFloat32Array = PackedFloat32Array()
var _beacon_damage: PackedFloat32Array = PackedFloat32Array()

# Pooled emissive beam segments (Thunder Core chains, Solar Focus beam, Aurora Field bursts).
var _beam_nodes: Array[MeshInstance3D] = []
var _beam_mats: Array[StandardMaterial3D] = []
var _beam_ages: PackedFloat32Array = PackedFloat32Array()
var _beam_lifetimes: PackedFloat32Array = PackedFloat32Array()
var _beam_base_colors: Array[Color] = []
var _beam_cursor: int = 0

var _debug_step: int = 0


func _ready() -> void:
	_rng.randomize()
	_allocate_pools()
	_init_bolt_multimesh()
	_init_disc_multimesh()
	_init_beacon_pool()
	_init_beam_pool()
	_init_cleaver_rig()


func setup(player: Node3D, horde: Node3D) -> void:
	_player = player
	_horde = horde
	weapons.clear()
	passive_levels.clear()
	_base_damage_mult = 1.0 + float(GameManager.get_skill_level("power")) * 0.10
	damage_multiplier = _base_damage_mult
	cooldown_multiplier = 1.0
	_bolt_count = 0
	_debug_step = 0
	_cleaver_swing_time = 0.0
	if _cleaver_pivot != null:
		_cleaver_pivot.visible = false
	for i in range(MAX_BEACONS):
		_beacon_active[i] = 0
		_beacon_nodes[i].visible = false
	for i in range(MAX_BEAMS):
		_beam_ages[i] = _beam_lifetimes[i]
		_beam_nodes[i].visible = false

	# Sync initial PulseCaster Lv1 silently (GameManager.start_run already logs starter Lv1).
	var starter_id: String = GameManager.current_weapon_id if not GameManager.current_weapon_id.is_empty() else WEAPON_PULSE_CASTER
	weapons[starter_id] = 1
	_pulse_cd = 0.25
	loadout_changed.emit(get_weapon_summary())


func _physics_process(delta: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if not is_instance_valid(_player) or not is_instance_valid(_horde):
		return

	_update_beams(delta)
	_update_pulse_caster(delta)
	_update_bolts(delta)
	_update_thunder_core(delta)
	_update_orbit_disc(delta)
	_update_light_beacon(delta)
	_update_greatsword(delta)
	_update_solar_focus(delta)
	_update_aurora_field(delta)


func add_or_upgrade_weapon(weapon_id: String) -> int:
	if weapon_id.is_empty():
		return 0
	var new_level: int = mini(MAX_WEAPON_LEVEL, int(weapons.get(weapon_id, 0)) + 1)
	weapons[weapon_id] = new_level
	GameManager.register_weapon_picked(weapon_id, new_level)
	loadout_changed.emit(get_weapon_summary())
	return new_level


func can_evolve(evo_id: String) -> bool:
	if weapons.has(evo_id):
		return false
	match evo_id:
		EVO_SOLAR_FOCUS:
			return int(weapons.get(WEAPON_PULSE_CASTER, 0)) >= evolution_min_level and int(weapons.get(WEAPON_LIGHT_BEACON, 0)) >= evolution_min_level
		EVO_AURORA_FIELD:
			return int(weapons.get(WEAPON_THUNDER_CORE, 0)) >= evolution_min_level and int(weapons.get(WEAPON_LIGHT_BEACON, 0)) >= evolution_min_level
	return false


func get_available_evolutions() -> Array[String]:
	var result: Array[String] = []
	if can_evolve(EVO_SOLAR_FOCUS):
		result.append(EVO_SOLAR_FOCUS)
	if can_evolve(EVO_AURORA_FIELD):
		result.append(EVO_AURORA_FIELD)
	return result


func evolve_weapon(evo_id: String) -> bool:
	if not can_evolve(evo_id):
		return false

	match evo_id:
		EVO_SOLAR_FOCUS:
			weapons.erase(WEAPON_PULSE_CASTER)
			weapons[EVO_SOLAR_FOCUS] = 1
			_solar_cd = 0.25
		EVO_AURORA_FIELD:
			weapons.erase(WEAPON_THUNDER_CORE)
			weapons[EVO_AURORA_FIELD] = 1
			_aurora_cd = 0.35
		_:
			return false

	GameManager.register_weapon_picked(evo_id, 1)
	GameManager.request_screen_shake(0.28, 0.18)
	SoundManager.play_sfx(&"generator_lit", -1.0, 0.96, 1.06, 1.5, 150)
	weapon_evolved.emit(evo_id)
	loadout_changed.emit(get_weapon_summary())
	return true


func is_point_in_light_beacon(world_point: Vector3) -> bool:
	for i in range(MAX_BEACONS):
		if _beacon_active[i] == 0:
			continue
		var dx: float = world_point.x - _beacon_pos[i].x
		var dz: float = world_point.z - _beacon_pos[i].z
		var r: float = _beacon_radius[i]
		if (dx * dx + dz * dz) <= (r * r):
			return true
	return false


func get_active_beacon_positions() -> PackedVector3Array:
	var result: PackedVector3Array = PackedVector3Array()
	for i in range(MAX_BEACONS):
		if _beacon_active[i] == 1:
			result.append(_beacon_pos[i])
	return result


func apply_passive(passive_id: String, player: Node3D, xp_gems: Node3D) -> int:
	if passive_id == "med_stim":
		if player != null and player.has_method("heal"):
			player.call("heal", 35.0)
		GameManager.register_weapon_picked("passive_med_stim", 1)
		return 1

	var new_rank: int = mini(MAX_PASSIVE_LEVEL, int(passive_levels.get(passive_id, 0)) + 1)
	passive_levels[passive_id] = new_rank

	match passive_id:
		PASSIVE_SWIFT_STEP:
			if player != null and player.has_method("apply_swift_step"):
				player.call("apply_swift_step")
		PASSIVE_BRIGHT_LUMEN:
			if player != null and player.has_method("apply_bright_lumen"):
				player.call("apply_bright_lumen")
			if xp_gems != null and xp_gems.has_method("boost_magnet_radius"):
				xp_gems.call("boost_magnet_radius", 1.1)
		PASSIVE_OVERCLOCK:
			damage_multiplier = _base_damage_mult * (1.0 + float(new_rank) * 0.10)
			cooldown_multiplier = maxf(0.45, pow(0.88, float(new_rank)))

	GameManager.register_weapon_picked("passive_" + passive_id, new_rank)
	loadout_changed.emit(get_weapon_summary())
	return new_rank


func get_upgrade_choices(max_count: int = 3) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []

	# Guaranteed golden evolution card whenever a synergy is ready.
	var evolutions: Array[String] = get_available_evolutions()
	if not evolutions.is_empty():
		var evo_id: String = evolutions[_rng.randi_range(0, evolutions.size() - 1)]
		var einfo: Dictionary = WEAPON_CATALOG[evo_id]
		choices.append({
			"kind": "evolution",
			"id": evo_id,
			"title": str(einfo["name"]),
			"badge": "★ EVOLUSİYA!",
			"desc": str(einfo["role"]),
			"synergy": "Sinerji: %s" % str(einfo["synergy"]),
		})

	var pool: Array[Dictionary] = []
	var base_ids: Array[String] = [
		WEAPON_PULSE_CASTER,
		WEAPON_THUNDER_CORE,
		WEAPON_ORBIT_DISC,
		WEAPON_LIGHT_BEACON,
		WEAPON_GREATSWORD,
	]

	for wid in base_ids:
		# Do not re-offer a base weapon that already evolved.
		if wid == WEAPON_PULSE_CASTER and weapons.has(EVO_SOLAR_FOCUS):
			continue
		if wid == WEAPON_THUNDER_CORE and weapons.has(EVO_AURORA_FIELD):
			continue

		var cur_lvl: int = int(weapons.get(wid, 0))
		var info: Dictionary = WEAPON_CATALOG[wid]
		if cur_lvl == 0:
			pool.append({
				"kind": "new",
				"id": wid,
				"title": str(info["name"]),
				"badge": "YENİ SİLAH",
				"desc": str(info["role"]),
				"synergy": "Sinerji: %s" % str(info["synergy"]),
			})
		elif cur_lvl < MAX_WEAPON_LEVEL:
			pool.append({
				"kind": "upgrade",
				"id": wid,
				"title": "%s  Lv%d → Lv%d" % [str(info["name"]), cur_lvl, cur_lvl + 1],
				"badge": "SİLAH UPGRADE",
				"desc": str(info["role"]),
				"synergy": "Sinerji: %s" % str(info["synergy"]),
			})

	for evo_owned in [EVO_SOLAR_FOCUS, EVO_AURORA_FIELD]:
		var elvl: int = int(weapons.get(evo_owned, 0))
		if elvl > 0 and elvl < MAX_WEAPON_LEVEL:
			var info_e: Dictionary = WEAPON_CATALOG[evo_owned]
			pool.append({
				"kind": "upgrade",
				"id": evo_owned,
				"title": "%s  Lv%d → Lv%d" % [str(info_e["name"]), elvl, elvl + 1],
				"badge": "EVOLUSİYA +",
				"desc": str(info_e["role"]),
				"synergy": str(info_e["synergy"]),
			})

	for pid in [PASSIVE_SWIFT_STEP, PASSIVE_BRIGHT_LUMEN, PASSIVE_OVERCLOCK]:
		var plvl: int = int(passive_levels.get(pid, 0))
		if plvl < MAX_PASSIVE_LEVEL:
			var pinfo: Dictionary = PASSIVE_CATALOG[pid]
			pool.append({
				"kind": "passive",
				"id": pid,
				"title": "%s  Lv%d" % [str(pinfo["name"]), plvl + 1],
				"badge": "PASSİV",
				"desc": str(pinfo["desc"]),
				"synergy": "Komanda güclənməsi",
			})

	# Fisher-Yates shuffle.
	for i in range(pool.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Dictionary = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp

	for item in pool:
		if choices.size() >= max_count:
			break
		choices.append(item)

	while choices.size() < max_count:
		choices.append({
			"kind": "passive",
			"id": "med_stim",
			"title": "Med-Stim",
			"badge": "BƏRPA",
			"desc": "Dərhal +35 HP bərpa edir.",
			"synergy": "Sığınacaq təchizatı",
		})

	return choices


func get_weapon_summary() -> String:
	var labels: PackedStringArray = PackedStringArray()
	var order: Array[String] = [
		WEAPON_PULSE_CASTER,
		EVO_SOLAR_FOCUS,
		WEAPON_THUNDER_CORE,
		EVO_AURORA_FIELD,
		WEAPON_ORBIT_DISC,
		WEAPON_LIGHT_BEACON,
		WEAPON_GREATSWORD,
	]
	var short_names: Dictionary = {
		WEAPON_PULSE_CASTER: "Pulse",
		EVO_SOLAR_FOCUS: "SOLAR*",
		WEAPON_THUNDER_CORE: "Thunder",
		EVO_AURORA_FIELD: "AURORA*",
		WEAPON_ORBIT_DISC: "Orbit",
		WEAPON_LIGHT_BEACON: "Beacon",
		WEAPON_GREATSWORD: "Cleaver",
	}
	for wid in order:
		if weapons.has(wid):
			labels.append("%s L%d" % [str(short_names[wid]), int(weapons[wid])])
	return " | ".join(labels) if not labels.is_empty() else "Silah yoxdur"


func debug_grant_next() -> String:
	var action_label: String = ""
	match _debug_step:
		0:
			add_or_upgrade_weapon(WEAPON_THUNDER_CORE)
			action_label = "+Thunder Core Lv1"
		1:
			add_or_upgrade_weapon(WEAPON_ORBIT_DISC)
			action_label = "+Orbit Disc Lv1"
		2:
			add_or_upgrade_weapon(WEAPON_LIGHT_BEACON)
			action_label = "+Light Beacon Lv1"
		3:
			add_or_upgrade_weapon(WEAPON_GREATSWORD)
			action_label = "+Iron Cleaver Lv1"
		4:
			if evolve_weapon(EVO_SOLAR_FOCUS):
				action_label = "Evolusiya: Solar Focus!"
			else:
				add_or_upgrade_weapon(WEAPON_PULSE_CASTER)
				action_label = "+PulseCaster"
		5:
			if evolve_weapon(EVO_AURORA_FIELD):
				action_label = "Evolusiya: Aurora Field!"
			else:
				add_or_upgrade_weapon(WEAPON_THUNDER_CORE)
				action_label = "+Thunder Core"
		_:
			var upgraded_any: bool = false
			for wid in weapons.keys():
				if int(weapons[wid]) < MAX_WEAPON_LEVEL:
					add_or_upgrade_weapon(str(wid))
					action_label = "Upgrade %s" % str(wid)
					upgraded_any = true
					break
			if not upgraded_any:
				action_label = "Hamısı MAX Lv%d" % MAX_WEAPON_LEVEL
	_debug_step += 1
	return action_label


# --- PulseCaster ---

func _update_pulse_caster(delta: float) -> void:
	var lvl: int = int(weapons.get(WEAPON_PULSE_CASTER, 0))
	if lvl <= 0:
		return

	_pulse_cd -= delta
	if _pulse_cd > 0.0:
		return

	var target_idx: int = int(_horde.call("find_nearest_enemy", _player.global_position, 16.5))
	if target_idx < 0:
		if not weapons.has(EVO_SOLAR_FOCUS) and _player.has_method("set_manual_aim_direction"):
			_player.call("set_manual_aim_direction", Vector3.ZERO)
		_pulse_cd = 0.12
		return

	var target_pos: Vector3 = _horde.call("get_enemy_position", target_idx)
	var origin: Vector3 = _player.global_position + Vector3(0.0, 0.95, 0.0)
	var dir: Vector3 = target_pos - _player.global_position
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		dir = Vector3.FORWARD
	dir = dir.normalized()

	if _player.has_method("set_manual_aim_direction"):
		_player.call("set_manual_aim_direction", dir)

	var bolt_damage: float = (18.0 + float(lvl - 1) * 6.5) * damage_multiplier
	var burst_count: int = 1 if lvl < 3 else (2 if lvl < 5 else 3)
	var spread_rad: float = 0.11

	for b in range(burst_count):
		var angle_offset: float = 0.0 if burst_count == 1 else (float(b) - float(burst_count - 1) * 0.5) * spread_rad
		var shot_dir: Vector3 = dir.rotated(Vector3.UP, angle_offset)
		_spawn_bolt(origin + shot_dir * 0.55, shot_dir * 22.0, bolt_damage)

	_pulse_cd = maxf(0.14, maxf(0.24, 0.58 - float(lvl - 1) * 0.07) * cooldown_multiplier)
	SoundManager.play_sfx(&"pulse_caster", -3.0, 0.92, 1.08, 2.0, 60)


func _spawn_bolt(origin: Vector3, velocity_vec: Vector3, damage: float) -> void:
	if _bolt_count >= MAX_BOLTS:
		return
	var idx: int = _bolt_count
	_bolt_count += 1
	_bolt_pos[idx] = origin
	_bolt_vel[idx] = velocity_vec
	_bolt_life[idx] = 1.15
	_bolt_damage[idx] = damage


func _update_bolts(delta: float) -> void:
	if _bolt_multimesh == null:
		return

	var dead_indices: Array[int] = []
	var i: int = _bolt_count - 1
	while i >= 0:
		_bolt_life[i] -= delta
		if _bolt_life[i] <= 0.0:
			_swap_remove_bolt(i)
			i -= 1
			continue

		var pos: Vector3 = _bolt_pos[i] + _bolt_vel[i] * delta
		_bolt_pos[i] = pos

		var hit_idx: int = int(_horde.call("find_nearest_enemy", pos, 1.05))
		if hit_idx >= 0:
			var is_crit: bool = _rng.randf() < 0.15
			var dmg: float = _bolt_damage[i] * (1.75 if is_crit else 1.0)
			var kb_dir: Vector3 = _bolt_vel[i].normalized()
			var died: bool = bool(_horde.call("damage_enemy", hit_idx, dmg, kb_dir, 6.2, is_crit, 0.0))
			if died:
				dead_indices.append(hit_idx)
			SoundManager.play_sfx(&"enemy_crit" if is_crit else &"enemy_hit", -5.0, 0.92, 1.08, 2.0, 50)
			_swap_remove_bolt(i)
		i -= 1

	if not dead_indices.is_empty():
		_horde.call("finalize_deaths", dead_indices)

	for k in range(_bolt_count):
		var v: Vector3 = _bolt_vel[k]
		var yaw: float = atan2(-v.x, -v.z)
		_bolt_multimesh.set_instance_transform(k, Transform3D(Basis(Vector3.UP, yaw), _bolt_pos[k]))
	_bolt_multimesh.visible_instance_count = _bolt_count


func _swap_remove_bolt(idx: int) -> void:
	var last: int = _bolt_count - 1
	if idx < last:
		_bolt_pos[idx] = _bolt_pos[last]
		_bolt_vel[idx] = _bolt_vel[last]
		_bolt_life[idx] = _bolt_life[last]
		_bolt_damage[idx] = _bolt_damage[last]
	_bolt_count -= 1


# --- Thunder Core ---

func _update_thunder_core(delta: float) -> void:
	var lvl: int = int(weapons.get(WEAPON_THUNDER_CORE, 0))
	if lvl <= 0:
		return

	_thunder_cd -= delta
	if _thunder_cd > 0.0:
		return

	var first_idx: int = int(_horde.call("find_nearest_enemy", _player.global_position, 14.0))
	if first_idx < 0:
		_thunder_cd = 0.2
		return

	var chain_count: int = 3 + mini(3, lvl - 1)
	var base_dmg: float = (20.0 + float(lvl - 1) * 7.0) * damage_multiplier
	var visited: Array[int] = [first_idx]
	var prev_pos: Vector3 = _player.global_position + Vector3(0.0, 1.15, 0.0)
	var dead_indices: Array[int] = []
	var current_idx: int = first_idx

	for hop in range(chain_count):
		var target_pos: Vector3 = _horde.call("get_enemy_position", current_idx)
		var beam_end: Vector3 = target_pos + Vector3(0.0, 0.95, 0.0)
		_spawn_beam(prev_pos, beam_end, 0.14, Color(0.55, 1.25, 1.85, 0.95), 0.18)

		var kb_dir: Vector3 = (target_pos - prev_pos)
		kb_dir.y = 0.0
		var is_crit: bool = _rng.randf() < 0.18
		var dmg: float = (base_dmg * pow(0.88, float(hop))) * (1.7 if is_crit else 1.0)
		if bool(_horde.call("damage_enemy", current_idx, dmg, kb_dir, 4.5, is_crit, 0.2)):
			dead_indices.append(current_idx)

		prev_pos = beam_end
		var next_candidates: Array[int] = _horde.call("find_enemies_in_radius", target_pos, 6.2, 4, visited)
		if next_candidates.is_empty():
			break
		current_idx = next_candidates[0]
		visited.append(current_idx)

	if not dead_indices.is_empty():
		_horde.call("finalize_deaths", dead_indices)

	GameManager.request_screen_shake(0.16, 0.09)
	SoundManager.play_sfx(&"thunder_core", -2.5, 0.92, 1.08, 2.0, 90)
	_thunder_cd = maxf(0.45, maxf(0.85, 1.75 - float(lvl - 1) * 0.18) * cooldown_multiplier)


# --- Orbit Disc ---

func _update_orbit_disc(delta: float) -> void:
	if _disc_multimesh == null:
		return
	var lvl: int = int(weapons.get(WEAPON_ORBIT_DISC, 0))
	if lvl <= 0:
		_disc_multimesh.visible_instance_count = 0
		return

	var disc_count: int = mini(MAX_DISCS, 2 + int(lvl / 2))
	var orbit_radius: float = 2.65 + float(lvl - 1) * 0.18
	var orbit_speed: float = 3.2 + float(lvl - 1) * 0.35
	_orbit_angle += orbit_speed * delta
	_orbit_hit_cd -= delta
	var deal_hit: bool = _orbit_hit_cd <= 0.0
	if deal_hit:
		_orbit_hit_cd = 0.22

	var player_pos: Vector3 = _player.global_position
	var dmg: float = (14.0 + float(lvl - 1) * 5.0) * damage_multiplier
	var any_hit: bool = false

	for d in range(disc_count):
		var angle: float = _orbit_angle + (TAU * float(d) / float(disc_count))
		var disc_pos: Vector3 = Vector3(
			player_pos.x + cos(angle) * orbit_radius,
			0.95,
			player_pos.z + sin(angle) * orbit_radius
		)
		var basis: Basis = Basis(Vector3.UP, _orbit_angle * 4.5)
		_disc_multimesh.set_instance_transform(d, Transform3D(basis, disc_pos))

		if deal_hit:
			var hits: int = int(_horde.call("damage_in_radius", disc_pos, 1.05, dmg, 7.5, false, 0.12))
			if hits > 0:
				any_hit = true

	_disc_multimesh.visible_instance_count = disc_count
	if any_hit:
		SoundManager.play_sfx(&"orbit_disc", -4.0, 0.92, 1.08, 2.0, 110)


# --- Light Beacon ---

func _update_light_beacon(delta: float) -> void:
	var lvl: int = int(weapons.get(WEAPON_LIGHT_BEACON, 0))
	if lvl > 0:
		_beacon_cd -= delta
		if _beacon_cd <= 0.0:
			_deploy_light_beacon(lvl)
			_beacon_cd = maxf(1.8, maxf(3.2, 5.4 - float(lvl - 1) * 0.45) * cooldown_multiplier)

	for i in range(MAX_BEACONS):
		if _beacon_active[i] == 0:
			continue
		_beacon_life[i] -= delta
		if _beacon_life[i] <= 0.0:
			_beacon_active[i] = 0
			_beacon_nodes[i].visible = false
			continue

		_beacon_lights[i].light_energy = 2.6 + sin(_beacon_life[i] * 5.0) * 0.35
		_beacon_tick[i] -= delta
		if _beacon_tick[i] <= 0.0:
			_beacon_tick[i] = 0.65
			_horde.call("damage_in_radius", _beacon_pos[i], _beacon_radius[i], _beacon_damage[i], 2.5, false, 0.1)


func _deploy_light_beacon(lvl: int) -> void:
	var slot: int = -1
	var lowest_life: float = 9999.0
	var fallback_slot: int = 0
	for i in range(MAX_BEACONS):
		if _beacon_active[i] == 0:
			slot = i
			break
		if _beacon_life[i] < lowest_life:
			lowest_life = _beacon_life[i]
			fallback_slot = i
	if slot < 0:
		slot = fallback_slot

	var aim: Vector3 = Vector3.FORWARD
	if _player.has_method("get_aim_direction"):
		aim = _player.call("get_aim_direction")
	var drop_pos: Vector3 = _player.global_position + aim * 1.6
	drop_pos.x = clampf(drop_pos.x, -arena_half_size, arena_half_size)
	drop_pos.z = clampf(drop_pos.z, -arena_half_size, arena_half_size)
	drop_pos.y = 0.0

	var radius: float = 5.2 + float(lvl - 1) * 0.45
	_beacon_active[slot] = 1
	_beacon_pos[slot] = drop_pos
	_beacon_life[slot] = 8.5 + float(lvl - 1) * 1.0
	_beacon_tick[slot] = 0.25
	_beacon_radius[slot] = radius
	_beacon_damage[slot] = (12.0 + float(lvl - 1) * 4.5) * damage_multiplier

	_beacon_nodes[slot].global_position = drop_pos
	_beacon_nodes[slot].visible = true
	_beacon_lights[slot].omni_range = radius + 2.5
	_beacon_rings[slot].scale = Vector3(radius, 1.0, radius)
	SoundManager.play_sfx(&"light_beacon", -2.5, 0.95, 1.05, 1.5, 220)


# --- Iron Cleaver (Berserk-inspired Heavy Greatsword, 140° arc) ---

func _update_greatsword(delta: float) -> void:
	if _cleaver_pivot != null and _cleaver_swing_time > 0.0:
		_cleaver_swing_time = maxf(0.0, _cleaver_swing_time - delta)
		var t: float = 1.0 - (_cleaver_swing_time / _cleaver_swing_duration)
		var half_arc: float = deg_to_rad(70.0)
		var swing_angle: float = lerpf(-half_arc, half_arc, 1.0 - pow(1.0 - t, 2.2))
		_cleaver_pivot.global_position = _player.global_position + Vector3(0.0, 1.0, 0.0)
		_cleaver_pivot.rotation.y = _cleaver_base_yaw + swing_angle
		if _cleaver_trail_mat != null:
			var col: Color = _cleaver_trail_mat.albedo_color
			col.a = lerpf(0.75, 0.0, t)
			_cleaver_trail_mat.albedo_color = col
		if _cleaver_swing_time <= 0.0:
			_cleaver_pivot.visible = false

	var lvl: int = int(weapons.get(WEAPON_GREATSWORD, 0))
	if lvl <= 0:
		return

	_cleaver_cd -= delta
	if _cleaver_cd > 0.0:
		return

	var reach: float = 4.4 + float(lvl - 1) * 0.35
	var target_idx: int = int(_horde.call("find_nearest_enemy", _player.global_position, reach + 2.2))
	if target_idx < 0:
		_cleaver_cd = 0.16
		return

	var target_pos: Vector3 = _horde.call("get_enemy_position", target_idx)
	var dir: Vector3 = target_pos - _player.global_position
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		dir = Vector3.FORWARD
	dir = dir.normalized()

	if _player.has_method("set_manual_aim_direction"):
		_player.call("set_manual_aim_direction", dir)

	_cleaver_base_yaw = atan2(-dir.x, -dir.z)
	_cleaver_reach = reach
	_cleaver_swing_time = _cleaver_swing_duration
	if _cleaver_pivot != null:
		_cleaver_pivot.global_position = _player.global_position + Vector3(0.0, 1.0, 0.0)
		_cleaver_pivot.rotation.y = _cleaver_base_yaw - deg_to_rad(70.0)
		_cleaver_pivot.scale = Vector3(1.0, 1.0, reach / 4.4)
		_cleaver_pivot.visible = true

	var dmg: float = (65.0 + float(lvl - 1) * 15.0) * damage_multiplier
	var crit_chance: float = 0.22 + float(lvl - 1) * 0.04
	var result: Dictionary = _horde.call("damage_arc", _player.global_position, dir, reach, 140.0, dmg, 17.5, crit_chance)
	var hits: int = int(result.get("hits", 0))

	if hits > 0:
		GameManager.trigger_hitstop(0.045)
		GameManager.request_screen_shake(0.52, 0.22)
	else:
		GameManager.request_screen_shake(0.22, 0.12)

	SoundManager.play_sfx(&"greatsword", -1.0, 0.88, 1.02, 2.0, 120)
	_cleaver_cd = maxf(0.62, maxf(1.05, 1.65 - float(lvl - 1) * 0.14) * cooldown_multiplier)


# --- Evolution 1: Solar Focus (pulse_caster + light_beacon) ---

func _update_solar_focus(delta: float) -> void:
	var lvl: int = int(weapons.get(EVO_SOLAR_FOCUS, 0))
	if lvl <= 0:
		return

	_solar_cd -= delta
	if _solar_cd > 0.0:
		return

	var target_idx: int = int(_horde.call("find_nearest_enemy", _player.global_position, 19.0))
	if target_idx < 0:
		if _player.has_method("set_manual_aim_direction"):
			_player.call("set_manual_aim_direction", Vector3.ZERO)
		_solar_cd = 0.16
		return

	var target_pos: Vector3 = _horde.call("get_enemy_position", target_idx)
	var dir: Vector3 = target_pos - _player.global_position
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		dir = Vector3.FORWARD
	dir = dir.normalized()

	if _player.has_method("set_manual_aim_direction"):
		_player.call("set_manual_aim_direction", dir)

	var beam_len: float = 19.0
	var start_pos: Vector3 = _player.global_position + Vector3(0.0, 0.98, 0.0) + dir * 0.6
	var end_pos: Vector3 = start_pos + dir * beam_len
	_spawn_beam(start_pos, end_pos, 0.42, Color(1.9, 1.55, 0.55, 0.96), 0.24)

	var dmg: float = (52.0 + float(lvl - 1) * 14.0) * damage_multiplier
	var result: Dictionary = _horde.call("damage_line", _player.global_position, dir, beam_len, 0.88, dmg, 10.5, 0.45)
	var hits: int = int(result.get("hits", 0))
	var crits: int = int(result.get("crits", 0))

	if hits > 0:
		if crits > 0 or hits >= 3:
			GameManager.trigger_hitstop(0.025)
		GameManager.request_screen_shake(0.28, 0.14)
	else:
		GameManager.request_screen_shake(0.14, 0.09)

	SoundManager.play_sfx(&"solar_focus", -1.5, 0.94, 1.06, 1.5, 140)
	_solar_cd = maxf(0.32, maxf(0.55, 0.95 - float(lvl - 1) * 0.08) * cooldown_multiplier)


# --- Evolution 2: Aurora Field (thunder_core + light_beacon) ---

func _update_aurora_field(delta: float) -> void:
	var lvl: int = int(weapons.get(EVO_AURORA_FIELD, 0))
	if lvl <= 0:
		return

	_aurora_cd -= delta
	if _aurora_cd > 0.0:
		return

	var origins: PackedVector3Array = get_active_beacon_positions()
	var radii: PackedFloat32Array = PackedFloat32Array()
	if not origins.is_empty():
		for i in range(MAX_BEACONS):
			if _beacon_active[i] == 1:
				radii.append(_beacon_radius[i])
	else:
		origins.append(_player.global_position)
		radii.append(7.0)

	var dmg: float = (34.0 + float(lvl - 1) * 10.0) * damage_multiplier
	var total_hits: int = 0
	var dead_indices: Array[int] = []

	for b in range(origins.size()):
		var origin: Vector3 = origins[b]
		var r: float = radii[b]
		var victims: Array[int] = _horde.call("find_enemies_in_radius", origin, r, 10)
		if victims.is_empty():
			continue
		var core_top: Vector3 = origin + Vector3(0.0, 1.35, 0.0)
		for v_idx in victims:
			var v_pos: Vector3 = _horde.call("get_enemy_position", v_idx)
			_spawn_beam(core_top, v_pos + Vector3(0.0, 0.9, 0.0), 0.16, Color(0.42, 1.85, 1.45, 0.95), 0.22)
			var is_crit: bool = _rng.randf() < 0.28
			var final_dmg: float = dmg * (1.75 if is_crit else 1.0)
			var kb_dir: Vector3 = v_pos - origin
			if bool(_horde.call("damage_enemy", v_idx, final_dmg, kb_dir, 6.0, is_crit, 0.25)):
				dead_indices.append(v_idx)
			total_hits += 1

	if total_hits > 0:
		if not dead_indices.is_empty():
			_horde.call("finalize_deaths", dead_indices)
		if total_hits >= 4:
			GameManager.trigger_hitstop(0.025)
		GameManager.request_screen_shake(0.24, 0.15)
		SoundManager.play_sfx(&"aurora_field", -1.5, 0.94, 1.06, 1.5, 160)

	_aurora_cd = maxf(0.55, maxf(0.95, 1.7 - float(lvl - 1) * 0.16) * cooldown_multiplier)


# --- Beam FX Pool ---

func _spawn_beam(from_pos: Vector3, to_pos: Vector3, thickness: float, color: Color, life: float) -> void:
	var diff: Vector3 = to_pos - from_pos
	var dist: float = diff.length()
	if dist < 0.05:
		return

	var slot: int = _beam_cursor
	_beam_cursor = (_beam_cursor + 1) % MAX_BEAMS

	var node: MeshInstance3D = _beam_nodes[slot]
	node.global_position = (from_pos + to_pos) * 0.5
	var dir_norm: Vector3 = diff / dist
	if absf(dir_norm.y) < 0.99:
		node.look_at(to_pos, Vector3.UP)
	node.scale = Vector3(thickness, thickness, dist)
	node.visible = true

	_beam_base_colors[slot] = color
	_beam_mats[slot].albedo_color = color
	_beam_ages[slot] = 0.0
	_beam_lifetimes[slot] = life


func _update_beams(delta: float) -> void:
	for i in range(MAX_BEAMS):
		if not _beam_nodes[i].visible:
			continue
		_beam_ages[i] += delta
		var life: float = _beam_lifetimes[i]
		if _beam_ages[i] >= life:
			_beam_nodes[i].visible = false
			continue
		var alpha_scale: float = clampf(1.0 - (_beam_ages[i] / life), 0.0, 1.0)
		var col: Color = _beam_base_colors[i]
		col.a *= alpha_scale
		_beam_mats[i].albedo_color = col


# --- Initialization ---

func _allocate_pools() -> void:
	_bolt_pos.resize(MAX_BOLTS)
	_bolt_vel.resize(MAX_BOLTS)
	_bolt_life.resize(MAX_BOLTS)
	_bolt_damage.resize(MAX_BOLTS)

	_beacon_active.resize(MAX_BEACONS)
	_beacon_pos.resize(MAX_BEACONS)
	_beacon_life.resize(MAX_BEACONS)
	_beacon_tick.resize(MAX_BEACONS)
	_beacon_radius.resize(MAX_BEACONS)
	_beacon_damage.resize(MAX_BEACONS)

	_beam_ages.resize(MAX_BEAMS)
	_beam_lifetimes.resize(MAX_BEAMS)
	_beam_base_colors.resize(MAX_BEAMS)


func _init_bolt_multimesh() -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(0.18, 0.14, 0.78)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 1.45, 1.85, 1.0)
	mesh.material = mat

	_bolt_multimesh = MultiMesh.new()
	_bolt_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_bolt_multimesh.mesh = mesh
	_bolt_multimesh.instance_count = MAX_BOLTS
	_bolt_multimesh.visible_instance_count = 0

	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = "PulseBolts"
	inst.multimesh = _bolt_multimesh
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


func _init_disc_multimesh() -> void:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.44
	mesh.bottom_radius = 0.44
	mesh.height = 0.08
	mesh.radial_segments = 16
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.05, 0.72, 1.85, 1.0)
	mesh.material = mat

	_disc_multimesh = MultiMesh.new()
	_disc_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_disc_multimesh.mesh = mesh
	_disc_multimesh.instance_count = MAX_DISCS
	_disc_multimesh.visible_instance_count = 0

	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = "OrbitDiscs"
	inst.multimesh = _disc_multimesh
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


func _init_beacon_pool() -> void:
	var core_mesh: CylinderMesh = CylinderMesh.new()
	core_mesh.top_radius = 0.22
	core_mesh.bottom_radius = 0.28
	core_mesh.height = 1.5
	core_mesh.radial_segments = 12
	var core_mat: StandardMaterial3D = StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.35, 1.48, 0.85, 1.0)
	core_mesh.material = core_mat

	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.96
	ring_mesh.outer_radius = 1.0
	ring_mesh.rings = 40
	ring_mesh.ring_segments = 8
	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.25, 1.4, 0.65, 0.42)
	ring_mesh.material = ring_mat

	for i in range(MAX_BEACONS):
		var root: Node3D = Node3D.new()
		root.name = "LightBeacon_%d" % i
		root.visible = false

		var core: MeshInstance3D = MeshInstance3D.new()
		core.mesh = core_mesh
		core.position = Vector3(0.0, 0.75, 0.0)
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(core)

		var ring: MeshInstance3D = MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.position = Vector3(0.0, 0.06, 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)

		var light: OmniLight3D = OmniLight3D.new()
		light.position = Vector3(0.0, 2.0, 0.0)
		light.light_color = Color(0.95, 0.98, 0.68)
		light.light_energy = 2.8
		light.omni_range = 7.5
		light.shadow_enabled = false
		root.add_child(light)

		add_child(root)
		_beacon_nodes.append(root)
		_beacon_lights.append(light)
		_beacon_rings.append(ring)


func _init_beam_pool() -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(1.0, 1.0, 1.0)

	for i in range(MAX_BEAMS):
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)

		var node: MeshInstance3D = MeshInstance3D.new()
		node.name = "BeamFX_%02d" % i
		node.mesh = mesh
		node.material_override = mat
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

		_beam_nodes.append(node)
		_beam_mats.append(mat)
		_beam_ages[i] = 1.0
		_beam_lifetimes[i] = 0.2
		_beam_base_colors[i] = Color.WHITE


func _init_cleaver_rig() -> void:
	_cleaver_pivot = Node3D.new()
	_cleaver_pivot.name = "IronCleaverRig"
	_cleaver_pivot.visible = false
	add_child(_cleaver_pivot)

	var iron_mat: StandardMaterial3D = StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.18, 0.19, 0.22)
	iron_mat.metallic = 0.82
	iron_mat.roughness = 0.42

	var edge_mat: StandardMaterial3D = StandardMaterial3D.new()
	edge_mat.albedo_color = Color(0.84, 0.86, 0.9)
	edge_mat.metallic = 0.95
	edge_mat.roughness = 0.24

	var blade: MeshInstance3D = MeshInstance3D.new()
	var blade_box: BoxMesh = BoxMesh.new()
	blade_box.size = Vector3(0.46, 0.11, 3.6)
	blade.mesh = blade_box
	blade.position = Vector3(0.0, 0.0, -2.5)
	blade.material_override = iron_mat
	blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cleaver_pivot.add_child(blade)

	var edge: MeshInstance3D = MeshInstance3D.new()
	var edge_box: BoxMesh = BoxMesh.new()
	edge_box.size = Vector3(0.12, 0.08, 3.7)
	edge.mesh = edge_box
	edge.position = Vector3(0.24, 0.0, -2.52)
	edge.material_override = edge_mat
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cleaver_pivot.add_child(edge)

	var guard: MeshInstance3D = MeshInstance3D.new()
	var guard_box: BoxMesh = BoxMesh.new()
	guard_box.size = Vector3(0.95, 0.18, 0.22)
	guard.mesh = guard_box
	guard.position = Vector3(0.0, 0.0, -0.68)
	guard.material_override = iron_mat
	guard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cleaver_pivot.add_child(guard)

	var hilt: MeshInstance3D = MeshInstance3D.new()
	var hilt_box: BoxMesh = BoxMesh.new()
	hilt_box.size = Vector3(0.14, 0.14, 0.72)
	hilt.mesh = hilt_box
	hilt.position = Vector3(0.0, 0.0, -0.3)
	hilt.material_override = iron_mat
	hilt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cleaver_pivot.add_child(hilt)

	_cleaver_trail_mat = StandardMaterial3D.new()
	_cleaver_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cleaver_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cleaver_trail_mat.albedo_color = Color(1.5, 1.1, 0.45, 0.68)

	var trail: MeshInstance3D = MeshInstance3D.new()
	var trail_box: BoxMesh = BoxMesh.new()
	trail_box.size = Vector3(1.15, 0.04, 3.8)
	trail.mesh = trail_box
	trail.position = Vector3(-0.32, 0.0, -2.55)
	trail.material_override = _cleaver_trail_mat
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cleaver_pivot.add_child(trail)
