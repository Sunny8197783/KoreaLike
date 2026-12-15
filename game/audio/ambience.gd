extends Node
## Ambience — 앰비언스 베드(화면별) · 시련 오버레이 · 풍경 원샷 · 무구 루프(방울 오라·명두 공전) · 저정기 심장
##   · 길베 스침(이동속도) · 거점 유지 허밍(산신 가호). 소유: audio.
## design/12 9.2: 베드 + 원샷 풀(랜덤 간격·랜덤 패닝). 전투 중 −34 LUFS-S 근처(소스 정규화), 강도 I2 이상 −4dB, 보스 −8dB.
## 풍경 원샷 간격은 영가 행렬이 길수록 짧아진다(18s → 4s): '넋이 모일수록 굿판이 맑아진다'(L12 넋 레이어 대용).
##
## 스테이지 흐름(재설계 M3 K, data audio_jangdan.stage_flow.ambience — 숫자·시각은 모두 데이터):
##   시간대 베드: beds[].from_sec 마다 느린 크로스페이드(해 질 녘 갯바람·갈대 → 밤 솔바람·풀벌레).
##   불(전조 scorch 부터 보스 시각까지 커짐): 낮춘 저역 베드 + 탁탁 불티 원샷(점점 촘촘) + 가끔 낮은 불길 '훅', 풀벌레는 잦아든다.
##   9:30 긴장: 바람 층이 올라오고 베드는 내려간다. 10:00 정적: 바람만. 그림자 전조: 낮은 돌풍 한 번.
##   전조는 MusicDirector 가 모아서 on_omen(kind, cfg) 로 넘긴다.
## 신령의 무대(재설계 M6, docs/redesign/09 §3): 무대가 열려 있는 동안(Events.trial_arena on ~ off) 시간대 베드 대신
##   그 신령의 소리 바탕(data/deities.json arena.<신령>.amb {id, db, pitch} — 있는 베드를 음높이만 바꿔 쓴다)이 무대와 같은 1초로 번지고 걷힌다.

const BED_RUN: StringName = &"amb_guksadang"
const BED_LOBBY: StringName = &"amb_lobby_sindang"
const TRIAL_BED: StringName = &"amb_trial_field"
const CHIME: StringName = &"sfx_amb_pungyeong"
const MUTE: float = -80.0

var _bed: Array[AudioStreamPlayer] = []
var _bed_id: PackedStringArray = PackedStringArray(["", ""])
var _bed_gain: PackedFloat32Array = PackedFloat32Array([MUTE, MUTE])
var _bed_tgt: PackedFloat32Array = PackedFloat32Array([MUTE, MUTE])
var _bed_cur: int = -1
var _bed_pitch: PackedFloat32Array = PackedFloat32Array([1.0, 1.0])
const ARENA_IDX: int = -2                 # _tod_idx 자리에 두는 '무대 베드' 표시
var _arena_amb: Dictionary = {}           # 지금 무대의 소리 바탕(빈 사전 = 무대 없음)
var _trial: AudioStreamPlayer
var _trial_gain: float = MUTE
var _trial_on: bool = false
const NLOOP: int = 5
var _loops: Array[AudioStreamPlayer] = []      # 0 방울 오라, 1 명두 공전, 2 저정기 심장, 3 길베 스침, 4 거점 유지 허밍
var _loop_id: Array[StringName] = [&"sfx_wpn_bangul__aura", &"sfx_wpn_myeongdu__hum", &"sfx_sys_eoduk_heart", &"sfx_sys_gilbe_loop", &"sfx_trl_grm_hold_loop"]
var _loop_bus: Array[StringName] = [&"SfxWhite", &"SfxWhite", &"SfxPlayer", &"SfxRitual", &"SfxRitual"]
var _loop_db: PackedFloat32Array = PackedFloat32Array([-15.0, -17.0, -10.0, -14.0, -6.0])
var _loop_want: PackedByteArray = PackedByteArray([0, 0, 0, 0, 0])
var _loop_gain: PackedFloat32Array = PackedFloat32Array([MUTE, MUTE, MUTE, MUTE, MUTE])
var _hold_pitch: float = 1.0
var _yeongga: int = 0
var _next_chime: float = 0.0
var _state_seen: int = -1
var _boss: bool = false

# ─── 스테이지 흐름(M3 K) ───
const AMB: String = "stage_flow.ambience."
const L_WIND: int = 0
const L_FIRE: int = 1
const L_GUST: int = 2
const NLAYER: int = 3
const LAYER_KEY: PackedStringArray = ["wind.id", "fire.bed_id", "gust.id"]
const NCRK: int = 4
var _bed_up: PackedFloat32Array = PackedFloat32Array([30.0, 30.0])     # 베드 플레이어별 오름·내림 속도(dB/s)·끊는 문턱
var _bed_dn: PackedFloat32Array = PackedFloat32Array([40.0, 40.0])
var _bed_cut: PackedFloat32Array = PackedFloat32Array([MUTE + 0.5, MUTE + 0.5])
var _tod_idx: int = -1
var _bed_from: PackedFloat32Array = PackedFloat32Array()   # beds[] 시작 시각(tod 이름 → waves tod_keys 시각)
var _layer: Array[AudioStreamPlayer] = []
var _layer_id: PackedStringArray = PackedStringArray(["", "", ""])
var _layer_gain: PackedFloat32Array = PackedFloat32Array([MUTE, MUTE, MUTE])
var _layer_tgt: PackedFloat32Array = PackedFloat32Array([MUTE, MUTE, MUTE])
var _layer_rate: PackedFloat32Array = PackedFloat32Array([6.0, 6.0, 200.0])
var _crk: Array[AudioStreamPlayer2D] = []
var _crk_i: int = 0
var _crk_next: float = 0.0
var _flare_next: float = 0.0
var _fire_t0: float = -1.0            # 불 시작(게임 초), −1 = 아직
var _gust_t0: float = -100.0          # 돌풍 시작(Audio.now)
var _acache: Dictionary = {}   # stage_flow.ambience 경로 → 값(런 시작 때 비움)
var _gust_env: Vector3 = Vector3(0.9, 0.7, 1.6)   # 오름·유지·잦아듦(초) — 그림자 길이(params.dur)에 맞춘다
var _boss_time: float = 600.0
var st_crackles: int = 0
var st_flares: int = 0
var st_gusts: int = 0
var _log_min: int = -1
var _log_flow: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# 웹: 루프(베드·시련·길베 등)를 '샘플'로 틀면 처음 한 번 파일 전체를 메인 스레드에서 풀고(수십 ms 멈춤),
	# 루프가 돌 때마다 브라우저 쪽에서 오디오 버퍼 전체를 복사한다 → 스트림(엔진 믹서)으로 튼다.
	var stream_type: bool = OS.has_feature("web")
	for i in 2:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = &"Ambience"
		p.volume_db = MUTE
		if stream_type:
			p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(p)
		_bed.append(p)
	_trial = AudioStreamPlayer.new()
	_trial.bus = &"Ambience"
	if stream_type:
		_trial.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_trial)
	for i in NLOOP:
		var lp: AudioStreamPlayer = AudioStreamPlayer.new()
		lp.bus = _loop_bus[i]
		lp.volume_db = MUTE
		if stream_type:
			lp.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(lp)
		_loops.append(lp)
	for i in NLAYER:
		var ly: AudioStreamPlayer = AudioStreamPlayer.new()
		ly.bus = &"Ambience"
		ly.volume_db = MUTE
		if stream_type:
			ly.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(ly)
		_layer.append(ly)
	for i in NCRK:
		var c: AudioStreamPlayer2D = AudioStreamPlayer2D.new()
		c.bus = &"Ambience"
		c.max_distance = 1400.0
		add_child(c)
		_crk.append(c)
	Events.trial_start.connect(func(_s: int, _d: StringName) -> void: _trial_on = true)
	Events.trial_end.connect(func(_s: int, _d: StringName, _w: StringName) -> void: _trial_on = false)
	Events.trial_arena.connect(_on_trial_arena)
	Events.yeongga_joined.connect(func(c: int, _sp: StringName) -> void: _yeongga = c)
	Events.yeongga_cheondo.connect(func(c: int, _r: StringName) -> void: _yeongga = maxi(0, c))
	Events.weapon_added.connect(_on_weapon_added)
	Events.run_started.connect(_on_run_started)
	Events.boss_incoming.connect(func(_s: StringName) -> void: _boss = true)


func _on_run_started(_c: StringName) -> void:
	_loop_want.fill(0)
	_yeongga = 0
	_boss = false
	_trial_on = false
	_arena_amb = {}
	_next_chime = Audio.now() + 6.0
	_acache.clear()
	_tod_idx = -1
	_fire_t0 = -1.0
	_gust_t0 = -100.0
	_boss_time = Data.num("waves_stage1", "boss_time_sec", 600.0)
	_bed_times()
	st_crackles = 0
	st_flares = 0
	st_gusts = 0
	_log_min = -1
	_log_flow = -1


func _on_weapon_added(weapon_id: StringName, _slot: int) -> void:
	if weapon_id == &"wpn_bangul":
		_loop_want[0] = 1
	elif weapon_id == &"wpn_myeongdu":
		_loop_want[1] = 1


func _stream(id: StringName) -> AudioStream:
	var d: int = Audio.def_of(id)
	if d < 0:
		return null
	var s: AudioStream = Audio.bank.named_stream(d, String(id).substr(String(id).find("__"))) if String(id).contains("__") else Audio.bank.pick_take(d, Audio.rng())
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	return s


## from_db·rate: 시간대 크로스페이드는 −36dB 에서 3dB/s 로 천천히 들어오고, 앞 베드도 같은 속도로 빠지다 from_db 에서 끊는다.
## pitch: 같은 베드라도 음높이가 다르면 다른 베드로 친다(신령의 무대).
func _set_bed(id: StringName, db: float, from_db: float = MUTE, rate: float = 0.0, pitch: float = 1.0) -> void:
	if _bed_cur >= 0 and _bed_id[_bed_cur] == String(id) and is_equal_approx(_bed_pitch[_bed_cur], pitch):
		_bed_tgt[_bed_cur] = db
		return
	if _bed_cur >= 0:
		_bed_tgt[_bed_cur] = MUTE
		_bed_dn[_bed_cur] = rate if rate > 0.0 else 40.0
		_bed_cut[_bed_cur] = from_db if rate > 0.0 else MUTE + 0.5
	if id == &"":
		_bed_cur = -1
		return
	var s: AudioStream = _stream(id)
	if s == null:
		_bed_cur = -1
		return
	var n: int = 0 if _bed_cur != 0 else 1
	_bed_id[n] = String(id)
	_bed_gain[n] = from_db
	_bed_tgt[n] = db
	_bed_up[n] = rate if rate > 0.0 else 30.0
	_bed_dn[n] = 40.0
	_bed_cut[n] = MUTE + 0.5
	_bed[n].stream = s
	_bed_pitch[n] = pitch
	_bed[n].pitch_scale = pitch
	if not Audio.silent:
		_bed[n].play(Audio.rng().randf_range(0.0, maxf(s.get_length() - 1.0, 0.0)))
	_bed_cur = n


func update(now: float, dt: float) -> void:
	if not _alog_q.is_empty():
		_alog_flush()
	var st: int = int(Game.state)
	var level: float = 0.0
	match Game.state:
		Game.State.TITLE:
			_want_bed(st, BED_RUN, -5.0)
		Game.State.LOBBY:
			_want_bed(st, BED_LOBBY, 0.0)
		Game.State.RUN:
			var inten: int = Audio.music.intensity if Audio.music != null else 0
			level = (-4.0 if inten >= 2 else 0.0) + (-8.0 if _boss else 0.0)
			_run_bed(st, level)
		Game.State.RESULT:
			_want_bed(st, BED_RUN, -6.0)
	for i in 2:
		var g: float = _bed_gain[i]
		var tg: float = _bed_tgt[i]
		if g != tg:
			g = minf(tg, g + _bed_up[i] * dt) if tg > g else maxf(tg, g - _bed_dn[i] * dt)
			_bed_gain[i] = g
			if g <= _bed_cut[i] and tg <= MUTE:
				_bed[i].stop()
				_bed[i].stream = null
				_bed_id[i] = ""
				_bed_gain[i] = MUTE
			elif absf(_bed[i].volume_db - g) > 0.02:
				_bed[i].volume_db = g
	_update_trial(dt)
	_update_loops(dt)
	var run: bool = Game.state == Game.State.RUN and Game.run_active
	_update_layers(now, dt, run)
	_update_fire_fx(now, run)
	if run and not Game.is_sim_paused() and now >= _next_chime:
		_chime(now)


func _want_bed(st: int, id: StringName, db: float) -> void:
	if st != _state_seen:
		_state_seen = st
		_set_bed(id, db)
		_alog("bed %s db=%.1f pitch=1.00 (state %d)" % [id, db, st])   # 판이 시험 도중 끝나도 바탕이 평소로 돌아왔는지(재설계 M6 검사)
	elif _bed_cur >= 0:
		_bed_tgt[_bed_cur] = db


# ─── 스테이지 흐름(M3 K) ─────────────────────────────────────────────────

## stage_flow.ambience 값. 매 프레임 읽으므로 경로별로 _acache 에 기억해 둔다(런 시작 때 비움).
func _an(path: String, default: float) -> float:
	var v: Variant = _av(path, default)
	return float(v) if (v is float or v is int) else default


func _av(path: String, default: Variant = null) -> Variant:
	if _acache.has(path):
		return _acache[path]
	var v: Variant = Data.get_value("audio_jangdan", AMB + path, default)
	_acache[path] = v
	return v


func _alog(msg: String) -> void:
	if Game.autotest or Audio.log_enabled:   # 줄에 두고 update 에서 찍는다(전조 신호 처리기 안 print 0.5–1.7ms, m4b_requests_D R-4)
		_alog_q.append("[amb] %s %s" % [K.fmt_time(Game.stage_sec()), msg])


var _alog_q: PackedStringArray = PackedStringArray()


func _alog_flush() -> void:
	for ln: String in _alog_q:
		print(ln)
	_alog_q.clear()


## beds[] 시작 시각: tod 이름이 waves_stage1.tod_keys 에 있으면 그 시각(화면 시간대와 함께), 없으면 from_sec.
func _bed_times() -> void:
	_bed_from = PackedFloat32Array()
	var beds: Variant = _av("beds", null)
	if not (beds is Array):
		return
	var tod: Dictionary = {}
	var tk: Variant = Data.get_value("waves_stage1", "tod_keys", [])
	if tk is Array:
		for e: Variant in tk:
			if e is Dictionary and (e as Dictionary).get("time_sec") != null:
				tod[String((e as Dictionary).get("name", ""))] = float((e as Dictionary).get("time_sec"))
	for e: Variant in beds:
		var ed: Dictionary = e if e is Dictionary else {}
		var nm: String = String(ed.get("tod", ""))
		_bed_from.append(float(tod[nm]) if tod.has(nm) else float(ed.get("from_sec", 0.0)))


## 런 베드: 시간대 표(beds[])가 있으면 그 시각의 베드, 없으면 옛 단일 베드.
func _run_bed(st: int, level: float) -> void:
	var beds: Variant = _av("beds", null)
	if not (beds is Array) or (beds as Array).is_empty():
		_want_bed(st, BED_RUN, level)
		return
	if _bed_from.size() != (beds as Array).size():
		_bed_times()
	var t: float = Game.stage_sec()
	var idx: int = 0
	for i in (beds as Array).size():
		if beds[i] is Dictionary and t >= _bed_from[i]:
			idx = i
	var ed: Dictionary = beds[idx] if beds[idx] is Dictionary else {}
	var id: StringName = StringName(String(ed.get("id", String(BED_RUN))))
	var db: float = float(ed.get("db", 0.0)) + level + _flow_bed_db()
	var pitch: float = 1.0
	if not _arena_amb.is_empty():
		idx = ARENA_IDX
		id = StringName(String(_arena_amb.get("id", "")))
		db = float(_arena_amb.get("db", 0.0)) + level
		pitch = clampf(float(_arena_amb.get("pitch", 1.0)), 0.5, 2.0)
	if st != _state_seen or _bed_cur < 0:
		_state_seen = st
		_tod_idx = idx
		_set_bed(id, db, MUTE, 0.0, pitch)
		_alog("bed %s db=%.1f (run start)" % [id, db])
	elif idx != _tod_idx:
		# 무대로 들고 날 때는 무대가 번지는 것과 같은 빠르기(약 1초), 시간대는 느리게
		var fast: bool = idx == ARENA_IDX or _tod_idx == ARENA_IDX
		_tod_idx = idx
		var rate: float = 30.0 if fast else _an("bed_xfade_db_per_sec", 3.0)
		_set_bed(id, db, -30.0 if fast else _an("bed_xfade_from_db", -36.0), rate, pitch)
		_alog("bed -> %s db=%.1f pitch=%.2f xfade %.0fdB/s" % [id, db, pitch, rate])
	elif _bed_cur >= 0:
		_bed_tgt[_bed_cur] = db


## 베드 추가 음량: 불이 커질수록 풀벌레가 잦아들고(insect_cut), 9:30 긴장엔 내려가고, 정적엔 거의 없다(바람만).
func _flow_bed_db() -> float:
	var md: Node = Audio.music
	if md == null:
		return 0.0
	if Audio.music.is_boss_silence():
		return _an("silence_bed_db", -20.0)
	var v: float = 0.0
	if _fire_t0 >= 0.0:
		v += _an("fire.insect_cut_db", -7.0) * _fire_k()
	if Audio.music.is_boss_music() and not _boss:
		v = minf(v, _an("boss_bed_db", -8.0))   # 보스전(불타는 밤): 풀벌레 베드를 낮춘다(boss_incoming 이 안 왔어도) — 불 깎임과 겹치지 않게 더 낮은 쪽
	var fs: int = Audio.music.flow_state()
	if fs == 1 or fs == 2:
		v += _an("tension_bed_db", -9.0)
	return v


func _fire_k() -> float:
	if _fire_t0 < 0.0:
		return 0.0
	return clampf((Game.stage_sec() - _fire_t0) / maxf(_boss_time - _fire_t0, 1.0), 0.0, 1.0)


## 전조(MusicDirector 가 사건·대체 시각을 모아 부른다). cfg = stage_flow.omens.kinds[kind], params = waves 사건 매개변수.
func on_omen(kind: String, cfg: Dictionary, params: Dictionary = {}) -> void:
	if bool(cfg.get("gust", false)):
		_gust_t0 = Audio.now()
		_gust_env = Vector3(_an("gust.rise_sec", 0.9), _an("gust.hold_sec", 0.7), _an("gust.fall_sec", 1.6))
		var dur: float = float(params.get("dur", 0.0))
		var rt: Variant = _av("gust.dur_ratio", null)
		if dur > 0.0 and rt is Array and (rt as Array).size() >= 3:
			_gust_env = Vector3(dur * float(rt[0]), dur * float(rt[1]), dur * float(rt[2]) + _an("gust.tail_sec", 0.8))
		st_gusts += 1
		_alog("gust (%s) peak=%.0fdB env=%.1f/%.1f/%.1fs" % [kind, _an("gust.peak_db", -1.0), _gust_env.x, _gust_env.y, _gust_env.z])
	if bool(cfg.get("fire_bed", false)) and _fire_t0 < 0.0:
		_fire_t0 = Game.stage_sec()
		_crk_next = Audio.now() + 0.4
		_flare_next = Audio.now() + 2.5
		_alog("fire start (%s) grows to %s" % [kind, K.fmt_time(_boss_time)])


## 바람·불·돌풍 층. 목표 음량을 정하고 정해진 속도로 따라간다(돌풍은 엔벨로프를 바로 쓴다).
func _update_layers(now: float, dt: float, run: bool) -> void:
	var md: Node = Audio.music
	var silence: bool = md != null and Audio.music.is_boss_silence()
	var boss: bool = md != null and Audio.music.is_boss_music()
	var fs: int = Audio.music.flow_state() if md != null else 0
	var w: float = MUTE
	var f: float = MUTE
	var g: float = MUTE
	if run:
		if silence:
			w = _an("wind.silence_db", -2.0)
		elif boss:
			w = _an("wind.boss_db", -12.0)
		elif fs == 1 or fs == 2:
			w = lerpf(_an("wind.tension_db_start", -14.0), _an("wind.tension_db_end", -3.0), Audio.music.tension_k())
		if _fire_t0 >= 0.0 and not silence:
			f = _an("fire.boss_db", -12.0) if boss else lerpf(_an("fire.db_start", -22.0), _an("fire.db_end", -7.0), _fire_k())
		var gt: float = now - _gust_t0
		var ra: float = _gust_env.x
		var ho: float = _gust_env.y
		var fa: float = _gust_env.z
		if gt >= 0.0 and gt < ra + ho + fa:
			var pk: float = _an("gust.peak_db", -1.0)
			var env: float = gt / maxf(ra, 0.01) if gt < ra else (1.0 if gt < ra + ho else 1.0 - (gt - ra - ho) / maxf(fa, 0.01))
			g = lerpf(-40.0, pk, clampf(env, 0.0, 1.0)) if env > 0.0 else MUTE
	_layer_rate[L_WIND] = _an("wind.db_per_sec", 6.0)
	_layer_set(L_WIND, w, _an("wind.pitch", 0.8), dt)
	_layer_set(L_FIRE, f, _an("fire.bed_pitch", 0.82), dt)
	_layer_set(L_GUST, g, _an("gust.pitch", 0.5), dt)
	if run and (Game.autotest or Audio.log_enabled):
		var m: int = int(Game.stage_sec() / 60.0)
		if fs != _log_flow or (m != _log_min and (_fire_t0 >= 0.0 or fs > 0)):
			_log_flow = fs
			_log_min = m
			_alog("layers flow=%d bed=%s %.1fdB wind=%.1f fire=%.1f(k=%.2f) crackles=%d flares=%d gusts=%d" % [fs,
				(_bed_id[_bed_cur] if _bed_cur >= 0 else "-"), (_bed_tgt[_bed_cur] if _bed_cur >= 0 else MUTE),
				_layer_tgt[L_WIND], _layer_tgt[L_FIRE], _fire_k(), st_crackles, st_flares, st_gusts])


func _layer_set(i: int, want: float, pitch: float, dt: float) -> void:
	var p: AudioStreamPlayer = _layer[i]
	_layer_tgt[i] = want
	if want > MUTE and p.stream == null:
		var id: StringName = StringName(String(_av(LAYER_KEY[i], "")))
		var s: AudioStream = _stream(id) if id != &"" else null
		if s == null:
			return
		p.stream = s
		_layer_id[i] = String(id)
		_layer_gain[i] = MUTE if i == L_GUST else maxf(want - 30.0, MUTE)
		p.volume_db = _layer_gain[i]
		if not Audio.silent:
			p.play(Audio.rng().randf_range(0.0, maxf(s.get_length() - 4.0, 0.0)))
	if p.stream == null:
		return
	var g: float = _layer_gain[i]
	if i == L_GUST:
		g = want
	elif g != want:
		g = minf(want, g + _layer_rate[i] * dt) if want > g else maxf(want, g - maxf(_layer_rate[i], 10.0) * dt)
	_layer_gain[i] = g
	if absf(p.volume_db - g) > 0.02:
		p.volume_db = maxf(g, MUTE)
	if absf(p.pitch_scale - pitch) > 0.001:
		p.pitch_scale = maxf(pitch, 0.05)
	if g <= MUTE + 0.5 and want <= MUTE:
		p.stop()
		p.stream = null
		_layer_id[i] = ""


## 불티 원샷: 간격은 불이 커질수록 촘촘(gap_start → gap_end), 음량도 오른다. 무당 둘레 임의 방위(2D 팬).
## 가끔 낮은 불길 '훅'(flare). 보스전은 boss_density 배로 드물게. 정적·일시정지 중에는 쉰다.
func _update_fire_fx(now: float, run: bool) -> void:
	if not run or _fire_t0 < 0.0 or Game.is_sim_paused() or (Audio.music != null and Audio.music.is_boss_silence()):
		return
	var k: float = _fire_k()
	var dens: float = _an("fire.boss_density", 0.5) if (Audio.music != null and Audio.music.is_boss_music()) else 1.0
	var r: RandomNumberGenerator = Audio.rng()
	if now >= _crk_next:
		var g0: Vector2 = _pair("fire.crackle_gap_start", Vector2(1.4, 2.6))
		var g1: Vector2 = _pair("fire.crackle_gap_end", Vector2(0.2, 0.55))
		var lo: float = lerpf(g0.x, g1.x, k)
		var hi: float = lerpf(g0.y, g1.y, k)
		_crk_next = now + r.randf_range(lo, hi) / maxf(dens, 0.05)
		var db: float = lerpf(_an("fire.crackle_db_start", -24.0), _an("fire.crackle_db_end", -12.0), k) - r.randf() * 3.0
		_oneshot(StringName(String(_av("fire.crackle_id", "sfx_enm_dokkaebi_bul"))), db, _pair("fire.crackle_pitch", Vector2(0.7, 1.3)))
		st_crackles += 1
	if now >= _flare_next:
		var fg: Vector2 = _pair("fire.flare_gap", Vector2(6.0, 12.0))
		_flare_next = now + r.randf_range(fg.x, fg.y) / maxf(dens, 0.05)
		var fdb: float = lerpf(_an("fire.flare_db_start", -30.0), _an("fire.flare_db_end", -20.0), k)
		_oneshot(StringName(String(_av("fire.flare_id", "sfx_dragon_breath"))), fdb, _pair("fire.flare_pitch", Vector2(0.5, 0.7)))
		st_flares += 1


func _pair(path: String, default: Vector2) -> Vector2:
	var v: Variant = _av(path, null)
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return default


## 앰비언스 버스 전용 2D 보이스(전투 소리 보이스 풀과 다투지 않는다).
func _oneshot(id: StringName, db: float, pitch_rng: Vector2) -> void:
	var d: int = Audio.def_of(id)
	if d < 0:
		return
	var r: RandomNumberGenerator = Audio.rng()
	var s: AudioStream = Audio.bank.pick_take(d, r)
	if s == null:
		return
	var c: AudioStreamPlayer2D = _crk[_crk_i % NCRK]
	_crk_i += 1
	var center: Vector2 = Game.player.global_position if Game.player != null else (Game.camera.global_position if Game.camera != null else Vector2.ZERO)
	var du: Vector2 = _pair("fire.crackle_dist_u", Vector2(5.0, 10.0))
	c.global_position = center + Vector2.from_angle(r.randf() * TAU) * r.randf_range(du.x, du.y) * K.UNIT_PX
	c.stream = s
	c.volume_db = db
	c.pitch_scale = r.randf_range(pitch_rng.x, pitch_rng.y)
	if not Audio.silent:
		c.play()


## 신령의 무대가 열리고 걷힐 때(연출 신호 — 베드 고르기는 다음 update 가 한다).
func _on_trial_arena(on: bool, d: StringName, _c: Vector2, _r: float) -> void:
	_arena_amb = {}
	if on:
		var a: Variant = Data.get_value("deities", "arena.%s.amb" % d, null)
		if a is Dictionary and String((a as Dictionary).get("id", "")) != "" and Audio.def_of(StringName(String((a as Dictionary).get("id")))) >= 0:
			_arena_amb = a
	_alog("arena %s %s amb=%s" % ["on" if on else "off", d, _arena_amb.get("id", "-")])


func _update_trial(dt: float) -> void:
	var want: float = -2.0 if (_trial_on and Game.state == Game.State.RUN) else MUTE
	if want > MUTE and _trial.stream == null:
		var s: AudioStream = _stream(TRIAL_BED)
		if s == null:
			return
		_trial.stream = s
		_trial_gain = MUTE
		if not Audio.silent:
			_trial.play()
	if _trial.stream == null:
		return
	_trial_gain = minf(want, _trial_gain + 25.0 * dt) if want > _trial_gain else maxf(want, _trial_gain - 30.0 * dt)
	if absf(_trial.volume_db - _trial_gain) > 0.02:
		_trial.volume_db = _trial_gain
	if _trial_gain <= MUTE + 0.5 and want <= MUTE:
		_trial.stop()
		_trial.stream = null


func _update_loops(dt: float) -> void:
	var run: bool = Game.state == Game.State.RUN and Game.run_active
	var low: bool = run and Game.hp > 0.0 and Game.hp / maxf(Game.hp_max, 1.0) <= 0.25
	_loop_want[2] = 1 if low else 0
	Audio.buses.set_music_shelf(low)
	_gilbe_level(run)
	_hold_level(run)
	var paused: bool = Game.is_sim_paused()
	for i in NLOOP:
		var p: AudioStreamPlayer = _loops[i]
		var want: float = _loop_db[i] if (run and _loop_want[i] == 1) else MUTE
		if want > MUTE and p.stream == null:
			var s: AudioStream = _stream(_loop_id[i])
			if s == null:
				_loop_want[i] = 0
				continue
			p.stream = s
			_loop_gain[i] = MUTE
			if not Audio.silent:
				p.play()
		if p.stream == null:
			continue
		# 값이 바뀔 때만 넣는다 — 웹(샘플 재생)은 세터마다 JS 를 부르고, stream_paused=false 는 소리를 처음부터 다시 튼다
		if p.stream_paused != paused:
			p.stream_paused = paused
		var g: float = _loop_gain[i]
		g = minf(want, g + 20.0 * dt) if want > g else maxf(want, g - 30.0 * dt)
		_loop_gain[i] = g
		if absf(p.volume_db - g) > 0.02:
			p.volume_db = g
		if i == 4 and absf(p.pitch_scale - _hold_pitch) > 0.001:
			p.pitch_scale = _hold_pitch
		if g <= MUTE + 0.5 and want <= MUTE:
			p.stop()
			p.stream = null


## 길베 스침: 무명 리본이 바닥을 끄는 루프. 볼륨 = 이동속도(−24 → −14dB), 신명 오름 중 +3dB. 멈추면 잦아든다.
func _gilbe_level(run: bool) -> void:
	_loop_want[3] = 0
	if not run or Game.player == null:
		return
	var v: Variant = Game.player.get("vel")
	var sp: float = (v as Vector2).length() if v is Vector2 else 0.0
	if sp < 20.0:
		return
	var k: float = clampf(sp / (4.0 * K.UNIT_PX), 0.0, 1.3)
	_loop_db[3] = lerpf(-24.0, -14.0, minf(k, 1.0)) + (3.0 if Game.sinmyeong_oreum else 0.0)
	_loop_want[3] = 1


## 거점 유지(산신 가호 grm_hold): 쉼터 안에 서 있는 동안 허밍, 가호 진척 비례 피치 0 → +7반음.
func _hold_level(run: bool) -> void:
	_loop_want[4] = 0
	if not run or not _trial_on or Audio.router == null:
		return
	var td: Node = Audio.router.trial_node()
	if td == null:
		return
	var task: Variant = td.get("task")
	if not (task is Object):
		return
	var tk: Object = task
	if int(tk.get("kind")) != 1 or bool(tk.get("done")) or Game.player == null:   # trial_task.Kind.HOLD
		return
	var zone: Variant = tk.get("zone")
	if not (zone is Vector2) or Game.player.global_position.distance_to(zone) > float(tk.get("zone_r")):
		return
	_hold_pitch = pow(2.0, 7.0 * clampf(float(Audio.router.gaho_steps()) / 10.0, 0.0, 1.0) / 12.0)
	_loop_want[4] = 1


## 풍경 원샷: 무당 둘레 6~11u 임의 방위(2D 패닝), 행렬이 길수록 자주.
func _chime(now: float) -> void:
	var r: RandomNumberGenerator = Audio.rng()
	var p: float = clampf(float(_yeongga) / 24.0, 0.0, 1.0)
	var base: float = lerpf(18.0, 4.0, p)
	_next_chime = now + base * r.randf_range(0.6, 1.4)
	var d: int = Audio.def_of(CHIME)
	if d < 0:
		return
	var pos: Vector2 = Audio.NO_POS
	if Game.player != null:
		pos = Game.player.global_position + Vector2.from_angle(r.randf() * TAU) * r.randf_range(6.0, 11.0) * K.UNIT_PX
	var tori: PackedInt32Array = Audio.router.tori
	var semi: int = tori[r.randi_range(0, tori.size() - 1)]
	Audio.play_def(d, -6.0 + 4.0 * p, pow(2.0, float(semi) / 12.0), pos)


func release() -> void:
	for p in _bed:
		p.stop()
		p.stream = null
	_trial.stop()
	_trial.stream = null
	for lp in _loops:
		lp.stop()
		lp.stream = null
	for ly in _layer:
		ly.stop()
		ly.stream = null
	for c in _crk:
		c.stop()
		c.stream = null
