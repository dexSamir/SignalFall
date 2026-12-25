extends Node
## Round-robin AudioStreamPlayer pool with pitch/volume randomization (autoload: SoundManager).
## Designed for mobile performance: pre-allocated pool, shuffle-bag variation selection,
## per-sound cooldown throttling, and oldest-voice stealing.

const DEFAULT_POOL_SIZE: int = 16
const DEFAULT_PITCH_MIN: float = 0.92
const DEFAULT_PITCH_MAX: float = 1.08
const DEFAULT_VOLUME_VARIANCE_DB: float = 2.0
const SFX_BUS_NAME: StringName = &"SFX"
const MUSIC_BUS_NAME: StringName = &"Music"

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _sfx_pool: Array[AudioStreamPlayer] = []
var _player_started_usec: PackedInt64Array = PackedInt64Array()
var _music_player: AudioStreamPlayer = null

# Maps StringName -> Array[AudioStream]
var _sound_banks: Dictionary = {}
# Maps StringName -> Array[int] (remaining shuffled indices for the current cycle)
var _shuffle_bags: Dictionary = {}
# Maps StringName -> int (last played variation index to prevent back-to-back repeats)
var _last_indices: Dictionary = {}
# Maps StringName -> int (last play timestamp in usec for rapid-fire throttling)
var _last_play_usec: Dictionary = {}
# Maps StringName -> bool (warn only once per missing sound_id)
var _warned_missing: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_init_pool(DEFAULT_POOL_SIZE)
	_init_music_player()


func register_sfx(sound_id: StringName, streams: Array[AudioStream]) -> void:
	var valid_streams: Array[AudioStream] = []
	for stream in streams:
		if stream != null:
			valid_streams.append(stream)

	if valid_streams.is_empty():
		_sound_banks.erase(sound_id)
		_shuffle_bags.erase(sound_id)
		_last_indices.erase(sound_id)
		return

	_sound_banks[sound_id] = valid_streams
	_shuffle_bags[sound_id] = []
	_last_indices[sound_id] = -1
	_warned_missing.erase(sound_id)


func unregister_sfx(sound_id: StringName) -> void:
	_sound_banks.erase(sound_id)
	_shuffle_bags.erase(sound_id)
	_last_indices.erase(sound_id)
	_last_play_usec.erase(sound_id)
	_warned_missing.erase(sound_id)


func has_sfx(sound_id: StringName) -> bool:
	return _sound_banks.has(sound_id)


func play_sfx(
	sound_id: StringName,
	volume_db: float = 0.0,
	pitch_min: float = DEFAULT_PITCH_MIN,
	pitch_max: float = DEFAULT_PITCH_MAX,
	volume_variance_db: float = DEFAULT_VOLUME_VARIANCE_DB,
	min_interval_ms: int = 0
) -> AudioStreamPlayer:
	if not _sound_banks.has(sound_id):
		if not _warned_missing.has(sound_id):
			_warned_missing[sound_id] = true
			push_warning("SoundManager: No audio variations registered for '%s'." % String(sound_id))
		return null

	var now_usec: int = Time.get_ticks_usec()
	if min_interval_ms > 0 and _last_play_usec.has(sound_id):
		var last_usec: int = int(_last_play_usec[sound_id])
		if now_usec - last_usec < min_interval_ms * 1000:
			return null

	var stream: AudioStream = _pick_round_robin_stream(sound_id)
	if stream == null:
		return null

	_last_play_usec[sound_id] = now_usec
	return play_stream(stream, volume_db, pitch_min, pitch_max, volume_variance_db)


func play_stream(
	stream: AudioStream,
	volume_db: float = 0.0,
	pitch_min: float = DEFAULT_PITCH_MIN,
	pitch_max: float = DEFAULT_PITCH_MAX,
	volume_variance_db: float = DEFAULT_VOLUME_VARIANCE_DB
) -> AudioStreamPlayer:
	if stream == null or _sfx_pool.is_empty():
		return null

	var slot: int = _acquire_player_slot()
	var player: AudioStreamPlayer = _sfx_pool[slot]

	var safe_pitch_min: float = maxf(0.1, minf(pitch_min, pitch_max))
	var safe_pitch_max: float = maxf(safe_pitch_min, maxf(pitch_min, pitch_max))
	var safe_vol_var: float = maxf(0.0, volume_variance_db)

	player.stream = stream
	player.bus = _resolve_bus_name(SFX_BUS_NAME)
	player.pitch_scale = _rng.randf_range(safe_pitch_min, safe_pitch_max)
	player.volume_db = volume_db + _rng.randf_range(-safe_vol_var, safe_vol_var)
	player.play()
	_player_started_usec[slot] = Time.get_ticks_usec()
	return player


func play_music(stream: AudioStream, volume_db: float = -6.0) -> void:
	if _music_player == null:
		return
	if stream == null:
		stop_music()
		return
	if _music_player.stream == stream and _music_player.playing:
		_music_player.volume_db = volume_db
		return

	_music_player.stream = stream
	_music_player.bus = _resolve_bus_name(MUSIC_BUS_NAME)
	_music_player.volume_db = volume_db
	_music_player.play()


func stop_music() -> void:
	if _music_player != null:
		_music_player.stop()


func set_master_volume_db(db: float) -> void:
	var idx: int = AudioServer.get_bus_index(&"Master")
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, db)


func set_bus_volume_db(bus_name: StringName, db: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, db)


func set_bus_muted(bus_name: StringName, muted: bool) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_mute(idx, muted)


func _init_pool(pool_size: int) -> void:
	var target_bus: StringName = _resolve_bus_name(SFX_BUS_NAME)
	_player_started_usec.resize(pool_size)
	for i in range(pool_size):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SFXPool_%02d" % i
		player.bus = target_bus
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_sfx_pool.append(player)
		_player_started_usec[i] = 0


func _init_music_player() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = _resolve_bus_name(MUSIC_BUS_NAME)
	_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music_player)


func _pick_round_robin_stream(sound_id: StringName) -> AudioStream:
	var streams: Array[AudioStream] = _sound_banks[sound_id]
	var count: int = streams.size()
	if count == 0:
		return null
	if count == 1:
		return streams[0]

	var bag: Array = _shuffle_bags.get(sound_id, [])
	if bag.is_empty():
		bag = _build_shuffled_bag(count, int(_last_indices.get(sound_id, -1)))
		_shuffle_bags[sound_id] = bag

	var chosen_index: int = int(bag.pop_back())
	_last_indices[sound_id] = chosen_index
	return streams[chosen_index]


func _build_shuffled_bag(count: int, last_index: int) -> Array:
	var bag: Array = []
	for i in range(count):
		bag.append(i)

	# Fisher-Yates shuffle.
	for i in range(count - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Variant = bag[i]
		bag[i] = bag[j]
		bag[j] = tmp

	# Elements are popped from the back, so avoid matching last_index at the tail.
	if count > 1 and int(bag[count - 1]) == last_index:
		var swap_idx: int = _rng.randi_range(0, count - 2)
		var tmp_last: Variant = bag[count - 1]
		bag[count - 1] = bag[swap_idx]
		bag[swap_idx] = tmp_last

	return bag


func _acquire_player_slot() -> int:
	var oldest_slot: int = 0
	var oldest_time: int = _player_started_usec[0]

	for i in range(_sfx_pool.size()):
		if not _sfx_pool[i].playing:
			return i
		if _player_started_usec[i] < oldest_time:
			oldest_time = _player_started_usec[i]
			oldest_slot = i

	_sfx_pool[oldest_slot].stop()
	return oldest_slot


func _resolve_bus_name(preferred_bus: StringName) -> StringName:
	if AudioServer.get_bus_index(preferred_bus) >= 0:
		return preferred_bus
	return &"Master"
