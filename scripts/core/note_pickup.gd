extends Area3D
## Glowing Lab Note / Radio Log pickup for Blackout District (Project Lumen).
## When the player touches it, calls GameManager.discover_note(note_id).

@export var note_id: String = "note_lumen_01"
@export var note_title: String = "Radio Qeydi #01"

var _collected: bool = false
var _time: float = 0.0
var _mesh: MeshInstance3D = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	_build_visuals()


func _process(delta: float) -> void:
	if _collected or _mesh == null:
		return
	_time += delta
	_mesh.position.y = 0.72 + sin(_time * 3.0) * 0.14
	_mesh.rotation.y = _time * 1.4


func _build_visuals() -> void:
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 1.65
	shape_node.shape = sphere
	shape_node.position = Vector3(0.0, 0.8, 0.0)
	add_child(shape_node)

	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.55, 0.42, 0.18)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.92, 1.0, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.35, 0.88, 1.0)
	mat.emission_energy_multiplier = 2.6
	box.material = mat

	_mesh = MeshInstance3D.new()
	_mesh.mesh = box
	_mesh.position = Vector3(0.0, 0.72, 0.0)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)

	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 1.15
	torus.outer_radius = 1.32
	torus.rings = 28
	torus.ring_segments = 8
	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.42, 1.32, 1.55, 0.6)
	torus.material = ring_mat
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.06, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	var light: OmniLight3D = OmniLight3D.new()
	light.position = Vector3(0.0, 1.4, 0.0)
	light.light_color = Color(0.45, 0.92, 1.0)
	light.light_energy = 1.8
	light.omni_range = 5.5
	light.shadow_enabled = false
	add_child(light)


func _on_body_entered(body: Node3D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	SoundManager.play_sfx(&"note_discovered", 0.0, 0.98, 1.04, 1.0, 200)
	GameManager.discover_note(note_id)
	queue_free()
