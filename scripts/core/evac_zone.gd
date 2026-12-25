extends Area3D
## Evacuation point for Blackout District.
## Unlocks mid-run (after time or generator count), offers evac via GameManager/AnalyticsManager,
## and completes extraction when the player holds position inside the zone.

signal evac_activated()
signal evac_progress_changed(progress: float)

@export var extract_duration_sec: float = 2.0
@export var zone_radius: float = 3.8

var is_active: bool = false
var extract_progress: float = 0.0

var _player_inside: bool = false
var _extracted: bool = false
var _pulse_time: float = 0.0

@onready var _beacon_light: OmniLight3D = $EvacLight
@onready var _pillar_mesh: MeshInstance3D = $PillarMesh
@onready var _outer_ring: MeshInstance3D = $OuterRing
@onready var _progress_ring: MeshInstance3D = $ProgressRing

var _pillar_mat: StandardMaterial3D = null
var _outer_mat: StandardMaterial3D = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if _pillar_mesh != null and _pillar_mesh.material_override is StandardMaterial3D:
		_pillar_mat = (_pillar_mesh.material_override as StandardMaterial3D).duplicate()
		_pillar_mesh.material_override = _pillar_mat
	if _outer_ring != null and _outer_ring.material_override is StandardMaterial3D:
		_outer_mat = (_outer_ring.material_override as StandardMaterial3D).duplicate()
		_outer_ring.material_override = _outer_mat

	_apply_locked_visuals()


func _process(delta: float) -> void:
	if not is_active or _extracted:
		return

	_pulse_time += delta
	var pulse: float = 0.5 + 0.5 * sin(_pulse_time * 3.8)
	if _beacon_light != null:
		_beacon_light.light_energy = 2.8 + pulse * 1.1
	if _outer_mat != null:
		var pulse_glow: float = 1.25 + pulse * 0.65
		_outer_mat.albedo_color = Color(0.2 * pulse_glow, 0.95 * pulse_glow, 0.52 * pulse_glow, 0.68)

	if GameManager.current_state != GameManager.GameState.PLAYING:
		return

	if _player_inside:
		extract_progress = minf(1.0, extract_progress + (delta / maxf(0.1, extract_duration_sec)))
		evac_progress_changed.emit(extract_progress)
		if extract_progress >= 1.0:
			_extracted = true
			GameManager.complete_evacuation()
			return
	elif extract_progress > 0.0:
		extract_progress = maxf(0.0, extract_progress - (delta * 0.4))
		evac_progress_changed.emit(extract_progress)

	if _progress_ring != null:
		_progress_ring.visible = extract_progress > 0.01
		var ring_scale: float = lerpf(0.6, zone_radius, extract_progress)
		_progress_ring.scale = Vector3(ring_scale, 1.0, ring_scale)


func activate() -> void:
	if is_active:
		return
	is_active = true

	if _beacon_light != null:
		_beacon_light.light_color = Color(0.22, 0.98, 0.55)
		_beacon_light.light_energy = 3.2
		_beacon_light.omni_range = 10.0

	if _pillar_mat != null:
		_pillar_mat.albedo_color = Color(0.32, 1.38, 0.78, 0.36)

	if _outer_mat != null:
		_outer_mat.albedo_color = Color(0.3, 1.42, 0.76, 0.68)

	SoundManager.play_sfx(&"evac_beacon", 0.0, 0.98, 1.02, 1.0, 300)
	GameManager.offer_evacuation()
	evac_activated.emit()


func _apply_locked_visuals() -> void:
	if _beacon_light != null:
		_beacon_light.light_color = Color(0.35, 0.45, 0.6)
		_beacon_light.light_energy = 0.25
		_beacon_light.omni_range = 4.0

	if _pillar_mat != null:
		_pillar_mat.albedo_color = Color(0.25, 0.32, 0.42, 0.08)

	if _outer_mat != null:
		_outer_mat.albedo_color = Color(0.4, 0.48, 0.6, 0.22)

	if _progress_ring != null:
		_progress_ring.visible = false


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_inside = true


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_inside = false
