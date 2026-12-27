extends Node

# Autoload. Plays every sound effect and piece of music by name. What happens in a run is
# turned into sounds by game_sounds.gd. A name without a file in FOLDER is simply silent.

const FOLDER := "res://Assets/sounds/"

# name: [most copies at once, how much the pitch varies, important]
# Important sounds always get through: they can take over another sound's voice, and
# everything else is quieter while they play.
const EFFECTS := {
	# Actions
	&"shoot": [4, 0.05, false], &"shoot_many": [3, 0.05, false], &"shoot_homing": [3, 0.03, false],
	&"shoot_recursion": [2, 0.03, false], &"blast": [3, 0.08, false], &"blast_scatter": [2, 0.08, false],
	&"chain": [2, 0.03, false], &"beam": [2, 0.03, false], &"strike": [2, 0.05, false], &"prune": [2, 0.05, false],
	&"freeze": [2, 0.03, false], &"leak": [2, 0.08, false], &"push": [2, 0.05, false], &"pull": [2, 0.05, false],
	&"heal": [2, 0.0, false], &"speed_up": [1, 0.0, false], &"power_up": [3, 0.03, false],
	&"bot_out": [2, 0.03, false], &"mine_set": [2, 0.05, false],
	&"sort": [2, 0.03, false], &"binary_search": [2, 0.03, false], &"hash_table": [3, 0.05, false],
	&"shortest_path": [2, 0.05, false],
	&"projection": [2, 0.03, false], &"transform": [2, 0.03, false], &"scale": [2, 0.0, false],
	&"integral": [2, 0.03, false], &"taylor_series": [2, 0.0, false], &"limit": [1, 0.0, false],
	# Fighting
	&"hit": [3, 0.12, false], &"blocked": [2, 0.08, false], &"kill": [4, 0.12, false], &"split": [2, 0.08, false],
	&"kill_big": [2, 0.05, false], &"swap": [2, 0.1, false], &"jump_mark": [2, 0.03, false], &"jump": [2, 0.05, false],
	&"double_up": [2, 0.05, false], &"charge": [2, 0.08, false],
	&"aim": [2, 0.05, false], &"grow": [1, 0.1, false], &"enemy_shoot": [3, 0.08, false],
	&"hurt": [2, 0.04, true], &"shield_up": [1, 0.0, true], &"shield_break": [1, 0.0, true],
	# The run
	&"level_up": [1, 0.0, true], &"card_pick": [1, 0.0, true], &"new_enemy": [1, 0.0, true],
	&"win": [1, 0.0, true], &"lose": [1, 0.0, true],
	# Bosses
	&"boss_warning": [1, 0.0, true], &"boss_arrive": [1, 0.0, true], &"boss_burst": [2, 0.0, true],
	&"boss_dash": [1, 0.0, true], &"boss_rewind": [1, 0.0, true], &"exit_open": [1, 0.0, true],
	&"loop_broken": [1, 0.0, true], &"boss_down": [1, 0.0, true], &"boss_input": [1, 0.0, true], &"squash_warn": [1, 0.0, true], &"squash": [1, 0.0, true],
	&"terms": [1, 0.0, true], &"term_catch": [4, 0.0, true], &"terms_add": [1, 0.0, true],
	&"converge": [1, 0.0, true], &"diverge": [1, 0.0, true],
	# The vector puzzle
	&"puzzle_open": [1, 0.0, true], &"puzzle_a": [2, 0.0, true], &"puzzle_b": [2, 0.0, true],
	&"puzzle_solve": [1, 0.0, true], &"arrow_new": [1, 0.0, true], &"arrow_take": [1, 0.0, true],
	# The block editor and menus
	&"editor_open": [1, 0.0, false], &"editor_apply": [1, 0.0, false], &"block_place": [2, 0.04, false],
	&"block_remove": [2, 0.04, false], &"wire_on": [2, 0.04, false], &"wire_off": [2, 0.04, false],
	&"wire_refused": [1, 0.0, false], &"click": [2, 0.04, false], &"pause": [1, 0.0, false],
}
const VOICES := 20            # sounds that can play at the same time
const MIN_GAP := 0.04         # the same sound can't start again sooner, so a crowd's kills blend
# Longer for what every one of an enemy's kind does all the time, or a crowd would never be quiet.
const LONG_GAPS := { &"aim": 0.6, &"grow": 0.5 }
const BACKGROUND_DB := -7.0   # everything else, while an important sound plays

# Each piece of music is one or more layers: [file, where it joins in]. That's how far the
# stage has got, or a number that the boss gives (see BOSS_MUSIC in game_sounds.gd).
const MUSIC := {
	&"menu": [["menu", 0.0]],
	&"stage": [["stage_base", 0.0], ["stage_beat", 0.15], ["stage_lead", 0.35]],
	&"boss": [["boss", 0.0]],
	&"boss_broken": [["boss_broken", 0.0]],
	&"worst_case": [["worst_case_base", 0.0], ["worst_case_more", 0.15], ["worst_case_most", 0.5]],
	&"singular": [["singular_line", 0.0], ["singular_plane", 0.2], ["singular_open", 0.6]],
	&"divergence": [["divergence_rest", 0.0], ["divergence_grow", 0.1], ["divergence_wild", 0.55]],
}
const LAYER_FADE := 0.03      # how much further a layer takes to reach full volume
# These follow what the boss does, so they stop with the game. Other music plays on,
# muffled, while the player is in a menu.
const STOPS_WITH_GAME := [&"boss", &"boss_broken", &"worst_case", &"singular", &"divergence"]
const IN_STEP := 0.1          # seconds a loop may be off before it's worth jumping back

var music := &""              # what's playing now
var _streams := {}            # name -> sound effect
var _voices: Array[AudioStreamPlayer] = []
var _last_start := {}         # name -> when it last played, in seconds
var _music_player: AudioStreamPlayer
var _was_paused := false

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	for sound in EFFECTS:
		var stream := _load_file(sound)
		if stream != null:
			_streams[sound] = stream
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)
	get_tree().node_added.connect(_on_node_added)

func _process(_delta: float) -> void:
	var paused := get_tree().paused
	if paused != _was_paused:
		_was_paused = paused
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(&"Music"), 0, paused)

# Every button in the game clicks, including ones made later.
func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(_on_button_pressed):
		node.pressed.connect(_on_button_pressed)

func _on_button_pressed() -> void:
	play(&"click")

func _load_file(file: String) -> AudioStream:
	var path := FOLDER + file + ".wav"
	return load(path) if ResourceLoader.exists(path) else null

# === Sound effects ===

func play(sound: StringName, delay := 0.0, pitch := 1.0) -> void:
	if not EFFECTS.has(sound):
		push_error("There is no sound called '%s'" % sound)
		return
	if delay > 0.0:
		get_tree().create_timer(delay, false).timeout.connect(play.bind(sound, 0.0, pitch))
		return
	var now := Time.get_ticks_msec() / 1000.0
	if not _streams.has(sound) or now - _last_start.get(sound, -INF) < LONG_GAPS.get(sound, MIN_GAP):
		return
	if count_playing(sound) >= EFFECTS[sound][0]:
		return
	var important: bool = EFFECTS[sound][2]
	var voice := _free_voice(important)
	if voice == null:
		return
	_last_start[sound] = now
	voice.set_meta("sound", sound)
	voice.stream = _streams[sound]
	voice.pitch_scale = pitch + randf_range(-1.0, 1.0) * EFFECTS[sound][1]
	voice.volume_db = 0.0 if important else _background_db()
	voice.play()

func count_playing(sound: StringName) -> int:
	return _playing().filter(func(voice: AudioStreamPlayer) -> bool: return voice.get_meta("sound") == sound).size()

func _playing() -> Array[AudioStreamPlayer]:
	return _voices.filter(func(voice: AudioStreamPlayer) -> bool: return voice.playing)

func _is_important(voice: AudioStreamPlayer) -> bool:
	return EFFECTS[voice.get_meta("sound")][2]

func _background_db() -> float:
	return BACKGROUND_DB if _playing().any(_is_important) else 0.0

# An important sound takes over the voice closest to finishing if they're all busy.
func _free_voice(important: bool) -> AudioStreamPlayer:
	var best: AudioStreamPlayer = null
	for voice in _voices:
		if not voice.playing:
			return voice
		if important and not _is_important(voice) and (best == null or _time_left(voice) < _time_left(best)):
			best = voice
	return best

func _time_left(voice: AudioStreamPlayer) -> float:
	return voice.stream.get_length() - voice.get_playback_position()

# === Music ===

# Fades over from whatever was playing.
func play_music(track: StringName, fade := 1.0) -> void:
	if track == music:
		return
	stop_music(fade)
	music = track
	var stream := AudioStreamSynchronized.new()
	for layer in MUSIC[track]:
		var part := _load_file(layer[0]) as AudioStreamWAV
		if part == null:
			return
		part.loop_mode = AudioStreamWAV.LOOP_FORWARD
		part.loop_end = roundi(part.get_length() * part.mix_rate)
		stream.stream_count += 1
		stream.set_sync_stream(stream.stream_count - 1, part)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = &"Music"
	_music_player.stream = stream
	if track in STOPS_WITH_GAME:
		_music_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_music_player)
	set_music_progress(0.0)
	_music_player.volume_linear = 0.0
	_music_player.play()
	create_tween().tween_property(_music_player, "volume_linear", 1.0, fade)

func stop_music(fade := 1.0) -> void:
	music = &""
	if _music_player == null:
		return
	var tween := create_tween()
	tween.tween_property(_music_player, "volume_linear", 0.0, fade)
	tween.tween_callback(_music_player.queue_free)
	_music_player = null

# Brings the music's layers in and out, from 0 to 1.
func set_music_progress(progress: float) -> void:
	if _music_player == null:
		return
	var layers: Array = MUSIC[music]
	for i in layers.size():
		var volume := clampf((progress - layers[i][1]) / LAYER_FADE, 0.0, 1.0) if i > 0 else 1.0
		_music_player.stream.set_sync_stream_volume(i, maxf(linear_to_db(volume), -60.0))

# Back to the beginning, unless the music has just looped by itself.
func restart_music() -> void:
	if _music_player == null:
		return
	var length: float = _music_player.stream.get_sync_stream(0).get_length()
	var position := _music_player.get_playback_position()
	if minf(position, length - position) > IN_STEP:
		_music_player.play()
