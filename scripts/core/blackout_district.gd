extends Node3D
## Blackout District map controller (Phase 3 vertical slice).
## Builds modular ground tiles with MultiMeshInstance3D (1 draw call), perimeter walls,
## sparse cover pillars, manages the 3 generators, and unlocks the evacuation zone.

const NOTE_PICKUP_SCRIPT: Script = preload("res://scripts/core/note_pickup.gd")

@export var arena_half_size: float = 28.0
@export var tile_size: float = 4.0
@export var evac_unlock_generators: int = 1
@export var evac_unlock_time_sec: float = 45.0

var _generators: Array[Node3D] = []
var _evac_unlocked: bool = false

@onready var _player: CharacterBody3D = $Player
@onready var _camera: Camera3D = $FollowCamera
@onready var _environment_root: Node3D = $EnvironmentGeo
@onready var _generators_root: Node3D = $Generators
@onready var _evac_zone: Area3D = $EvacZone
@onready var _damage_numbers: Node3D = $DamageNumbers
@onready var _xp_gems: Node3D = $XPGemManager
@onready var _enemy_horde: Node3D = $EnemyHordeManager
@onready var _weapon_manager: Node3D = $WeaponManager
@onready var _companion_bot: Node3D = $CompanionBot
@onready var _hud: CanvasLayer = $TestHUD
@onready var _level_up_overlay: CanvasLayer = $LevelUpOverlay


func _ready() -> void:
	_build_modular_floor()
	_build_grass_patches()
	_build_perimeter_walls()
	_build_cover_props()
	_collect_generators()
	_spawn_note_pickups()

	GameManager.generator_activated.connect(_on_generator_activated)
	if not GameManager.run_active:
		GameManager.start_run("blackout_district", "", "", _generators.size())

	if _camera != null and _camera.has_method("set_target") and _player != null:
		_camera.call("set_target", _player, true)

	if _enemy_horde != null and _enemy_horde.has_method("setup") and _player != null:
		_enemy_horde.call("setup", _player, self, _damage_numbers)

	if _xp_gems != null and _xp_gems.has_method("setup") and _player != null:
		_xp_gems.call("setup", _player)

	if _companion_bot != null and _companion_bot.has_method("setup") and _player != null:
		_companion_bot.call("setup", _player, _enemy_horde, _xp_gems)

	if _weapon_manager != null and _weapon_manager.has_method("setup") and _player != null:
		_weapon_manager.call("setup", _player, _enemy_horde)

	if _level_up_overlay != null and _level_up_overlay.has_method("setup"):
		_level_up_overlay.call("setup", _player, _weapon_manager, _xp_gems)

	if _enemy_horde != null and _xp_gems != null and _enemy_horde.has_signal("enemy_killed"):
		_enemy_horde.connect("enemy_killed", Callable(_xp_gems, "spawn_gem_for_enemy"))

	if _player != null and _player.has_signal("flash_burst_triggered"):
		_player.connect("flash_burst_triggered", _on_player_flash_burst)

	if _hud != null and _hud.has_method("bind_player") and _player != null:
		_hud.call("bind_player", _player, self, _enemy_horde, _xp_gems, _weapon_manager)


func _process(_delta: float) -> void:
	if _evac_unlocked or not GameManager.run_active:
		return
	if GameManager.run_time_sec >= evac_unlock_time_sec:
		_unlock_evac()


func is_point_in_safe_zone(world_point: Vector3) -> bool:
	for gen in _generators:
		if gen != null and gen.has_method("is_point_in_safe_zone"):
			if bool(gen.call("is_point_in_safe_zone", world_point)):
				return true
	if _weapon_manager != null and _weapon_manager.has_method("is_point_in_light_beacon"):
		if bool(_weapon_manager.call("is_point_in_light_beacon", world_point)):
			return true
	return false


func get_lit_generator_positions() -> PackedVector3Array:
	var result: PackedVector3Array = PackedVector3Array()
	for gen in _generators:
		if gen != null and bool(gen.get("is_lit")):
			result.append(gen.global_position)
	if _weapon_manager != null and _weapon_manager.has_method("get_active_beacon_positions"):
		var beacons: PackedVector3Array = _weapon_manager.call("get_active_beacon_positions")
		for bpos in beacons:
			result.append(bpos)
	return result


func _on_player_flash_burst(origin: Vector3, radius: float) -> void:
	if _enemy_horde != null and _enemy_horde.has_method("apply_flash_burst"):
		_enemy_horde.call("apply_flash_burst", origin, radius, 22.0, 15.0, 1.4)


func get_generators() -> Array[Node3D]:
	return _generators


func get_evac_zone() -> Area3D:
	return _evac_zone


func _collect_generators() -> void:
	_generators.clear()
	if _generators_root == null:
		return
	for child in _generators_root.get_children():
		if child is Node3D:
			_generators.append(child as Node3D)


func _spawn_note_pickups() -> void:
	var note_defs: Array[Dictionary] = [
		{"id": "note_lumen_01", "title": "Radio Qeydi #01 — Sönmə Gecəsi", "pos": Vector3(-5.5, 0.0, -3.5)},
		{"id": "note_lumen_02", "title": "Lab Qeydi #04 — Hound & Stalker", "pos": Vector3(9.5, 0.0, -12.5)},
	]
	for item in note_defs:
		var nid: String = str(item["id"])
		if GameManager.discovered_notes.has(nid):
			continue
		var pickup: Area3D = Area3D.new()
		pickup.name = "NotePickup_%s" % nid
		pickup.set_script(NOTE_PICKUP_SCRIPT)
		pickup.position = item["pos"]
		pickup.set("note_id", nid)
		pickup.set("note_title", str(item["title"]))
		add_child(pickup)


func _on_generator_activated(_generator_id: String, lit_count: int, _total_count: int) -> void:
	if not _evac_unlocked and lit_count >= evac_unlock_generators:
		_unlock_evac()


func _unlock_evac() -> void:
	if _evac_unlocked:
		return
	_evac_unlocked = true
	if _evac_zone != null and _evac_zone.has_method("activate"):
		_evac_zone.call("activate")


func _build_modular_floor() -> void:
	var tiles_per_side: int = int(floor((arena_half_size * 2.0) / tile_size))
	var total_tiles: int = tiles_per_side * tiles_per_side

	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(tile_size - 0.14, 0.2, tile_size - 0.14)

	var tile_mat: StandardMaterial3D = StandardMaterial3D.new()
	tile_mat.vertex_color_use_as_albedo = true
	tile_mat.roughness = 0.9
	tile_mat.metallic = 0.04
	mesh.material = tile_mat

	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = total_tiles

	var start_coord: float = -arena_half_size + (tile_size * 0.5)
	var idx: int = 0
	for gx in range(tiles_per_side):
		for gz in range(tiles_per_side):
			var px: float = start_coord + float(gx) * tile_size
			var pz: float = start_coord + float(gz) * tile_size
			multimesh.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(px, -0.1, pz)))

			# Daylight / golden dusk palette: weathered sunlit asphalt + dusty ochre road avenue.
			var checker: bool = ((gx + gz) % 2) == 0
			var is_avenue: bool = absf(px) <= tile_size * 1.1 or absf(pz + 4.0) <= tile_size * 0.65
			var is_outer: bool = absf(px) >= arena_half_size - 8.0 or absf(pz) >= arena_half_size - 8.0
			var color: Color
			if is_avenue:
				color = Color(0.56, 0.48, 0.36) if checker else Color(0.50, 0.43, 0.32)
			elif is_outer:
				color = Color(0.42, 0.45, 0.34) if checker else Color(0.38, 0.41, 0.31)
			else:
				color = Color(0.39, 0.40, 0.42) if checker else Color(0.34, 0.35, 0.37)
			multimesh.set_instance_color(idx, color)
			idx += 1

	var mm_instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mm_instance.name = "ModularFloorTiles"
	mm_instance.multimesh = multimesh
	mm_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_environment_root.add_child(mm_instance)

	# Warm dusty crack seam base slightly below the tile tops.
	var base_mesh: PlaneMesh = PlaneMesh.new()
	base_mesh.size = Vector2(arena_half_size * 2.0 + 4.0, arena_half_size * 2.0 + 4.0)
	var base_mat: StandardMaterial3D = StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.28, 0.24, 0.19)
	base_mat.roughness = 0.96
	base_mesh.material = base_mat

	var base_plane: MeshInstance3D = MeshInstance3D.new()
	base_plane.name = "FloorSeamBase"
	base_plane.mesh = base_mesh
	base_plane.position = Vector3(0.0, -0.02, 0.0)
	base_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_environment_root.add_child(base_plane)

	# Flat floor collider whose top surface sits at y = 0.0.
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.name = "FloorCollider"
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_shape_node: CollisionShape3D = CollisionShape3D.new()
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(arena_half_size * 2.0 + 4.0, 1.0, arena_half_size * 2.0 + 4.0)
	floor_shape_node.shape = floor_box
	floor_body.add_child(floor_shape_node)
	_environment_root.add_child(floor_body)


func _build_grass_patches() -> void:
	var patches: Array[Vector3] = [
		Vector3(-21.0, 0.015, 16.0), Vector3(-16.0, 0.015, 18.0), Vector3(17.0, 0.015, 15.0),
		Vector3(21.0, 0.015, 19.0), Vector3(-22.0, 0.015, 4.0), Vector3(22.0, 0.015, 2.0),
		Vector3(-20.0, 0.015, -11.0), Vector3(20.0, 0.015, -12.0), Vector3(-12.0, 0.015, -19.0),
		Vector3(12.0, 0.015, -20.0), Vector3(-8.0, 0.015, 12.0), Vector3(8.5, 0.015, 11.5),
		Vector3(-11.0, 0.015, 2.5), Vector3(11.0, 0.015, 3.0), Vector3(-18.5, 0.015, -21.0),
		Vector3(19.0, 0.015, -20.5), Vector3(-23.0, 0.015, -18.0), Vector3(23.0, 0.015, -4.5),
	]

	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = Vector2(3.6, 3.2)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mesh.material = mat

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = patches.size()

	for i in range(patches.size()):
		var yaw: float = float(i) * 0.72
		var scale_f: float = 0.8 + float(i % 4) * 0.22
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(scale_f, 1.0, scale_f)), patches[i]))
		mm.set_instance_color(i, Color(0.32, 0.48, 0.22) if (i % 2 == 0) else Color(0.38, 0.52, 0.24))

	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = "OvergrownGrassPatches"
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_environment_root.add_child(inst)


func _build_perimeter_walls() -> void:
	var wall_mat: StandardMaterial3D = StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.50, 0.46, 0.41)
	wall_mat.roughness = 0.9

	var trim_mat: StandardMaterial3D = StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.62, 0.28, 0.14)
	trim_mat.roughness = 0.72
	trim_mat.metallic = 0.35

	var span: float = arena_half_size * 2.0 + 1.2
	var h: float = 2.6
	var t: float = 1.2

	_spawn_solid_box("WallNorth", Vector3(0.0, h * 0.5, -arena_half_size - t * 0.5), Vector3(span, h, t), wall_mat)
	_spawn_solid_box("WallSouth", Vector3(0.0, h * 0.5, arena_half_size + t * 0.5), Vector3(span, h, t), wall_mat)
	_spawn_solid_box("WallWest", Vector3(-arena_half_size - t * 0.5, h * 0.5, 0.0), Vector3(t, h, span), wall_mat)
	_spawn_solid_box("WallEast", Vector3(arena_half_size + t * 0.5, h * 0.5, 0.0), Vector3(t, h, span), wall_mat)

	# Emissive corner warning beacons for fast orientation in darkness.
	var corner_offsets: Array[Vector3] = [
		Vector3(-arena_half_size + 0.5, 2.75, -arena_half_size + 0.5),
		Vector3(arena_half_size - 0.5, 2.75, -arena_half_size + 0.5),
		Vector3(-arena_half_size + 0.5, 2.75, arena_half_size - 0.5),
		Vector3(arena_half_size - 0.5, 2.75, arena_half_size - 0.5),
	]
	for i in range(corner_offsets.size()):
		var marker: MeshInstance3D = MeshInstance3D.new()
		marker.name = "CornerBeacon_%d" % i
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(1.1, 0.35, 1.1)
		marker.mesh = box
		marker.material_override = trim_mat
		marker.position = corner_offsets[i]
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_environment_root.add_child(marker)


func _build_cover_props() -> void:
	var rust_mat: StandardMaterial3D = StandardMaterial3D.new()
	rust_mat.albedo_color = Color(0.58, 0.28, 0.15)
	rust_mat.roughness = 0.78
	rust_mat.metallic = 0.22

	var concrete_mat: StandardMaterial3D = StandardMaterial3D.new()
	concrete_mat.albedo_color = Color(0.55, 0.51, 0.46)
	concrete_mat.roughness = 0.88
	concrete_mat.metallic = 0.04

	# Sparse sunlit urban barricades & rusted containers clear of spawn, generators, and evac.
	var props: Array[Dictionary] = [
		{"pos": Vector3(-7.0, 1.3, 2.0), "size": Vector3(2.2, 2.6, 2.2), "rust": false},
		{"pos": Vector3(7.0, 1.3, 2.0), "size": Vector3(2.2, 2.6, 2.2), "rust": false},
		{"pos": Vector3(-8.5, 1.1, -10.5), "size": Vector3(3.2, 2.2, 1.3), "rust": true},
		{"pos": Vector3(8.5, 1.1, -10.5), "size": Vector3(3.2, 2.2, 1.3), "rust": true},
		{"pos": Vector3(-18.0, 1.5, 9.0), "size": Vector3(2.8, 3.0, 2.8), "rust": true},
		{"pos": Vector3(18.0, 1.5, 9.0), "size": Vector3(2.8, 3.0, 2.8), "rust": true},
		{"pos": Vector3(-16.5, 1.4, -15.5), "size": Vector3(2.5, 2.8, 2.5), "rust": false},
		{"pos": Vector3(16.5, 1.4, -15.5), "size": Vector3(2.5, 2.8, 2.5), "rust": false},
	]

	for i in range(props.size()):
		var item: Dictionary = props[i]
		_spawn_solid_box("Cover_%d" % i, item["pos"], item["size"], rust_mat if bool(item["rust"]) else concrete_mat)


func _spawn_solid_box(box_name: String, pos: Vector3, box_size: Vector3, mat: Material) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = box_name
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0

	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = box_size
	shape_node.shape = box_shape
	body.add_child(shape_node)

	var mesh_node: MeshInstance3D = MeshInstance3D.new()
	var box_mesh: BoxMesh = BoxMesh.new()
	box_mesh.size = box_size
	mesh_node.mesh = box_mesh
	mesh_node.material_override = mat
	body.add_child(mesh_node)

	_environment_root.add_child(body)
