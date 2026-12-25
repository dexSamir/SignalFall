extends Node
## Lightweight local JSON analytics logger (autoload: AnalyticsManager).
## Writes events to user://analytics.json and prints them to the console.

const ANALYTICS_PATH: String = "user://analytics.json"
const ANALYTICS_TEMP_PATH: String = "user://analytics.json.tmp"
const MAX_STORED_EVENTS: int = 1000

var session_id: String = ""
var current_run_id: String = ""
var log_to_console: bool = true

var _events: Array[Dictionary] = []
var _run_counter: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	session_id = _generate_id("sess")
	_load_events()


func run_start(region_id: String, character_id: String, weapon_id: String) -> void:
	_run_counter += 1
	current_run_id = _generate_id("run_%d" % _run_counter)
	log_event("run_start", {
		"region_id": region_id,
		"character_id": character_id,
		"weapon_id": weapon_id,
	})


func weapon_picked(weapon_id: String, level: int) -> void:
	log_event("weapon_picked", {
		"weapon_id": weapon_id,
		"level": level,
	})


func generator_lit(generator_id: String, time_sec: float) -> void:
	log_event("generator_lit", {
		"generator_id": generator_id,
		"time_sec": snappedf(time_sec, 0.01),
	})


func evac_offered(time_sec: float = -1.0, wave: int = 0) -> void:
	var payload: Dictionary = {}
	if time_sec >= 0.0:
		payload["time_sec"] = snappedf(time_sec, 0.01)
	if wave > 0:
		payload["wave"] = wave
	log_event("evac_offered", payload)


func evac_taken(time_sec: float = -1.0, wave: int = 0) -> void:
	var payload: Dictionary = {}
	if time_sec >= 0.0:
		payload["time_sec"] = snappedf(time_sec, 0.01)
	if wave > 0:
		payload["wave"] = wave
	log_event("evac_taken", payload)


func player_died(time_sec: float, wave: int, killer_type: String) -> void:
	log_event("player_died", {
		"time_sec": snappedf(time_sec, 0.01),
		"wave": wave,
		"killer_type": killer_type,
	})


func note_discovered(note_id: String) -> void:
	log_event("note_discovered", {
		"note_id": note_id,
	})


func log_event(event_name: String, data: Dictionary = {}) -> void:
	var entry: Dictionary = {
		"event": event_name,
		"timestamp": Time.get_datetime_string_from_system(true) + "Z",
		"unix_time": int(Time.get_unix_time_from_system()),
		"session_id": session_id,
		"run_id": current_run_id,
		"data": data,
	}

	_events.append(entry)
	while _events.size() > MAX_STORED_EVENTS:
		_events.pop_front()

	if log_to_console:
		print("[Analytics] %s %s" % [event_name, JSON.stringify(data)])

	_save_events()


func get_events() -> Array[Dictionary]:
	return _events.duplicate(true)


func _load_events() -> void:
	_events.clear()
	if not FileAccess.file_exists(ANALYTICS_PATH):
		return

	var file: FileAccess = FileAccess.open(ANALYTICS_PATH, FileAccess.READ)
	if file == null:
		push_warning("AnalyticsManager: Failed to read %s (err=%d)" % [ANALYTICS_PATH, FileAccess.get_open_error()])
		return

	var raw_text: String = file.get_as_text()
	file.close()

	if raw_text.strip_edges().is_empty():
		return

	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_ARRAY:
		push_warning("AnalyticsManager: Invalid JSON format in %s; starting fresh." % ANALYTICS_PATH)
		return

	var arr: Array = parsed
	for item in arr:
		if typeof(item) == TYPE_DICTIONARY:
			_events.append(item)


func _save_events() -> void:
	var json_text: String = JSON.stringify(_events, "\t")
	var temp_file: FileAccess = FileAccess.open(ANALYTICS_TEMP_PATH, FileAccess.WRITE)
	if temp_file != null:
		temp_file.store_string(json_text)
		temp_file.close()
		var rename_err: Error = DirAccess.rename_absolute(ANALYTICS_TEMP_PATH, ANALYTICS_PATH)
		if rename_err == OK:
			return

	var fallback_file: FileAccess = FileAccess.open(ANALYTICS_PATH, FileAccess.WRITE)
	if fallback_file == null:
		push_warning("AnalyticsManager: Failed to write %s (err=%d)" % [ANALYTICS_PATH, FileAccess.get_open_error()])
		return
	fallback_file.store_string(json_text)
	fallback_file.close()


func _generate_id(prefix: String) -> String:
	return "%s_%d_%d" % [prefix, int(Time.get_unix_time_from_system()), Time.get_ticks_usec() % 1000000]
