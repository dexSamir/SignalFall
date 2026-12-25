extends CanvasLayer
## Pause-safe Level Up overlay presenting 3 dynamic upgrade / synergy / evolution cards.
## Queues multiple level-ups if gained simultaneously and highlights evolutions in gold.

var _player: Node3D = null
var _weapon_manager: Node3D = null
var _xp_gems: Node3D = null
var _pending_levels: Array[int] = []
var _showing: bool = false

@onready var _backdrop: ColorRect = $Backdrop
@onready var _title_label: Label = $Backdrop/CenterMargin/VBox/HeaderPanel/HeaderVBox/TitleLabel
@onready var _cards_container: VBoxContainer = $Backdrop/CenterMargin/VBox/CardsContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _backdrop != null:
		_backdrop.visible = false
	GameManager.run_ended.connect(_on_run_ended)


func setup(player: Node3D, weapon_manager: Node3D, xp_gems: Node3D) -> void:
	_player = player
	_weapon_manager = weapon_manager
	_xp_gems = xp_gems
	_pending_levels.clear()
	_showing = false
	if _backdrop != null:
		_backdrop.visible = false
	if _xp_gems != null and _xp_gems.has_signal("leveled_up"):
		if not _xp_gems.is_connected("leveled_up", _on_leveled_up):
			_xp_gems.connect("leveled_up", _on_leveled_up)


func _on_leveled_up(new_level: int) -> void:
	if not GameManager.run_active:
		return
	_pending_levels.append(new_level)
	if not _showing:
		_show_next_level_up()


func _show_next_level_up() -> void:
	if _pending_levels.is_empty() or not GameManager.run_active or _weapon_manager == null:
		_showing = false
		if _backdrop != null:
			_backdrop.visible = false
		if GameManager.current_state == GameManager.GameState.LEVEL_UP:
			GameManager.set_state(GameManager.GameState.PLAYING)
		return

	_showing = true
	var lvl: int = _pending_levels.pop_front()
	if _title_label != null:
		_title_label.text = "SƏVİYYƏ ARTDI!  (LV %d)" % lvl

	GameManager.set_state(GameManager.GameState.LEVEL_UP)
	_populate_cards()
	if _backdrop != null:
		_backdrop.visible = true


func _populate_cards() -> void:
	for child in _cards_container.get_children():
		child.queue_free()

	var choices: Array[Dictionary] = _weapon_manager.call("get_upgrade_choices", 3)
	for choice in choices:
		_cards_container.add_child(_build_card_button(choice))


func _build_card_button(choice: Dictionary) -> Button:
	var kind: String = str(choice.get("kind", "passive"))
	var is_evo: bool = kind == "evolution"
	var is_new: bool = kind == "new"
	var is_passive: bool = kind == "passive"

	var bg: Color = Color(0.24, 0.17, 0.04, 0.98) if is_evo else (Color(0.08, 0.13, 0.19, 0.97) if is_new else Color(0.09, 0.11, 0.16, 0.96))
	var bg_hover: Color = Color(0.32, 0.22, 0.06, 0.99) if is_evo else Color(0.14, 0.18, 0.25, 0.99)
	var border: Color = Color(1.0, 0.82, 0.24, 1.0) if is_evo else (Color(0.38, 0.88, 1.0, 0.9) if is_new else (Color(0.32, 0.92, 0.58, 0.85) if is_passive else Color(0.88, 0.68, 0.28, 0.85)))
	var badge_color: Color = Color(1.0, 0.88, 0.28) if is_evo else border

	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0, 215)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal", _make_style(bg, border, 4 if is_evo else 2, 18))
	btn.add_theme_stylebox_override("hover", _make_style(bg_hover, border, 4, 18))
	btn.add_theme_stylebox_override("pressed", _make_style(bg_hover, Color.WHITE, 4, 18))

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 8)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER

	var badge: Label = Label.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.text = str(choice.get("badge", "UPGRADE"))
	badge.add_theme_font_size_override("font_size", 24 if is_evo else 21)
	badge.add_theme_color_override("font_color", badge_color)

	var title: Label = Label.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = str(choice.get("title", ""))
	title.add_theme_font_size_override("font_size", 36 if is_evo else 32)
	title.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78) if is_evo else Color.WHITE)

	var desc: Label = Label.new()
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc.text = str(choice.get("desc", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 23)
	desc.add_theme_color_override("font_color", Color(0.86, 0.9, 0.95))

	var synergy: Label = Label.new()
	synergy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	synergy.text = str(choice.get("synergy", ""))
	synergy.add_theme_font_size_override("font_size", 20)
	synergy.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35) if is_evo else Color(0.55, 0.88, 1.0))

	vbox.add_child(badge)
	vbox.add_child(title)
	vbox.add_child(desc)
	vbox.add_child(synergy)
	margin.add_child(vbox)
	btn.add_child(margin)

	var captured_choice: Dictionary = choice
	btn.pressed.connect(func() -> void: _on_card_selected(captured_choice))
	return btn


func _on_card_selected(choice: Dictionary) -> void:
	var kind: String = str(choice.get("kind", "passive"))
	var item_id: String = str(choice.get("id", ""))

	if kind == "evolution":
		_weapon_manager.call("evolve_weapon", item_id)
	elif kind == "new" or kind == "upgrade":
		_weapon_manager.call("add_or_upgrade_weapon", item_id)
		SoundManager.play_sfx(&"ui_click", -2.0, 0.96, 1.06, 1.0, 40)
	else:
		_weapon_manager.call("apply_passive", item_id, _player, _xp_gems)
		SoundManager.play_sfx(&"ui_click", -2.0, 0.96, 1.06, 1.0, 40)

	if _pending_levels.is_empty():
		_showing = false
		if _backdrop != null:
			_backdrop.visible = false
		GameManager.set_state(GameManager.GameState.PLAYING)
	else:
		_show_next_level_up()


func _on_run_ended(_evacuated: bool, _summary: Dictionary) -> void:
	_pending_levels.clear()
	_showing = false
	if _backdrop != null:
		_backdrop.visible = false


func _make_style(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = width
	sb.border_width_top = width
	sb.border_width_right = width
	sb.border_width_bottom = width
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	return sb
