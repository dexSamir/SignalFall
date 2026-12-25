extends Node3D
## Data-oriented enemy horde manager for mobile (30-60 FPS with hundreds of enemies).
## 5 archetypes: Walker (human), Hound (fast low zombie dog), Stalker (mutant cat/hunter with leap),
## Sporeback (explodes in a toxic AoE on death), and Colossus (giant tank).

signal enemy_killed(world_pos: Vector3, enemy_type: int, xp_value: int)
signal kill_count_changed(kills: int)

enum EnemyType {
	WALKER = 0,    # Human zombie: steady swarm, balanced stats.
	HOUND = 1,     # Zombie dog: fast, low elongated silhouette.
	STALKER = 2,   # Mutant hunter/cat: telegraphed leap attack.
	SPOREBACK = 3, # Original toxic mutant: explodes in AoE on death.
	COLOSSUS = 4,  # Giant tank: high HP, heavy knockback + hitstop.
}

const ARCHETYPE_COUNT: int = 5
const MAX_ENEMIES: int = 320
const MAX_SPORE_FX: int = 10
const GRID_CELL_SIZE: float = 2.5
const GRID_DIM: int = 24 # 24 * 2.5 = 60m span covering [-30, +30]
const GRID_ORIGIN: float = -30.0
const GRID_CELL_COUNT: int = GRID_DIM * GRID_DIM
const MAX_SEPARATION_CHECKS: int = 10
const FLASH_DURATION_SEC: float = 0.11
const SPORE_EXPLOSION_RADIUS: float = 4.2

@export var arena_half_size: float = 27.2
@export var wave_duration_sec: float = 25.0
@export var spawn_min_dist: float = 15.0
@export var spawn_max_dist: float = 22.0
@export var player_radius: float = 0.45

var kill_count: int = 0

var _player: Node3D = null
var _level: Node3D = null
var _damage_numbers: Node3D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Archetype stats indexed by EnemyType (Walker, Hound, Stalker, Sporeback, Colossus).
var _base_hp: PackedFloat32Array = PackedFloat32Array([40.0, 28.0, 44.0, 62.0, 240.0])
var _base_speed: PackedFloat32Array = PackedFloat32Array([2.85, 5.55, 4.05, 2.45, 1.9])
var _base_radius: PackedFloat32Array = PackedFloat32Array([0.48, 0.46, 0.50, 0.62, 1.05])
var _base_damage: PackedFloat32Array = PackedFloat32Array([9.0, 13.0, 17.0, 12.0, 34.0])
var _base_xp: PackedInt32Array = PackedInt32Array([10, 14, 20, 24, 55])
var _base_colors: Array[Color] = [
	Color(0.52, 0.56, 0.46, 1.0), # Walker: weathered olive-grey
	Color(0.48, 0.24, 0.18, 1.0), # Hound: feral rust-brown
	Color(0.24, 0.22, 0.36, 1.0), # Stalker: dark slate-indigo predator
	Color(0.54, 0.84, 0.22, 1.0), # Sporeback: toxic lime mutant
	Color(0.28, 0.29, 0.31, 1.0), # Colossus: heavy dark iron
]
var _killer_names: PackedStringArray = PackedStringArray(["walker", "hound", "stalker", "sporeback", "colossus"])

# Data-oriented enemy arrays (indices 0.._count - 1 are active).
var _count: int = 0
var _types: PackedInt32Array = PackedInt32Array()
var _pos_x: PackedFloat32Array = PackedFloat32Array()
var _pos_z: PackedFloat32Array = PackedFloat32Array()
var _vel_x: PackedFloat32Array = PackedFloat32Array()
var _vel_z: PackedFloat32Array = PackedFloat32Array()
var _yaw: PackedFloat32Array = PackedFloat32Array()
var _hp: PackedFloat32Array = PackedFloat32Array()
var _flash_timer: PackedFloat32Array = PackedFloat32Array()
var _blind_timer: PackedFloat32Array = PackedFloat32Array()
var _attack_cd: PackedFloat32Array = PackedFloat32Array()
var _wobble_phase: PackedFloat32Array = PackedFloat32Array()
# Stalker leap timers & direction.
var _leap_cd: PackedFloat32Array = PackedFloat32Array()
var _leap_windup: PackedFloat32Array = PackedFloat32Array()
var _leap_active: PackedFloat32Array = PackedFloat32Array()
var _leap_dir_x: PackedFloat32Array = PackedFloat32Array()
var _leap_dir_z: PackedFloat32Array = PackedFloat32Array()

# Flat linked-list spatial hash grid (zero per-frame heap allocations).
var _grid_head: PackedInt32Array = PackedInt32Array()
var _grid_next: PackedInt32Array = PackedInt32Array()

# MultiMesh renderers (1 per archetype + 1 shared contact blob-shadow pass).
var _archetype_meshes: Array[MultiMesh] = []
var _shadow_multimesh: MultiMesh = null

# Pooled Sporeback explosion rings.
var _spore_nodes: Array[MeshInstance3D] = []
var _spore_mats: Array[StandardMaterial3D] = []
var _spore_ages: PackedFloat32Array = PackedFloat32Array()
var _spore_cursor: int = 0

var _spawn_timer: float = 0.0
var _sim_time: float = 0.0


func _ready() -> void:
	_rng.randomize()
	_allocate_arrays()
	_init_multimeshes()
	_init_spore_fx_pool()


func setup(player: Node3D, level: Node3D, damage_numbers: Node3D) -> void:
	_player = player
	_level = level
	_damage_numbers = damage_numbers
	_count = 0
	kill_count = 0
	_spawn_timer = 0.6
	for i in range(MAX_SPORE_FX):
		_spore_nodes[i].visible = false
	_sync_multimeshes()
	kill_count_changed.emit(kill_count)


func _physics_process(delta: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if not is_instance_valid(_player):
		return

	_sim_time += delta
	_update_spore_fx(delta)
	_update_wave_and_spawning(delta)
	_rebuild_spatial_grid()
	_step_enemies(delta)
	_sync_multimeshes()


func get_active_count() -> int:
	return _count


func get_kill_count() -> int:
	return kill_count


func get_enemy_position(index: int) -> Vector3:
	if index < 0 or index >= _count:
		return Vector3.ZERO
	return Vector3(_pos_x[index], 0.0, _pos_z[index])


func get_enemy_radius(index: int) -> float:
	if index < 0 or index >= _count:
		return 0.48
	return _base_radius[_types[index]]


func finalize_deaths(dead_indices: Array[int]) -> void:
	_resolve_deaths(dead_indices)


func find_nearest_enemy(origin: Vector3, max_range: float = 999.0) -> int:
	var best_idx: int = -1
	var best_sq: float = max_range * max_range
	for i in range(_count):
		var dx: float = _pos_x[i] - origin.x
		var dz: float = _pos_z[i] - origin.z
		var d_sq: float = dx * dx + dz * dz
		if d_sq < best_sq:
			best_sq = d_sq
			best_idx = i
	return best_idx


func find_enemies_in_radius(
	origin: Vector3,
	radius: float,
	max_results: int = 16,
	exclude_indices: Array[int] = []
) -> Array[int]:
	var results: Array[int] = []
	if _count == 0 or radius <= 0.0 or max_results <= 0:
		return results

	_rebuild_spatial_grid()
	var min_cx: int = _coord_to_cell(origin.x - radius)
	var max_cx: int = _coord_to_cell(origin.x + radius)
	var min_cz: int = _coord_to_cell(origin.z - radius)
	var max_cz: int = _coord_to_cell(origin.z + radius)
	var r_sq: float = radius * radius

	for cz in range(min_cz, max_cz + 1):
		var row_offset: int = cz * GRID_DIM
		for cx in range(min_cx, max_cx + 1):
			var idx: int = _grid_head[row_offset + cx]
			while idx != -1:
				if _hp[idx] > 0.0 and not exclude_indices.has(idx):
					var dx: float = _pos_x[idx] - origin.x
					var dz: float = _pos_z[idx] - origin.z
					if (dx * dx + dz * dz) <= r_sq:
						results.append(idx)
						if results.size() >= max_results:
							return results
				idx = _grid_next[idx]

	return results


func spawn_enemy(enemy_type: EnemyType, world_pos: Vector3) -> int:
	if _count >= MAX_ENEMIES:
		return -1

	var idx: int = _count
	_count += 1
	var wave_hp_scale: float = 1.0 + maxf(0.0, float(GameManager.current_wave - 1)) * 0.14

	_types[idx] = enemy_type
	_pos_x[idx] = clampf(world_pos.x, -arena_half_size, arena_half_size)
	_pos_z[idx] = clampf(world_pos.z, -arena_half_size, arena_half_size)
	_vel_x[idx] = 0.0
	_vel_z[idx] = 0.0
	_yaw[idx] = _rng.randf_range(-PI, PI)
	_hp[idx] = _base_hp[enemy_type] * wave_hp_scale
	_flash_timer[idx] = 0.0
	_blind_timer[idx] = 0.0
	_attack_cd[idx] = 0.0
	_wobble_phase[idx] = _rng.randf_range(0.0, TAU)
	_leap_cd[idx] = _rng.randf_range(1.2, 2.6)
	_leap_windup[idx] = 0.0
	_leap_active[idx] = 0.0
	_leap_dir_x[idx] = 0.0
	_leap_dir_z[idx] = 0.0
	return idx


func damage_enemy(
	idx: int,
	amount: float,
	knockback_dir: Vector3,
	knockback_force: float,
	is_crit: bool = false,
	blind_sec: float = 0.0
) -> bool:
	if idx < 0 or idx >= _count or _hp[idx] <= 0.0:
		return false

	_hp[idx] -= amount
	_flash_timer[idx] = FLASH_DURATION_SEC
	if blind_sec > 0.0:
		_blind_timer[idx] = maxf(_blind_timer[idx], blind_sec)

	var resistance: float = 0.28 if _types[idx] == EnemyType.COLOSSUS else 1.0
	var kb_len_sq: float = knockback_dir.x * knockback_dir.x + knockback_dir.z * knockback_dir.z
	if kb_len_sq > 0.0001 and knockback_force > 0.0:
		var inv_len: float = 1.0 / sqrt(kb_len_sq)
		_vel_x[idx] += knockback_dir.x * inv_len * knockback_force * resistance
		_vel_z[idx] += knockback_dir.z * inv_len * knockback_force * resistance

	if _damage_numbers != null and _damage_numbers.has_method("spawn_number"):
		_damage_numbers.call("spawn_number", Vector3(_pos_x[idx], 0.0, _pos_z[idx]), amount, is_crit)

	return _hp[idx] <= 0.0


func damage_arc(
	origin: Vector3,
	dir: Vector3,
	reach: float,
	arc_degrees: float,
	amount: float,
	knockback_force: float,
	crit_chance: float = 0.0
) -> Dictionary:
	var summary: Dictionary = {"hits": 0, "crits": 0}
	if _count == 0 or reach <= 0.0:
		return summary

	var flat_dir: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat_dir.length_squared() < 0.0001:
		flat_dir = Vector3.FORWARD
	else:
		flat_dir = flat_dir.normalized()

	var cos_half_arc: float = cos(deg_to_rad(arc_degrees * 0.5))
	var dead_indices: Array[int] = []
	var hits: int = 0
	var crits: int = 0

	for i in range(_count):
		if _hp[i] <= 0.0:
			continue
		var dx: float = _pos_x[i] - origin.x
		var dz: float = _pos_z[i] - origin.z
		var max_r: float = reach + _base_radius[_types[i]]
		var d_sq: float = dx * dx + dz * dz
		if d_sq > max_r * max_r:
			continue

		var dist: float = sqrt(maxf(0.0001, d_sq))
		var ndx: float = dx / dist
		var ndz: float = dz / dist
		if d_sq > 0.64 and (ndx * flat_dir.x + ndz * flat_dir.z) < cos_half_arc:
			continue

		var is_crit: bool = crit_chance > 0.0 and _rng.randf() < crit_chance
		var dmg: float = amount * 1.8 if is_crit else amount
		if damage_enemy(i, dmg, Vector3(ndx, 0.0, ndz), knockback_force, is_crit, 0.16):
			dead_indices.append(i)
		hits += 1
		if is_crit:
			crits += 1

	if hits > 0:
		SoundManager.play_sfx(&"enemy_crit" if crits > 0 else &"enemy_hit", -2.0, 0.9, 1.06, 2.0, 45)
		_resolve_deaths(dead_indices)

	summary["hits"] = hits
	summary["crits"] = crits
	return summary


func damage_line(
	origin: Vector3,
	dir: Vector3,
	length: float,
	half_width: float,
	amount: float,
	knockback_force: float,
	crit_chance: float = 0.0
) -> Dictionary:
	var summary: Dictionary = {"hits": 0, "crits": 0}
	if _count == 0 or length <= 0.0:
		return summary

	var flat_dir: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat_dir.length_squared() < 0.0001:
		return summary
	flat_dir = flat_dir.normalized()

	var dead_indices: Array[int] = []
	var hits: int = 0
	var crits: int = 0

	for i in range(_count):
		if _hp[i] <= 0.0:
			continue
		var rx: float = _pos_x[i] - origin.x
		var rz: float = _pos_z[i] - origin.z
		var proj: float = rx * flat_dir.x + rz * flat_dir.z
		if proj < -0.5 or proj > length:
			continue
		var perp: float = absf(rx * -flat_dir.z + rz * flat_dir.x)
		if perp > half_width + _base_radius[_types[i]]:
			continue

		var is_crit: bool = crit_chance > 0.0 and _rng.randf() < crit_chance
		var dmg: float = amount * 1.8 if is_crit else amount
		if damage_enemy(i, dmg, flat_dir, knockback_force, is_crit):
			dead_indices.append(i)
		hits += 1
		if is_crit:
			crits += 1

	if hits > 0:
		SoundManager.play_sfx(&"enemy_crit" if crits > 0 else &"enemy_hit", -2.5, 0.92, 1.08, 2.0, 50)
		_resolve_deaths(dead_indices)

	summary["hits"] = hits
	summary["crits"] = crits
	return summary


func apply_flash_burst(
	origin: Vector3,
	radius: float,
	damage: float = 22.0,
	knockback_force: float = 15.0,
	blind_sec: float = 1.4
) -> int:
	if _count == 0 or radius <= 0.0:
		return 0

	_rebuild_spatial_grid()

	var min_cx: int = _coord_to_cell(origin.x - radius)
	var max_cx: int = _coord_to_cell(origin.x + radius)
	var min_cz: int = _coord_to_cell(origin.z - radius)
	var max_cz: int = _coord_to_cell(origin.z + radius)
	var r_sq: float = radius * radius
	var crit_r_sq: float = (radius * 0.5) * (radius * 0.5)

	var hit_count: int = 0
	var crit_hit: bool = false
	var dead_indices: Array[int] = []

	for cz in range(min_cz, max_cz + 1):
		var row_offset: int = cz * GRID_DIM
		for cx in range(min_cx, max_cx + 1):
			var idx: int = _grid_head[row_offset + cx]
			while idx != -1:
				var dx: float = _pos_x[idx] - origin.x
				var dz: float = _pos_z[idx] - origin.z
				var d_sq: float = dx * dx + dz * dz
				if d_sq <= r_sq:
					var is_crit: bool = d_sq <= crit_r_sq
					var dmg: float = damage * 1.75 if is_crit else damage
					var kb_dir: Vector3 = Vector3(dx, 0.0, dz)
					if d_sq < 0.01:
						kb_dir = Vector3.FORWARD
					var died: bool = damage_enemy(idx, dmg, kb_dir, knockback_force, is_crit, blind_sec)
					hit_count += 1
					if is_crit:
						crit_hit = true
					if died:
						dead_indices.append(idx)
				idx = _grid_next[idx]

	if hit_count > 0:
		GameManager.trigger_hitstop(0.025)
		SoundManager.play_sfx(&"enemy_crit" if crit_hit else &"enemy_hit", -2.0, 0.92, 1.08, 2.0, 55)
		_resolve_deaths(dead_indices)

	return hit_count


func damage_in_radius(
	origin: Vector3,
	radius: float,
	amount: float,
	knockback_force: float,
	is_crit: bool = false,
	crit_chance: float = 0.0
) -> int:
	if _count == 0 or radius <= 0.0:
		return 0

	_rebuild_spatial_grid()

	var min_cx: int = _coord_to_cell(origin.x - radius)
	var max_cx: int = _coord_to_cell(origin.x + radius)
	var min_cz: int = _coord_to_cell(origin.z - radius)
	var max_cz: int = _coord_to_cell(origin.z + radius)
	var r_sq: float = radius * radius

	var hit_count: int = 0
	var any_crit: bool = is_crit
	var dead_indices: Array[int] = []

	for cz in range(min_cz, max_cz + 1):
		var row_offset: int = cz * GRID_DIM
		for cx in range(min_cx, max_cx + 1):
			var idx: int = _grid_head[row_offset + cx]
			while idx != -1:
				var dx: float = _pos_x[idx] - origin.x
				var dz: float = _pos_z[idx] - origin.z
				var d_sq: float = dx * dx + dz * dz
				if d_sq <= r_sq:
					var kb_dir: Vector3 = Vector3(dx, 0.0, dz)
					if d_sq < 0.01:
						kb_dir = Vector3.FORWARD
					var hit_crit: bool = is_crit or (crit_chance > 0.0 and _rng.randf() < crit_chance)
					var dmg: float = amount * 1.75 if (hit_crit and not is_crit) else amount
					if hit_crit:
						any_crit = true
					if damage_enemy(idx, dmg, kb_dir, knockback_force, hit_crit):
						dead_indices.append(idx)
					hit_count += 1
				idx = _grid_next[idx]

	if hit_count > 0:
		SoundManager.play_sfx(&"enemy_crit" if any_crit else &"enemy_hit", -3.0, 0.92, 1.08, 2.0, 50)
		_resolve_deaths(dead_indices)

	return hit_count


func _update_wave_and_spawning(delta: float) -> void:
	var target_wave: int = 1 + int(GameManager.run_time_sec / maxf(5.0, wave_duration_sec))
	if target_wave > GameManager.current_wave:
		GameManager.advance_wave(target_wave)

	var wave: int = GameManager.current_wave
	var target_population: int = mini(MAX_ENEMIES, 20 + (wave - 1) * 14)
	var spawn_interval: float = maxf(0.28, 1.3 - float(wave - 1) * 0.13)

	_spawn_timer -= delta
	if _spawn_timer > 0.0 or _count >= target_population:
		return

	_spawn_timer = spawn_interval
	var batch_size: int = mini(target_population - _count, 2 + int(wave / 2))
	var player_pos: Vector3 = _player.global_position

	for _b in range(batch_size):
		var angle: float = _rng.randf_range(0.0, TAU)
		var dist: float = _rng.randf_range(spawn_min_dist, spawn_max_dist)
		var sx: float = clampf(player_pos.x + cos(angle) * dist, -arena_half_size, arena_half_size)
		var sz: float = clampf(player_pos.z + sin(angle) * dist, -arena_half_size, arena_half_size)
		if (sx - player_pos.x) * (sx - player_pos.x) + (sz - player_pos.z) * (sz - player_pos.z) < 64.0:
			continue
		spawn_enemy(_pick_enemy_type_for_wave(wave), Vector3(sx, 0.0, sz))


func _pick_enemy_type_for_wave(wave: int) -> EnemyType:
	var roll: float = _rng.randf()
	if wave == 1:
		if roll < 0.62:
			return EnemyType.WALKER
		if roll < 0.90:
			return EnemyType.HOUND
		return EnemyType.SPOREBACK
	if wave == 2:
		if roll < 0.42:
			return EnemyType.WALKER
		if roll < 0.68:
			return EnemyType.HOUND
		if roll < 0.85:
			return EnemyType.STALKER
		if roll < 0.95:
			return EnemyType.SPOREBACK
		return EnemyType.COLOSSUS
	if roll < 0.30:
		return EnemyType.WALKER
	if roll < 0.54:
		return EnemyType.HOUND
	if roll < 0.72:
		return EnemyType.STALKER
	if roll < 0.88:
		return EnemyType.SPOREBACK
	return EnemyType.COLOSSUS


func _rebuild_spatial_grid() -> void:
	_grid_head.fill(-1)
	for i in range(_count):
		var cell: int = _coord_to_cell(_pos_z[i]) * GRID_DIM + _coord_to_cell(_pos_x[i])
		_grid_next[i] = _grid_head[cell]
		_grid_head[cell] = i


func _step_enemies(delta: float) -> void:
	var player_pos: Vector3 = _player.global_position
	var vel_decay: float = exp(-7.5 * delta)

	for i in range(_count):
		if _flash_timer[i] > 0.0:
			_flash_timer[i] = maxf(0.0, _flash_timer[i] - delta)
		if _blind_timer[i] > 0.0:
			_blind_timer[i] = maxf(0.0, _blind_timer[i] - delta)
		if _attack_cd[i] > 0.0:
			_attack_cd[i] = maxf(0.0, _attack_cd[i] - delta)

		var etype: int = _types[i]
		var px: float = _pos_x[i]
		var pz: float = _pos_z[i]
		var radius: float = _base_radius[etype]
		var speed: float = _base_speed[etype]

		var in_light: bool = false
		if _level != null and _level.has_method("is_point_in_safe_zone"):
			in_light = bool(_level.call("is_point_in_safe_zone", Vector3(px, 0.0, pz)))

		# Fast predators slow down inside generator / Light Beacon safe zones.
		if in_light and (etype == EnemyType.HOUND or etype == EnemyType.STALKER):
			speed *= 0.62

		if _blind_timer[i] > 0.0:
			speed *= 0.22

		var dx: float = player_pos.x - px
		var dz: float = player_pos.z - pz
		var dist_sq: float = dx * dx + dz * dz
		var seek_x: float = 0.0
		var seek_z: float = 0.0

		# Stalker leap / pounce AI.
		if etype == EnemyType.STALKER and _blind_timer[i] <= 0.0:
			if _leap_active[i] > 0.0:
				_leap_active[i] = maxf(0.0, _leap_active[i] - delta)
				seek_x = _leap_dir_x[i] * 13.5
				seek_z = _leap_dir_z[i] * 13.5
			elif _leap_windup[i] > 0.0:
				_leap_windup[i] -= delta
				seek_x = 0.0
				seek_z = 0.0
				if _leap_windup[i] <= 0.0:
					_leap_active[i] = 0.30
					_leap_cd[i] = _rng.randf_range(2.6, 3.8)
			else:
				_leap_cd[i] = maxf(0.0, _leap_cd[i] - delta)
				if _leap_cd[i] <= 0.0 and dist_sq >= 10.24 and dist_sq <= 64.0:
					var inv_ld: float = 1.0 / sqrt(maxf(0.0001, dist_sq))
					_leap_dir_x[i] = dx * inv_ld
					_leap_dir_z[i] = dz * inv_ld
					_leap_windup[i] = 0.28
				elif dist_sq > 0.04:
					var inv_d: float = 1.0 / sqrt(dist_sq)
					seek_x = dx * inv_d * speed
					seek_z = dz * inv_d * speed
		elif dist_sq > 0.04:
			var inv_d2: float = 1.0 / sqrt(dist_sq)
			seek_x = dx * inv_d2 * speed
			seek_z = dz * inv_d2 * speed

		# Separation steering via 3x3 spatial grid neighbors.
		var sep_x: float = 0.0
		var sep_z: float = 0.0
		var cx: int = _coord_to_cell(px)
		var cz: int = _coord_to_cell(pz)
		var checks: int = 0
		for oz in range(-1, 2):
			var nz: int = cz + oz
			if nz < 0 or nz >= GRID_DIM:
				continue
			var row_offset: int = nz * GRID_DIM
			for ox in range(-1, 2):
				var nx: int = cx + ox
				if nx < 0 or nx >= GRID_DIM:
					continue
				var other: int = _grid_head[row_offset + nx]
				while other != -1 and checks < MAX_SEPARATION_CHECKS:
					if other != i:
						var sdx: float = px - _pos_x[other]
						var sdz: float = pz - _pos_z[other]
						var min_sep: float = radius + _base_radius[_types[other]]
						var sd_sq: float = sdx * sdx + sdz * sdz
						if sd_sq > 0.0001 and sd_sq < min_sep * min_sep:
							var sd: float = sqrt(sd_sq)
							var push: float = (min_sep - sd) / min_sep
							sep_x += (sdx / sd) * push * 4.8
							sep_z += (sdz / sd) * push * 4.8
							checks += 1
					other = _grid_next[other]

		_vel_x[i] *= vel_decay
		_vel_z[i] *= vel_decay

		var move_x: float = seek_x + sep_x + _vel_x[i]
		var move_z: float = seek_z + sep_z + _vel_z[i]
		px = clampf(px + move_x * delta, -arena_half_size, arena_half_size)
		pz = clampf(pz + move_z * delta, -arena_half_size, arena_half_size)
		_pos_x[i] = px
		_pos_z[i] = pz

		if move_x * move_x + move_z * move_z > 0.25:
			_yaw[i] = atan2(-move_x, -move_z)

		# Player contact check.
		var pdx: float = player_pos.x - px
		var pdz: float = player_pos.z - pz
		var contact_r: float = player_radius + radius
		if (pdx * pdx + pdz * pdz) <= (contact_r * contact_r) and _attack_cd[i] <= 0.0 and _blind_timer[i] <= 0.0:
			_attack_cd[i] = 0.95 if etype == EnemyType.COLOSSUS else 0.65
			var kb_dir: Vector3 = Vector3(pdx, 0.0, pdz)
			if kb_dir.length_squared() < 0.0001:
				kb_dir = Vector3.BACK
			var kb_force: float = 15.5 if etype == EnemyType.COLOSSUS else (8.5 if etype == EnemyType.STALKER else 5.5)
			var hitstop: float = 0.04 if etype == EnemyType.COLOSSUS else 0.0
			if _player.has_method("take_damage"):
				var hit_applied: bool = bool(_player.call("take_damage", _base_damage[etype], kb_dir, kb_force, _killer_names[etype], hitstop))
				if hit_applied:
					_vel_x[i] -= kb_dir.normalized().x * 5.0
					_vel_z[i] -= kb_dir.normalized().z * 5.0


func _resolve_deaths(dead_indices: Array[int]) -> void:
	if dead_indices.is_empty():
		return

	var pending: Array[int] = dead_indices.duplicate()
	var safety_iters: int = 0
	var spore_origins: Array[Vector3] = []

	while not pending.is_empty() and safety_iters < 6:
		safety_iters += 1
		pending.sort()
		var last_seen: int = -1
		var killed_spores: Array[Vector3] = []

		for k in range(pending.size() - 1, -1, -1):
			var idx: int = pending[k]
			if idx == last_seen or idx < 0 or idx >= _count:
				continue
			last_seen = idx
			var pos: Vector3 = Vector3(_pos_x[idx], 0.0, _pos_z[idx])
			var etype: int = _types[idx]
			var xp_val: int = _base_xp[etype]
			_swap_remove(idx)
			kill_count += 1
			enemy_killed.emit(pos, etype, xp_val)
			if etype == EnemyType.SPOREBACK:
				killed_spores.append(pos)

		pending.clear()
		if not killed_spores.is_empty():
			for origin in killed_spores:
				spore_origins.append(origin)
				var chain_deaths: Array[int] = _apply_spore_explosion(origin)
				for c_idx in chain_deaths:
					pending.append(c_idx)

	if not spore_origins.is_empty():
		GameManager.request_screen_shake(0.28, 0.16)
		SoundManager.play_sfx(&"spore_burst", -1.5, 0.9, 1.08, 2.0, 90)

	kill_count_changed.emit(kill_count)
	SoundManager.play_sfx(&"enemy_death", -2.5, 0.92, 1.08, 2.0, 55)


func _apply_spore_explosion(origin: Vector3) -> Array[int]:
	_spawn_spore_fx(origin)
	var extra_deaths: Array[int] = []
	var r_sq: float = SPORE_EXPLOSION_RADIUS * SPORE_EXPLOSION_RADIUS

	for i in range(_count):
		if _hp[i] <= 0.0:
			continue
		var dx: float = _pos_x[i] - origin.x
		var dz: float = _pos_z[i] - origin.z
		var d_sq: float = dx * dx + dz * dz
		if d_sq <= r_sq:
			var kb: Vector3 = Vector3(dx, 0.0, dz)
			if d_sq < 0.01:
				kb = Vector3.FORWARD
			if damage_enemy(i, 26.0, kb, 10.5, false, 0.35):
				extra_deaths.append(i)

	if is_instance_valid(_player):
		var pdx: float = _player.global_position.x - origin.x
		var pdz: float = _player.global_position.z - origin.z
		if (pdx * pdx + pdz * pdz) <= r_sq * 0.72 and _player.has_method("take_damage"):
			_player.call("take_damage", 12.0, Vector3(pdx, 0.0, pdz), 8.0, "sporeback", 0.0)

	return extra_deaths


func _swap_remove(idx: int) -> void:
	var last: int = _count - 1
	if idx < last:
		_types[idx] = _types[last]
		_pos_x[idx] = _pos_x[last]
		_pos_z[idx] = _pos_z[last]
		_vel_x[idx] = _vel_x[last]
		_vel_z[idx] = _vel_z[last]
		_yaw[idx] = _yaw[last]
		_hp[idx] = _hp[last]
		_flash_timer[idx] = _flash_timer[last]
		_blind_timer[idx] = _blind_timer[last]
		_attack_cd[idx] = _attack_cd[last]
		_wobble_phase[idx] = _wobble_phase[last]
		_leap_cd[idx] = _leap_cd[last]
		_leap_windup[idx] = _leap_windup[last]
		_leap_active[idx] = _leap_active[last]
		_leap_dir_x[idx] = _leap_dir_x[last]
		_leap_dir_z[idx] = _leap_dir_z[last]
	_count -= 1


func _sync_multimeshes() -> void:
	var counts: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
	var y_centers: PackedFloat32Array = PackedFloat32Array([0.78, 0.34, 0.48, 0.78, 1.48])
	var shadow_scales: PackedFloat32Array = PackedFloat32Array([1.15, 1.25, 1.35, 1.6, 2.55])

	for i in range(_count):
		var etype: int = _types[i]
		var slot: int = counts[etype]
		counts[etype] = slot + 1

		var bob: float = sin(_sim_time * (11.0 if etype == EnemyType.HOUND else 6.0) + _wobble_phase[i]) * 0.05
		var leap_hop: float = 0.0
		if etype == EnemyType.STALKER and _leap_active[i] > 0.0:
			leap_hop = sin((_leap_active[i] / 0.30) * PI) * 0.95
		elif etype == EnemyType.STALKER and _leap_windup[i] > 0.0:
			leap_hop = -0.14

		var pos: Vector3 = Vector3(_pos_x[i], y_centers[etype] + bob + leap_hop, _pos_z[i])
		var basis: Basis = Basis(Vector3.UP, _yaw[i])
		var mm: MultiMesh = _archetype_meshes[etype]
		mm.set_instance_transform(slot, Transform3D(basis, pos))

		var col: Color = _base_colors[etype]
		if etype == EnemyType.STALKER and _leap_windup[i] > 0.0:
			col = col.lerp(Color(1.0, 0.65, 0.18, 1.0), 0.72)
		elif _blind_timer[i] > 0.0:
			col = col.lerp(Color(0.55, 0.9, 1.0, 1.0), 0.45)
		mm.set_instance_color(slot, col)

		var flash: float = clampf(_flash_timer[i] / FLASH_DURATION_SEC, 0.0, 1.0)
		mm.set_instance_custom_data(slot, Color(flash, 0.0, 0.0, 0.0))

		var sh_scale: float = shadow_scales[etype]
		_shadow_multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sh_scale, 1.0, sh_scale)), Vector3(_pos_x[i], 0.025, _pos_z[i])))

	for et in range(ARCHETYPE_COUNT):
		_archetype_meshes[et].visible_instance_count = counts[et]
	_shadow_multimesh.visible_instance_count = _count


func _spawn_spore_fx(origin: Vector3) -> void:
	var slot: int = _spore_cursor
	_spore_cursor = (_spore_cursor + 1) % MAX_SPORE_FX
	_spore_ages[slot] = 0.0
	_spore_nodes[slot].global_position = Vector3(origin.x, 0.12, origin.z)
	_spore_nodes[slot].scale = Vector3(0.5, 1.0, 0.5)
	_spore_nodes[slot].visible = true
	_spore_mats[slot].albedo_color = Color(0.75, 1.35, 0.25, 0.78)


func _update_spore_fx(delta: float) -> void:
	for i in range(MAX_SPORE_FX):
		if not _spore_nodes[i].visible:
			continue
		_spore_ages[i] += delta
		var t: float = _spore_ages[i] / 0.36
		if t >= 1.0:
			_spore_nodes[i].visible = false
			continue
		var r: float = lerpf(0.6, SPORE_EXPLOSION_RADIUS, 1.0 - pow(1.0 - t, 2.2))
		_spore_nodes[i].scale = Vector3(r, 1.0, r)
		var col: Color = _spore_mats[i].albedo_color
		col.a = lerpf(0.78, 0.0, t)
		_spore_mats[i].albedo_color = col


func _coord_to_cell(coord: float) -> int:
	return clampi(int((coord - GRID_ORIGIN) / GRID_CELL_SIZE), 0, GRID_DIM - 1)


func _allocate_arrays() -> void:
	_types.resize(MAX_ENEMIES)
	_pos_x.resize(MAX_ENEMIES)
	_pos_z.resize(MAX_ENEMIES)
	_vel_x.resize(MAX_ENEMIES)
	_vel_z.resize(MAX_ENEMIES)
	_yaw.resize(MAX_ENEMIES)
	_hp.resize(MAX_ENEMIES)
	_flash_timer.resize(MAX_ENEMIES)
	_blind_timer.resize(MAX_ENEMIES)
	_attack_cd.resize(MAX_ENEMIES)
	_wobble_phase.resize(MAX_ENEMIES)
	_leap_cd.resize(MAX_ENEMIES)
	_leap_windup.resize(MAX_ENEMIES)
	_leap_active.resize(MAX_ENEMIES)
	_leap_dir_x.resize(MAX_ENEMIES)
	_leap_dir_z.resize(MAX_ENEMIES)
	_grid_head.resize(GRID_CELL_COUNT)
	_grid_next.resize(MAX_ENEMIES)
	_spore_ages.resize(MAX_SPORE_FX)


func _init_multimeshes() -> void:
	var flash_shader: Shader = Shader.new()
	flash_shader.code = """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

varying float v_flash;

void vertex() {
	v_flash = clamp(INSTANCE_CUSTOM.r, 0.0, 1.0);
}

void fragment() {
	ALBEDO = mix(COLOR.rgb, vec3(1.0), v_flash);
	ROUGHNESS = 0.72;
	METALLIC = 0.08;
	EMISSION = vec3(1.0, 0.96, 0.92) * (v_flash * 2.2);
}
"""
	var enemy_mat: ShaderMaterial = ShaderMaterial.new()
	enemy_mat.shader = flash_shader

	# Distinct silhouettes for instant daylight readability.
	var walker_mesh: CapsuleMesh = CapsuleMesh.new()
	walker_mesh.radius = 0.36
	walker_mesh.height = 1.55
	walker_mesh.material = enemy_mat

	var hound_mesh: BoxMesh = BoxMesh.new()
	hound_mesh.size = Vector3(0.46, 0.56, 1.2)
	hound_mesh.material = enemy_mat

	var stalker_mesh: BoxMesh = BoxMesh.new()
	stalker_mesh.size = Vector3(0.56, 0.78, 1.38)
	stalker_mesh.material = enemy_mat

	var spore_mesh: SphereMesh = SphereMesh.new()
	spore_mesh.radius = 0.68
	spore_mesh.height = 1.45
	spore_mesh.radial_segments = 12
	spore_mesh.rings = 8
	spore_mesh.material = enemy_mat

	var colossus_mesh: BoxMesh = BoxMesh.new()
	colossus_mesh.size = Vector3(1.85, 2.95, 1.55)
	colossus_mesh.material = enemy_mat

	var defs: Array[Mesh] = [walker_mesh, hound_mesh, stalker_mesh, spore_mesh, colossus_mesh]
	var names: PackedStringArray = PackedStringArray(["WalkerHorde", "HoundHorde", "StalkerHorde", "SporebackHorde", "ColossusHorde"])

	_archetype_meshes.clear()
	for i in range(ARCHETYPE_COUNT):
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = defs[i]
		mm.instance_count = MAX_ENEMIES
		mm.visible_instance_count = 0

		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.name = names[i]
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
		_archetype_meshes.append(mm)

	# Shared ground contact shadows for all active enemies (1 draw call).
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	grad.colors = PackedColorArray([Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.18), Color(0, 0, 0, 0.0)])
	var grad_tex: GradientTexture2D = GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.width = 32
	grad_tex.height = 32
	grad_tex.fill = GradientTexture2D.FILL_RADIAL
	grad_tex.fill_from = Vector2(0.5, 0.5)
	grad_tex.fill_to = Vector2(0.5, 0.0)

	var shadow_plane: PlaneMesh = PlaneMesh.new()
	shadow_plane.size = Vector2(1.0, 1.0)
	var shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_mat.albedo_texture = grad_tex
	shadow_plane.material = shadow_mat

	_shadow_multimesh = MultiMesh.new()
	_shadow_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_shadow_multimesh.mesh = shadow_plane
	_shadow_multimesh.instance_count = MAX_ENEMIES
	_shadow_multimesh.visible_instance_count = 0

	var shadow_inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	shadow_inst.name = "EnemyBlobShadows"
	shadow_inst.multimesh = _shadow_multimesh
	shadow_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow_inst)


func _init_spore_fx_pool() -> void:
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 8

	for i in range(MAX_SPORE_FX):
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.75, 1.35, 0.25, 0.0)

		var ring: MeshInstance3D = MeshInstance3D.new()
		ring.name = "SporeRing_%d" % i
		ring.mesh = torus
		ring.material_override = mat
		ring.visible = false
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)

		_spore_nodes.append(ring)
		_spore_mats.append(mat)
