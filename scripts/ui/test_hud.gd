extends CanvasLayer
## Minimal test HUD for Phase 3 & 4 verification:
## Virtual joystick, Dash button, HP/XP bars, Wave/Kill counter, Generator/Evac status, and debug line.

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main_menu.tscn"
const NOTE_TITLES: Dictionary = {
	"note_lumen_01": "Radio Qeydi #01 — Sönmə Gecəsi",
	"note_lumen_02": "Lab Qeydi #04 — Hound & Stalker",
	"note_lumen_03": "Evakuasiya Protokolu — Sector B",
}

@export var show_debug_weapon_button: bool = false

var _player: Node3D = null
var _level: Node3D = null
var _horde: Node3D = null
var _xp_gems: Node3D = null
var _weapon_manager: Node3D = null
var _kills: int = 0
var _player_level: int = 1
var _last_event_text: String = "Hazır"
var _toast_timer: float = 0.0

@onready var _joystick: Control = $Root/VirtualJoystick
@onready var _dash_button: Button = $Root/DashButton
@onready var _weapon_test_button: Button = $Root/WeaponTestButton
@onready var _gen_label: Label = $Root/TopBar/VBox/Row/GenLabel
@onready var _evac_label: Label = $Root/TopBar/VBox/Row/EvacLabel
@onready var _timer_label: Label = $Root/TopBar/VBox/Row/TimerLabel
@onready var _wave_kill_label: Label = $Root/TopBar/VBox/StatsRow/WaveKillLabel
@onready var _hp_bar: ProgressBar = $Root/TopBar/VBox/StatsRow/HPBar
@onready var _xp_bar: ProgressBar = $Root/TopBar/VBox/XPRow/XPBar
@onready var _lv_label: Label = $Root/TopBar/VBox/XPRow/LevelLabel
@onready var _weapon_label: Label = $Root/TopBar/VBox/WeaponLabel
@onready var _debug_label: Label = $Root/TopBar/VBox/DebugLabel
@onready var _toast_panel: PanelContainer = $Root/ToastPanel
@onready var _toast_label: Label = $Root/ToastPanel/ToastLabel
@onready var _result_panel: PanelContainer = $Root/ResultPanel
@onready var _result_body: Label = $Root/ResultPanel/VBox/ResultBody
@onready var _restart_button: Button = $Root/ResultPanel/VBox/ButtonRow/RestartButton
@onready var _menu_button: Button = $Root/ResultPanel/VBox/ButtonRow/MenuButton


func _ready() -> void:
	if _joystick != null:
		_joystick.connect("direction_changed", _on_joystick_direction_changed)
	if _dash_button != null:
		_dash_button.button_down.connect(_on_dash_button_down)
	if _weapon_test_button != null:
		_weapon_test_button.visible = show_debug_weapon_button
		_weapon_test_button.pressed.connect(_on_weapon_test_pressed)
	if _restart_button != null:
		_restart_button.pressed.connect(_on_restart_pressed)
	if _menu_button != null:
		_menu_button.pressed.connect(_on_menu_pressed)
	if _toast_panel != null:
		_toast_panel.visible = false
	if _result_panel != null:
		_result_panel.visible = false

	GameManager.generator_activated.connect(_on_generator_activated)
	GameManager.evac_availability_changed.connect(_on_evac_availability_changed)
	GameManager.note_unlocked.connect(_on_note_unlocked)
	GameManager.run_ended.connect(_on_run_ended)


func _process(delta: float) -> void:
	_update_top_bar()
	_update_debug_line()
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_panel != null:
			_toast_panel.modulate.a = clampf(_toast_timer / 0.6, 0.0, 1.0)
			if _toast_timer <= 0.0:
				_toast_panel.visible = false


func bind_player(player: Node3D, level: Node3D, horde: Node3D = null, xp_gems: Node3D = null, weapon_manager: Node3D = null) -> void:
	_player = player
	_level = level
	_horde = horde
	_xp_gems = xp_gems
	_weapon_manager = weapon_manager

	if _player != null:
		if _player.has_signal("dash_cooldown_updated"):
			_player.connect("dash_cooldown_updated", _on_dash_cooldown_updated)
		if _player.has_signal("flash_burst_triggered"):
			_player.connect("flash_burst_triggered", _on_flash_burst_triggered)
		if _player.has_signal("hp_changed"):
			_player.connect("hp_changed", _on_hp_changed)
		if _player.has_method("get"):
			var max_hp_val: float = float(_player.get("max_hp"))
			var cur_hp_val: float = float(_player.get("current_hp"))
			_on_hp_changed(cur_hp_val, max_hp_val)

	if _horde != null and _horde.has_signal("kill_count_changed"):
		_horde.connect("kill_count_changed", _on_kill_count_changed)

	if _xp_gems != null:
		if _xp_gems.has_signal("xp_changed"):
			_xp_gems.connect("xp_changed", _on_xp_changed)
		if _xp_gems.has_signal("leveled_up"):
			_xp_gems.connect("leveled_up", _on_leveled_up)
		_on_xp_changed(int(_xp_gems.get("current_xp")), int(_xp_gems.get("xp_to_next_level")), int(_xp_gems.get("current_level")))

	if _weapon_manager != null:
		if _weapon_manager.has_signal("loadout_changed"):
			_weapon_manager.connect("loadout_changed", _on_loadout_changed)
		if _weapon_manager.has_signal("weapon_evolved"):
			_weapon_manager.connect("weapon_evolved", _on_weapon_evolved)
		if _weapon_manager.has_method("get_weapon_summary"):
			_on_loadout_changed(str(_weapon_manager.call("get_weapon_summary")))


func _update_top_bar() -> void:
	if _gen_label != null:
		_gen_label.text = "GEN: %d/%d" % [GameManager.lit_generator_ids.size(), GameManager.total_generators]
	if _evac_label != null:
		if GameManager.evac_available:
			_evac_label.text = "EVAK: AÇIQ"
			_evac_label.modulate = Color(0.32, 1.0, 0.62)
		else:
			_evac_label.text = "EVAK: GÖZLƏ"
			_evac_label.modulate = Color(0.75, 0.8, 0.9)
	if _timer_label != null:
		var total_sec: int = int(GameManager.run_time_sec)
		_timer_label.text = "%02d:%02d" % [total_sec / 60, total_sec % 60]
	if _wave_kill_label != null:
		_wave_kill_label.text = "DALĞA: %d  |  KILL: %d" % [GameManager.current_wave, _kills]


func _update_debug_line() -> void:
	if _debug_label == null:
		return

	var fps: int = Engine.get_frames_per_second()
	var enemy_count: int = int(_horde.call("get_active_count")) if _horde != null and _horde.has_method("get_active_count") else 0
	var gem_count: int = int(_xp_gems.call("get_active_count")) if _xp_gems != null and _xp_gems.has_method("get_active_count") else 0
	var zone_text: String = "AÇIQ SAHƏ"
	if _player != null and _level != null and _level.has_method("is_point_in_safe_zone"):
		if bool(_level.call("is_point_in_safe_zone", _player.global_position)):
			zone_text = "İŞIQ ZONASI"

	_debug_label.text = "FPS:%d | Zombi:%d | Gem:%d | %s | %s" % [fps, enemy_count, gem_count, zone_text, _last_event_text]


func _on_joystick_direction_changed(direction: Vector2) -> void:
	if _player != null and _player.has_method("set_move_input"):
		_player.call("set_move_input", direction)


func _on_dash_button_down() -> void:
	if _player != null and _player.has_method("trigger_dash"):
		_player.call("trigger_dash")


func _on_dash_cooldown_updated(remaining_sec: float, _total_sec: float) -> void:
	if _dash_button == null:
		return
	if remaining_sec <= 0.0:
		_dash_button.disabled = false
		_dash_button.text = "DASH\nFƏNƏR"
	else:
		_dash_button.disabled = true
		_dash_button.text = "DASH\n%.1fs" % remaining_sec


func _on_hp_changed(current_hp: float, max_hp: float) -> void:
	if _hp_bar != null:
		_hp_bar.max_value = maxf(1.0, max_hp)
		_hp_bar.value = clampf(current_hp, 0.0, max_hp)


func _on_xp_changed(current_xp: int, xp_needed: int, level: int) -> void:
	_player_level = level
	if _lv_label != null:
		_lv_label.text = "LV %d" % level
	if _xp_bar != null:
		_xp_bar.max_value = maxf(1.0, float(xp_needed))
		_xp_bar.value = clampf(float(current_xp), 0.0, float(xp_needed))


func _on_leveled_up(new_level: int) -> void:
	_last_event_text = "Level %d!" % new_level


func _on_kill_count_changed(kills: int) -> void:
	_kills = kills


func _on_weapon_test_pressed() -> void:
	if _weapon_manager != null and _weapon_manager.has_method("debug_grant_next"):
		_last_event_text = str(_weapon_manager.call("debug_grant_next"))


func _on_loadout_changed(summary: String) -> void:
	if _weapon_label != null:
		_weapon_label.text = "SİLAH: %s" % summary


func _on_weapon_evolved(evo_id: String) -> void:
	_last_event_text = "EVOLUSİYA: %s!" % evo_id


func _on_flash_burst_triggered(_origin: Vector3, _radius: float) -> void:
	_last_event_text = "Fənər partlayışı!"


func _on_generator_activated(generator_id: String, lit_count: int, total_count: int) -> void:
	_last_event_text = "Generator %s (%d/%d)" % [generator_id, lit_count, total_count]


func _on_evac_availability_changed(available: bool) -> void:
	if available:
		_last_event_text = "Evakuasiya açıldı!"


func _on_note_unlocked(note_id: String) -> void:
	var note_title: String = str(NOTE_TITLES.get(note_id, note_id))
	_last_event_text = "Not tapıldı: %s" % note_id
	if _toast_panel != null and _toast_label != null:
		_toast_label.text = "NOT TAPILDI: %s" % note_title
		_toast_panel.modulate.a = 1.0
		_toast_panel.visible = true
		_toast_timer = 3.2


func _on_run_ended(evacuated: bool, summary: Dictionary) -> void:
	if _result_panel == null or _result_body == null:
		return
	_result_panel.visible = true
	var title: String = "EVAKUASIYA TAMAMLANDI" if evacuated else "MƏĞLUBİYYƏT"
	var t: float = float(summary.get("time_sec", 0.0))
	var wave: int = int(summary.get("wave", 1))
	var gens: int = int(summary.get("generators_lit", 0))
	var total: int = int(summary.get("total_generators", 3))
	var retained: int = int(summary.get("loot_retained", 0))
	var lost: int = int(summary.get("loot_lost", 0))
	var killer_line: String = "" if evacuated else "\nSəbəb: %s" % str(summary.get("killer_type", "unknown"))
	_result_body.text = "%s%s\nVaxt: %.1fs | Dalğa: %d | Kill: %d | LV: %d\nGenerator: %d/%d | Loot: +%d (itki: %d)" % [
		title, killer_line, t, wave, _kills, _player_level, gens, total, retained, lost
	]


func _on_restart_pressed() -> void:
	SoundManager.play_sfx(&"ui_click", -3.0, 0.96, 1.04, 1.0, 60)
	GameManager.return_to_menu()
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	SoundManager.play_sfx(&"ui_click", -3.0, 0.96, 1.04, 1.0, 60)
	GameManager.return_to_menu()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
