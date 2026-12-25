extends Camera3D
## Smooth isometric 2.5D/3D follow camera (Phase 3).
## Listens to GameManager.screen_shake_requested, hitstop_started, and hitstop_ended.
## Tracks shake and hitstop feedback in real time so micro-freezes still feel responsive.

@export var target_path: NodePath
@export var follow_offset: Vector3 = Vector3(0.0, 14.5, 11.5)
@export var look_offset: Vector3 = Vector3(0.0, 0.6, -0.5)
@export var follow_speed: float = 7.5
@export var base_fov: float = 42.0
@export var hitstop_fov_punch: float = 1.8

var _target: Node3D = null
var _anchor_pos: Vector3 = Vector3.ZERO
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_end_usec: int = 0
var _hitstop_active: bool = false
var _last_tick_usec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	fov = base_fov
	_last_tick_usec = Time.get_ticks_usec()

	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D

	if _target != null:
		_anchor_pos = _target.global_position
		global_position = _anchor_pos + follow_offset
		look_at(_anchor_pos + look_offset, Vector3.UP)

	GameManager.screen_shake_requested.connect(_on_screen_shake_requested)
	GameManager.hitstop_started.connect(_on_hitstop_started)
	GameManager.hitstop_ended.connect(_on_hitstop_ended)


func _process(delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_delta: float = clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, 0.1)
	_last_tick_usec = now_usec

	if _target == null:
		var players: Array[Node] = get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			_target = players[0] as Node3D

	if _target != null and not _hitstop_active:
		var blend: float = 1.0 - exp(-follow_speed * delta)
		_anchor_pos = _anchor_pos.lerp(_target.global_position, blend)

	var shake_offset: Vector3 = _compute_shake_offset(now_usec)
	global_position = _anchor_pos + follow_offset + shake_offset
	look_at(_anchor_pos + look_offset + Vector3(shake_offset.x * 0.35, 0.0, shake_offset.z * 0.35), Vector3.UP)

	var desired_fov: float = base_fov - hitstop_fov_punch if _hitstop_active else base_fov
	fov = lerpf(fov, desired_fov, 1.0 - exp(-18.0 * real_delta))


func set_target(new_target: Node3D, snap: bool = false) -> void:
	_target = new_target
	if snap and _target != null:
		_anchor_pos = _target.global_position
		global_position = _anchor_pos + follow_offset
		look_at(_anchor_pos + look_offset, Vector3.UP)


func _compute_shake_offset(now_usec: int) -> Vector3:
	if _shake_intensity <= 0.0:
		return Vector3.ZERO
	if now_usec >= _shake_end_usec:
		_shake_intensity = 0.0
		_shake_duration = 0.0
		return Vector3.ZERO

	var remaining_ratio: float = 0.0
	if _shake_duration > 0.0:
		remaining_ratio = clampf(float(_shake_end_usec - now_usec) / (_shake_duration * 1_000_000.0), 0.0, 1.0)

	var amplitude: float = _shake_intensity * remaining_ratio
	return Vector3(
		_rng.randf_range(-amplitude, amplitude),
		_rng.randf_range(-amplitude * 0.4, amplitude * 0.4),
		_rng.randf_range(-amplitude, amplitude)
	)


func _on_screen_shake_requested(intensity: float, duration_sec: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var end_usec: int = now_usec + int(duration_sec * 1_000_000.0)
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_duration = maxf(_shake_duration, duration_sec)
	_shake_end_usec = maxi(_shake_end_usec, end_usec)


func _on_hitstop_started(_duration_sec: float) -> void:
	_hitstop_active = true
	_on_screen_shake_requested(0.14, 0.06)


func _on_hitstop_ended() -> void:
	_hitstop_active = false
