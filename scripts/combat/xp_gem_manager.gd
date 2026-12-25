extends Node3D
## Lightweight MultiMeshInstance3D XP gem manager with magnet pull.
## Zero per-gem Nodes or physics colliders for mobile performance.

signal xp_changed(current_xp: int, xp_needed: int, level: int)
signal leveled_up(new_level: int)

const MAX_GEMS: int = 240

@export var magnet_radius: float = 4.8
@export var pickup_radius: float = 0.9
@export var base_pull_speed: float = 11.5
@export var base_xp_needed: int = 50
@export var xp_step_per_level: int = 35

var current_level: int = 1
var current_xp: int = 0
var xp_to_next_level: int = 50

var _player: Node3D = null
var _count: int = 0
var _positions: PackedVector3Array = PackedVector3Array()
var _xp_values: PackedInt32Array = PackedInt32Array()
var _magnetized: PackedByteArray = PackedByteArray()
var _bob_phases: PackedFloat32Array = PackedFloat32Array()
var _colors: PackedColorArray = PackedColorArray()

var _multimesh: MultiMesh = null
var _time: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_positions.resize(MAX_GEMS)
	_xp_values.resize(MAX_GEMS)
	_magnetized.resize(MAX_GEMS)
	_bob_phases.resize(MAX_GEMS)
	_colors.resize(MAX_GEMS)
	xp_to_next_level = base_xp_needed
	_init_multimesh()


func setup(player: Node3D) -> void:
	_player = player
	current_level = 1
	current_xp = 0
	xp_to_next_level = base_xp_needed
	_count = 0
	if _multimesh != null:
		_multimesh.visible_instance_count = 0
	xp_changed.emit(current_xp, xp_to_next_level, current_level)


func spawn_gem_for_enemy(world_pos: Vector3, enemy_type: int, xp_value: int) -> void:
	var salvage_map: PackedInt32Array = PackedInt32Array([2, 3, 4, 5, 10])
	var salvage_val: int = salvage_map[clampi(enemy_type, 0, salvage_map.size() - 1)]
	GameManager.add_run_loot(salvage_val)
	spawn_gem(world_pos, xp_value)


func spawn_gem(world_pos: Vector3, xp_value: int) -> void:
	if xp_value <= 0:
		return

	# If at capacity, merge value into the oldest gem to avoid losing XP.
	if _count >= MAX_GEMS:
		_xp_values[0] += xp_value
		return

	var idx: int = _count
	_count += 1
	_positions[idx] = Vector3(
		world_pos.x + _rng.randf_range(-0.4, 0.4),
		0.45,
		world_pos.z + _rng.randf_range(-0.4, 0.4)
	)
	_xp_values[idx] = xp_value
	_magnetized[idx] = 0
	_bob_phases[idx] = _rng.randf_range(0.0, TAU)

	if xp_value >= 40:
		_colors[idx] = Color(1.5, 1.15, 0.25, 1.0) # Brute gold crystal
	elif xp_value >= 15:
		_colors[idx] = Color(0.32, 1.45, 0.85, 1.0) # Runner emerald crystal
	else:
		_colors[idx] = Color(0.35, 1.15, 1.55, 1.0) # Moth cyan crystal


func _process(delta: float) -> void:
	if _multimesh == null:
		return
	if GameManager.current_state != GameManager.GameState.PLAYING:
		_sync_multimesh()
		return

	_time += delta
	var has_player: bool = is_instance_valid(_player)
	var player_pos: Vector3 = _player.global_position if has_player else Vector3.ZERO
	var magnet_sq: float = magnet_radius * magnet_radius
	var pickup_sq: float = pickup_radius * pickup_radius

	var i: int = _count - 1
	while i >= 0:
		var pos: Vector3 = _positions[i]
		if has_player:
			var dx: float = player_pos.x - pos.x
			var dz: float = player_pos.z - pos.z
			var dist_sq: float = dx * dx + dz * dz

			if dist_sq <= pickup_sq:
				_collect_gem(i)
				i -= 1
				continue

			if _magnetized[i] == 1 or dist_sq <= magnet_sq:
				_magnetized[i] = 1
				var dist: float = sqrt(maxf(0.0001, dist_sq))
				var pull_speed: float = base_pull_speed + maxf(0.0, magnet_radius - dist) * 1.8
				var step: float = minf(dist, pull_speed * delta)
				pos.x += (dx / dist) * step
				pos.z += (dz / dist) * step
				pos.y = lerpf(pos.y, 0.85, minf(1.0, delta * 8.0))
				_positions[i] = pos
			else:
				pos.y = 0.42 + sin(_time * 3.4 + _bob_phases[i]) * 0.1
				_positions[i] = pos
		i -= 1

	_sync_multimesh()


func get_active_count() -> int:
	return _count


func boost_magnet_radius(bonus: float) -> void:
	magnet_radius += maxf(0.0, bonus)


func _collect_gem(idx: int) -> void:
	var xp_gain: int = _xp_values[idx]
	_swap_remove(idx)

	current_xp += xp_gain

	while current_xp >= xp_to_next_level:
		current_xp -= xp_to_next_level
		current_level += 1
		xp_to_next_level = base_xp_needed + (current_level - 1) * xp_step_per_level
		leveled_up.emit(current_level)

	xp_changed.emit(current_xp, xp_to_next_level, current_level)
	SoundManager.play_sfx(&"xp_pickup", -3.0, 0.92, 1.08, 2.0, 45)


func _swap_remove(idx: int) -> void:
	var last: int = _count - 1
	if idx < last:
		_positions[idx] = _positions[last]
		_xp_values[idx] = _xp_values[last]
		_magnetized[idx] = _magnetized[last]
		_bob_phases[idx] = _bob_phases[last]
		_colors[idx] = _colors[last]
	_count -= 1


func _sync_multimesh() -> void:
	var spin: float = _time * 2.2
	for i in range(_count):
		var xp_val: int = _xp_values[i]
		var gem_scale: float = 1.38 if xp_val >= 40 else (1.08 if xp_val >= 15 else 0.9)
		var basis: Basis = Basis(Vector3.UP, spin + _bob_phases[i]) * Basis(Vector3.RIGHT, 0.785398) * Basis.from_scale(Vector3.ONE * gem_scale)
		_multimesh.set_instance_transform(i, Transform3D(basis, _positions[i]))
		_multimesh.set_instance_color(i, _colors[i])
	_multimesh.visible_instance_count = _count


func _init_multimesh() -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(0.28, 0.28, 0.28)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat

	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.mesh = mesh
	_multimesh.instance_count = MAX_GEMS
	_multimesh.visible_instance_count = 0

	var mm_inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mm_inst.name = "XPGemMultiMesh"
	mm_inst.multimesh = _multimesh
	mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mm_inst)
