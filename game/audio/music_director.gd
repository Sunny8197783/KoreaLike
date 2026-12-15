extends Node
## MusicDirector — 장단 스템 레이어 + Beat 박 시계 추종 + 거리 크로스페이드 + 흥·신명·시련·보스·합일 큐. 소유: audio.
##
## 스템(assets/music/music_index.json, tools/audio/build_jangdan.py 산출): tier 마다 7스템
##   janggu(L00 장구 박, 상시) · buk(L02 대북=산신) · jing(L03 징=용왕) · kkwaenggwari(L04 꽹과리=칠성)
##   jegeum(L07 제금=제석·대감) · melody(L05 태평소 메김 + L06 피리 받음 = 장군·바리) · bed(L01 바닥)
##   같은 tier 의 스템은 길이·박 0 위치가 같다 → AudioStreamSynchronized 하나로 묶어 샘플 단위로 같이 돈다.
##   레이어 볼륨은 set_sync_stream_volume(매 믹스 블록에서 읽힘) — 재시작 없이 언제든 바꿔도 박이 어긋나지 않는다.
##
## 박 동기(design/12 §3.2, A1: 시뮬레이션 박 틱이 권위, 음악이 따라간다):
##   기대 위치 = fposmod((Beat.beat_pos + 틱 보간) × 60/스템BPM, 루프 샘플 길이/샘플레이트)
##   들리는 위치 = get_playback_position() + time_since_last_mix − output_latency
##   오차(EMA 0.3s)는 재생 속도 미세 조정(±0.8% ≈ ±14센트, 귀로 구분 안 됨)으로 끊김 없이 0 으로 끌어온다(PLL).
##   EMA > 35ms 가 남으면 다음 박 경계 직후에 seek(장구 타점 어택이 가림). 250ms 초과는 즉시.
##   시작·재개 직후 첫 측정에서 18ms 이상이면 한 번 즉시 seek(페이드인 중이라 안 들림). 프레임 멈춤(dt>45ms) 직후 0.25s 는 재지 않는다.
##   보스·결산 장단은 Beat BPM 과 달라도 '소박 격자 맞춤'으로 잠근다: 스템 소박(bpm×subbeats)×p = k×(Beat 그리드/분)
##   이 되는 재생 속도 p(0.84~1.12)를 골라, 무구 발사 그리드가 보스 장단의 소박 위에 정확히 떨어지게 한다.
##   배속(F1)·일시정지 중에는 재지 않는다. 점지·일시정지: 메인 음악 stop(재개는 박 위치에서 다시 play) + 베드 스템만 −12dB·LPF 800Hz 로 흐름.
##
## 빌드 = 악단(design/12 0.1-2, A4):
##   신령 빙의(trial_end winner / possession_changed / trial_resolved) → 그 신령 악기 스템 영구 0dB(미완 −3dB).
##   시련 중에는 후보 신령 악기가 게이지에 비례해 −18 → −6dB 로 '오디션'처럼 커진다(무엇을 모시는지 귀로 안다).
##   무구 획득(2번째부터)도 무구 계열 악기를 부분 음량(−10dB, 같은 계열 추가마다 +2dB, 상한 −4dB)으로 합류시킨다 —
##   빙의가 없더라도 런이 진행될수록 악단이 두꺼워지고, 빙의하면 그 악기가 앞으로 나선다.
## 신명 고조: 흥 단계(Beat.heung_mult 1.04/1.08 → _h1/_h2 스템, 박 위치 보존 120ms 크로스페이드) +
##   흥 표현 레이어(mode_muhan heung_expression: 꽹과리 몰이 흥1 −12dB / 흥2 −6dB / 신명 오름 0dB, 장구 +2dB).
## 강도 I(4.4): 10u 내 적 수·정기·정예·적 탄 → I0..I3(히스테리시스) → 베드 −6/−4dB, 합류 레이어 +0..3dB.
##
## 스테이지 흐름(재설계 M3 K, data audio_jangdan.stage_flow — 숫자·시각은 모두 데이터):
##   막(geori) 전환 = 박 맞춤 크로스페이드 + 막별 스팅어. 막 안에서는 진행 비율에 따라 악기 층이 더해진다(act_layers, 전투 강도와 무관).
##   9:30 긴장(전조 flee_all 사건 · waves omens · boss_time − 30s 대체) = 음악 버스 저역 통과 쓸어내림 + 심장박(점점 빨라짐),
##   9:45(clear 사건 · +15s) 음악 거의 없음, 10:00 정적(enter_silence) → 보스 장단(boss_music.tier, waves boss.music.tier 우선).
##   전조 사건: roar_far = 먼 포효 + 음악 −6dB 1.5s 덕, shadow_pass = 낮은 돌풍(앰비언스), scorch = 불 베드 시작(앰비언스).
##   공개 API: boss_phase(n) — M4 용 보스 페이즈(3 = 모든 악기 합류), tension_k() / flow_state() — 앰비언스가 읽는다.

const INDEX_PATH: String = "res://assets/music/music_index.json"
const STEMS: PackedStringArray = ["janggu", "buk", "jing", "kkwaenggwari", "jegeum", "melody", "bed"]
const NS: int = 7
const S_JANGGU: int = 0
const S_BUK: int = 1
const S_JING: int = 2
const S_KKW: int = 3
const S_JEGEUM: int = 4
const S_MELODY: int = 5
const S_BED: int = 6
const Buses = preload("res://audio/audio_buses.gd")
const BAND: PackedInt32Array = [1, 2, 3, 4, 5]          # buk jing kkwaenggwari jegeum melody
const I_UP: PackedFloat32Array = [0.0, 0.30, 0.55, 0.80]
const I_DN: PackedFloat32Array = [0.0, 0.22, 0.45, 0.70]
const MUTE: float = -80.0
const FLOOR: float = -60.0
const RESYNC_MS: float = 35.0         # 오디오 드라이버 언더런 등으로 생긴 계단형 어긋남은 PLL(8ms/s)로 끌지 않고 다음 박에 맞춘다
const PLL_GAIN: float = 0.6           # 오차 1s 당 속도 보정(1/s)
const PLL_MAX: float = 0.008
const ERR_TAU: float = 0.3
const HARD_RESYNC_S: float = 0.25
## 웹(스레드 없는 빌드): 7스템 OGG seek 한 번이 메인 스레드 25~35ms(프레임 끊김). 믹스가 덩어리로 돌아 오차 측정도 출렁인다
## → seek 문턱을 높이고 간격을 둔다(작은 어긋남은 재생 속도 PLL 이 끌어온다).
const WEB_RESYNC_MS: float = 150.0
const WEB_HARD_S: float = 0.5
const WEB_SEEK_GAP: float = 8.0
var _web: bool = OS.has_feature("web")
var _last_seek_t: float = -100.0
## 데스크톱도 재동기 seek 사이 최소 간격(OGG seek 한 번 = 메인 스레드 7~18ms, M3 P 실측). 박 경계 재동기만 — 0.25초 넘는 큰 어긋남은 즉시.
const DESK_SEEK_GAP: float = 2.0
## 고정 fps 실행(--fixed-fps: 시험·캡처·무비)은 게임 시계가 실시간이 아니다(창 캡처는 실시간보다 빨리 돈다) → 오디오 시계와 맞출 수 없고,
## 맞추려는 seek 가 게임 초마다 터져 프레임 p99 를 부풀렸다(M3 P). 이때는 PLL·seek 을 끄고 기본 속도로만 튼다.
## 박 격자(무구 발사·Beat)는 게임 시계라 시뮬은 그대로다.
var _free_clock: bool = OS.get_cmdline_args().has("--fixed-fps")

enum Mode { NONE, TITLE, LOBBY, RUN, BOSS_SILENCE, BOSS, RESULT }

const DEITY_STEM: Dictionary = {
	&"deity_sansin": S_BUK, &"deity_yongwang": S_JING, &"deity_chilseong": S_KKW,
	&"deity_janggun": S_MELODY, &"deity_barigongju": S_MELODY, &"deity_jeseok_daegam": S_JEGEUM,
}
## 무구 → 합류 악기(부분 음량). 적 근접·중량 = 대북, 적 원거리·칼날 = 제금, 백 선율형 = 선율, 백 금속·빛 = 꽹과리, 장구·오방 = 징.
const WEAPON_STEM: Dictionary = {
	&"wpn_sinkal": S_BUK, &"wpn_woldo": S_BUK, &"wpn_jakdu": S_BUK, &"wpn_pyeongon": S_BUK, &"wpn_hojakdo": S_BUK,
	&"wpn_samjichang": S_JEGEUM, &"wpn_sainsageom": S_JEGEUM, &"wpn_gakgung": S_JEGEUM, &"wpn_jangchang": S_JEGEUM,
	&"wpn_cheoljillyeo": S_JEGEUM,
	&"wpn_bangul": S_MELODY, &"wpn_buchae": S_MELODY, &"wpn_neokjeon": S_MELODY, &"wpn_gilbe": S_MELODY,
	&"wpn_ssukmul": S_MELODY,
	&"wpn_jijeon": S_KKW, &"wpn_myeongdu": S_KKW, &"wpn_sogeum": S_KKW,
	&"wpn_janggu": S_JING, &"wpn_obanggi": S_JING,
}

var tiers: Dictionary = {}            # "jd_jungmori" / "jd_jungmori_h1" -> Dictionary
var trims: PackedFloat32Array = PackedFloat32Array()
var mode: Mode = Mode.NONE

var _geori_tier: Dictionary = {}      # geori_id -> tier id
var _geori_start: PackedFloat32Array = PackedFloat32Array()   # waves_stage1 geori 경계(게임 초)
var _fx_div: Dictionary = {}          # tier id -> fx_snap_div
var _ogg: Dictionary = {}             # res path -> AudioStreamOggVorbis
var _requested: Dictionary = {}

# 슬롯 2개(크로스페이드)
var _pl: Array[AudioStreamPlayer] = []
var _stream: Array[AudioStreamSynchronized] = [null, null]
var _key: PackedStringArray = PackedStringArray(["", ""])
var _sync: PackedByteArray = PackedByteArray([0, 0])
var _bpm: PackedFloat32Array = PackedFloat32Array([120.0, 120.0])
var _loop_len: PackedFloat64Array = PackedFloat64Array([32.0, 32.0])
var _gak: PackedFloat32Array = PackedFloat32Array([1.0, 1.0])
var _spb: PackedFloat64Array = PackedFloat64Array([0.5, 0.5])    # Beat 1박 당 스트림 초
var _pbase: PackedFloat32Array = PackedFloat32Array([1.0, 1.0])  # 기본 재생 속도(소박 격자 맞춤이면 ≠1)
var _hfollow: PackedByteArray = PackedByteArray([0, 0])          # 1 = 흥 배속을 재생 속도로 따라간다(_h 스템 없음)
var _gain: PackedFloat32Array = PackedFloat32Array([MUTE, MUTE])
var _gain_tgt: PackedFloat32Array = PackedFloat32Array([MUTE, MUTE])
var _gain_rate: PackedFloat32Array = PackedFloat32Array([60.0, 60.0])
var _cur: int = -1
var _tier_id: String = ""
var _heung: int = 0

var _lvl: PackedFloat32Array = PackedFloat32Array()
var _tgt: PackedFloat32Array = PackedFloat32Array()
var _applied: PackedFloat32Array = PackedFloat32Array()

# 게임 상태 입력
var deity_db: PackedFloat32Array = PackedFloat32Array()
var build_db: PackedFloat32Array = PackedFloat32Array()
var _build_n: PackedInt32Array = PackedInt32Array()
var _weapons_seen: Dictionary = {}
var trial_active: bool = false
var _preview_stem: int = -1
var _preview_db: float = MUTE
var intensity: int = 0
var _i_val: float = 0.0
var _i_next: float = 0.0
var _qbuf: PackedInt32Array = PackedInt32Array()
var dead: bool = false
var boss_form: StringName = &""
var mboss: bool = false               # 중간보스 긴장(mus_mboss_* 큐 ~ 거리 큐 복귀): 대북·징 합류, 강도 ≥ I2
var hapil: bool = false               # 합일(18:00 작두거리): 악단 전원 합류

# 동기 상태
var _beat_off: float = 0.0
var _last_bp: float = 0.0
var _last_geori: StringName = &""
var _err_ema: float = 0.0
var _resync_pending: bool = false
var _lead_adj: float = 0.0
var _calib: bool = false
var _snap_left: int = 0               # 시작·재개 직후 즉시 보정 seek 남은 횟수
var _last_gak_i: int = -1
var _settle_until: float = 0.0
var _paused: bool = false
var _pause_pl: AudioStreamPlayer
var _was_speed1: bool = true
var _bridge_for: int = -1
var _boss_t: float = -1.0
var _result_t: float = -1.0
var _cutscene: bool = false      # 콜드 오픈 동안 상태 변화로 음악을 바꾸지 않음(cutscene())
# 흑룡(M4 N): 보스 장단은 등장 포효(dragon_entrance 3)에 맞춰 선다 — 정적 → 그림자 → 내려옴 동안은 음악 없이.
#  처치(dragon_phase_changed 9)부터는 음악을 거둬 처치 연출(6.6초)이 조용히 울리게 하고, 결과 화면이 길군악을 튼다.
var _dr_run: bool = false             # 이번 판 보스가 흑룡
var _dr_roared: bool = false          # 등장 포효를 지났다(보스 장단 시작 허락)
var _dr_dead: bool = false            # 처치됨 — 보스 장단을 다시 세우지 않는다
# 흑룡 자체 큐(M4 반복 2 D): 페이즈마다 장단·층이 올라가고(1 지상 = 북 무게, 2 하늘 = 징·꽹과리·제금, 3 불 = 휘모리 전원),
#  처치 순간 짧게 끊어 정적을 붙잡고, 승천(새벽) 박에 진양조가 한지 빛처럼 풀린다 → 결과 화면이 길군악.
var _dr_bt0: int = -1                 # 처치 박 틱(Game.beat_tick — 배속·히트스톱과 같은 박 시계, 렌더 전용 읽기)
var _dawn_on: bool = false            # 새벽 풀림 장단이 섰다
var _dr_pre_t: float = -1.0           # 정적 중 보스 장단을 소리 없이 미리 틀 실시각(재생 시작 비용 ~16ms 를 포효 프레임에서 뺀다)
var _dr_held: bool = false            # 보스 장단이 소리 없이(−79dB) 돌고 있다 — 포효에 음량만 올린다
const HELD_DB: float = MUTE + 1.0     # 미리 튼 슬롯 음량(_fade_slots 가 끄지 않는 가장 낮은 값, 들리지 않음)
var _amb_q: Array = []                  # 다음 프레임에 넘길 ambience.on_omen [kind, cfg, params]
var _preq: PackedStringArray = PackedStringArray()    # 스템 미리 읽기 요청 줄(프레임마다 하나)
var _dr_expect: bool = false          # 판 데이터의 보스가 흑룡(waves_stage1.boss.id) — 정적 때 미리 틀기(보스 생성 신호는 정적 뒤에 온다)
var _log_q: PackedStringArray = PackedStringArray()   # 검사 로그 줄(신호 처리 중엔 쌓기만 — 콘솔 쓰기·flush 가 처리기 시간에 안 들게)
var _dawn_at: float = 2.65            # 처치 → 새벽 박초(boss_heukryong death.dawn_at, stage_flow.boss_music.dragon_dawn.at_beats 가 있으면 그것)
var _state_seen: int = -1
var _cost_log: bool = false           # 검사용(--sig-prof): 장단 시작 비용(스템 읽기·재생 시작) 줄

# 통계
var st_err_sum: float = 0.0
var st_err_n: int = 0
var st_err_max: float = 0.0
var st_err_signed: float = 0.0
var w_sum: float = 0.0                # 마지막 stats_line 이후 창(점프·착지 직후 제외한 정상 상태 확인용)
var w_n: int = 0
var w_max: float = 0.0
var st_resyncs: int = 0
var st_hard: int = 0
var st_xfades: int = 0
var st_heung_sw: int = 0

# ─── 스테이지 흐름(M3 K) ───
const FLOW: String = "stage_flow"
const LPF_OPEN_HZ: float = 20000.0
var _flow_ok: bool = false
var _act_floor: PackedFloat32Array = PackedFloat32Array()   # 악기별 최소 음량(막 진행·보스 페이즈), MUTE = 없음
var _act_tier: String = ""
var _act_step: int = -1
var boss_phase_n: int = 0
var _boss_time: float = 600.0
var _tension: int = 0                 # 0 없음 · 1 걸러짐(9:30) · 2 거의 없음(9:45) · 3 풀림(정적·보스)
var _tension_t0: float = -1.0         # 게임 초
var _tension_stage: int = -1
var _tension_db: float = 0.0          # 음악 전체 추가 감쇠(현재·목표·속도 dB/s)
var _tension_db_tgt: float = 0.0
var _tension_db_rate: float = 10.0
var _lpf: AudioEffectLowPassFilter = null
var _lpf_idx: int = -1
var _lpf_from: float = LPF_OPEN_HZ
var _lpf_to: float = LPF_OPEN_HZ
var _lpf_t0: float = 0.0
var _lpf_dur: float = 0.0
var _lpf_cur: float = LPF_OPEN_HZ
var _hb_next: float = -1.0
var _hb_count: int = 0
var _omen_last: Dictionary = {}       # 종류 -> 마지막으로 울린 게임 초
var _omen_fb: Array = []              # [{t, kind, grace, done}]
var _omen_alias: Dictionary = {}      # 별칭 -> 종류
var _duck_t0: float = -100.0
var _duck_db: float = 0.0
var _duck_a: float = 0.15
var _duck_h: float = 1.5
var _duck_r: float = 0.8
var _duck_cur: float = 0.0
var _boss_fallback_done: bool = false
var _tension_fb_t: float = 570.0      # 긴장 대체 시작(게임 초)
var _fcache: Dictionary = {}   # stage_flow 경로 → 값(런 시작 때 비움)
var _span_idx: int = -2               # 막 진행 비율 캐시(같은 tier 가 이어지는 거리 묶음)
var _span_st: float = 0.0
var _span_en: float = 0.0
var _pre_for: int = -1                # 앞당김 스팅어(lead_sec)를 이미 예약한 거리 경계 번호
## 막 미룸(재설계 M5 반복 2 D): 중간보스가 아직 살아 막 배너가 미뤄지면(waves banners[].after_midboss_sec, 늦어도 hold_max_sec 6:20)
## 새 막 장단·스팅어도 배너가 뜨는 그 순간까지 앞 막 음악을 그대로 둔다. 그동안 Beat 는 이미 새 박이므로 박 맞춤은 쉬고 제 속도로 흐른다.
var _act_hold_t0: float = -1.0        # 미뤄진 막의 시작 초(-1 = 없음)
var _flow_prev_now: float = -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_lvl.resize(NS); _lvl.fill(MUTE)
	_tgt.resize(NS); _tgt.fill(MUTE)
	_applied.resize(NS); _applied.fill(999.0)
	deity_db.resize(NS); deity_db.fill(MUTE)
	build_db.resize(NS); build_db.fill(MUTE)
	_build_n.resize(NS); _build_n.fill(0)
	_qbuf.resize(160)
	_act_floor.resize(NS); _act_floor.fill(MUTE)
	for i in 2:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = &"Music"
		p.volume_db = MUTE
		add_child(p)
		_pl.append(p)
	_pause_pl = AudioStreamPlayer.new()
	_pause_pl.bus = &"Music"
	if _web:
		# 웹: 긴 베드 스템을 '샘플'로 틀면 처음 한 번 파일 전체를 메인 스레드에서 풀어 100ms+ 멈춘다 → 스트림(믹서)으로
		_pause_pl.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_pause_pl)
	_load_index()
	Events.geori_changed.connect(_on_geori_changed)
	Events.run_started.connect(_on_run_started)
	Events.run_ended.connect(_on_run_ended)
	Events.player_died.connect(func() -> void: dead = true)
	Events.trial_start.connect(_on_trial_start)
	Events.trial_gauge_changed.connect(_on_trial_gauge)
	Events.trial_end.connect(_on_trial_end)
	Events.trial_resolved.connect(_on_trial_resolved)
	Events.possession_changed.connect(_on_possession)
	Events.hapil_start.connect(_on_hapil)
	Events.weapon_added.connect(_on_weapon_added)
	Events.boss_incoming.connect(func(_s: StringName) -> void: _preload_boss())
	Events.boss_spawned.connect(_on_boss_spawned)
	Events.settlement_started.connect(_on_settlement)
	Events.wave_event.connect(_on_wave_event)
	Events.boss_incoming.connect(func(sp: StringName) -> void: _dr_run = String(sp).contains("heukryong"))
	if Events.has_signal(&"dragon_entrance"):
		Events.dragon_entrance.connect(_on_dragon_entrance)
		Events.dragon_phase_changed.connect(_on_dragon_phase)
		Events.dragon_left.connect(func(_r: StringName) -> void: _dr_dead = true)
	if Events.has_signal(&"stage_banner"):
		Events.connect(&"stage_banner", _on_stage_banner)


func _load_index() -> void:
	if FileAccess.file_exists(INDEX_PATH):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX_PATH))
		if j is Dictionary:
			var t: Variant = j.get("tiers", {})
			if t is Dictionary:
				tiers = t
			var mix: Variant = j.get("layer_mix_db", {})
			trims.resize(NS)
			for i in NS:
				trims[i] = float(mix.get(STEMS[i], 0.0)) if mix is Dictionary else 0.0
	if trims.size() != NS:
		trims.resize(NS)
		trims.fill(0.0)
	var jt: Variant = Data.get_value("audio_jangdan", "tiers", [])
	if jt is Array:
		for e: Variant in jt:
			if e is Dictionary:
				var gid: String = String(e.get("geori", ""))
				if gid != "":
					_geori_tier[gid] = String(e.get("id", ""))
				_fx_div[String(e.get("id", ""))] = int(e.get("fx_snap_div", 4))
	var gl: Variant = Data.get_value("waves_stage1", "geori", [])
	if gl is Array:
		for g: Variant in gl:
			if g is Dictionary and g.get("start_sec", null) != null:
				_geori_start.append(float(g.get("start_sec", 0)))
	_flow_ok = Data.get_value("audio_jangdan", FLOW, null) is Dictionary
	var kinds: Variant = _fv("omens.kinds", {})
	if kinds is Dictionary:
		for k: String in kinds:
			_omen_alias[k] = k
			var al: Variant = (kinds[k] as Dictionary).get("aliases", []) if kinds[k] is Dictionary else []
			if al is Array:
				for a: Variant in al:
					_omen_alias[String(a)] = k


func tier_count() -> int:
	return tiers.size()


## stage_flow 값(없으면 기본값). 매 프레임 읽으므로 경로별로 _fcache 에 기억해 둔다(런 시작 때 비움 — 데이터 다시 읽기 반영).
func _fv(path: String, default: Variant = null) -> Variant:
	if _fcache.has(path):
		return _fcache[path]
	var v: Variant = Data.get_value("audio_jangdan", FLOW + "." + path, default)
	_fcache[path] = v
	return v


func _fn(path: String, default: float) -> float:
	var v: Variant = _fv(path, default)
	return float(v) if (v is float or v is int) else default


func _flog(msg: String) -> void:
	if Game.autotest or Audio.log_enabled:
		_log_q.append("[music] %s %s" % [K.fmt_time(Game.stage_sec()), msg])


func _log_flush() -> void:
	if _log_q.is_empty():
		return
	print("\n".join(_log_q))
	_log_q.clear()


# ─── 스트림 구성 ─────────────────────────────────────────────────────────

## 막 → tier: waves geori[].music_tier → stage_flow.jangdan_tier[장단] → "jd_"+장단 → tiers[].geori(옛 거리 id 표).
## 장단을 먼저 보는 이유: M3 에서 거리 id 를 그대로 두고 장단만 바꿔도(예: 0:00 중모리) 음악이 따라가게.
func _tier_for_geori(geori_id: StringName, jangdan: StringName) -> String:
	var gd: Dictionary = _geori_dict(geori_id)
	var mt: String = String(gd.get("music_tier", ""))
	if mt != "" and tiers.has(mt):
		return mt
	var jd: String = String(jangdan)
	if jd != "":
		var jt: String = String(_fv("jangdan_tier." + jd, ""))
		if jt != "" and tiers.has(jt):
			return jt
		var map: Dictionary = {"jinyangjo": "jd_jinyang", "jinyang": "jd_jinyang"}
		var j: String = String(map.get(jd, "jd_" + jd))
		if tiers.has(j):
			return j
	var t: String = String(_geori_tier.get(String(geori_id), ""))
	return t if t != "" and tiers.has(t) else ""


func _geori_dict(geori_id: StringName) -> Dictionary:
	for g: Variant in Beat.geori_list:
		if g is Dictionary and String(g.get("id", "")) == String(geori_id):
			return g
	return {}


func _heung_key(tier_id: String, h: int) -> String:
	if h > 0:
		var k: String = tier_id + "_h" + str(h)
		if tiers.has(k):
			return k
	return tier_id


func _stem_path(key: String, i: int) -> String:
	var t: Dictionary = tiers.get(key, {})
	var files: Variant = t.get("files", {})
	if files is Dictionary and files.has(STEMS[i]):
		return "res://" + String(files[STEMS[i]])
	return ""


## 다음에 쓸 tier 스템을 백그라운드로 읽기 시작(전환 프레임 히치 방지). 요청은 줄에 넣고 update 가 프레임마다 하나씩 건다
## (M4 반복 2 D: 스템 7개 요청을 한 번에 걸면 1~4ms — 용 처치·전조 신호 처리기 안에서 났다).
func preload_tier(key: String) -> void:
	if not tiers.has(key):
		return
	for i in NS:
		var p: String = _stem_path(key, i)
		if p == "" or _ogg.has(p) or _requested.has(p) or _preq.has(p):
			continue
		_preq.append(p)


func _amb_flush() -> void:
	var q: Array = _amb_q
	_amb_q = []
	if Audio.ambience == null:
		return
	for e: Variant in q:
		var a: Array = e
		Audio.ambience.on_omen(String(a[0]), a[1] as Dictionary, a[2] as Dictionary)


func _pump_preload() -> void:
	while not _preq.is_empty():
		var p: String = _preq[0]
		_preq.remove_at(0)
		if _ogg.has(p) or _requested.has(p):
			continue
		if ResourceLoader.exists(p) and ResourceLoader.load_threaded_request(p, "AudioStreamOggVorbis") == OK:
			_requested[p] = true
		return


func _get_ogg(p: String) -> AudioStreamOggVorbis:
	if _ogg.has(p):
		return _ogg[p]
	var s: AudioStreamOggVorbis = null
	if _requested.has(p):
		var st: int = ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			s = ResourceLoader.load_threaded_get(p) as AudioStreamOggVorbis
		_requested.erase(p)
	if s == null and ResourceLoader.exists(p):
		s = load(p) as AudioStreamOggVorbis
	if s != null:
		s.loop = true
		s.loop_offset = 0.0
		_ogg[p] = s
	return s


func _build(key: String) -> AudioStreamSynchronized:
	var s: AudioStreamSynchronized = AudioStreamSynchronized.new()
	s.stream_count = NS
	for i in NS:
		var p: String = _stem_path(key, i)
		var o: AudioStreamOggVorbis = _get_ogg(p) if p != "" else null
		s.set_sync_stream(i, o)
		s.set_sync_stream_volume(i, _stem_db(i))
	return s


func _stem_db(i: int) -> float:
	return MUTE if _lvl[i] <= FLOOR + 0.5 else _lvl[i]


# ─── 재생 제어 ───────────────────────────────────────────────────────────

## tier 시작. synced = Beat 박 위치에 맞춰 시작·추종. fade_in 0 = 즉시 0dB, xfade = 이전 슬롯 페이드아웃 초.
func _start(tier_id: String, synced: bool, fade_in: float, xfade: float) -> void:
	var key: String = _heung_key(tier_id, _heung if synced else 0)
	if not tiers.has(key):
		return
	var t: Dictionary = tiers[key]
	var n: int = 0 if _cur != 0 else 1
	if _cur >= 0:
		_gain_tgt[_cur] = MUTE
		_gain_rate[_cur] = 70.0 / maxf(xfade, 0.05)
	var pu0: int = Time.get_ticks_usec()
	var s: AudioStreamSynchronized = _build(key)
	var pu1: int = Time.get_ticks_usec()
	_stream[n] = s
	_key[n] = key
	_sync[n] = 1 if synced else 0
	_bpm[n] = float(t.get("bpm", 120.0))
	var sr: float = float(t.get("sample_rate", 44100))
	_loop_len[n] = float(t.get("loop_samples", 0)) / sr if int(t.get("loop_samples", 0)) > 0 else float(t.get("loop_s", 32.0))
	var bpc: int = int(t.get("beats_per_cycle", 4))
	var gak: float = maxf(1.0, float(bpc) / 4.0)
	if gak >= 6.0:
		gak *= 0.5   # 진양조: 반각(3박)을 마디로 본다(audio_jangdan heung.switch_on)
	_gak[n] = gak
	_spb[n] = 60.0 / _bpm[n]
	_pbase[n] = 1.0
	_hfollow[n] = 0
	if synced and absf(float(tiers[tier_id].get("bpm", 0.0)) - Beat.bpm) >= 0.5:
		var rp: float = _ratio_pitch(tier_id)
		_pbase[n] = rp
		_hfollow[n] = 1
		_spb[n] = rp * 60.0 / Beat.bpm
	_gain[n] = MUTE if fade_in > 0.0 else 0.0
	_gain_tgt[n] = 0.0
	_gain_rate[n] = 70.0 / maxf(fade_in, 0.05)
	_tier_id = tier_id
	var p: AudioStreamPlayer = _pl[n]
	p.stream = s
	p.stream_paused = false
	p.volume_db = _gain[n]
	_applied.fill(999.0)
	var from: float = 0.0
	if synced:
		from = fposmod(_expected_beats() * _spb[n], _loop_len[n]) + _lead() * _pbase[n]
	p.pitch_scale = _pbase[n] * (Beat.heung_mult if _hfollow[n] == 1 else 1.0)
	var pu2: int = Time.get_ticks_usec()
	if not Audio.silent:
		var u0: int = Time.get_ticks_usec() if DebugTools.perf_on else 0
		p.play(from)
		if DebugTools.perf_on:
			DebugTools.perf_add(&"m_start", Time.get_ticks_usec() - u0)
	if synced and Game.sim_speed == 1:
		# 박 자리에서 막 틀었다 — 배속이 1 로 돌아온 직후라도 _sync_check 가 같은 프레임에 또 seek(~11ms)하지 않게
		# (시작 12ms + seek 11ms 가 한 프레임에 겹쳐 등장 창 32.8ms 였다 — 통합 M4 반복 2, 배속 바뀌는 시험 판에서만)
		_was_speed1 = true
	if _cost_log:
		var pu3: int = Time.get_ticks_usec()
		print("[music] start cost %s build=%.2fms play=%.2fms from=%.2fs" % [key, float(pu1 - pu0) / 1000.0, float(pu3 - pu2) / 1000.0, from])
	_cur = n
	_err_ema = 0.0
	_resync_pending = false
	_calib = true
	_snap_left = 1
	_settle_until = Audio.now() + 0.35
	st_xfades += 1
	if Audio.log_enabled:
		print("[audio] music start %s synced=%s from=%.3fs loop=%.6fs gak=%.1f beats bpm=%.2f pitch=%.4f (beat bpm=%.2f x%.2f)" % [
			key, synced, from, _loop_len[n], gak, _bpm[n], _pbase[n], Beat.bpm, Beat.heung_mult])


## 시작·seek 때 미리 당겨 둘 시간: 출력 지연 + 믹스 블록 대기. _lead_adj 는 시작 직후 실측 오차로 스스로 보정된다.
func _lead() -> float:
	return AudioServer.get_output_latency() + 0.004 + _lead_adj


func stop_all(fade: float) -> void:
	for i in 2:
		_gain_tgt[i] = MUTE
		_gain_rate[i] = 70.0 / maxf(fade, 0.05)
	_cur = -1
	_tier_id = ""


func on_cue(cue: StringName) -> void:
	# 런 안의 거리 전환 자체는 geori_changed 가 박 위치 맞춰 처리한다. 여기서는 waves 큐의 '의미'만 받는다:
	#   stg_*            스팅어 원샷(다음 박)            mus_mboss_*   중간보스 긴장 레이어 on
	#   mus_guksadang_*  거리 음악 복귀(중간보스 off)     mus_boss_*    보스 장단 시작(형태 = 접미 han/sal)
	var c: String = String(cue)
	if c.begins_with("stg_"):
		var d: int = Audio.def_of(cue)
		if d >= 0:
			var delay: float = Audio.router.snap_delay(true) if Audio.router != null else 0.0
			Audio.schedule(delay, d)
			Audio.note_ext(d, delay)
		return
	if c == "mus_title":
		_enter_mode(Mode.TITLE)
	elif c.begins_with("mus_hub") or (c.begins_with("jd_gutgeori") and not Game.run_active):
		_enter_mode(Mode.LOBBY)
	elif c == "mus_results":
		_enter_mode(Mode.RESULT)
	elif not Game.run_active:
		return
	elif c.begins_with("mus_mboss"):
		if not mboss:
			_flog("midboss tension on (%s)" % c)
		mboss = true
	elif c.begins_with("mus_boss"):
		# 보스 큐(mus_boss · mus_boss_<id> · 옛 mus_boss_yeokryeo_<form>): 장단은 데이터(boss_music)가 정한다. 형태 접미는 옛 대체용.
		if c.ends_with("_han"):
			boss_form = &"han"
		elif c.ends_with("_sal"):
			boss_form = &"sal"
		if mode != Mode.BOSS and not _dr_hold():
			_start_boss()
	elif c.begins_with("mus_"):
		if mboss:
			_flog("midboss tension off (%s)" % c)
		mboss = false   # 거리 음악 복귀 큐(mus_guksadang_* 등 이름과 무관) = 중간보스 긴장 끝


func _enter_mode(m: Mode) -> void:
	if m == mode:
		return
	mode = m
	match m:
		Mode.TITLE:
			_start("jd_jinyang", false, 2.5, 1.5)
		Mode.LOBBY:
			_start("jd_gutgeori", false, 2.0, 1.2)
		Mode.RESULT:
			stop_all(2.0)
			_result_t = Audio.now() + 2.2


func _expected_beats() -> float:
	var b: float = Beat.beat_pos + _beat_off
	if Game.run_active and not Game.is_sim_paused() and Game.sim_speed == 1:
		b += Engine.get_physics_interpolation_fraction() * Beat.bpm * Beat.heung_mult / 3600.0
	return b


# ─── 이벤트 ─────────────────────────────────────────────────────────────

func _on_run_started(_c: StringName) -> void:
	_cost_log = Game.autotest and DebugTools.arg("sig-prof") != ""   # DebugTools 는 Audio 뒤에 준비된다
	mode = Mode.RUN
	_result_t = -1.0        # 재설계 M5 통합 R-N2: 결과 화면 2.2초 안에 새 판이 서면 굿거리가 판 음악을 덮던 것
	_cutscene = false
	dead = false
	boss_form = &""
	mboss = false
	hapil = false
	trial_active = false
	_preview_stem = -1
	_boss_t = -1.0
	_dr_run = false
	_dr_roared = false
	_dr_dead = false
	_dr_bt0 = -1
	_dawn_on = false
	_dr_held = false
	_dr_pre_t = -1.0
	_bridge_for = -1
	_beat_off = 0.0
	_last_bp = 0.0
	_heung = 0
	deity_db.fill(MUTE)
	build_db.fill(MUTE)
	_build_n.fill(0)
	_weapons_seen.clear()
	_i_val = 0.0
	intensity = 0
	st_err_sum = 0.0; st_err_n = 0; st_err_max = 0.0; st_err_signed = 0.0; st_resyncs = 0; st_hard = 0
	_last_geori = Beat.geori_id
	_flow_reset()
	var t: String = _tier_for_geori(Beat.geori_id, Beat.jangdan)
	if t != "":
		_start(t, _can_sync(t), 0.0, 0.6)
		_flog("run start tier=%s geori=%s jangdan=%s bpm=%.0f boss_t=%.0f" % [t, Beat.geori_id, Beat.jangdan, Beat.bpm, _boss_time])
	_preload_next()


func _on_geori_changed(geori_id: StringName, bpm: float, jangdan: StringName) -> void:
	if not Game.run_active:
		return
	_beat_off = 0.0
	_last_bp = 0.0
	_last_geori = geori_id
	if String(geori_id) == "geori_myeongbu" or String(jangdan) == "boss":
		_boss_silence()
		return
	_act_hold_t0 = -1.0
	var t: String = _tier_for_geori(geori_id, jangdan)
	if t == "" or (t == _tier_id and _cur >= 0):
		return
	if mode != Mode.RUN:
		return   # 정적·보스 중의 거리 경계는 무시(보스 장단 유지)
	var t0: float = _geori_t0()
	if _act_banner_held(t0):
		_act_hold_t0 = t0
		if _cur >= 0:
			_sync[_cur] = 0
		_flog("act %s held (midboss) — music stays %s" % [geori_id, _tier_id])
		return
	_enter_act(geori_id, t, bpm)


## 지금 Beat 거리의 시작 초.
func _geori_t0() -> float:
	var i: int = Beat.geori_idx
	if i < 0 or i >= Beat.geori_list.size():
		return -1.0
	var st: Variant = Beat.geori_list[i].get("start_sec", null)
	return float(st) if st != null else -1.0


func _act_banner_held(t0: float) -> bool:
	if t0 < 0.0 or Game.run_root == null:
		return false
	var sd: Variant = Game.run_root.get(&"spawn")     # 자동 로드(Audio)가 Run 타입을 끌어오지 않게 동적으로
	return sd is Object and (sd as Object).has_method(&"act_banner_held") and bool((sd as Object).call(&"act_banner_held", t0))


## 미뤄진 막을 지금 시작한다(배너 순간). 앞당김 스팅어는 이미 지난 일이라 그냥 스팅어만.
func _release_act() -> void:
	var t0: float = _act_hold_t0
	_act_hold_t0 = -1.0
	if mode != Mode.RUN:
		return
	var t: String = _tier_for_geori(Beat.geori_id, Beat.jangdan)
	if t == "" or (t == _tier_id and _cur >= 0):
		return
	_flog("act released with banner +%.1fs" % (Game.stage_sec() - t0))
	_enter_act(Beat.geori_id, t, Beat.bpm)


func _enter_act(geori_id: StringName, t: String, bpm: float) -> void:
	# 막 전환: 새 장단은 박 위치에 맞춰 짧게 들어오고(fade_in) 앞 장단은 조금 길게 빠진다 + 막별 스팅어
	_start(t, _can_sync(t), _fn("act_change.fade_in_sec", 0.0), _fn("act_change.fade_out_sec", 0.45))
	var names: String = _play_list(_act_stingers(t, false))
	_act_step = -1
	_flog("act %s -> %s bpm=%.0f stinger=[%s] tension=%d" % [geori_id, t, bpm, names, _tension])
	if Audio.log_enabled:
		print("[audio] geori %s -> %s (beat bpm %.1f)" % [geori_id, t, bpm])
	_preload_next()


func _can_sync(tier_id: String) -> bool:
	var t: Dictionary = tiers.get(tier_id, {})
	return absf(float(t.get("bpm", 0.0)) - Beat.bpm) < 0.5 or _ratio_pitch(tier_id) > 0.0


## 소박 격자 맞춤 재생 속도(0 = 불가). 스템 소박/분 × p = k × Beat 그리드/분 (k = 1..4), p 는 1 에 가장 가까운 것.
func _ratio_pitch(tier_id: String) -> float:
	var t: Dictionary = tiers.get(tier_id, {})
	var sub: float = float(t.get("bpm", 0.0)) * float(t.get("subbeats_per_beat", 1))
	var grid: float = Beat.bpm / maxf(Beat.grid_frac, 0.05)
	if sub <= 0.0 or grid <= 0.0:
		return 0.0
	var best: float = 0.0
	for k in range(1, 5):
		var p: float = float(k) * grid / sub
		if p >= 0.84 and p <= 1.12 and (best == 0.0 or absf(p - 1.0) < absf(best - 1.0)):
			best = p
	return best


func _preload_next() -> void:
	var tnow: float = Game.stage_sec()
	for st: float in _geori_start:
		if st > tnow + 0.5:
			var k: int = _geori_index_at(st)
			if k >= 0:
				var g: Dictionary = Beat.geori_list[k]
				var tid: String = _tier_for_geori(StringName(String(g.get("id", ""))), StringName(String(g.get("jangdan", ""))))
				if tid != "":
					preload_tier(tid)
			return


func _geori_index_at(t: float) -> int:
	var idx: int = -1
	for i in Beat.geori_list.size():
		var st: Variant = Beat.geori_list[i].get("start_sec", null)
		if st != null and t >= float(st):
			idx = i
	return idx


func _on_run_ended(_r: Dictionary) -> void:
	if trial_active:                       # 시험 도중 판이 끝나면 미리 듣던 신령 악기도 거둔다(재설계 M6)
		trial_active = false
		_preview_stem = -1
		_flog("trial stem off (run ended)")
	_enter_mode(Mode.RESULT)
	_tension_db = 0.0
	_tension_db_tgt = 0.0
	_duck_t0 = -100.0
	_duck_cur = 0.0
	_lpf_sweep(LPF_OPEN_HZ, 0.0)   # 결과 화면 음악은 걸러지지 않게 바로 연다


func _on_trial_start(_slot: int, deity_id: StringName) -> void:
	trial_active = true
	_preview_stem = int(DEITY_STEM.get(deity_id, -1))
	_preview_db = -18.0
	_flog("trial stem on %s s=%d" % [deity_id, _preview_stem])


func _on_trial_gauge(_slot: int, wieom: float, gaho: float) -> void:
	_preview_db = -18.0 + 12.0 * clampf(maxf(wieom, gaho), 0.0, 1.0)


func _on_trial_end(_slot: int, deity_id: StringName, winner: StringName) -> void:
	trial_active = false
	_preview_stem = -1
	if winner != &"none":                  # 진 시험(&"none")은 힘이 없다 — 그 신령 악기도 악단에 남지 않는다(재설계 M6)
		_possess(deity_id, 0.0)
	_flog("trial stem off %s winner=%s kept=%s" % [deity_id, winner, str(winner != &"none")])


func _on_trial_resolved(_slot: int, deity_id: StringName, _face: StringName, complete: bool) -> void:
	_possess(deity_id, 0.0 if complete else -3.0)


func _on_possession(deity_id: StringName, active: bool) -> void:
	if active:
		_possess(deity_id, 0.0)
	else:
		var s: int = int(DEITY_STEM.get(deity_id, -1))
		if s >= 0:
			deity_db[s] = MUTE


func _possess(deity_id: StringName, db: float) -> void:
	var s: int = int(DEITY_STEM.get(deity_id, -1))
	if s >= 0:
		deity_db[s] = maxf(deity_db[s], db)


func _on_hapil(_ids: Array) -> void:
	hapil = true
	for i in NS:
		if deity_db[i] > MUTE:
			deity_db[i] = 0.0   # 합일: 미완 빙의 −3dB 를 풀고 완성


func _on_weapon_added(weapon_id: StringName, _slot: int) -> void:
	if _weapons_seen.has(weapon_id):
		return
	_weapons_seen[weapon_id] = true
	if _weapons_seen.size() <= 1:
		return   # 시작 무구는 장구·베드만의 '아직 아무것도 없음'(진양조 편곡 지시 4.3)을 지킨다
	var s: int = int(WEAPON_STEM.get(weapon_id, -1))
	if s < 0:
		return
	_build_n[s] += 1
	build_db[s] = minf(-10.0 + 2.0 * float(_build_n[s] - 1), -4.0)


func _on_boss_spawned(_h: int, sp: StringName, form: StringName) -> void:
	if form != &"":
		boss_form = form
	if String(sp).contains("heukryong"):
		_dr_run = true


## 흑룡이 아직 포효하지 않았거나 이미 쓰러졌다 → 보스 장단을 세우지 않는다(큐·정적 대체 시각 모두).
func _dr_hold() -> bool:
	return _dr_run and (_dr_dead or not _dr_roared)


func _on_dragon_entrance(stage: int, _p: Dictionary) -> void:
	_dr_run = true
	if stage == 1:
		# 정적이 끝났다: 용 그림자가 온다 — 적·앰비언스를 누르던 정적 덕킹을 푼다(음악은 포효까지 기다린다)
		Audio.buses.cancel(Buses.Duck.BOSS_SILENCE)
		if mode == Mode.BOSS_SILENCE:
			_boss_t = Audio.now() + _fn("boss_music.dragon_hold_cap_sec", 6.0)
	if stage == 2 and _dr_pre_t > 0.0:
		# 미리 틀기가 아직이면(실시각 0.6초 — 빨리감기·고정 fps 캡처에서는 포효 뒤로 밀렸다) 다음 update 에서 바로.
		# 2단계(내려옴)에서: 1단계 틱은 용 소환(~10ms)과 같은 프레임이라 피한다. 포효(3단계)까지 게임 약 1.2초가 남아
		# 미리 튼 장단이 포효 틱에서 스템 짓기(~12ms)를 하지 않는다(통합 M4 반복 2)
		_dr_pre_t = Audio.now()
	elif stage >= 3 and not _dr_roared:
		_dr_roared = true
		if mode != Mode.BOSS and not _dr_dead and Game.run_active:
			_flog("dragon roar -> boss music")
			if _dr_held:
				_start_boss()                 # 미리 튼 장단: 음량만(싸다)
			else:
				_start_boss.call_deferred()   # 미리 틀기를 못 했으면 시작 비용(~12ms)을 시뮬 틱(신호 처리기) 밖으로


func _on_dragon_phase(ph: int, _r: float) -> void:
	_dr_run = true
	if ph >= 1 and ph <= 3:
		if not _dr_roared:
			_dr_roared = true
			if mode != Mode.BOSS and not _dr_dead and Game.run_active:
				_start_boss()
		boss_phase(ph)
	elif ph == 9 and not _dr_dead:
		_dr_dead = true
		_boss_t = -1.0
		_dr_bt0 = Game.beat_tick
		_dawn_on = false
		_dr_held = false
		_dr_pre_t = -1.0
		var at: float = _fn("boss_music.dragon_dawn.at_beats", -1.0)
		_dawn_at = at if at >= 0.0 else Data.num("boss_heukryong", "death.dawn_at", 2.65)
		stop_all(_fn("boss_music.dragon_death_fade_sec", 0.8))
		mode = Mode.BOSS_SILENCE
		_flog("dragon down -> music out (hold silence, dawn at %.2f beats)" % _dawn_at)


## 흑룡 페이즈 장단(stage_flow.boss_music.dragon_phase_tiers). 없으면 보통 보스 장단.
func _dr_tier(ph: int) -> String:
	var tv: Variant = _fv("boss_music.dragon_phase_tiers", null)
	if tv is Dictionary:
		for p in range(clampi(ph, 1, 3), 0, -1):
			var t: String = String((tv as Dictionary).get(str(p), ""))
			if t != "" and tiers.has(t):
				return t
	return ""


## 처치 뒤 새벽 박이 되면 풀림 장단(진양조, 박 맞춤 없음)을 천천히 연다. 결과 화면이 오면 RESULT 가 거둔다.
func _dawn_logic() -> void:
	if not _dr_dead or _dawn_on or _dr_bt0 < 0 or mode != Mode.BOSS_SILENCE or not Game.run_active:
		return
	if float(Game.beat_tick - _dr_bt0) / float(K.TICK_HZ) < _dawn_at:
		return
	_dawn_on = true
	var t: String = String(_fv("boss_music.dragon_dawn.tier", "jd_jinyang"))
	if not tiers.has(t):
		return
	_start(t, false, _fn("boss_music.dragon_dawn.fade_in_sec", 2.0), 0.2)
	# 결과 화면 장단(굿거리)을 새벽 동안 한 스템씩 읽어 둔다 — 안 읽어 두면 결과 화면 첫 프레임에 스템 짓기 27~36ms(M4 반복 2 D 측정)
	preload_tier("jd_gutgeori")
	_flog("dragon dawn -> %s" % t)


## 보스 예고: 보스 장단을 미리 읽어 둔다(보스 등장 프레임 히치 방지).
func _preload_boss() -> void:
	var t: String = _boss_tier()
	if t != "":
		preload_tier(t)
	if _dr_run or _dr_expect:
		# 흑룡 큐: 페이즈 장단 + 새벽 풀림 장단(프레임마다 한 스템씩 요청)
		for ph in range(1, 4):
			var dt: String = _dr_tier(ph)
			if dt != "":
				preload_tier(dt)
		preload_tier(String(_fv("boss_music.dragon_dawn.tier", "jd_jinyang")))
	else:
		preload_tier("jd_salpuri")
		preload_tier("jd_eotmori")


## 보스 장단: waves_stage1.boss.music.tier → stage_flow.boss_music.tier → (둘 다 없으면 "") 옛 형태별 표.
func _boss_tier() -> String:
	var wt: String = String(Data.get_value("waves_stage1", "boss.music.tier", ""))
	if wt != "" and tiers.has(wt):
		return wt
	var ft: String = String(_fv("boss_music.tier", ""))
	return ft if ft != "" and tiers.has(ft) else ""


## 10:00 보스 정적(waves stop_music / 보스 거리 진입) → mus_boss* 큐(정적 뒤)에 보스 장단.
## 큐가 오지 않으면(구버전 waves·테스트) silence_timeout_sec(3.5s) 뒤 스스로 시작.
func enter_silence() -> void:
	if mode == Mode.BOSS_SILENCE or mode == Mode.BOSS or not Game.run_active:
		return
	mode = Mode.BOSS_SILENCE
	stop_all(0.4)
	Audio.buses.duck(Buses.Duck.BOSS_SILENCE)
	Audio.play_sfx(&"stg_boss_silence")
	_boss_t = Audio.now() + _fn("boss_music.silence_timeout_sec", 3.5)
	if _dr_run:
		# 흑룡: 정적(2초) → 그림자·내려옴(2.2초) → 포효에 장단. 대체 시각은 포효가 안 올 때만(상한).
		_boss_t = Audio.now() + _fn("boss_music.dragon_silence_cap_sec", 7.5)
	if _dr_run or _dr_expect:
		# 거리 음악이 다 꺼진 뒤(0.4초 페이드) 보스 장단을 소리 없이 미리 튼다 — 포효 프레임엔 음량만 올린다
		_dr_pre_t = Audio.now() + 0.6
	# 긴장 풀기: 심장박 멈춤, 저역 통과는 빨리 연다(정적 스팅어는 Music 버스를 지나므로 걸러지면 안 된다)
	if _tension > 0 and _tension < 3:
		_tension = 3
	_tension_db_tgt = 0.0
	_tension_db_rate = 60.0
	_lpf_sweep(LPF_OPEN_HZ, _fn("tension.lpf_release_sec", 0.35))
	_preload_boss()
	_flog("silence (heartbeats=%d)" % _hb_count)


func _boss_silence() -> void:
	enter_silence()


## 흑룡 정적 중: 1페이즈 장단을 −79dB 로 미리 튼다(스템 7개 디코더·박 맞춤 seek 비용이 정적 첫 초에 — 화면이 비어 있을 때).
func _dr_prestart() -> void:
	if not (_dr_run or _dr_expect) or _dr_roared or _dr_dead or mode != Mode.BOSS_SILENCE or not Game.run_active:
		return
	var t: String = _dr_tier(maxi(boss_phase_n, 1))
	if t == "":
		t = _boss_tier()
	if t == "" or not tiers.has(t):
		return
	_start(t, _can_sync(t), 0.6, 0.05)
	if _cur >= 0:
		_gain[_cur] = HELD_DB
		_gain_tgt[_cur] = HELD_DB
		_dr_held = true
		_flog("dragon boss music prestart (held) tier=%s" % t)


func _start_boss() -> void:
	_dr_pre_t = -1.0
	var held: bool = _dr_held and _cur >= 0 and _key[_cur] != ""
	_dr_held = false
	if held:
		# 미리 튼 장단: 다시 시작하지 않고 음량만(재생 시작 비용 없음)
		mode = Mode.BOSS
		_boss_t = -1.0
		mboss = false
		Audio.buses.cancel(Buses.Duck.BOSS_SILENCE)
		_tension = 3 if _tension > 0 else 0
		_tension_db = 0.0
		_tension_db_tgt = 0.0
		_lpf_sweep(LPF_OPEN_HZ, 0.05)
		if boss_phase_n <= 0:
			boss_phase_n = 1
		_act_step = -1
		_gain_tgt[_cur] = 0.0
		_gain_rate[_cur] = 70.0 / maxf(_fn("boss_music.fade_in_sec", 0.6), 0.05)
		var hn: String = _play_list(_fv("boss_music.stinger", [{"id": "stg_geori_land", "db": 0.0}]))
		_flog("boss music tier=%s phase=%d stinger=[%s] (from held)" % [_tier_id, boss_phase_n, hn])
		return
	mode = Mode.BOSS
	_boss_t = -1.0
	mboss = false
	Audio.buses.cancel(Buses.Duck.BOSS_SILENCE)
	_tension = 3 if _tension > 0 else 0
	_tension_db = 0.0
	_tension_db_tgt = 0.0
	_lpf_sweep(LPF_OPEN_HZ, 0.05)
	var t: String = _boss_tier()
	if t == "":
		var form: String = String(boss_form)
		var han: bool
		if form != "":
			han = form.contains("han")
		else:
			var tot: int = Game.kills_toechi + Game.kills_haewon
			han = tot == 0 or float(Game.kills_haewon) / float(tot) >= 0.5
		t = String(_fv("boss_music.legacy_form_tiers." + ("han" if han else "sal"), "jd_salpuri" if han else "jd_eotmori"))
	if boss_phase_n <= 0:
		boss_phase_n = 1
	if _dr_run:
		var dt: String = _dr_tier(boss_phase_n)
		if dt != "":
			t = dt
	_act_step = -1
	_start(t, _can_sync(t), _fn("boss_music.fade_in_sec", 0.6), _fn("boss_music.fade_out_sec", 0.3))
	var names: String = _play_list(_fv("boss_music.stinger", [{"id": "stg_geori_land", "db": 0.0}]))
	_flog("boss music tier=%s phase=%d stinger=[%s]" % [t, boss_phase_n, names])


## M4 용 보스 페이즈(1..3). 페이즈마다 악기 최소 음량(boss_music.phase_layers)이 올라가고, 3 = 모든 악기 합류.
## 보스 장단이 아직 안 섰으면 값만 기억했다가 시작할 때 쓴다.
func boss_phase(p: int) -> void:
	var n: int = clampi(p, 1, 9)
	if n == boss_phase_n:
		return
	var up: bool = n > boss_phase_n
	boss_phase_n = n
	_act_step = -1
	var names: String = ""
	if up and mode == Mode.BOSS and n > 1:
		names = _play_list(_fv("boss_music.phase_stinger", []))
	if _dr_run and mode == Mode.BOSS and n <= 3:
		var dt: String = _dr_tier(n)
		if dt != "" and dt != _tier_id:
			_start(dt, _can_sync(dt), _fn("boss_music.dragon_phase_fade_sec", 0.5), _fn("boss_music.dragon_phase_fade_sec", 0.5))
			names += (" tier->%s" % dt)
		var nx: String = _dr_tier(n + 1)
		if nx != "":
			preload_tier(nx)
	_flog("boss_phase %d stinger=[%s]" % [n, names])


func _on_settlement(route: StringName, _p: Dictionary) -> void:
	if route == &"sal_geodum":
		_start("jd_hwimori", _can_sync("jd_hwimori"), 0.5, 0.5)
	elif route == &"saja_bow":
		_start("jd_gutgeori", false, 2.5, 2.0)


# ─── 스테이지 흐름(M3 K: 막 층·전조·9:30 긴장·보스 페이즈) ──────────────────

func _flow_reset() -> void:
	_fcache.clear()
	_boss_time = Data.num("waves_stage1", "boss_time_sec", 600.0)
	_act_floor.fill(MUTE)
	_act_tier = ""
	_act_step = -1
	_span_idx = -2
	boss_phase_n = 0
	_tension = 0
	_tension_t0 = -1.0
	_tension_stage = -1
	_tension_db = 0.0
	_tension_db_tgt = 0.0
	_hb_next = -1.0
	_hb_count = 0
	_omen_last.clear()
	_duck_t0 = -100.0
	_duck_cur = 0.0
	_boss_fallback_done = false
	_pre_for = -1
	_act_hold_t0 = -1.0
	_lpf_sweep(LPF_OPEN_HZ, 0.0)
	_tension_fb_t = _boss_time - _fn("tension.fallback_before_boss_sec", 30.0)
	# 전조 대체 시각: waves_stage1.omens[] 가 있으면 그것(조건부 항목 after·condition·trigger 는 시각이 정해지지 않아 뺀다),
	# 없으면 stage_flow.omens.fallback.
	_omen_fb.clear()
	var src: Variant = Data.get_value("waves_stage1", "omens", null)
	var from_waves: bool = src is Array and not (src as Array).is_empty()
	# waves 가 전조 사건을 직접 보내면(Events.omen 이 있는 M3 waves) 전조 소리는 사건만 따른다 — 강철이 처치 뒤 포효처럼
	# 시각이 조건부인 전조를 시각 대체가 앞질러 울리지 않게. 9:30 긴장 대체 시각만 waves 에서 읽는다.
	var emitter: bool = from_waves and Events.has_signal(&"omen")
	if not from_waves:
		src = _fv("omens.fallback", [])
	var grace_def: float = _fn("omens.fallback_grace_sec", 1.5)
	if src is Array:
		for e: Variant in src:
			if not (e is Dictionary):
				continue
			var ed: Dictionary = e
			var kind: String = _canon_kind(String(ed.get("kind", ed.get("type", ed.get("id", "")))))
			var ts: Variant = ed.get("time_sec", ed.get("t", ed.get("at", null)))
			if kind == "" or not (ts is float or ts is int):
				continue
			if from_waves and (ed.has("after") or ed.has("condition") or ed.has("trigger")):
				continue
			if _is_kind(kind, "tension.trigger_kinds"):
				_tension_fb_t = float(ts)   # 9:30 은 따로(단계·심장박) 다룬다
				continue
			if emitter or not (_fv("omens.kinds." + kind, null) is Dictionary):
				continue
			_omen_fb.append({"t": float(ts), "kind": kind, "grace": float(ed.get("grace_sec", grace_def)), "done": false})
	_dr_expect = not Game.tutorial_mode and String(Data.get_value("waves_stage1", "boss.id", "")).contains("heukryong")
	_prewarm_flow()
	_flog("flow reset boss_t=%.0f tension_fb=%.0f omen_fb=%d(%s)" % [_boss_time, _tension_fb_t, _omen_fb.size(),
		("waves-events" if emitter else "waves") if from_waves else "audio_jangdan"])


## 전조·보스 소리를 판 시작에 미리 PCM 으로(Audio.prewarm — 배경 변환). 전조 처리기에서 첫 OGG 디코더 생성(0.4~0.6ms × 소리 수)을 뺀다.
func _prewarm_flow() -> void:
	var ids: Array = ["stg_boss_silence"]
	var kinds: Variant = _fv("omens.kinds", {})
	if kinds is Dictionary:
		for k: Variant in (kinds as Dictionary).keys():
			var c: Variant = kinds[k]
			if c is Dictionary and (c as Dictionary).get("sfx", null) is Array:
				for e: Variant in (c as Dictionary)["sfx"]:
					if e is Dictionary:
						ids.append(String((e as Dictionary).get("id", "")))
	for path: String in ["boss_music.stinger", "boss_music.phase_stinger"]:
		var l: Variant = _fv(path, [])
		if l is Array:
			for e: Variant in l:
				if e is Dictionary:
					ids.append(String((e as Dictionary).get("id", "")))
	Audio.prewarm(ids)


func _canon_kind(s: String) -> String:
	return String(_omen_alias.get(s, s))


func _is_kind(kind: String, list_path: String) -> bool:
	var l: Variant = _fv(list_path, [])
	if l is Array:
		for k: Variant in l:
			if String(k) == kind:
				return true
	return false


## 막 스팅어 목록. lead = true 면 lead_sec(경계보다 먼저 울려 타점이 경계에 떨어지는 것)만, false 면 그 밖의 것.
func _act_stingers(tier: String, lead: bool) -> Array:
	var st: Variant = _fv("act_change.stingers." + tier, null)
	if not (st is Array):
		st = _fv("act_change.stinger_default", [{"id": "stg_geori_land", "db": 0.0}])
	var out: Array = []
	for e: Variant in st:
		if e is Dictionary and (float((e as Dictionary).get("lead_sec", 0.0)) > 0.0) == lead:
			out.append(e)
	return out


## 다음 막 경계 lead_sec 전에 앞당김 스팅어를 예약(역재생 놋쇠처럼 타점이 소리 중간에 있는 것). 배속과 무관하게 돈다.
func _prestinger_logic(t: float) -> void:
	if _tension > 0 or Game.is_sim_paused():
		return
	for k in _geori_start.size():
		var st: float = _geori_start[k]
		if st <= t:
			continue
		if _pre_for == k:
			return
		var gk: int = _geori_index_at(st)
		if gk < 0:
			return
		var g: Dictionary = Beat.geori_list[gk]
		var tier: String = _tier_for_geori(StringName(String(g.get("id", ""))), StringName(String(g.get("jangdan", ""))))
		if tier == "" or tier == _tier_id:
			return
		var lst: Array = _act_stingers(tier, true)
		var lead_max: float = 0.0
		for e: Dictionary in lst:
			lead_max = maxf(lead_max, float(e.get("lead_sec", 0.0)))
		var rem: float = st - t
		if lst.is_empty() or rem > lead_max + 0.05:
			return
		_pre_for = k
		if _act_banner_held(st):
			return                        # 막이 미뤄질 참 — 경계에 맞춘 역재생 놋쇠를 울리지 않는다
		var names: PackedStringArray = PackedStringArray()
		for e: Dictionary in lst:
			var d: int = Audio.def_of(StringName(String(e.get("id", ""))))
			if d < 0:
				continue
			var delay: float = maxf(0.0, rem - float(e.get("lead_sec", 0.0)))
			Audio.schedule(delay, d, float(e.get("db", 0.0)), float(e.get("pitch", 1.0)))
			Audio.note_ext(d, delay)
			names.append(String(e.get("id", "")))
		_flog("pre-stinger for %s in %.2fs [%s]" % [tier, rem, ",".join(names)])
		return


func _flow_update(now: float, dt: float) -> void:
	var t: float = Game.stage_sec()
	if mode == Mode.RUN:
		_prestinger_logic(t)
		_omen_fallbacks(t)
		if _tension == 0 and t >= _tension_fb_t + 0.25:
			_begin_tension("fallback")
		if not _boss_fallback_done and t >= _boss_time + 1.0:
			_boss_fallback_done = true   # waves 가 정적을 안 냈으면(구버전·테스트) 스스로 정적 → 보스 장단 대기
			_flog("boss_time fallback silence")
			enter_silence()
	_tension_logic(now, dt)
	_act_layers_step()
	_duck_step(now)
	_lpf_step(now)


## 막 진행(act_layers) · 보스 페이즈(phase_layers) → 악기 최소 음량. 단계가 바뀔 때만 다시 계산·기록.
func _act_layers_step() -> void:
	var key: String = ""
	var step: int = 0
	var d: Variant = null
	var n_steps: int = 0
	var fr: float = 0.0
	if mode == Mode.BOSS:
		var pl: Variant = _fv("boss_music.dragon_phase_layers", null) if _dr_run else null
		if not (pl is Dictionary):
			pl = _fv("boss_music.phase_layers", {})
		if pl is Dictionary:
			for p in range(maxi(boss_phase_n, 1), 0, -1):
				if (pl as Dictionary).has(str(p)):
					step = p
					d = pl[str(p)]
					break
		key = "boss"
	elif mode == Mode.RUN and _tier_id != "":
		key = _tier_id
		var keys: Variant = _fv("act_layers." + _tier_id, null)
		if keys is Array and not (keys as Array).is_empty():
			fr = _act_frac()
			n_steps = (keys as Array).size()
			for i in n_steps:
				var e: Variant = keys[i]
				if e is Dictionary and fr >= float((e as Dictionary).get("at", 0.0)):
					step = i
					d = e
	if key == _act_tier and step == _act_step:
		return
	_act_tier = key
	_act_step = step
	_act_floor.fill(MUTE)
	var lv: PackedStringArray = PackedStringArray()
	if d is Dictionary:
		for i in NS:
			if (d as Dictionary).has(STEMS[i]):
				_act_floor[i] = float(d[STEMS[i]])
				lv.append("%s:%.0f" % [STEMS[i].substr(0, 3), _act_floor[i]])
	if key != "":
		if key == "boss":
			_flog("layers boss phase %d [%s]" % [step, " ".join(lv)])
		else:
			_flog("layers %s step %d/%d frac=%.2f [%s]" % [key, step + 1, n_steps, fr, " ".join(lv)])


## 지금 막의 진행 비율(0..1). 같은 tier 가 이어지는 거리들은 한 막으로 본다(다음 다른 tier 시작 또는 보스 시각까지).
func _act_frac() -> float:
	var gl: Array = Beat.geori_list
	var i: int = Beat.geori_idx
	if i < 0 or i >= gl.size():
		return 0.0
	if _act_hold_t0 >= 0.0:
		return 1.0                        # 미뤄진 동안 앞 막은 끝 단계(모든 층) 그대로
	if i != _span_idx:
		_span_idx = i
		var tier: String = _tier_at(i)
		var a: int = i
		while a > 0 and _tier_at(a - 1) == tier:
			a -= 1
		var b: int = i
		while b + 1 < gl.size() and _tier_at(b + 1) == tier:
			b += 1
		_span_st = float(gl[a].get("start_sec", 0.0)) if gl[a].get("start_sec") != null else 0.0
		if b + 1 < gl.size() and gl[b + 1].get("start_sec") != null:
			_span_en = float(gl[b + 1].get("start_sec"))
		elif gl[b].get("end_sec") != null:
			_span_en = float(gl[b].get("end_sec"))
		else:
			_span_en = _boss_time
	if _span_en <= _span_st:
		return 0.0
	return clampf((Game.stage_sec() - _span_st) / (_span_en - _span_st), 0.0, 1.0)


func _tier_at(i: int) -> String:
	var g: Dictionary = Beat.geori_list[i]
	return _tier_for_geori(StringName(String(g.get("id", ""))), StringName(String(g.get("jangdan", ""))))


# 전조 ─────────────────────────────────────────────────────────────

## waves 사건 → 전조 종류. 'omen'(params.kind) · 'omen_<종류>' · 종류 id 그대로 · 별칭(stage_flow.omens.kinds[].aliases).
func _on_wave_event(id: StringName, p: Dictionary) -> void:
	if not Game.run_active or not _flow_ok:
		return
	var s: String = String(id)
	var kind: String = s
	if s == "omen" or s == "dragon_omen":
		kind = String(p.get("kind", p.get("type", p.get("omen", p.get("id", "")))))
	elif s.begins_with("omen_"):
		kind = s.substr(5)
	kind = _canon_kind(kind)
	var src: String = "event:" + s + ("/" + kind if kind != s else "")
	if _is_kind(kind, "tension.trigger_kinds"):
		_begin_tension(src)
	elif _is_kind(kind, "tension.clear_kinds"):
		if _tension == 1:
			_tension_to_stage(1, src)
	elif _is_kind(kind, "tension.silence_kinds"):
		if mode == Mode.RUN:
			_flog("silence by %s" % src)
			enter_silence()
	elif _fv("omens.kinds." + kind, null) is Dictionary:
		_cancel_fallback(kind, Game.stage_sec())
		_omen_fire(kind, src, p)


## 막 배너(waves_stage1.banners[] → Events.stage_banner). style 'dread'(9:30 '무언가 다가온다')도 긴장 시작으로 본다.
func _on_stage_banner(_title: String, _sub: String, style: StringName, _sec: float) -> void:
	if _act_hold_t0 >= 0.0 and not _act_banner_held(_act_hold_t0):
		_release_act()
	if Game.run_active and _flow_ok and _is_kind(String(style), "tension.trigger_banner_styles"):
		_begin_tension("banner:" + String(style))


func _omen_fallbacks(t: float) -> void:
	for fb: Dictionary in _omen_fb:
		if not bool(fb["done"]) and t >= float(fb["t"]) + float(fb["grace"]):
			fb["done"] = true
			_omen_fire(String(fb["kind"]), "fallback@%s" % K.fmt_time(float(fb["t"])))


## 사건이 왔으면 그 종류의 가까운 대체 시각(사건보다 omens.cancel_window_sec 뒤까지)을 지운다.
func _cancel_fallback(kind: String, t: float) -> void:
	for fb: Dictionary in _omen_fb:
		if not bool(fb["done"]) and String(fb["kind"]) == kind and float(fb["t"]) <= t + _fn("omens.cancel_window_sec", 30.0):
			fb["done"] = true
			return


## params.sfx(waves 가 데이터로 고른 소리 id)가 있으면 목록 첫 소리를 그것으로 바꾼다.
func _omen_fire(kind: String, src: String, params: Dictionary = {}) -> void:
	if mode != Mode.RUN:
		return
	var t: float = Game.stage_sec()
	if t - float(_omen_last.get(kind, -1e9)) < _fn("omens.dedupe_sec", 12.0):
		_flog("omen %s skip(dedupe) src=%s" % [kind, src])
		return
	_omen_last[kind] = t
	var cv: Variant = _fv("omens.kinds." + kind, null)
	var cfg: Dictionary = cv if cv is Dictionary else {}
	# 다른 모듈이 같은 소리를 방금 직접 냈으면(겹침) 건너뛴다
	var lst: Array = []
	var sfx: Variant = cfg.get("sfx", [])
	if sfx is Array:
		for i in (sfx as Array).size():
			var e: Variant = sfx[i]
			if e is Dictionary:
				if i == 0 and String(params.get("sfx", "")) != "" and Audio.def_of(StringName(String(params["sfx"]))) >= 0:
					e = (e as Dictionary).duplicate()
					e["id"] = String(params["sfx"])
				var d: int = Audio.def_of(StringName(String((e as Dictionary).get("id", ""))))
				if d >= 0 and Audio.now() - Audio._ext_t[d] < 1.0:
					continue
				lst.append(e)
	var cu0: int = Time.get_ticks_usec()
	var names: String = _play_list(lst)
	var cu1: int = Time.get_ticks_usec()
	var dd: float = float(cfg.get("music_duck_db", 0.0))
	if dd < 0.0:
		_duck_db = dd
		_duck_a = float(cfg.get("duck_attack_sec", 0.15))
		_duck_h = float(cfg.get("duck_hold_sec", 1.5))
		_duck_r = float(cfg.get("duck_release_sec", 0.8))
		_duck_t0 = Audio.now()
	# 바람·불 층(ambience.on_omen)은 다음 프레임 update 에서 — 그 안의 --autotest 기록 print 가 신호 처리기(시뮬 틱) 안에서
	# 0.5~1.7ms 였다(M4 반복 2 D 측정, scorch·shadow_pass). 한 프레임(16ms) 늦은 돌풍·불 시작은 들리지 않는다.
	if Audio.ambience != null:
		_amb_q.append([kind, cfg, params])
	if _cost_log:
		_flog("omen cost %s play=%.3fms" % [kind, float(cu1 - cu0) / 1000.0])
	_flog("omen %s src=%s sfx=[%s] duck=%.0fdB/%.1fs" % [kind, src, names, dd, _duck_h if dd < 0.0 else 0.0])


func _duck_step(now: float) -> void:
	var t: float = now - _duck_t0
	var f: float = 0.0
	if t < 0.0:
		f = 0.0
	elif t < _duck_a:
		f = t / maxf(_duck_a, 0.001)
	elif t < _duck_a + _duck_h:
		f = 1.0
	elif t < _duck_a + _duck_h + _duck_r:
		f = 1.0 - (t - _duck_a - _duck_h) / maxf(_duck_r, 0.001)
	_duck_cur = _duck_db * clampf(f, 0.0, 1.0)


# 9:30 긴장 ──────────────────────────────────────────────────────────

func _begin_tension(src: String) -> void:
	if _tension != 0 or mode != Mode.RUN:
		return
	_tension = 1
	_tension_t0 = Game.stage_sec()
	_tension_stage = -1
	_hb_next = Audio.now() + 0.3
	_tension_to_stage(0, src)
	if _dr_expect:
		_preload_boss()   # 9:30: 용 큐 스템을 30초 앞서(프레임마다 하나씩) 읽어 둔다 — 10:00 미리 틀기·페이즈·새벽이 디스크를 안 기다리게


func _tension_to_stage(k: int, src: String) -> void:
	var st: Variant = _fv("tension.stages", [])
	if not (st is Array) or k >= (st as Array).size() or k <= _tension_stage:
		return
	_tension_stage = k
	var e: Dictionary = st[k] if st[k] is Dictionary else {}
	_lpf_sweep(float(e.get("lpf_hz", 650.0)), float(e.get("sweep_sec", 3.0)))
	_tension_db_tgt = float(e.get("music_db", 0.0))
	_tension_db_rate = absf(_tension_db_tgt - _tension_db) / maxf(float(e.get("ramp_sec", 3.0)), 0.05)
	_tension = 1 if k == 0 else 2
	_flog("tension stage %d src=%s lpf=%.0fHz/%.1fs music=%.0fdB/%.1fs" % [k, src, _lpf_to, _lpf_dur, _tension_db_tgt, float(e.get("ramp_sec", 3.0))])


func _tension_logic(now: float, dt: float) -> void:
	if (_tension == 1 or _tension == 2) and mode == Mode.RUN:
		var st: Variant = _fv("tension.stages", [])
		if st is Array:
			var el: float = Game.stage_sec() - _tension_t0
			for k in range(_tension_stage + 1, (st as Array).size()):
				if st[k] is Dictionary and el >= float((st[k] as Dictionary).get("at", 1e9)):
					_tension_to_stage(k, "time")
		_heartbeat(now)
	# 램프는 Audio.now() 차이로(헤드리스 배속에서도 저역 통과 쓸기와 같은 시계)
	var sdt: float = clampf(now - _flow_prev_now, 0.0, 0.25) if _flow_prev_now > 0.0 else dt
	_flow_prev_now = now
	if _tension_db != _tension_db_tgt:
		_tension_db = move_toward(_tension_db, _tension_db_tgt, _tension_db_rate * sdt)


## 심장박: 간격 gap_start → gap_end(점점 빨라짐), 음량·피치도 조금씩 오른다. 일시정지(점지 카드) 중에는 쉰다.
func _heartbeat(now: float) -> void:
	if Game.is_sim_paused():
		_hb_next = maxf(_hb_next, now + 0.35)
		return
	if now < _hb_next:
		return
	var k: float = tension_k()
	_hb_next = now + lerpf(_fn("tension.heartbeat.gap_start_sec", 0.9), _fn("tension.heartbeat.gap_end_sec", 0.72), k)
	var d: int = Audio.def_of(StringName(String(_fv("tension.heartbeat.id", "sfx_heartbeat"))))
	if d < 0:
		return
	var db: float = lerpf(_fn("tension.heartbeat.db_start", -10.0), _fn("tension.heartbeat.db_end", -3.0), k)
	var pitch: float = lerpf(_fn("tension.heartbeat.pitch_start", 1.0), _fn("tension.heartbeat.pitch_end", 1.05), k)
	Audio.play_def(d, db, pitch, Audio.NO_POS, null, &"", false)
	Audio.note_ext(d)
	_hb_count += 1
	if _hb_count == 1 or _hb_count % 10 == 0:
		_flog("heartbeat #%d gap=%.2fs db=%.1f pitch=%.3f k=%.2f lpf=%.0fHz music=%.1fdB" % [_hb_count, _hb_next - now, db, pitch, k, _lpf_cur, _tension_db])


## 0..1: 긴장 시작 → 보스 시각까지의 진행(심장박·바람이 읽는다). 긴장이 아니면 0.
func tension_k() -> float:
	if _tension <= 0 or _tension >= 3 or _tension_t0 < 0.0:
		return 0.0
	return clampf((Game.stage_sec() - _tension_t0) / maxf(_boss_time - _tension_t0, 1.0), 0.0, 1.0)


## 0 평소 · 1 긴장(걸러짐) · 2 거의 없음 · 3 풀림(정적·보스). 앰비언스가 읽는다.
func flow_state() -> int:
	return _tension


func is_boss_silence() -> bool:
	return mode == Mode.BOSS_SILENCE


func is_boss_music() -> bool:
	return mode == Mode.BOSS


# 음악 버스 저역 통과(긴장 전용, Music 버스 맨 끝 효과 'tension_lpf') ─────────────

func _ensure_lpf() -> bool:
	if _lpf != null:
		return _lpf_idx >= 0
	var mu: int = AudioServer.get_bus_index(&"Music")
	if mu < 0:
		return false
	for i in AudioServer.get_bus_effect_count(mu):
		var e: AudioEffect = AudioServer.get_bus_effect(mu, i)
		if e is AudioEffectLowPassFilter and e.resource_name == "tension_lpf":
			_lpf = e
			_lpf_idx = i
			return true
	var f: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	f.resource_name = "tension_lpf"
	f.cutoff_hz = LPF_OPEN_HZ
	f.resonance = _fn("tension.lpf_resonance", 0.6)
	AudioServer.add_bus_effect(mu, f)
	_lpf_idx = AudioServer.get_bus_effect_count(mu) - 1
	AudioServer.set_bus_effect_enabled(mu, _lpf_idx, false)
	_lpf = f
	return true


func _lpf_sweep(to_hz: float, dur: float) -> void:
	_lpf_from = _lpf_cur
	_lpf_to = to_hz
	_lpf_t0 = Audio.now()
	_lpf_dur = maxf(dur, 0.0)
	if _lpf_dur <= 0.0:
		_lpf_apply(to_hz)


func _lpf_step(now: float) -> void:
	if _lpf_cur == _lpf_to:
		return
	var f: float = 1.0 if _lpf_dur <= 0.0 else clampf((now - _lpf_t0) / _lpf_dur, 0.0, 1.0)
	# 로그 주파수로 보간 — 귀에 고르게 내려간다
	var hz: float = _lpf_to if f >= 1.0 else exp(lerpf(log(maxf(_lpf_from, 20.0)), log(maxf(_lpf_to, 20.0)), f))
	_lpf_apply(hz)


func _lpf_apply(hz: float) -> void:
	_lpf_cur = hz
	var on: bool = hz < LPF_OPEN_HZ - 1.0
	if not on and _lpf == null:
		return
	if not _ensure_lpf():
		return
	if absf(_lpf.cutoff_hz - hz) > hz * 0.005 or (not on and _lpf.cutoff_hz != LPF_OPEN_HZ):
		_lpf.cutoff_hz = hz
	var mu: int = AudioServer.get_bus_index(&"Music")
	if mu >= 0 and _lpf_idx < AudioServer.get_bus_effect_count(mu) and AudioServer.is_bus_effect_enabled(mu, _lpf_idx) != on:
		AudioServer.set_bus_effect_enabled(mu, _lpf_idx, on)


## 소리 목록 [{id, db, pitch, delay}] 재생. 반환: 울린 id 들(기록용).
func _play_list(lst: Variant) -> String:
	var names: PackedStringArray = PackedStringArray()
	if not (lst is Array):
		return ""
	for e: Variant in lst:
		if not (e is Dictionary):
			continue
		var ed: Dictionary = e
		var id: StringName = StringName(String(ed.get("id", "")))
		var d: int = Audio.def_of(id)
		if d < 0:
			continue
		var db: float = float(ed.get("db", 0.0))
		var pitch: float = float(ed.get("pitch", 1.0))
		var delay: float = float(ed.get("delay", 0.0))
		if delay > 0.004:
			Audio.schedule(delay, d, db, pitch)
		else:
			Audio.play_def(d, db, pitch, Audio.NO_POS, null, &"", is_equal_approx(pitch, 1.0))
		Audio.note_ext(d, delay)
		names.append(String(id))
	return ",".join(names)


# ─── 매 프레임 ───────────────────────────────────────────────────────────

func update(now: float, dt: float) -> void:
	_log_flush()
	if not _amb_q.is_empty():
		_amb_flush()
	if not _preq.is_empty():
		_pump_preload()
	_poll_state()
	if _dr_pre_t > 0.0 and now >= _dr_pre_t:
		_dr_pre_t = -1.0
		_dr_prestart()
	if _result_t > 0.0 and now >= _result_t:
		_result_t = -1.0
		_start("jd_gutgeori", false, 3.0, 0.5)
	if _boss_t > 0.0 and now >= _boss_t:
		_boss_t = -1.0
		if not (_dr_run and _dr_dead):
			_start_boss()
	if _dr_dead and not _dawn_on:
		_dawn_logic()
	if Game.run_active and (mode == Mode.RUN or mode == Mode.BOSS):
		_track_segments()
		_pause_logic()
		_heung_logic()
		_bridge_logic()
		if now >= _i_next:
			_i_next = now + 0.25
			_intensity_step(0.25)
	if Game.run_active and _flow_ok:
		_flow_update(now, dt)
	_compute_targets()
	_smooth_levels(dt)
	_apply_levels()
	_fade_slots(dt)
	if _cur >= 0 and _sync[_cur] == 1 and Game.run_active:
		_sync_check(now, dt)


## 연출 장면(콜드 오픈 — 재설계 M5 통합 R-N2): 켜면 결과 굿거리 예약을 지우고 타이틀 진양조(낮은 판)를 깐다.
## 켜져 있는 동안 Game.state 가 바뀌어도(정산 → 타이틀 등) 음악을 바꾸지 않는다. 판이 서면(run_started) 저절로 꺼진다.
func cutscene(on: bool) -> void:
	_result_t = -1.0
	_cutscene = on
	if on:
		_enter_mode(Mode.TITLE)
	_state_seen = int(Game.state)
	if Game.autotest:
		print("[music] cutscene %s mode=%d" % [str(on), int(mode)])


func _poll_state() -> void:
	var s: int = int(Game.state)
	if s == _state_seen:
		return
	_state_seen = s
	if _cutscene:
		return
	match Game.state:
		Game.State.TITLE:
			_enter_mode(Mode.TITLE)
		Game.State.LOBBY:
			_enter_mode(Mode.LOBBY)
		Game.State.RESULT:
			_enter_mode(Mode.RESULT)


## Beat 구간이 같은 거리 안에서 다시 시작되면(흥 전환을 구간으로 구현한 경우) 박 위치를 이어 붙인다.
func _track_segments() -> void:
	var bp: float = Beat.beat_pos
	if Beat.geori_id == _last_geori and bp + 0.25 < _last_bp:
		_beat_off += _last_bp - bp
	_last_bp = bp


func _pause_logic() -> void:
	var paused: bool = Game.is_sim_paused()
	if paused == _paused or _cur < 0:
		return
	_paused = paused
	var p: AudioStreamPlayer = _pl[_cur]
	if paused:
		# 멈춤은 stop, 재개는 Beat 박 위치에서 다시 play(짧은 페이드인) — stream_paused 는 동기화 스트림 위치가 어긋나 재개 때 seek 가 튄다
		var at: float = p.get_playback_position()
		p.stop()
		Audio.buses.set_music_lpf(true)
		Audio.buses.set_snapshot(&"Ambience", -10.0)
		var bed: AudioStreamOggVorbis = _ogg.get(_stem_path(_key[_cur], S_BED), null)
		if bed != null and not Audio.silent:
			_pause_pl.stream = bed
			_pause_pl.volume_db = -12.0
			_pause_pl.play(fposmod(at, maxf(bed.get_length(), 1.0)))
	else:
		_pause_pl.stop()
		_pause_pl.stream = null
		Audio.buses.set_music_lpf(dead)
		Audio.buses.set_snapshot(&"Ambience", 0.0)
		_gain[_cur] = -12.0
		_gain_rate[_cur] = 60.0   # 200ms 페이드인
		p.volume_db = -12.0
		var base: float = _pbase[_cur] * (Beat.heung_mult if _hfollow[_cur] == 1 else 1.0)
		var from: float = p.get_playback_position()
		if _sync[_cur] == 1:
			from = fposmod(_expected_beats() * _spb[_cur] + _lead() * base, _loop_len[_cur])
		p.pitch_scale = base
		if not Audio.silent and p.stream != null:
			p.play(from)
		_err_ema = 0.0
		_calib = true
		_snap_left = 1
		_settle_until = Audio.now() + 0.3


func _heung_logic() -> void:
	if _cur < 0 or _sync[_cur] == 0:
		return
	var m: float = Beat.heung_mult
	var h: int = 0 if m < 1.02 else (1 if m < 1.06 else 2)
	if h == _heung:
		return
	_heung = h
	var key: String = _heung_key(_tier_id, h)
	if key == _key[_cur]:
		return
	st_heung_sw += 1
	_start(_tier_id, true, 0.12, 0.12)   # 박 위치 보존 + 120ms 크로스페이드(audio_jangdan heung.transition)


## 거리 경계 T−3s: 굴림 브리지(장구 굴림+라이저, 끝이 T 정각) + 장구 외 레이어 서서히 −9dB.
func _bridge_logic() -> void:
	if mode != Mode.RUN or Game.sim_speed != 1 or Game.is_sim_paused() or _tension > 0:
		return   # 9:30 긴장 뒤에는 굴림 브리지 없음(음악이 잦아들어 정적으로 간다)
	var t: float = Game.stage_sec()
	for k in _geori_start.size():
		var st: float = _geori_start[k]
		if st <= t:
			continue
		var rem: float = st - t
		if rem <= 3.0 and _bridge_for != k and rem > 0.6:
			_bridge_for = k
			if _act_banner_held(st):
				return                    # 중간보스 싸움이 막 경계를 넘긴다 — 굴림 브리지 없이 지금 장단 그대로
			var d: int = Audio.def_of(&"stg_bridge_gullim")
			if d >= 0:
				var s: AudioStream = Audio.bank.pick_take(d, Audio.rng())
				var len_s: float = s.get_length() if s != null else 3.0
				Audio.schedule(maxf(0.0, rem - len_s), d, 0.0, 1.0, Audio.NO_POS, s)
			Audio.buses.duck(Buses.Duck.BRIDGE, maxf(0.0, rem - 2.6))
			var gk: int = _geori_index_at(st)
			if gk >= 0:
				var g: Dictionary = Beat.geori_list[gk]
				preload_tier(_tier_for_geori(StringName(String(g.get("id", ""))), StringName(String(g.get("jangdan", "")))))
		return


func _intensity_step(dt: float) -> void:
	var d: float = 0.0
	var e: float = 0.0
	var em: Node = Game.enemies
	if em != null and Game.player != null:
		var ppos: Vector2 = Game.player.global_position
		var n: int = int(em.call(&"query_circle", ppos, 10.0 * K.UNIT_PX, _qbuf, _qbuf.size()))
		d = clampf(float(n) / 120.0, 0.0, 1.0)
		var fl: PackedInt32Array = em.get(&"flags")
		var elite_bit: int = int(em.get(&"F_ELITE_PLUS")) if em.get(&"F_ELITE_PLUS") != null else 4
		for k in n:
			if (fl[_qbuf[k]] & elite_bit) != 0:
				e = 1.0
				break
	var h: float = clampf((0.6 - Game.hp / maxf(Game.hp_max, 1.0)) / 0.5, 0.0, 1.0)
	var p: float = 0.0
	var pp: Node = Game.projectiles
	if pp != null:
		var a: Variant = pp.get(&"alive_count")
		var pa: Variant = pp.get(&"player_alive")
		var ea: int = int(a) - (int(pa) if pa != null else 0)
		p = clampf(float(ea) / 40.0, 0.0, 1.0)
	var raw: float = clampf(0.40 * d + 0.25 * h + 0.20 * e + 0.15 * p, 0.0, 1.0)
	var tau: float = 1.5 if raw > _i_val else 4.0
	_i_val += (raw - _i_val) * (1.0 - exp(-dt / tau))
	if intensity < 3 and _i_val >= I_UP[intensity + 1]:
		intensity += 1
	elif intensity > 0 and _i_val < I_DN[intensity]:
		intensity -= 1


func _compute_targets() -> void:
	for i in NS:
		_tgt[i] = MUTE
	if _dawn_on and mode == Mode.BOSS_SILENCE:
		var dl: Variant = _fv("boss_music.dragon_dawn.layers", {})
		if dl is Dictionary:
			for i in NS:
				if (dl as Dictionary).has(STEMS[i]):
					_tgt[i] = float(dl[STEMS[i]]) + trims[i]
		return
	match mode:
		Mode.TITLE:
			_tgt[S_BED] = -1.0
			_tgt[S_MELODY] = -3.0
			_tgt[S_JING] = -14.0
		Mode.LOBBY:
			_tgt[S_JANGGU] = -7.0
			_tgt[S_BED] = -2.0
			_tgt[S_MELODY] = -2.0
		Mode.RESULT:
			_tgt[S_JANGGU] = -10.0
			_tgt[S_BED] = -2.0
			_tgt[S_MELODY] = -4.0
		Mode.RUN, Mode.BOSS, Mode.BOSS_SILENCE:
			_run_targets()
		_:
			pass
	for i in NS:
		if _tgt[i] > MUTE:
			_tgt[i] += trims[i]


func _run_targets() -> void:
	var ch: PackedFloat32Array = Audio.buses.ch_db
	var duck_m: float = ch[Buses.CH_MUSIC_DUCK]
	var duck_d: float = ch[Buses.CH_DEITY]
	var oreum: bool = Game.sinmyeong_oreum
	_tgt[S_JANGGU] = (2.0 if oreum else 0.0) + float(intensity) * 0.5
	var melody_owned: bool = deity_db[S_MELODY] > MUTE or build_db[S_MELODY] > MUTE
	_tgt[S_BED] = (-6.0 if intensity == 0 else -4.0) + (0.0 if melody_owned else 2.0) + duck_m
	var boost: float = float(maxi(intensity, 2 if mboss else 0))
	for s: int in BAND:
		# 막 진행·보스 페이즈 층(act_layers / phase_layers)은 무구·신령 합류와 큰 쪽
		var v: float = maxf(maxf(deity_db[s], build_db[s]), _act_floor[s])
		if v > MUTE:
			v += boost
			if trial_active and deity_db[s] > MUTE:
				v -= 3.0   # mix_trial: 기존 신령 레이어 −3dB
		if trial_active and s == _preview_stem:
			v = maxf(v, _preview_db)
		if s == S_KKW:
			var sm: float = Game.sinmyeong
			var hx: float = 0.0 if oreum else (-6.0 if sm >= 0.70 else (-12.0 if sm >= 0.35 else MUTE))
			v = maxf(v, hx)
		if mode == Mode.BOSS and s == S_MELODY:
			v = maxf(v, -2.0)   # 보스 장단 선율 = 아쟁(적 팔레트)
		if mboss and (s == S_BUK or s == S_JING):
			v = maxf(v, -5.0)   # 중간보스: 대북·징이 밀고 들어와 긴장을 올린다
		if hapil and mode == Mode.RUN:
			v = maxf(v, -6.0)   # 합일: 모든 신령 악기가 함께 탄다(작두거리)
		if v > MUTE:
			v += duck_m + duck_d
		_tgt[s] = v


func _smooth_levels(dt: float) -> void:
	for i in NS:
		var cur: float = _lvl[i]
		var tgt: float = maxf(_tgt[i], MUTE)
		if absf(cur - tgt) < 0.01:
			_lvl[i] = tgt
			continue
		if tgt > cur:
			if cur <= FLOOR:
				cur = maxf(FLOOR, tgt - 30.0)   # 무음에서 들어올 때는 −30dB 지점부터 올린다(2각 ≈ 2~4s)
			_lvl[i] = minf(tgt, cur + 15.0 * dt)
		else:
			_lvl[i] = maxf(tgt, cur - 30.0 * dt)


func _apply_levels() -> void:
	if _cur < 0 or _stream[_cur] == null:
		return
	var s: AudioStreamSynchronized = _stream[_cur]
	for i in NS:
		var v: float = _stem_db(i)
		if absf(v - _applied[i]) > 0.05:
			_applied[i] = v
			s.set_sync_stream_volume(i, v)


func _fade_slots(dt: float) -> void:
	var all_db: float = Audio.buses.ch_db[Buses.CH_MUSIC_ALL] + (-8.0 if dead else 0.0) + _tension_db + _duck_cur
	if dead:
		Audio.buses.set_music_lpf(true)
	for i in 2:
		var g: float = _gain[i]
		var tg: float = _gain_tgt[i]
		if g != tg:
			var step: float = _gain_rate[i] * dt
			g = minf(tg, g + step) if tg > g else maxf(tg, g - step)
			_gain[i] = g
		var p: AudioStreamPlayer = _pl[i]
		if g <= MUTE + 0.5 and tg <= MUTE:
			if p.playing or p.stream != null:
				p.stop()
				p.stream = null
				_stream[i] = null
				_key[i] = ""
			continue
		var v: float = g + (all_db if i == _cur else 0.0)
		if absf(p.volume_db - v) > 0.02:
			p.volume_db = maxf(v, MUTE)


func _sync_check(now: float, dt: float) -> void:
	if Audio.silent or Game.is_sim_paused():
		return
	var n: int = _cur
	var p: AudioStreamPlayer = _pl[n]
	if not p.playing or p.stream_paused:
		return
	var base: float = _pbase[n] * (Beat.heung_mult if _hfollow[n] == 1 else 1.0)
	if Game.sim_speed != 1 or _free_clock:
		_was_speed1 = false
		_set_pitch(p, base)
		return
	var eb: float = _expected_beats()
	var L: float = _loop_len[n]
	var expect: float = fposmod(eb * _spb[n], L)
	if not _was_speed1:
		_was_speed1 = true
		_seek(p, expect, L, base, now)
		st_hard += 1
		return
	if dt > 0.045:
		# 프레임 멈춤(저사양·로딩): 물리 틱이 몇 프레임에 걸쳐 따라잡는 동안의 박 위치는 일시적으로 뒤처져 있다.
		# 그 순간을 재고 seek 하면 음악이 뒤로 튄다 → 멈춤 직후 0.25s 는 재지 않는다.
		_settle_until = now + 0.25
		return
	if now < _settle_until:
		return
	var heard: float = p.get_playback_position() + (AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()) * base
	var err: float = (fposmod(heard - expect + L * 0.5, L) - L * 0.5) / base   # 실시간 초(+ = 음악이 앞섬)
	var ae: float = absf(err)
	if _calib:
		_calib = false
		if ae < 0.08:
			_lead_adj = clampf(_lead_adj - err * 0.5, -0.04, 0.04)
		# 시작·재개 직후 한 번: 프레임 지터로 생긴 18ms 이상 어긋남은 PLL(±0.8%, 수 초) 대신 즉시 맞춘다.
		# 이 시점은 새 슬롯이 아직 페이드인 중이라 seek 가 들리지 않는다.
		if _snap_left > 0 and ae >= 0.018 and ae <= HARD_RESYNC_S and not _web:
			_snap_left -= 1
			_seek(p, expect, L, base, now)
			st_resyncs += 1
			return
	st_err_sum += ae
	st_err_signed += err
	st_err_n += 1
	if ae > st_err_max:
		st_err_max = ae
	w_sum += ae
	w_n += 1
	if ae > w_max:
		w_max = ae
	if ae > (WEB_HARD_S if _web else HARD_RESYNC_S) and (not _web or now - _last_seek_t > 20.0):
		_seek(p, expect, L, base, now)
		st_hard += 1
		return
	_err_ema = lerpf(_err_ema, err, 1.0 - exp(-dt / ERR_TAU))
	_set_pitch(p, base * (1.0 - clampf(_err_ema * PLL_GAIN, -PLL_MAX, PLL_MAX)))
	if absf(_err_ema) * 1000.0 > (WEB_RESYNC_MS if _web else RESYNC_MS) and now - _last_seek_t > (WEB_SEEK_GAP if _web else DESK_SEEK_GAP):
		_resync_pending = true
	# 재동기 seek 은 박 경계 직후(장구 타점의 어택이 가린다). 각(마디) 단위로 기다리면 진양조는 4s 나 끌린다.
	var gi: int = int(floor(eb))
	if _resync_pending and gi != _last_gak_i:
		_seek(p, expect, L, base, now)
		st_resyncs += 1
	_last_gak_i = gi


func _seek(p: AudioStreamPlayer, expect: float, L: float, base: float, now: float) -> void:
	var u0: int = Time.get_ticks_usec() if DebugTools.perf_on else 0
	p.seek(fposmod(expect + _lead() * base, L))
	if DebugTools.perf_on:
		DebugTools.perf_add(&"m_seek", Time.get_ticks_usec() - u0)
	_last_seek_t = now
	_set_pitch(p, base)
	_resync_pending = false
	_calib = true
	_err_ema = 0.0
	_settle_until = now + 0.3


func _set_pitch(p: AudioStreamPlayer, v: float) -> void:
	if absf(p.pitch_scale - v) > 0.0002:
		p.pitch_scale = v


func stats_line() -> String:
	var avg: float = (st_err_sum / st_err_n * 1000.0) if st_err_n > 0 else 0.0
	var lv: PackedStringArray = PackedStringArray()
	for i in NS:
		lv.append("%s:%s" % [STEMS[i].substr(0, 3), ("--" if _lvl[i] <= FLOOR + 0.5 else "%.0f" % _lvl[i])])
	var wavg: float = (w_sum / w_n * 1000.0) if w_n > 0 else 0.0
	var sgn: float = (st_err_signed / st_err_n * 1000.0) if st_err_n > 0 else 0.0
	var line: String = "music key=%s mode=%d sync_n=%d win[n=%d avg_ms=%.2f max_ms=%.2f] all[avg_ms=%.2f signed_ms=%.2f max_ms=%.1f] pitch=%.4f resync=%d hard=%d xfades=%d heung_sw=%d I=%d layers=[%s]" % [
		(_key[_cur] if _cur >= 0 else "-"), mode, st_err_n, w_n, wavg, w_max * 1000.0, avg, sgn, st_err_max * 1000.0,
		(_pl[_cur].pitch_scale if _cur >= 0 else 1.0), st_resyncs, st_hard, st_xfades, st_heung_sw, intensity, " ".join(lv)]
	w_sum = 0.0
	w_n = 0
	w_max = 0.0
	return line


func fx_snap_div() -> int:
	return int(_fx_div.get(_tier_id, 4))


func release() -> void:
	for i in 2:
		_pl[i].stop()
		_pl[i].stream = null
		_stream[i] = null
	if _pause_pl != null:
		_pause_pl.stop()
		_pause_pl.stream = null
	for p: String in _requested:
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(p)
	_requested.clear()
	_ogg.clear()
