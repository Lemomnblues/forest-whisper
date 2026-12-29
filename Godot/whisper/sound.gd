extends Node
## 森之语 · 刀兵、步声和风声均在本场景内混音。
## 参考录像中的金铁声和低频冲击已分轨，按判定分别播放。顿帧期间保留余响。

const SFX := "res://whisper/sfx/"
const TAKES := {
	"step": 3, "jump": 1, "land": 1, "dodge": 1,
	"swing": 3, "hit": 3, "weight":1, "hurt": 1, "death": 1,
	"block": 5, "parry": 1, "enchant": 1, "wave": 1,
	"counter": 1, "break": 1, "win": 1, "select": 1,
}

var muted := false:
	set(value):
		muted = value
		if not _bus.is_empty():
			AudioServer.set_bus_mute(AudioServer.get_bus_index(_bus), value)
			if value:
				_stop_effects()
var _bus: StringName
var _players: Dictionary[String, AudioStreamPlayer] = {}
var _last := {}
var _held := false
var _rng := RandomNumberGenerator.new()
var _silent := false

func _ready() -> void:
	_silent=DisplayServer.get_name()=="headless" and Engine.get_write_movie_path().is_empty()
	if _silent: return
	_bus = StringName("Whisper_%d" % get_instance_id())
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, _bus)
	AudioServer.set_bus_volume_db(index, -3.0)
	AudioServer.set_bus_mute(index, muted)
	# 极端情况下，同一帧的破防、附魔与波纹叠加也不会削波。
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	AudioServer.add_bus_effect(index, limiter)
	for cue: String in TAKES:
		for take in range(1, TAKES[cue] + 1):
			_add_player(_key(cue, take))
	var leaves := _add_player("leaves")
	var wind := leaves.stream as AudioStreamWAV
	wind.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wind.loop_begin = 0
	wind.loop_end = roundi(wind.get_length() * wind.mix_rate)
	leaves.play()

func _key(cue: String, take: int) -> String:
	return cue + str(take) if TAKES[cue] > 1 else cue

func _add_player(key: String) -> AudioStreamPlayer:
	var path := SFX + key + ".wav"
	var player := AudioStreamPlayer.new()
	player.name = key
	# 直接启动尚未导入的工程和读取导出包时，分别加载原文件和导入资源。
	if key=="weight":
		player.stream=_impact_body()
	elif FileAccess.file_exists(path):
		player.stream = AudioStreamWAV.load_from_file(path)
	else:
		player.stream = load(path)
	player.bus = _bus
	player.max_polyphony = 2 if key.begins_with("swing") or key.begins_with("hit") else 1
	add_child(player)
	_players[key] = player
	return player

# A very short damped thump behind the existing blade contact. Build it once
# at scene creation so heavy attacks do not allocate or read any files.
func _impact_body() -> AudioStreamWAV:
	var clip:=AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=24000
	var random:=RandomNumberGenerator.new()
	random.seed=37247
	var data:=PackedByteArray()
	var frames:=int(.172*clip.mix_rate)
	data.resize(frames*2)
	var grain:=0.0
	for i in frames:
		var t:=i/float(clip.mix_rate)
		var phase:=TAU*(67*t+1.7*(1-exp(-t*61)))
		var body:=(sin(phase)+.32*sin(phase*1.87))*exp(-t*25)
		grain=lerpf(grain,random.randf_range(-1,1),.32)
		var crack:=grain*exp(-absf(t-.012)*92)
		var value:=(.32*body+.36*crack)*smoothstep(0,.002,t)*(1-smoothstep(.12,.17,t))
		data.encode_s16(i*2,int(value*32767))
	clip.data=data
	return clip

# variant 从 1 起。格挡 1/2 为刀枪相接，3/4 为敌方架刀，5 为重挡。
# 传 0 时在常用音色间交替，终击和重挡由战斗判定指定。
func play(cue: String, variant: int = 0) -> void:
	if _silent or muted or (_held and cue != "select") or not TAKES.has(cue):
		return
	var count: int = TAKES[cue]
	var take := clampi(variant, 1, count)
	if variant <= 0 and count > 1:
		var pool := 2 if cue in ["block", "hit"] else count
		take = 1 + int(_last.get(cue, 0)) % pool
	_last[cue] = take
	var player := _players[_key(cue, take)]
	var spread := 0.0
	match cue:
		"step": spread = 0.064
		"jump", "land", "dodge", "hit", "hurt", "swing": spread = 0.033
		"block": spread = 0.012
	player.pitch_scale = _rng.randf_range(1.0 - spread, 1.0 + spread)
	if cue=="weight": player.pitch_scale=.89 if variant==3 else 1.0
	player.play()

func hold(paused: bool) -> void:
	_held = paused
	for key: String in _players:
		if key != "select":
			_players[key].stream_paused = paused

func _stop_effects() -> void:
	for key: String in _players:
		if key != "leaves":
			_players[key].stop()

func clear() -> void:
	_stop_effects()
	_last.clear()
	hold(false)

func shutdown() -> void:
	_silent=true
	for player in _players.values():
		player.stop()

func _exit_tree() -> void:
	shutdown()
	if _bus.is_empty():return
	var index := AudioServer.get_bus_index(_bus)
	if index > 0:
		AudioServer.remove_bus(index)
	_bus = &""
