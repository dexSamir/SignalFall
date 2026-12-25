extends Area3D
## Light generator / beacon zone for Blackout District.
## Player stands inside the charge radius to power it on, creating a safe light zone.

signal lit(generator_id: String)

@export var generator_id: String = "gen_01"
@export var charge_duration_sec: float = 2.5
@export var decay_rate: float = 0.35
@export var safe_zone_radius: float = 8.0

var is_lit: bool = false
var charge_progress: float = 0.0

var _player_inside: bool = false
var _pulse_time: float = 0.0

@onready var _beacon_light: OmniLight3D = $BeaconLight
@onready var _core_mesh: MeshInstance3D = $CoreMesh
@onready var _progress_ring: MeshInstance3D = $ProgressRing
@onready var _safe_zone_ring: MeshInstance3D = $SafeZoneRing

var _core_mat: StandardMaterial3D = null
var _progress_mat: StandardMaterial3D = null
var _safe_ring_mat: StandardMaterial3D = null


func _ready() -> void:
	add_to_group("generators")
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	# Duplicate materials so each generator instance animates independently.
	if _core_mesh != null and _core_mesh.material_override is StandardMaterial3D:
		_core_mat = (_core_mesh.material_override as StandardMaterial3D).duplicate()
		_core_mesh.material_override = _core_mat
	if _progress_ring != null and _progress_ring.material_override is StandardMaterial3D:
		_progress_mat = (_progress_ring.material_override as StandardMaterial3D).duplicate()
		_progress_ring.material_override = _progress_mat
	if _safe_zone_ring != null and _safe_zone_ring.material_override is StandardMaterial3D:
		_safe_ring_mat = (_safe_zone_ring.material_override as StandardMaterial3D).duplicate()
		_safe_zone_ring.material_override = _safe_ring_mat

	_apply_unlit_visuals()


func _process(delta: float) -> void:
	_pulse_time += delta

	if is_lit:
		if _beacon_light != null:
			_beacon_light.light_energy = 3.8 + sin(_pulse_time * 2.2) * 0.25
		return

	if GameManager.current_state != GameManager.GameState.PLAYING:
		return

	if _player_inside:
		charge_progress = minf(1.0, charge_progress + (delta / maxf(0.1, charge_duration_sec)))
		if charge_progress >= 1.0:
			_activate()
			return
	elif charge_progress > 0.0:
		charge_progress = maxf(0.0, charge_progress - (delta * decay_rate / maxf(0.1, charge_duration_sec)))

	_update_charging_visuals()


func is_point_in_safe_zone(world_point: Vector3) -> bool:
	if not is_lit:
		return false
	var dx: float = world_point.x - global_position.x
	var dz: float = world_point.z - global_position.z
	return (dx * dx + dz * dz) <= (safe_zone_radius * safe_zone_radius)


func _activate() -> void:
	if is_lit:
		return
	is_lit = true
	charge_progress = 1.0

	if _beacon_light != null:
		_beacon_light.light_color = Color(0.55, 0.92, 1.0)
		_beacon_light.light_energy = 4.0
		_beacon_light.omni_range = safe_zone_radius + 3.0

	if _core_mat != null:
		var lit_color: Color = Color(0.5, 0.95, 1.0)
		_core_mat.albedo_color = lit_color
		_core_mat.emission = lit_color
		_core_mat.emission_energy_multiplier = 3.4

	if _progress_ring != null:
		_progress_ring.visible = false

	if _safe_zone_ring != null:
		_safe_zone_ring.visible = true
		_safe_zone_ring.scale = Vector3(safe_zone_radius, 1.0, safe_zone_radius)
		if _safe_ring_mat != null:
			_safe_ring_mat.albedo_color = Color(0.45, 1.32, 1.55, 0.45)

	SoundManager.play_sfx(&"generator_lit", 0.0, 0.96, 1.04, 1.5, 200)
	GameManager.request_screen_shake(0.24, 0.22)
	# Calls AnalyticsManager.generator_lit and emits GameManager.generator_activated.
	GameManager.register_generator_lit(generator_id)
	lit.emit(generator_id)


func _apply_unlit_visuals() -> void:
	if _beacon_light != null:
		_beacon_light.light_color = Color(1.0, 0.36, 0.16)
		_beacon_light.light_energy = 0.8
		_beacon_light.omni_range = 4.5

	if _core_mat != null:
		var idle_color: Color = Color(1.0, 0.32, 0.15)
		_core_mat.albedo_color = idle_color
		_core_mat.emission = idle_color
		_core_mat.emission_energy_multiplier = 1.1

	if _progress_ring != null:
		_progress_ring.visible = false
		_progress_ring.scale = Vector3(0.3, 1.0, 0.3)

	if _safe_zone_ring != null:
		_safe_zone_ring.visible = true
		_safe_zone_ring.scale = Vector3(3.8, 1.0, 3.8)
		if _safe_ring_mat != null:
			_safe_ring_mat.albedo_color = Color(1.0, 0.42, 0.2, 0.24)


func _update_charging_visuals() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_pulse_time * (5.0 if _player_inside else 2.4))

	if _beacon_light != null:
		_beacon_light.light_energy = lerpf(0.65 + pulse * 0.35, 2.8, charge_progress)
		_beacon_light.light_color = Color(1.0, 0.36, 0.16).lerp(Color(0.55, 0.92, 1.0), charge_progress)

	if _core_mat != null:
		var col: Color = Color(1.0, 0.32, 0.15).lerp(Color(0.5, 0.95, 1.0), charge_progress)
		_core_mat.albedo_color = col
		_core_mat.emission = col
		_core_mat.emission_energy_multiplier = lerpf(0.9 + pulse * 0.5, 2.9, charge_progress)

	if _progress_ring != null:
		_progress_ring.visible = charge_progress > 0.01
		var ring_scale: float = lerpf(0.6, 3.8, charge_progress)
		_progress_ring.scale = Vector3(ring_scale, 1.0, ring_scale)
		if _progress_mat != null:
			var pcol: Color = Color(1.0, 0.68, 0.2).lerp(Color(0.45, 0.96, 1.0), charge_progress)
			_progress_mat.albedo_color = Color(pcol.r * 1.4, pcol.g * 1.4, pcol.b * 1.4, 0.78)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_inside = true


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_inside = false
