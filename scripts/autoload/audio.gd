extends Node
## Dźwięki i muzyka. Audio.play("snip"), Audio.music("rome"), Audio.toggle_mute() (klawisz M).

const SFX := ["snip", "bloom", "perfect", "error", "damage", "combo", "jump", "land", "climb", "win", "lose", "click"]
const VOICES := 8

var muted := false
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_id := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in SFX:
		var path := "res://assets/audio/%s.wav" % id
		if ResourceLoader.exists(path):
			_streams[id] = load(path)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -10.0
	add_child(_music)


func play(id: String, pitch_jitter: float = 0.06, volume_db: float = 0.0) -> void:
	if muted or not _streams.has(id):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[id]
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.volume_db = volume_db
	p.play()


func music(id: String) -> void:
	if _music_id == id and _music.playing:
		return
	var path := "res://assets/audio/music_%s.ogg" % id
	if not ResourceLoader.exists(path):
		return
	var s: AudioStream = load(path)
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	_music.stream = s
	_music_id = id
	if not muted:
		_music.play()


func toggle_mute() -> void:
	muted = not muted
	if muted:
		_music.stop()
	elif _music.stream:
		_music.play()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		toggle_mute()
