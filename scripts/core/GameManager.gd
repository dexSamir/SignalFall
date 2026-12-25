extends Node
## Central game state, run lifecycle, meta progression, and game-feel hooks (autoload: GameManager).

enum GameState {
	MENU,
	PLAYING,
	PAUSED,
	LEVEL_UP,
	EVAC_RESULT,
	GAME_OVER,
}

signal state_changed(new_state: GameState, old_state: GameState)
signal run_started(region_id: String, character_id: String, weapon_id: String)
signal run_ended(evacuated: bool, summary: Dictionary)
signal wave_changed(wave: int)
signal generator_activated(generator_id: String, lit_count: int, total_count: int)
signal evac_availability_changed(available: bool)
signal loot_changed(run_loot: int, bank_loot: int)
signal note_unlocked(note_id: String)
signal region_cleared(region_id: String)
signal screen_shake_requested(intensity: float, duration_sec: float)
signal hitstop_started(duration_sec: float)
signal hitstop_ended()

const SAVE_PATH: String = "user://save_data.json"
const SAVE_TEMP_PATH: String = "user://save_data.json.tmp"

const DEFAULT_REGION_ID: String = "blackout_district"
const DEFAULT_CHARACTER_ID: String = "scout"
const DEFAULT_WEAPON_ID: String = "pulse_caster"
const DEFAULT_PET_ID: String = "echo"
const TOTAL_GENERATORS_DEFAULT: int = 3
const DEATH_LOOT_RETENTION: float = 0.5
const SALVAGE_SELL_RATE: int = 3
const MAX_SKILL_LEVEL: int = 10

# Meta progression (persisted to SAVE_PATH).
var loot_bank: int = 0
var credits_bank: int = 0
var cleared_regions: Array[String] = []
var discovered_notes: Array[String] = []
var selected_region_id: String = DEFAULT_REGION_ID
var selected_character_id: String = DEFAULT_CHARACTER_ID
var selected_weapon_id: String = DEFAULT_WEAPON_ID
var selected_pet_id: String = DEFAULT_PET_ID
var player_skills: Dictionary = {"power": 0, "speed": 0, "health": 0}
var last_run_summary: Dictionary = {}

# Active run state.
var current_state: GameState = GameState.MENU
var run_active: bool = false
var run_time_sec: float = 0.0
var current_wave: int = 0
var current_region_id: String = DEFAULT_REGION_ID
var current_character_id: String = DEFAULT_CHARACTER_ID
var current_weapon_id: String = DEFAULT_WEAPON_ID
var total_generators: int = TOTAL_GENERATORS_DEFAULT
var lit_generator_ids: Array[String] = []
var evac_offered: bool = false
var evac_available: bool = false
var run_loot: int = 0
var run_notes: Array[String] = []
var weapon_levels: Dictionary = {}

# Hitstop (micro-freeze) state tracked in real time so time_scale cannot stall it.
var _hitstop_active: bool = false
var _hitstop_end_usec: int = 0
var _hitstop_scale: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_progress()


func _process(delta: float) -> void:
	if _hitstop_active and Time.get_ticks_usec() >= _hitstop_end_usec:
		_end_hitstop()

	if run_active and current_state == GameState.PLAYING:
		run_time_sec += delta


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			if current_state == GameState.PLAYING:
				set_paused(true)
			save_progress()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_end_hitstop()
			save_progress()


func _exit_tree() -> void:
	_end_hitstop()


func start_run(
	region_id: String = "",
	character_id: String = "",
	weapon_id: String = "",
	generator_count: int = TOTAL_GENERATORS_DEFAULT
) -> void:
	current_region_id = region_id if not region_id.is_empty() else selected_region_id
	current_character_id = character_id if not character_id.is_empty() else selected_character_id
	current_weapon_id = weapon_id if not weapon_id.is_empty() else selected_weapon_id

	selected_region_id = current_region_id
	selected_character_id = current_character_id
	selected_weapon_id = current_weapon_id

	run_active = true
	run_time_sec = 0.0
	current_wave = 1
	total_generators = maxi(0, generator_count)
	lit_generator_ids.clear()
	evac_offered = false
	evac_available = false
	run_loot = 0
	run_notes.clear()
	weapon_levels = {current_weapon_id: 1}

	_end_hitstop()
	set_state(GameState.PLAYING)

	AnalyticsManager.run_start(current_region_id, current_character_id, current_weapon_id)
	AnalyticsManager.weapon_picked(current_weapon_id, 1)

	run_started.emit(current_region_id, current_character_id, current_weapon_id)
	wave_changed.emit(current_wave)
	loot_changed.emit(run_loot, loot_bank)
	evac_availability_changed.emit(false)


func set_state(new_state: GameState) -> void:
	if new_state == current_state:
		return

	var old_state: GameState = current_state
	current_state = new_state

	if new_state != GameState.PLAYING:
		_end_hitstop()

	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = new_state == GameState.PAUSED or new_state == GameState.LEVEL_UP

	state_changed.emit(new_state, old_state)


func set_paused(paused: bool) -> void:
	if paused and current_state == GameState.PLAYING:
		set_state(GameState.PAUSED)
	elif not paused and current_state == GameState.PAUSED:
		set_state(GameState.PLAYING)


func toggle_pause() -> void:
	if current_state == GameState.PLAYING:
		set_paused(true)
	elif current_state == GameState.PAUSED:
		set_paused(false)


func advance_wave(wave_number: int) -> void:
	if not run_active or wave_number <= current_wave:
		return
	current_wave = wave_number
	wave_changed.emit(current_wave)


func register_weapon_picked(weapon_id: String, level: int) -> void:
	if not run_active or weapon_id.is_empty():
		return
	weapon_levels[weapon_id] = level
	AnalyticsManager.weapon_picked(weapon_id, level)


func register_generator_lit(generator_id: String) -> void:
	if not run_active or generator_id.is_empty():
		return
	if lit_generator_ids.has(generator_id):
		return

	lit_generator_ids.append(generator_id)
	AnalyticsManager.generator_lit(generator_id, run_time_sec)
	generator_activated.emit(generator_id, lit_generator_ids.size(), total_generators)


func offer_evacuation() -> void:
	if not run_active or evac_offered:
		return

	evac_offered = true
	evac_available = true
	AnalyticsManager.evac_offered(run_time_sec, current_wave)
	evac_availability_changed.emit(true)


func complete_evacuation() -> Dictionary:
	if not run_active:
		return {}

	run_active = false
	evac_available = false
	_end_hitstop()

	var retained_loot: int = run_loot
	loot_bank += retained_loot

	var newly_cleared: bool = false
	if not cleared_regions.has(current_region_id):
		cleared_regions.append(current_region_id)
		newly_cleared = true

	var summary: Dictionary = {
		"evacuated": true,
		"region_id": current_region_id,
		"newly_cleared": newly_cleared,
		"time_sec": snappedf(run_time_sec, 0.01),
		"wave": current_wave,
		"generators_lit": lit_generator_ids.size(),
		"total_generators": total_generators,
		"loot_retained": retained_loot,
		"loot_lost": 0,
		"notes_found": run_notes.duplicate(),
	}

	last_run_summary = summary.duplicate(true)
	AnalyticsManager.evac_taken(run_time_sec, current_wave)
	save_progress()
	set_state(GameState.EVAC_RESULT)

	evac_availability_changed.emit(false)
	loot_changed.emit(run_loot, loot_bank)
	if newly_cleared:
		region_cleared.emit(current_region_id)
	run_ended.emit(true, summary)
	return summary


func fail_run(killer_type: String = "unknown") -> Dictionary:
	if not run_active:
		return {}

	run_active = false
	evac_available = false
	_end_hitstop()

	var retained_loot: int = int(round(float(run_loot) * DEATH_LOOT_RETENTION))
	var lost_loot: int = maxi(0, run_loot - retained_loot)
	loot_bank += retained_loot

	var summary: Dictionary = {
		"evacuated": false,
		"region_id": current_region_id,
		"killer_type": killer_type,
		"time_sec": snappedf(run_time_sec, 0.01),
		"wave": current_wave,
		"generators_lit": lit_generator_ids.size(),
		"total_generators": total_generators,
		"loot_retained": retained_loot,
		"loot_lost": lost_loot,
		"notes_found": run_notes.duplicate(),
	}

	last_run_summary = summary.duplicate(true)
	AnalyticsManager.player_died(run_time_sec, current_wave, killer_type)
	save_progress()
	set_state(GameState.GAME_OVER)

	evac_availability_changed.emit(false)
	loot_changed.emit(run_loot, loot_bank)
	run_ended.emit(false, summary)
	return summary


func discover_note(note_id: String) -> void:
	if note_id.is_empty():
		return

	var is_new_global: bool = not discovered_notes.has(note_id)
	if is_new_global:
		discovered_notes.append(note_id)

	if run_active and not run_notes.has(note_id):
		run_notes.append(note_id)

	if is_new_global:
		AnalyticsManager.note_discovered(note_id)
		save_progress()
		note_unlocked.emit(note_id)


func add_run_loot(amount: int) -> void:
	if not run_active or amount <= 0:
		return
	run_loot += amount
	loot_changed.emit(run_loot, loot_bank)


func is_region_cleared(region_id: String) -> bool:
	return cleared_regions.has(region_id)


func select_region(region_id: String) -> void:
	if region_id.is_empty():
		return
	selected_region_id = region_id
	save_progress()


func select_character(character_id: String) -> void:
	if character_id.is_empty():
		return
	selected_character_id = character_id
	save_progress()


func select_weapon(weapon_id: String) -> void:
	if weapon_id.is_empty():
		return
	selected_weapon_id = weapon_id
	save_progress()


func select_pet(pet_id: String) -> void:
	if pet_id.is_empty():
		return
	selected_pet_id = pet_id
	save_progress()


func sell_salvage(amount: int) -> int:
	var sell_qty: int = clampi(amount, 0, loot_bank)
	if sell_qty <= 0:
		return 0
	var earned: int = sell_qty * SALVAGE_SELL_RATE
	loot_bank -= sell_qty
	credits_bank += earned
	save_progress()
	loot_changed.emit(run_loot, loot_bank)
	return earned


func get_skill_level(skill_id: String) -> int:
	return clampi(int(player_skills.get(skill_id, 0)), 0, MAX_SKILL_LEVEL)


func get_skill_upgrade_cost(skill_id: String) -> int:
	return 30 + get_skill_level(skill_id) * 20


func upgrade_skill(skill_id: String) -> bool:
	if not player_skills.has(skill_id):
		return false
	var lvl: int = get_skill_level(skill_id)
	if lvl >= MAX_SKILL_LEVEL:
		return false
	var cost: int = get_skill_upgrade_cost(skill_id)
	if credits_bank < cost:
		return false
	credits_bank -= cost
	player_skills[skill_id] = lvl + 1
	save_progress()
	return true


func return_to_menu() -> void:
	run_active = false
	evac_available = false
	_end_hitstop()
	set_state(GameState.MENU)


func trigger_hitstop(duration_sec: float = 0.03, time_scale: float = 0.05) -> void:
	if current_state != GameState.PLAYING:
		return

	var clamped_duration: float = clampf(duration_sec, 0.0, 0.25)
	if clamped_duration <= 0.0:
		return

	var clamped_scale: float = clampf(time_scale, 0.01, 1.0)
	var candidate_end_usec: int = Time.get_ticks_usec() + int(clamped_duration * 1_000_000.0)

	if _hitstop_active:
		_hitstop_end_usec = maxi(_hitstop_end_usec, candidate_end_usec)
		_hitstop_scale = minf(_hitstop_scale, clamped_scale)
	else:
		_hitstop_active = true
		_hitstop_end_usec = candidate_end_usec
		_hitstop_scale = clamped_scale
		hitstop_started.emit(clamped_duration)

	Engine.time_scale = _hitstop_scale


func request_screen_shake(intensity: float, duration_sec: float = 0.12) -> void:
	if intensity <= 0.0 or duration_sec <= 0.0:
		return
	screen_shake_requested.emit(intensity, duration_sec)


func save_progress() -> void:
	var payload: Dictionary = {
		"loot_bank": loot_bank,
		"credits_bank": credits_bank,
		"cleared_regions": cleared_regions,
		"discovered_notes": discovered_notes,
		"selected_region_id": selected_region_id,
		"selected_character_id": selected_character_id,
		"selected_weapon_id": selected_weapon_id,
		"selected_pet_id": selected_pet_id,
		"player_skills": player_skills,
		"last_run_summary": last_run_summary,
	}

	var json_text: String = JSON.stringify(payload, "\t")
	var temp_file: FileAccess = FileAccess.open(SAVE_TEMP_PATH, FileAccess.WRITE)
	if temp_file != null:
		temp_file.store_string(json_text)
		temp_file.close()
		if DirAccess.rename_absolute(SAVE_TEMP_PATH, SAVE_PATH) == OK:
			return

	var fallback_file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if fallback_file == null:
		push_warning("GameManager: Failed to save %s (err=%d)" % [SAVE_PATH, FileAccess.get_open_error()])
		return
	fallback_file.store_string(json_text)
	fallback_file.close()


func load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return

	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("GameManager: Failed to load %s (err=%d)" % [SAVE_PATH, FileAccess.get_open_error()])
		return

	var raw_text: String = file.get_as_text()
	file.close()
	if raw_text.strip_edges().is_empty():
		return

	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("GameManager: Invalid JSON in %s; using defaults." % SAVE_PATH)
		return

	var data: Dictionary = parsed
	loot_bank = maxi(0, int(data.get("loot_bank", 0)))
	credits_bank = maxi(0, int(data.get("credits_bank", 0)))
	selected_region_id = str(data.get("selected_region_id", DEFAULT_REGION_ID))
	selected_character_id = str(data.get("selected_character_id", DEFAULT_CHARACTER_ID))
	selected_weapon_id = str(data.get("selected_weapon_id", DEFAULT_WEAPON_ID))
	selected_pet_id = str(data.get("selected_pet_id", DEFAULT_PET_ID))
	var raw_skills: Variant = data.get("player_skills", {})
	if typeof(raw_skills) == TYPE_DICTIONARY:
		var sd: Dictionary = raw_skills
		player_skills = {
			"power": clampi(int(sd.get("power", 0)), 0, MAX_SKILL_LEVEL),
			"speed": clampi(int(sd.get("speed", 0)), 0, MAX_SKILL_LEVEL),
			"health": clampi(int(sd.get("health", 0)), 0, MAX_SKILL_LEVEL),
		}
	var raw_summary: Variant = data.get("last_run_summary", {})
	last_run_summary = raw_summary if typeof(raw_summary) == TYPE_DICTIONARY else {}
	cleared_regions = _to_string_array(data.get("cleared_regions", []))
	discovered_notes = _to_string_array(data.get("discovered_notes", []))


func _end_hitstop() -> void:
	if not _hitstop_active and is_equal_approx(Engine.time_scale, 1.0):
		return
	var was_active: bool = _hitstop_active
	_hitstop_active = false
	_hitstop_end_usec = 0
	_hitstop_scale = 1.0
	Engine.time_scale = 1.0
	if was_active:
		hitstop_ended.emit()


func _to_string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if typeof(value) != TYPE_ARRAY:
		return result
	var arr: Array = value
	for item in arr:
		var s: String = str(item)
		if not s.is_empty() and not result.has(s):
			result.append(s)
	return result
