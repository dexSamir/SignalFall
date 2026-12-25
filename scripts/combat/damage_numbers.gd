extends Node3D
## Pooled floating 3D damage numbers (zero runtime allocations on mobile).
## Supports normal hits (white/cyan) and enlarged yellow crit pops.

const POOL_SIZE: int = 48

var _labels: Array[Label3D] = []
var _velocities: PackedVector3Array = PackedVector3Array()
var _ages: PackedFloat32Array = PackedFloat32Array()
var _lifetimes: PackedFloat32Array = PackedFloat32Array()
var _base_scales: PackedFloat32Array = PackedFloat32Array()
var _is_crit: PackedByteArray = PackedByteArray()
var _active: PackedByteArray = PackedByteArray()
var _write_cursor: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_velocities.resize(POOL_SIZE)
	_ages.resize(POOL_SIZE)
	_lifetimes.resize(POOL_SIZE)
	_base_scales.resize(POOL_SIZE)
	_is_crit.resize(POOL_SIZE)
	_active.resize(POOL_SIZE)

	for i in range(POOL_SIZE):
		var lbl: Label3D = Label3D.new()
		lbl.name = "DmgNum_%02d" % i
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.font_size = 56
		lbl.pixel_size = 0.0085
		lbl.outline_size = 10
		lbl.outline_modulate = Color(0.02, 0.03, 0.06, 0.92)
		lbl.visible = false
		lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lbl)
		_labels.append(lbl)
		_active[i] = 0


func _process(delta: float) -> void:
	for i in range(POOL_SIZE):
		if _active[i] == 0:
			continue

		_ages[i] += delta
		var life: float = _lifetimes[i]
		if _ages[i] >= life:
			_active[i] = 0
			_labels[i].visible = false
			continue

		var t: float = _ages[i] / life
		var lbl: Label3D = _labels[i]
		_velocities[i].y -= 4.2 * delta
		lbl.global_position += _velocities[i] * delta

		# Pop-in curve for crits; gentle settle for normal hits.
		var target_scale: float = _base_scales[i]
		var pop: float = 1.0
		if _is_crit[i] == 1:
			pop = lerpf(1.45, 1.0, minf(1.0, t * 4.0))
		else:
			pop = lerpf(1.18, 0.95, minf(1.0, t * 3.0))
		lbl.scale = Vector3.ONE * (target_scale * pop)

		var col: Color = lbl.modulate
		col.a = clampf(1.0 - pow(t, 1.8), 0.0, 1.0)
		lbl.modulate = col


func spawn_number(world_pos: Vector3, amount: float, is_crit: bool = false, custom_color: Color = Color(0, 0, 0, 0)) -> void:
	var slot: int = _acquire_slot()
	var lbl: Label3D = _labels[slot]

	var display_val: int = maxi(1, int(round(amount)))
	lbl.text = "%d!" % display_val if is_crit else str(display_val)
	lbl.global_position = world_pos + Vector3(
		_rng.randf_range(-0.32, 0.32),
		_rng.randf_range(1.65, 2.05),
		_rng.randf_range(-0.22, 0.22)
	)

	if custom_color.a > 0.0:
		lbl.modulate = custom_color
	elif is_crit:
		lbl.modulate = Color(1.0, 0.88, 0.16, 1.0)
	else:
		lbl.modulate = Color(0.92, 0.97, 1.0, 1.0)

	_velocities[slot] = Vector3(_rng.randf_range(-1.1, 1.1), _rng.randf_range(3.0, 3.8) if is_crit else _rng.randf_range(2.2, 2.9), _rng.randf_range(-0.5, 0.5))
	_ages[slot] = 0.0
	_lifetimes[slot] = 0.72 if is_crit else 0.52
	_base_scales[slot] = 1.48 if is_crit else 1.0
	_is_crit[slot] = 1 if is_crit else 0
	_active[slot] = 1
	lbl.scale = Vector3.ONE * (_base_scales[slot] * (1.45 if is_crit else 1.18))
	lbl.visible = true


func _acquire_slot() -> int:
	for attempt in range(POOL_SIZE):
		var idx: int = (_write_cursor + attempt) % POOL_SIZE
		if _active[idx] == 0:
			_write_cursor = (idx + 1) % POOL_SIZE
			return idx
	var steal_idx: int = _write_cursor
	_write_cursor = (_write_cursor + 1) % POOL_SIZE
	return steal_idx
