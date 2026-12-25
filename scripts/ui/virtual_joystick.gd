extends Control
## Multi-touch virtual joystick for one-handed mobile control.
## Tracks a single touch index so the Dash button can be pressed simultaneously.

signal direction_changed(direction: Vector2)

@export var deadzone: float = 0.14
@export var max_radius: float = 95.0
@export var base_color: Color = Color(0.75, 0.88, 1.0, 0.18)
@export var ring_color: Color = Color(0.45, 0.88, 1.0, 0.42)
@export var knob_color: Color = Color(0.65, 0.94, 1.0, 0.78)

var output: Vector2 = Vector2.ZERO

var _active_touch_id: int = -1
var _base_center: Vector2 = Vector2.ZERO
var _knob_offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base_center = size * 0.5
	resized.connect(_on_resized)
	queue_redraw()


func _on_resized() -> void:
	if _active_touch_id == -1:
		_base_center = size * 0.5
		queue_redraw()


func _input(event: InputEvent) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		if _active_touch_id != -1:
			_reset()
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			if _active_touch_id == -1 and get_global_rect().has_point(touch.position):
				_active_touch_id = touch.index
				_base_center = touch.position - global_position
				_update_knob(touch.position)
		elif touch.index == _active_touch_id:
			_reset()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if drag.index == _active_touch_id:
			_update_knob(drag.position)


func _draw() -> void:
	draw_circle(_base_center, max_radius, base_color)
	draw_arc(_base_center, max_radius, 0.0, TAU, 48, ring_color, 4.0, true)
	draw_circle(_base_center + _knob_offset, max_radius * 0.36, knob_color)


func _update_knob(global_pos: Vector2) -> void:
	var local_pos: Vector2 = global_pos - global_position
	var delta_vec: Vector2 = local_pos - _base_center
	var dist: float = delta_vec.length()

	if dist > max_radius and dist > 0.0:
		delta_vec = (delta_vec / dist) * max_radius

	_knob_offset = delta_vec
	var normalized_mag: float = clampf(dist / maxf(1.0, max_radius), 0.0, 1.0)
	if normalized_mag < deadzone:
		output = Vector2.ZERO
	else:
		var rescaled: float = (normalized_mag - deadzone) / (1.0 - deadzone)
		output = delta_vec.normalized() * clampf(rescaled, 0.0, 1.0)

	direction_changed.emit(output)
	queue_redraw()


func _reset() -> void:
	_active_touch_id = -1
	_base_center = size * 0.5
	_knob_offset = Vector2.ZERO
	output = Vector2.ZERO
	direction_changed.emit(Vector2.ZERO)
	queue_redraw()
