extends Node3D
## Flying companion bot / drone (Echo or Beacon) selected in Crew tab.
## Echo: agile recon drone that boosts XP magnet radius & fires quick cyan pulses.
## Beacon: warm lantern drone that casts a light aura & fires solar pulses.

var _player: Node3D = null
var _horde: Node3D = null
var _xp_gems: Node3D = null
var _bot_id: String = "echo"
var _time: float = 0.0
var _fire_cd: float = 1.2
var _beam_timer: float = 0.0

var _visual_root: Node3D = null
var _beam_mesh: MeshInstance3D = null
var _beam_mat: StandardMaterial3D = null


func setup(player: Node3D, horde: Node3D, xp_gems: Node3D) -> void:
	_player = player
	_horde = horde
	_xp_gems = xp_gems
	_bot_id = GameManager.selected_pet_id if not GameManager.selected_pet_id.is_empty() else "echo"

	_clear_children()
	_build_visuals()

	if _player != null:
		global_position = _player.global_position + Vector3(1.5, 2.0, 0.8)

	# Echo grants an immediate magnet pull bonus to help sweep XP/salvage.
	if _bot_id == "echo" and _xp_gems != null and _xp_gems.has_method("boost_magnet_radius"):
		_xp_gems.call("boost_magnet_radius", 2.0)


func _physics_process(delta: float) -> void:
	if _visual_root == null or not is_instance_valid(_player):
		return
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return

	_time += delta
	var hover_offset: Vector3 = Vector3(
		1.45 + sin(_time * 1.6) * 0.35,
		2.05 + sin(_time * 3.1) * 0.2,
		0.85 + cos(_time * 1.4) * 0.3
	)
	var target_pos: Vector3 = _player.global_position + hover_offset
	var blend: float = 1.0 - exp(-6.5 * delta)
	global_position = global_position.lerp(target_pos, blend)
	_visual_root.rotation.y += delta * 1.8

	if _beam_timer > 0.0:
		_beam_timer = maxf(0.0, _beam_timer - delta)
		if _beam_timer <= 0.0:
			_beam_mesh.visible = false
		else:
			var col: Color = _beam_mat.albedo_color
			col.a = clampf(_beam_timer / 0.14, 0.0, 1.0)
			_beam_mat.albedo_color = col

	_fire_cd -= delta
	if _fire_cd <= 0.0 and is_instance_valid(_horde):
		var target_idx: int = int(_horde.call("find_nearest_enemy", global_position, 10.5))
		if target_idx >= 0:
			var enemy_pos: Vector3 = _horde.call("get_enemy_position", target_idx)
			var is_beacon: bool = _bot_id == "beacon"
			var dmg: float = 12.0 if is_beacon else 9.0
			var blind_sec: float = 0.4 if is_beacon else 0.0
			var kb_dir: Vector3 = enemy_pos - global_position
			var died: bool = bool(_horde.call("damage_enemy", target_idx, dmg, kb_dir, 2.8, false, blind_sec))
			if died:
				var dead_list: Array[int] = [target_idx]
				_horde.call("finalize_deaths", dead_list)
			_fire_beam(global_position, enemy_pos + Vector3(0.0, 0.85, 0.0))
			_fire_cd = 1.55 if is_beacon else 1.25
		else:
			_fire_cd = 0.25


func _fire_beam(from_pos: Vector3, to_pos: Vector3) -> void:
	if _beam_mesh == null:
		return
	var diff: Vector3 = to_pos - from_pos
	var dist: float = diff.length()
	if dist < 0.05:
		return
	_beam_mesh.global_position = (from_pos + to_pos) * 0.5
	if absf(diff.y / dist) < 0.99:
		_beam_mesh.look_at(to_pos, Vector3.UP)
	_beam_mesh.scale = Vector3(0.11, 0.11, dist)
	var base_col: Color = Color(1.5, 1.15, 0.35, 0.9) if _bot_id == "beacon" else Color(0.42, 1.35, 1.65, 0.9)
	_beam_mat.albedo_color = base_col
	_beam_mesh.visible = true
	_beam_timer = 0.14


func _build_visuals() -> void:
	var is_beacon: bool = _bot_id == "beacon"
	_visual_root = Node3D.new()
	_visual_root.name = "BotVisual"
	add_child(_visual_root)

	var hull_mat: StandardMaterial3D = StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.82, 0.62, 0.22) if is_beacon else Color(0.24, 0.29, 0.35)
	hull_mat.roughness = 0.45
	hull_mat.metallic = 0.55

	var core_mat: StandardMaterial3D = StandardMaterial3D.new()
	core_mat.albedo_color = Color(1.0, 0.85, 0.32) if is_beacon else Color(0.38, 0.92, 1.0)
	core_mat.emission_enabled = true
	core_mat.emission = core_mat.albedo_color
	core_mat.emission_energy_multiplier = 2.4

	var body: MeshInstance3D = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.52
	sphere.radial_segments = 12
	sphere.rings = 8
	body.mesh = sphere
	body.material_override = hull_mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(body)

	var eye: MeshInstance3D = MeshInstance3D.new()
	var eye_box: BoxMesh = BoxMesh.new()
	eye_box.size = Vector3(0.34, 0.12, 0.34)
	eye.mesh = eye_box
	eye.material_override = core_mat
	eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(eye)

	var fin: MeshInstance3D = MeshInstance3D.new()
	var fin_box: BoxMesh = BoxMesh.new()
	fin_box.size = Vector3(0.88, 0.06, 0.18)
	fin.mesh = fin_box
	fin.material_override = hull_mat
	fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(fin)

	if is_beacon:
		var light: OmniLight3D = OmniLight3D.new()
		light.light_color = Color(1.0, 0.86, 0.45)
		light.light_energy = 1.6
		light.omni_range = 6.5
		light.shadow_enabled = false
		_visual_root.add_child(light)

	_beam_mat = StandardMaterial3D.new()
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)

	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.name = "BotBeam"
	var beam_box: BoxMesh = BoxMesh.new()
	beam_box.size = Vector3(1.0, 1.0, 1.0)
	_beam_mesh.mesh = beam_box
	_beam_mesh.material_override = _beam_mat
	_beam_mesh.top_level = true
	_beam_mesh.visible = false
	_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam_mesh)


func _clear_children() -> void:
	for child in get_children():
		child.queue_free()
	_visual_root = null
	_beam_mesh = null
