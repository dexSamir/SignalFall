extends CharacterBody3D
## Player controller for SIGNALFALL: Night Protocol (Phase 3).
## Supports one-handed virtual joystick movement (plus WASD/arrow fallback),
## auto-aim target hook, conical flashlight + blob shadow, and Dash / Flash Burst.

signal dash_started(direction: Vector3, duration_sec: float)
signal flash_burst_triggered(origin: Vector3, radius: float)
signal dash_cooldown_updated(remaining_sec: float, total_sec: float)
signal hp_changed(current_hp: float, max_hp: float)
signal damaged(amount: float, killer_type: String)
signal died(killer_type: String)

@export_group("Health")
@export var max_hp: float = 100.0
@export var invulnerable_duration_sec: float = 0.55

@export_group("Movement")
@export var move_speed: float = 6.8
@export var acceleration: float = 28.0
@export var turn_speed: float = 14.0

@export_group("Dash / Flash Burst")
@export var dash_speed: float = 19.5
@export var dash_duration_sec: float = 0.18
@export var dash_cooldown_sec: float = 2.8
@export var flash_burst_radius: float = 7.5
@export var dash_shake_intensity: float = 0.42
@export var dash_shake_duration: float = 0.16

@export_group("Flashlight")
@export var base_light_energy: float = 1.6
@export var base_spot_range: float = 14.0
@export var burst_light_energy: float = 12.0
@export var burst_spot_range: float = 21.0

var auto_aim_target: Node3D = null
var is_dashing: bool = false
var current_hp: float = 100.0
var is_dead: bool = false

var _joystick_input: Vector2 = Vector2.ZERO
var _manual_aim_override: Vector3 = Vector3.ZERO
var _aim_direction: Vector3 = Vector3.FORWARD
var _dash_direction: Vector3 = Vector3.FORWARD
var _dash_time_left: float = 0.0
var _dash_cooldown_left: float = 0.0
var _invuln_timer: float = 0.0
var _knockback_velocity: Vector3 = Vector3.ZERO
var _hit_flash_timer: float = 0.0
var _burst_fx_time: float = 0.0
var _burst_fx_duration: float = 0.34
var _last_emitted_cooldown: float = -1.0

@onready var _visual_pivot: Node3D = $VisualPivot
@onready var _body_mesh: MeshInstance3D = $VisualPivot/BodyMesh
@onready var _flashlight: SpotLight3D = $VisualPivot/Flashlight
@onready var _flashlight_cone: MeshInstance3D = $VisualPivot/FlashlightCone
@onready var _burst_ring: MeshInstance3D = $BurstRing
@onready var _burst_ring_mat: StandardMaterial3D = $BurstRing.material_override as StandardMaterial3D

var _body_mat: StandardMaterial3D = null
var _body_base_color: Color = Color(0.18, 0.22, 0.28, 1.0)


func _ready() -> void:
	add_to_group("player")
	max_hp += float(GameManager.get_skill_level("health")) * 20.0
	move_speed *= 1.0 + float(GameManager.get_skill_level("speed")) * 0.06
	current_hp = max_hp
	is_dead = false
	if _body_mesh != null and _body_mesh.material_override is StandardMaterial3D:
		_body_mat = (_body_mesh.material_override as StandardMaterial3D).duplicate()
		_body_mesh.material_override = _body_mat
		_body_base_color = _body_mat.albedo_color
	if _flashlight != null:
		_flashlight.light_energy = base_light_energy
		_flashlight.spot_range = base_spot_range
	if _burst_ring != null:
		_burst_ring.visible = false
	dash_cooldown_updated.emit(0.0, dash_cooldown_sec)
	hp_changed.emit(current_hp, max_hp)


func _physics_process(delta: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING or is_dead:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)
		return

	_update_dash_timers(delta)
	_update_status_timers(delta)
	_update_flash_burst_fx(delta)

	var move_input: Vector2 = _get_combined_move_input()
	var move_dir: Vector3 = Vector3(move_input.x, 0.0, move_input.y)

	if is_dashing:
		velocity.x = _dash_direction.x * dash_speed
		velocity.z = _dash_direction.z * dash_speed
	else:
		var target_vel: Vector3 = move_dir * move_speed
		if _knockback_velocity.length_squared() > 0.25:
			velocity.x = target_vel.x + _knockback_velocity.x
			velocity.z = target_vel.z + _knockback_velocity.z
		else:
			velocity.x = move_toward(velocity.x, target_vel.x, acceleration * delta)
			velocity.z = move_toward(velocity.z, target_vel.z, acceleration * delta)

	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0

	move_and_slide()
	_update_facing(move_dir, delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event
		if key_event.keycode == KEY_SPACE or key_event.keycode == KEY_SHIFT:
			trigger_dash()


func set_move_input(input_vec: Vector2) -> void:
	if input_vec.length_squared() > 1.0:
		_joystick_input = input_vec.normalized()
	else:
		_joystick_input = input_vec


func set_auto_aim_target(target: Node3D) -> void:
	auto_aim_target = target


func set_manual_aim_direction(dir: Vector3) -> void:
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() > 0.0001:
		_manual_aim_override = flat.normalized()
	else:
		_manual_aim_override = Vector3.ZERO


func get_aim_direction() -> Vector3:
	return _aim_direction


func get_dash_cooldown_remaining() -> float:
	return _dash_cooldown_left


func trigger_dash() -> bool:
	if GameManager.current_state != GameManager.GameState.PLAYING or is_dead:
		return false
	if is_dashing or _dash_cooldown_left > 0.0:
		return false

	var move_input: Vector2 = _get_combined_move_input()
	if move_input.length_squared() > 0.04:
		_dash_direction = Vector3(move_input.x, 0.0, move_input.y).normalized()
	else:
		_dash_direction = _aim_direction

	is_dashing = true
	_dash_time_left = dash_duration_sec
	_dash_cooldown_left = dash_cooldown_sec
	_burst_fx_time = _burst_fx_duration
	_last_emitted_cooldown = -1.0

	if _flashlight != null:
		_flashlight.light_energy = burst_light_energy
		_flashlight.spot_range = burst_spot_range
	if _burst_ring != null:
		_burst_ring.visible = true
		_burst_ring.scale = Vector3(0.4, 1.0, 0.4)

	GameManager.request_screen_shake(dash_shake_intensity, dash_shake_duration)
	SoundManager.play_sfx(&"dash", -1.0, 0.92, 1.08, 2.0, 120)

	dash_started.emit(_dash_direction, dash_duration_sec)
	flash_burst_triggered.emit(global_position, flash_burst_radius)
	dash_cooldown_updated.emit(_dash_cooldown_left, dash_cooldown_sec)
	return true


func take_damage(
	amount: float,
	knockback_dir: Vector3 = Vector3.ZERO,
	knockback_force: float = 0.0,
	killer_type: String = "enemy",
	hitstop_sec: float = 0.0
) -> bool:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return false
	if is_dead or is_dashing or _invuln_timer > 0.0 or amount <= 0.0:
		return false

	current_hp = maxf(0.0, current_hp - amount)
	_invuln_timer = invulnerable_duration_sec
	_hit_flash_timer = 0.14

	var flat_kb: Vector3 = Vector3(knockback_dir.x, 0.0, knockback_dir.z)
	if flat_kb.length_squared() > 0.0001 and knockback_force > 0.0:
		_knockback_velocity = flat_kb.normalized() * knockback_force

	GameManager.request_screen_shake(0.55 if hitstop_sec > 0.0 else 0.28, 0.2 if hitstop_sec > 0.0 else 0.12)
	if hitstop_sec > 0.0:
		GameManager.trigger_hitstop(hitstop_sec)
	SoundManager.play_sfx(&"player_hit", -1.0, 0.92, 1.08, 2.0, 90)

	hp_changed.emit(current_hp, max_hp)
	damaged.emit(amount, killer_type)

	if current_hp <= 0.0:
		is_dead = true
		died.emit(killer_type)
		GameManager.fail_run(killer_type)

	return true


func apply_swift_step() -> void:
	move_speed *= 1.12
	dash_cooldown_sec = maxf(1.2, dash_cooldown_sec - 0.25)
	_dash_cooldown_left = minf(_dash_cooldown_left, dash_cooldown_sec)
	dash_cooldown_updated.emit(_dash_cooldown_left, dash_cooldown_sec)


func apply_bright_lumen() -> void:
	base_spot_range += 2.2
	base_light_energy += 1.0
	burst_spot_range += 2.4
	burst_light_energy += 1.8
	flash_burst_radius += 1.2
	if _flashlight != null and _burst_fx_time <= 0.0:
		_flashlight.spot_range = base_spot_range
		_flashlight.light_energy = base_light_energy


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	current_hp = minf(max_hp, current_hp + amount)
	hp_changed.emit(current_hp, max_hp)


func _update_status_timers(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)

	_knockback_velocity *= exp(-10.0 * delta)
	if _knockback_velocity.length_squared() < 0.01:
		_knockback_velocity = Vector3.ZERO

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		if _body_mat != null:
			var t: float = clampf(_hit_flash_timer / 0.14, 0.0, 1.0)
			_body_mat.albedo_color = _body_base_color.lerp(Color(1.0, 0.35, 0.35, 1.0), t)
			_body_mat.emission_enabled = t > 0.02
			_body_mat.emission = Color(1.0, 0.25, 0.25)
			_body_mat.emission_energy_multiplier = t * 1.8
	elif _body_mat != null and _body_mat.emission_enabled:
		_body_mat.albedo_color = _body_base_color
		_body_mat.emission_enabled = false


func _get_combined_move_input() -> Vector2:
	var vec: Vector2 = _joystick_input
	if vec.length_squared() < 0.001:
		var kb_x: float = 0.0
		var kb_y: float = 0.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			kb_x += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			kb_x -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			kb_y += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			kb_y -= 1.0
		vec = Vector2(kb_x, kb_y)
		if vec.length_squared() > 1.0:
			vec = vec.normalized()
	return vec


func _update_dash_timers(delta: float) -> void:
	if is_dashing:
		_dash_time_left -= delta
		if _dash_time_left <= 0.0:
			is_dashing = false
			_dash_time_left = 0.0

	if _dash_cooldown_left > 0.0:
		_dash_cooldown_left = maxf(0.0, _dash_cooldown_left - delta)
		if _dash_cooldown_left == 0.0 or absf(_dash_cooldown_left - _last_emitted_cooldown) >= 0.04:
			_last_emitted_cooldown = _dash_cooldown_left
			dash_cooldown_updated.emit(_dash_cooldown_left, dash_cooldown_sec)


func _update_flash_burst_fx(delta: float) -> void:
	if _burst_fx_time <= 0.0:
		return

	_burst_fx_time = maxf(0.0, _burst_fx_time - delta)
	var t: float = 1.0 - (_burst_fx_time / _burst_fx_duration)

	if _flashlight != null:
		_flashlight.light_energy = lerpf(burst_light_energy, base_light_energy, t)
		_flashlight.spot_range = lerpf(burst_spot_range, base_spot_range, t)

	if _flashlight_cone != null:
		var cone_scale: float = lerpf(1.38, 1.0, t)
		_flashlight_cone.scale = Vector3(cone_scale, 1.0, 0.06)

	if _burst_ring != null:
		var ring_radius: float = lerpf(0.6, flash_burst_radius, 1.0 - pow(1.0 - t, 2.5))
		_burst_ring.scale = Vector3(ring_radius, 1.0, ring_radius)
		if _burst_ring_mat != null:
			var col: Color = _burst_ring_mat.albedo_color
			col.a = lerpf(0.75, 0.0, t)
			_burst_ring_mat.albedo_color = col
		if _burst_fx_time <= 0.0:
			_burst_ring.visible = false
			if _flashlight_cone != null:
				_flashlight_cone.scale = Vector3(1.0, 1.0, 0.06)


func _update_facing(move_dir: Vector3, delta: float) -> void:
	var desired_dir: Vector3 = _aim_direction

	if is_instance_valid(auto_aim_target):
		var to_target: Vector3 = auto_aim_target.global_position - global_position
		to_target.y = 0.0
		if to_target.length_squared() > 0.04:
			desired_dir = to_target.normalized()
	elif _manual_aim_override.length_squared() > 0.001:
		desired_dir = _manual_aim_override
	elif move_dir.length_squared() > 0.01:
		desired_dir = move_dir.normalized()

	_aim_direction = desired_dir
	if _visual_pivot == null:
		return

	var target_yaw: float = atan2(-desired_dir.x, -desired_dir.z)
	var blend: float = 1.0 - exp(-turn_speed * delta)
	_visual_pivot.rotation.y = lerp_angle(_visual_pivot.rotation.y, target_yaw, blend)
