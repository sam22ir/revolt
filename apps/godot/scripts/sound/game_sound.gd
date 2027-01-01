class_name GameSound
extends Node
## Everything the game plays, in one place: GameSound.play("tap") from anywhere, the camp's beds and the music that follow what is on screen,
## and the people's voices, with the music ducking under them. Three buses (Music, Effects, Voices) follow the switches in Settings. Every
## button in the game knocks when pressed without knowing about it. With no GameSound in the tree (tests, tools) the calls do nothing.

const UI := "res://audio/ui/%s.ogg"
const CAMP := "res://audio/camp/%s.ogg"
const MUSIC := "res://audio/music/%s.ogg"
const VOICE := "res://audio/people/%s_%s.ogg"
const BUSES := {"music": "Music", "effects": "Effects", "voices": "Voices"}
const MUSIC_DB := -9.0
const DUCK_DB := -8.0
## Seconds for a bed or the music to come and go.
const FADE := 1.6
const POOL := 12
## The same sound again within this many ms is one sound.
const TOO_SOON_MS := 60

static var _box: GameSound

var _pool: Array[AudioStreamPlayer] = []
var _beds := {}
var _want := {}
var _music: Array[AudioStreamPlayer] = []
var _track := ""
var _voice := AudioStreamPlayer.new()
var _last := {}
var _duck := 0.0

func _enter_tree() -> void:
	_box = self

func _exit_tree() -> void:
	if _box == self:
		_box = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for kind: String in BUSES:
		_make_bus(BUSES[kind])
		AudioServer.set_bus_mute(AudioServer.get_bus_index(BUSES[kind]), not SoundSettings.is_on(kind))
	# Everything at once (a battle) stays clear of the speaker's limit.
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		_pool.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.volume_db = -60.0
		add_child(m)
		_music.append(m)
	_voice.bus = "Voices"
	add_child(_voice)
	get_tree().node_added.connect(_on_node_added)

static func _make_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)

## Any button that joins the game knocks when it is pressed (its own sound, if it plays one, comes over it).
func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta("silent"):
		(node as BaseButton).pressed.connect(func() -> void: _play("tap", 0.0))

## A one-shot: an interface sound (audio/ui) or one of the camp's (audio/camp).
static func play(id: String, db := 0.0, pitch := 1.0) -> void:
	if _box != null:
		_box._play(id, db, pitch)

static func path_of(id: String) -> String:
	return UI % id if ResourceLoader.exists(UI % id) else CAMP % id

func _play(id: String, db: float, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -1000)) < TOO_SOON_MS:
		return
	_last[id] = now
	var path := path_of(id)
	if not ResourceLoader.exists(path):
		return
	for p in _pool:
		if not p.playing:
			p.stream = load(path)
			p.volume_db = db
			p.pitch_scale = pitch
			p.play()
			return

## One of the camp's people says a line. Returns whether there is a recording (the text shows either way).
static func say(who: String, line: String, db := 0.0) -> bool:
	# The recordings are the first land's people, in Darija; the others are read.
	if not Loc.background_id in ["", LandLook.FIRST]:
		return false
	var path := VOICE % [who, line]
	if _box == null or not ResourceLoader.exists(path):
		return false
	_box._voice.stream = load(path)
	_box._voice.volume_db = db
	_box._voice.play()
	return true

static func hush() -> void:
	if _box != null:
		_box._voice.stop()

## How loud each bed should be (SoundModel.beds) and which music plays ("" for none). Called as often as wanted: it only sets where to go.
static func scene(beds: Dictionary, track: String) -> void:
	if _box == null:
		return
	_box._want = beds
	_box._set_track(track)

func _set_track(track: String) -> void:
	if track == _track:
		return
	_track = track
	_music.reverse()
	if track == "":
		return
	# The new track comes in on the player that was fading out.
	_music[0].stream = _looped(MUSIC % track)
	_music[0].volume_db = -60.0
	_music[0].play()

static func _looped(path: String) -> AudioStream:
	var stream := load(path) as AudioStreamOggVorbis
	stream.loop = true
	return stream

func _process(delta: float) -> void:
	var step := delta / FADE
	_duck = move_toward(_duck, 1.0 if _voice.playing else 0.0, delta * 3.0)
	for i in _music.size():
		var target := db_to_linear(MUSIC_DB + DUCK_DB * _duck) if i == 0 and _track != "" else 0.0
		var level := move_toward(db_to_linear(_music[i].volume_db), target, step)
		_music[i].volume_db = linear_to_db(maxf(level, 0.001))
		if i > 0 and _music[i].playing and level <= 0.002:
			_music[i].stop()
	for id: String in SoundModel.BEDS:
		var want := float(_want.get(id, 0.0))
		if not _beds.has(id):
			if want <= SoundModel.SILENT:
				continue
			var p := AudioStreamPlayer.new()
			p.bus = "Effects"
			p.stream = _looped(CAMP % id)
			p.volume_db = -60.0
			add_child(p)
			_beds[id] = p
		var bed: AudioStreamPlayer = _beds[id]
		var gain := move_toward(db_to_linear(bed.volume_db), want, step)
		bed.volume_db = linear_to_db(maxf(gain, 0.001))
		if gain > SoundModel.SILENT and not bed.playing:
			# Not from the same place each time.
			bed.play(randf() * bed.stream.get_length() * 0.8)
		elif gain <= SoundModel.SILENT and want <= SoundModel.SILENT and bed.playing:
			bed.stop()

## A switch in Settings.
static func set_on(kind: String, on: bool) -> void:
	SoundSettings.save(kind, on)
	var bus := AudioServer.get_bus_index(BUSES[kind])
	if bus >= 0:
		AudioServer.set_bus_mute(bus, not on)

## Silent while the phone shows something else.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		AudioServer.set_bus_mute(0, false)
