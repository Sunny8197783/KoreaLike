extends Node
## SfxRouter — Events → SFX 매핑. 소유: audio. (구독만 한다 — 시뮬레이션 상태를 바꾸지 않는다)
##
## 해원은 음(音), 퇴치는 타(打) (design/12 A3):
##   해원 = 방울 토리 사다리(11.1: 1.5초 안 연속이면 한 칸씩 위로, 같은 프레임 3개는 화음 i,i−1,i−2, 넘치면 마지막 음 +1.5dB/개)
##        + 풍경(처마 바람종) 한 겹(0.22s 간격 상한) — '딸랑' 위에 맑은 여운이 번진다. 첫 해원은 즉시, 다발은 연출 스냅(≤250ms).
##   퇴치 = 한 파열 '탁'(40ms 히트 집계 → __agg2..4 군집 테이크), 결단타 '싹', 정예 이상은 개별.
##        + M2-E 처치 똑딱 가락(M2 반복 2): 일반 퇴치마다 밝은 '똑'(sfx_kill_tick)이 0.6초 창 안에서 경토리 한 칸씩 오른다
##          (D6 E6 G6 A6 B6 D7 → D6 강세 +1.5dB 로 돌아 계속, 창을 넘기면 D6 부터). 최소 간격 35ms·동시 3보이스 — 같은 순간 처치는
##          한 똑딱(한 칸)으로 묶어 더 크게, 보이스가 다 차면 버리지 않고 다음 빈 칸에 합친다.
##          sfx_kill_tick 이 없으면 한파 '탁'을 사다리 음정으로(이때 한파 집계 대신).
##   큰 무리 처치(Events.mass_kill — HitFeedback 이 보냄) = 낮은 '쿵' sfx_mass_kill(없으면 한파 __agg4 를 낮게).
##   벽사 부적 = sfx_talisman_blast(없으면 결단타 낮게 + 한파 __agg4) · 초혼발 = sfx_vacuum(없으면 집음 소리 + 풍경 오름 5음).
## 무구: 발동음은 그리드 위(신호가 이미 양자화) + 슬롯 플램 15ms(최대 75ms). 적중음은 즉시·40ms 집계,
##   무구별 고유 적중음(sfx_wpn_<id>_hit). 적중 신호에 무구 id 가 없어서 색별 '가장 최근 발동 무구'로 귀속한다
##   (TODO(enemies): enemy_hit 에 source 무구 슬롯을 실으면 정확해진다 — queue_hit 의 source_slot).

const Buses = preload("res://audio/audio_buses.gd")
const TORI_GYEONG: PackedInt32Array = [0, 2, 5, 7, 9]     # 국사당 경토리(design/12 6.3) 반음 오프셋
const SAME_FRAME_CAP: int = 3
const HW_RESET: float = 1.5
const ORB_RESET: float = 0.6

var tori: PackedInt32Array = TORI_GYEONG

var _d_haewon: int = -1
var _d_haewon_elite: int = -1
var _d_pung: int = -1
var _d_hanpa: int = -1
var _d_gyeoldan: int = -1
var _d_knot: int = -1
var _d_pullil: int = -1
var _d_orb: int = -1
var _orb_m: AudioStream = null
var _orb_l: AudioStream = null
var _hw_oct1: AudioStream = null

var _wpn_fire: Dictionary = {}        # weapon_id -> def
var _wpn_hit: Dictionary = {}         # weapon_id -> def
var _wpn_white: Dictionary = {}       # weapon_id -> bool
var _last_red: StringName = &""
var _last_white: StringName = &""
# combat 이 알려 주는 적중 무구(정확한 귀속) — 색별 가장 최근 것
var _src_red: int = -1
var _src_white: int = -1
var _src_red_t: float = -10.0
var _src_white_t: float = -10.0
var _def_white: Dictionary = {}       # 적중 정의 -> 백 무구인가
# combat 이 직접 부른 발동음 1건 보류(weapon_fired 가 바로 따라오면 라우터 판으로 대체)
var _xf_d: int = -1
var _xf_vol: float = 0.0
var _xf_pv: float = 0.0
var _xf_t: float = 0.0

# 해원 사다리
var _hw_c: int = -1
var _dr_down: bool = false             # 이번 판 흑룡이 쓰러졌다(M4 — 보스 해결 소리를 연출에 맡긴다)
var _hw_last: float = -10.0
var _hw_play_last: float = -10.0
var _hw_n: int = 0
var _hw_x: float = 0.0
var _hw_y: float = 0.0
var _pung_last: float = -10.0
# 구슬
var _orb_c: int = -1
var _orb_last: float = -10.0
var _orb_n: int = 0
var _orb_amt: float = 0.0
# M2-E 처치 똑딱 가락(M2 반복 2): 경토리 D6 E6 G6 A6 B6 D7 를 한 칸씩 오르고, D7 다음은 D6(+1.5dB 강세)로 돌아 계속 간다.
# sfx_kill_tick 기본음 C6 → 으뜸 D = +2반음(KT_ROOT_MUL), 칸 i 의 음 = _ladder_pitch(i) × KT_ROOT_MUL × (i ≥ 5 면 ×2).
const KT_WINDOW: float = 0.6
const KT_GAP: float = 0.035
const KT_PHRASE: int = 6                  # D6 E6 G6 A6 B6 D7
const KT_ROOT_MUL: float = 1.122462048309373   # 2^(2/12): C6 → D6
const KT_WRAP_DB: float = 1.5             # D7 → D6 로 돌아올 때 첫 음 강세
const KT_VOICES: int = 3
const KT_DUR: float = 0.12
const KT_LOG_N: int = 32                  # 검증용 최근 음 고리(반음, 강세는 +100)
var _d_ktick: int = -1
var _d_mass: int = -1
var _d_tal: int = -1
var _d_vac: int = -1
var _d_lvb: int = -1                    # 통합(M2-F·H): sfx_levelup_burst — 있으면 PowerFx 가 레벨업 사건에서 울린다
var _d_evb: int = -1                    # 통합(M2-F·H): sfx_evolve_burst — 있으면 PowerFx 가 진화 사건에서 울린다
var _kt_n: int = 0
var _kt_x: float = 0.0
var _kt_y: float = 0.0
var _kt_step: int = -1                  # 가락 칸 0..KT_PHRASE-1(-1 = 창 밖, 다음 처치는 D6 부터)
var _kt_lap: int = 0                    # 이번 연속에서 D7 → D6 로 돈 횟수
var _kt_run: int = 0                    # 이번 연속에서 울린 음 수
var _kt_last: float = -10.0             # 마지막으로 울린 시각(창·간격 기준)
var _kt_vend: PackedFloat32Array = PackedFloat32Array([-1.0, -1.0, -1.0])
var _kt_held: bool = false              # 보이스가 다 차서 기다리는 중(다음 빈 칸에 한 번에 더 크게)
var _mass_snd_last: float = -10.0
var stat_kt_plays: int = 0
var stat_kt_drop: int = 0               # 보이스가 차서 묶음을 미룬 횟수(버리지 않는다 — 다음 똑딱에 합쳐진다)
var stat_kt_top: int = 0                # D7 를 울린 횟수
var stat_kt_wrap: int = 0               # D7 → D6 강세로 돈 횟수
var stat_kt_run_max: int = 0            # 한 연속(0.6초 창)에서 울린 가장 긴 음 수
var stat_kt_hist: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0])
var _kt_log: PackedInt32Array = PackedInt32Array()
var _kt_log_head: int = 0
var stat_mass_snd: int = 0
var _orb_play_last: float = -10.0
# 시련 게이지 사다리
var _gauge_w: int = 0
var _gauge_g: int = 0
var _trial_t0: float = -1.0
var _trial_warned: int = 0
var _trial_len: float = 30.0
var _close_ready_last: float = -10.0
var _sinmyeong_full: bool = false
var _pullil_last: float = -10.0
var _tele_last: float = -10.0
var _settle_last: float = -10.0
# 2026-11-24 무음 27종 연결(build_sfx_silent.py): 발소리·신명 틱·도량·기운 경계·적 기척·공물상·시련 과제
const STEP_STRIDE_PX: float = 34.0     # 한 걸음 ≈ 1.05u (기본 속도 4u/s 에서 0.27s 간격)
const STEP_MIN_SPEED: float = 24.0     # px/s 미만은 제자리(발소리 없음)
const ENM_SPECIES_GAP: float = 6.0     # 같은 종 기척 최소 간격(첫 등장은 예외)
const ENM_GLOBAL_GAP: float = 1.5      # 적 기척 전체 최소 간격
var _d_step: int = -1
var _d_tick: int = -1
var _d_doryang: int = -1
var _d_giun: int = -1
var _md_area: int = 60
var _sm_prev: float = 0.0
var _step_acc: float = 0.0
var _flush_last: float = -1.0
var _enm_seen: Dictionary = {}         # species root -> 마지막 기척 시각
var _enm_last: float = -10.0
var _giun_side: int = 0                # 0 미정 · 1 넋쪽 · -1 살쪽
var _giun_next: float = 0.0
var _gongmul_done: bool = false
var _td: Node = null                   # run/Systems/TrialDirector (deities) — 과제 last_event 를 읽기만 한다
var _task_ev_t: float = -10.0
var _task_flag_i: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_d_haewon = Audio.def_of(&"sfx_sys_haewon")
	_d_haewon_elite = Audio.def_of(&"sfx_sys_haewon_elite")
	_d_pung = Audio.def_of(&"sfx_sys_pungyeong")
	_d_hanpa = Audio.def_of(&"sfx_sys_hanpa")
	_d_gyeoldan = Audio.def_of(&"sfx_sys_gyeoldanta")
	_d_knot = Audio.def_of(&"sfx_sys_maedeup_lock")
	_d_pullil = Audio.def_of(&"sfx_sys_pullil_enter")
	_d_orb = Audio.def_of(&"sfx_pick_wonhon")
	_orb_m = Audio.bank.named_stream(_d_orb, "__m")
	_orb_l = Audio.bank.named_stream(_d_orb, "__l")
	_hw_oct1 = Audio.bank.named_stream(_d_haewon, "__oct1")
	_trial_len = Data.num("combat_core", "trial.duration_sec", 30.0)
	_d_step = Audio.def_of(&"sfx_plr_step")
	_d_tick = Audio.def_of(&"sfx_sys_sinmyeong_tick")
	_d_doryang = Audio.def_of(&"sfx_sys_doryang")
	_d_giun = Audio.def_of(&"sfx_sys_giun_cross")
	_md_area = int(Data.num("combat_core", "ring.mandala_area", 60))
	_resolve_m2()
	# combat
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.enemy_hit.connect(_on_enemy_hit)
	Events.player_damaged.connect(_on_player_damaged)
	Events.player_died.connect(_on_player_died)
	Events.weapon_evolved.connect(_on_weapon_evolved)
	# enemies
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.pullil_entered.connect(_on_pullil)
	Events.maetim_returned.connect(func(_h: int, _s: StringName, p: Vector2) -> void: _play_at(&"sfx_sys_maetim", p, -3.0))
	Events.elite_spawned.connect(_on_elite_spawned)
	Events.boss_spawned.connect(_on_boss_spawned)
	if Events.has_signal(&"dragon_died"):
		Events.dragon_died.connect(func(_p: Vector2) -> void: _dr_down = true)
	Events.xp_collected.connect(_on_xp)
	Events.level_up.connect(_on_level_up)
	if Events.has_signal(&"mass_kill"):
		Events.mass_kill.connect(func(n: int, p: Vector2) -> void: mass_kill(p, n))
	Events.enemy_pattern.connect(_on_enemy_pattern)
	Events.pickup_collected.connect(_on_pickup)
	Events.enemy_spawned.connect(_on_enemy_spawned)
	Events.wave_event.connect(_on_wave_event)
	# waves
	Events.midboss_incoming.connect(_on_midboss)
	Events.wave_warn.connect(func(_e: StringName, _t: float, _p: Dictionary) -> void: _play(&"sfx_trl_timeout_warn", -5.0))
	Events.daehaewon.connect(_on_daehaewon)
	Events.boss_resolved.connect(_on_boss_resolved)
	Events.settlement_started.connect(_on_settlement)
	Events.settlement_progress.connect(_on_settlement_progress)
	# haewon
	Events.yeongga_joined.connect(func(_c: int, _s: StringName) -> void: _snap_play(&"sfx_sys_yeongga_join", -5.0))
	Events.yeongga_cheondo.connect(func(_c: int, _r: StringName) -> void: _snap_play(&"sfx_sys_cheondo", -3.0))
	Events.gilbe_ready.connect(_on_gilbe_ready)
	Events.ring_closed.connect(_on_ring_closed)
	Events.wongwi_return.connect(_on_wongwi)
	Events.sinmyeong_changed.connect(_on_sinmyeong)
	Events.sinmyeong_oreum.connect(func(on: bool) -> void: _snap_play(&"sfx_sys_oreum_start" if on else &"sfx_sys_oreum_end", 0.0, true))
	# deities
	Events.trial_warn.connect(func(_s: int, _d: StringName, _t: float) -> void: _play(&"sfx_trl_omen"))
	Events.trial_start.connect(_on_trial_start)
	Events.trial_gauge_changed.connect(_on_trial_gauge)
	Events.trial_end.connect(_on_trial_end)
	Events.hapil_start.connect(func(_ids: Array) -> void: _snap_play(&"sfx_trl_hapil", 0.0, true))
	# ui
	Events.levelup_offer.connect(func(_c: Array) -> void: _play(&"sfx_ui_jeomji_open"))
	Events.levelup_chosen.connect(func(_c: Dictionary) -> void: _play(&"sfx_ui_card_select"))
	Events.pause_changed.connect(_on_pause_changed)
	Events.run_started.connect(_on_run_started)


## M2-E 새 소리 id(Package H). 없으면 -1 → 기존 소리로 대신한다. 판 시작마다 다시 찾는다(데이터 다시 읽기 뒤에도).
func _resolve_m2() -> void:
	_d_ktick = _exact(&"sfx_kill_tick")
	_d_mass = _exact(&"sfx_mass_kill")
	_d_tal = _exact(&"sfx_talisman_blast")
	_d_vac = _exact(&"sfx_vacuum")
	_d_lvb = _exact(&"sfx_levelup_burst")
	_d_evb = _exact(&"sfx_evolve_burst")


## 레벨업: 예전 '점지 직전' 스웰(sfx_plr_levelup_ready). 통합(M2-F·H): sfx_levelup_burst 가 있으면 레벨업 사건(run._level_burst →
## PowerFx)이 밀어내기 '훅'+화음을 울리므로 겹치지 않게 생략. 연습 굿판(사건 없음)·burst 없음은 예전 그대로.
func _on_level_up(_l: int) -> void:
	if _d_lvb >= 0 and not Game.tutorial_mode:
		return
	_play(&"sfx_plr_levelup_ready")


## 진화·결합 공개: 예전 스팅어(sfx_evo_reveal). 통합(M2-F·H): sfx_evolve_burst 가 있으면 진화 사건(WeaponManager._evolve_burst →
## PowerFx)이 징 부풀음+상행을 울리므로 스팅어는 생략(징·스팅어·신명 소리 세 겹이 되지 않게).
func _on_weapon_evolved(_f: StringName, _t: StringName) -> void:
	if _d_evb >= 0 and Game.run_active:
		return
	_play(&"sfx_evo_reveal")


## 정확히 그 id 가 있을 때만(뱅크 대체 규칙으로 엉뚱한 소리에 붙지 않게 — 대체 슬롯은 names[d] 가 다르다).
func _exact(id: StringName) -> int:
	if Audio.bank == null:
		return -1
	var d: int = Audio.def_of(id)
	if d < 0 or d >= Audio.bank.names.size() or Audio.bank.names[d] != id:
		return -1
	return d


func _on_run_started(_c: StringName) -> void:
	_resolve_m2()
	_dr_down = false
	_kt_n = 0
	_kt_step = -1
	_kt_lap = 0
	_kt_run = 0
	_kt_held = false
	_kt_last = -10.0
	_hw_c = -1
	_orb_c = -1
	_last_red = &""
	_last_white = &""
	_src_red = -1
	_src_white = -1
	_xf_d = -1
	_sinmyeong_full = false
	_trial_t0 = -1.0
	_sm_prev = 0.0
	_step_acc = 0.0
	_enm_seen.clear()
	_enm_last = -10.0
	_giun_side = 0
	_giun_next = 0.0
	_gongmul_done = false
	_td = null
	_task_ev_t = -10.0
	_task_flag_i = 0
	Audio.play_sfx(&"sfx_sys_deungbul", &"SFX", -4.0)   # 00:00 등불 점화(캐논 3.4) — 장구 덩은 음악 0박


# ─── 헬퍼 ────────────────────────────────────────────────────────────────

func _play(id: StringName, vol: float = 0.0, pitch: float = 1.0) -> void:
	var d: int = Audio.def_of(id)
	if d >= 0 and Audio.router_claim(d):
		Audio.play_def(d, vol, pitch, Audio.NO_POS, Audio._variant_stream(id, d))


func _play_at(id: StringName, pos: Vector2, vol: float = 0.0, pitch: float = 1.0) -> void:
	var d: int = Audio.def_of(id)
	if d >= 0 and Audio.router_claim(d):
		Audio.play_def(d, vol, pitch, pos, Audio._variant_stream(id, d))


## 연출 스냅(≤250ms): 다음 스냅 격자(장단 fx_snap_div) 또는 beat=true 면 다음 박.
func snap_delay(beat: bool = false) -> float:
	if not Game.run_active or Game.is_sim_paused():
		return 0.0
	var div: int = 1 if beat else maxi(1, Audio.music.fx_snap_div())
	var step: float = 1.0 / float(div)
	var b: float = Beat.beat_pos
	var nb: float = ceil(b / step - 1e-4) * step
	var delay: float = (nb - b) * Beat.beat_len_sec()
	return clampf(delay, 0.0, 0.25 if not beat else 0.6)


func _snap_play(id: StringName, vol: float, beat: bool = false) -> void:
	var d: int = Audio.def_of(id)
	if d < 0:
		return
	var delay: float = snap_delay(beat)
	if Audio.router_claim(d, delay):
		Audio.schedule(delay, d, vol, 1.0, Audio.NO_POS, Audio._variant_stream(id, d))


## 보스 등장 소리. 흑룡(M4 조정③)은 등장 단계에 맞춰 vfx/dragon_cinematics.gd 가 울린다(먼 포효 → 내려옴 → 포효) — 여기서는 건너뛴다.
func _on_boss_spawned(_h: int, sp: StringName, _f: StringName) -> void:
	var root: String = _species_root(sp)
	if root.contains("heukryong"):
		return
	_snap_play(StringName("sfx_" + root), 0.0)


func _species_root(sp: StringName) -> String:
	var s: String = String(sp)
	var k: int = s.find("__")
	return s.substr(0, k) if k >= 0 else s


func _ladder_pitch(i: int) -> float:
	return pow(2.0, float(tori[i % 5]) / 12.0)


# ─── 무구 ────────────────────────────────────────────────────────────────

func _weapon_info(wid: StringName) -> void:
	if _wpn_fire.has(wid):
		return
	_wpn_fire[wid] = Audio.def_of(StringName("sfx_" + String(wid)))
	_wpn_hit[wid] = Audio.def_of(StringName("sfx_" + String(wid) + "_hit"))
	var w: Dictionary = Data.weapon(String(wid))
	var color: String = String(w.get("color", ""))
	if w.is_empty():
		# 진화·결합 무구: 적중음은 원무구의 것(재료가 같다), 색은 진화 정의의 것.
		var base: String = ""
		var e: Dictionary = Data.evolution(String(wid))
		if e.is_empty():
			var u: Dictionary = Data.union(String(wid))
			var evs: Variant = (u.get("recipe", {}) as Dictionary).get("evolutions", []) if u.get("recipe", {}) is Dictionary else []
			color = String(u.get("color", "red"))
			if evs is Array and not (evs as Array).is_empty():
				e = Data.evolution(String((evs as Array)[0]))
		else:
			color = String(e.get("color", "red"))
		var rc: Variant = e.get("recipe", {})
		if rc is Dictionary:
			base = String((rc as Dictionary).get("weapon", ""))
		var hd: int = int(_wpn_hit[wid])
		if base != "" and (hd < 0 or Audio.bank.wpn_kind[hd] != 2):   # 적중 전용 소리가 아니면(결합 = 장구 발동음 대체) 원무구 적중음
			_wpn_hit[wid] = Audio.def_of(StringName("sfx_" + base + "_hit"))
		if int(_wpn_fire[wid]) < 0 and base != "":
			_wpn_fire[wid] = Audio.def_of(StringName("sfx_" + base))
	_wpn_white[wid] = color == "white"


## Audio.play_sfx(sfx_wpn_X_hit) 경유: 이 무구가 방금 적을 맞혔다(곧 enemy_hit 이 온다).
func note_hit_source(d: int) -> void:
	var white: bool
	if _def_white.has(d):
		white = _def_white[d]
	else:
		var nm: String = String(Audio.bank.names[d])
		var w: Dictionary = Data.weapon(nm.substr(4, nm.length() - 8))   # sfx_ + wpn_x + _hit
		white = String(w.get("color", "red")) == "white"
		_def_white[d] = white
	if white:
		_src_white = d
		_src_white_t = Audio.now()
	else:
		_src_red = d
		_src_red_t = Audio.now()


## Audio.play_sfx(sfx_wpn_X) 경유: 보류했다가 weapon_fired 가 안 따라오면 그대로 재생.
func ext_fire(d: int, vol: float, pitch_var: float) -> void:
	if _xf_d >= 0:
		_play_xf()
	_xf_d = d
	_xf_vol = vol
	_xf_pv = pitch_var
	_xf_t = Audio.now()


func _play_xf() -> void:
	var d: int = _xf_d
	_xf_d = -1
	var pitch: float = 1.0 + (Audio.rng().randf_range(-_xf_pv, _xf_pv) if _xf_pv > 0.0 else 0.0)
	Audio.play_def(d, _xf_vol, pitch, Audio.NO_POS, null, &"", _xf_pv <= 0.0)


func _on_weapon_fired(wid: StringName, slot: int, pos: Vector2) -> void:
	_weapon_info(wid)
	var d: int = int(_wpn_fire[wid])
	if _xf_d >= 0 and Audio.now() - _xf_t < 0.004:
		if d >= 0:
			_xf_d = -1       # 같은 발동: 라우터 판(플램·피치·위치)만 울린다
		else:
			_play_xf()
	if bool(_wpn_white[wid]):
		_last_white = wid
	else:
		_last_red = wid
	if d < 0:
		return
	var pitch: float = 1.0
	var vol: float = -2.0
	if wid == &"wpn_bangul":
		pitch = _ladder_pitch(Beat.beat_index)   # 방울 박 펄스: 토리 음을 박마다 한 칸씩
		vol = -5.0
	elif wid == &"wpn_janggu":
		vol = -1.0
	Audio.schedule(minf(float(slot) * 0.015, 0.075), d, vol, pitch, pos)


func _on_enemy_hit(_h: int, _sp: StringName, pos: Vector2, _dmg: float, color: int, crit: bool, knot_locked: bool) -> void:
	if knot_locked:
		Audio.agg_add(_d_knot, pos, false, -3.0)
		return
	var white: bool = color == K.DmgColor.WHITE
	var now: float = Audio.now()
	var d: int = -1
	# 1) combat 이 알려 준 무구(같은 색 우선, 0.35s 안) 2) 다른 색이라도 방금(0.1s) 알려 준 무구 3) 색별 최근 발동 무구
	if white and now - _src_white_t < 0.35:
		d = _src_white
	elif not white and now - _src_red_t < 0.35:
		d = _src_red
	elif now - maxf(_src_white_t, _src_red_t) < 0.1:
		d = _src_white if _src_white_t > _src_red_t else _src_red
	else:
		var wid: StringName = _last_white if white else _last_red
		if wid != &"":
			d = int(_wpn_hit.get(wid, -1))
	if d >= 0:
		Audio.agg_add(d, pos, crit, 0.0)


# ─── 처치 ────────────────────────────────────────────────────────────────

func _on_enemy_killed(_h: int, _sp: StringName, pos: Vector2, kind: StringName, cause: StringName, tier: StringName) -> void:
	if cause == &"dragon":
		return   # 흑룡 머리 처치(M4 §7.6): 처치 연출(깊은 쿵·마디 터짐·대폭발·승천)이 소리를 낸다
	var big: bool = tier == K.TIER_ELITE or tier == K.TIER_MBOSS or tier == K.TIER_BOSS
	if kind == K.KIND_HAEWON:
		if big:
			Audio.schedule(snap_delay(), _d_haewon_elite, 0.0, 1.0, pos)
			Audio.buses.duck(Buses.Duck.HAEWON_ELITE)
			return
		if cause == &"ring":
			return   # 고리 일괄 해원은 ring_closed 의 방울 폭포가 대신한다(11.1)
		_hw_n += 1
		_hw_x += pos.x
		_hw_y += pos.y
		return
	if cause == &"saja":
		return
	if cause == &"gyeoldan":
		Audio.play_def(_d_gyeoldan, 0.0, 1.0, pos)
		return
	if big:
		var s: AudioStream = Audio.bank.named_stream(_d_hanpa, "__agg4")
		Audio.play_def(_d_hanpa, 2.0, 0.84, pos, s)
		return
	# M2-E 처치 똑딱 사다리: 같은 순간 처치는 flush 에서 한 번에(최소 간격 35ms)
	_kt_n += 1
	_kt_x += pos.x
	_kt_y += pos.y
	if _d_ktick >= 0:
		Audio.agg_add(_d_hanpa, pos, false, -1.0)


## M2-E 처치 똑딱 한 번(M2 반복 2 — 가락): 창(0.6초) 안이면 경토리 한 칸 위로. D6 E6 G6 A6 B6 D7 다음은 D6 로 돌아
## +1.5dB 강세를 주고 계속 오른다(예전 반음 사다리는 +12 상한에 405번 중 369번 머물러 평평해졌다). 같은 순간 처치 묶음은
## 한 똑딱 = 한 칸(묶음이 클수록 조금 크게) — 몇 마리를 한 번에 잡아도 가락이 건너뛰지 않는다. 3보이스가 다 차 있으면
## 이번 묶음을 버리지 않고 남겨 둔다 → 보이스가 비는 프레임에 뒤 처치와 합쳐 한 번 더 크게(들리는 가락은 늘 이어진다).
func _flush_kill_tick(now: float) -> void:
	var vk: int = -1
	for k in KT_VOICES:
		if _kt_vend[k] <= now:
			vk = k
			break
	if vk < 0:
		if not _kt_held:
			_kt_held = true
			stat_kt_drop += 1
		return
	_kt_held = false
	var n: int = _kt_n
	var pos: Vector2 = Vector2(_kt_x / float(n), _kt_y / float(n))
	_kt_n = 0
	_kt_x = 0.0
	_kt_y = 0.0
	if now - _kt_last > KT_WINDOW:
		_kt_step = -1
		_kt_lap = 0
		_kt_run = 0
	_kt_last = now
	_kt_step += 1
	var accent: float = 0.0
	if _kt_step >= KT_PHRASE:
		_kt_step = 0
		_kt_lap += 1
		stat_kt_wrap += 1
		accent = KT_WRAP_DB
	var i: int = _kt_step
	var pitch: float = _ladder_pitch(i) * KT_ROOT_MUL * (2.0 if i >= 5 else 1.0)
	if i == KT_PHRASE - 1:
		stat_kt_top += 1
	stat_kt_hist[i] += 1
	_kt_run += 1
	stat_kt_run_max = maxi(stat_kt_run_max, _kt_run)
	_kt_log_push(2 + tori[i % 5] + (12 if i >= 5 else 0) + (100 if accent > 0.0 else 0))
	_kt_vend[vk] = now + KT_DUR
	var gain: float = minf(float(n - 1), 8.0) * 0.9 + accent
	stat_kt_plays += 1
	if _d_ktick >= 0:
		Audio.play_def(_d_ktick, -7.0 + gain, pitch, pos, null, &"", false)
	else:
		# 대신: 한파 '탁' 군집 테이크를 가락 음정으로(한파 집계 대신이라 겹치지 않는다)
		var tier: int = 1 if n <= 1 else (2 if n <= 5 else (3 if n <= 20 else 4))
		var st: AudioStream = Audio.bank.agg_stream(_d_hanpa, tier, Audio.rng())
		Audio.play_def(_d_hanpa, -1.0 + gain * 0.6, pitch, pos, st, &"", false)


func _kt_log_push(semi: int) -> void:
	if _kt_log.size() < KT_LOG_N:
		_kt_log.append(semi)
		return
	_kt_log[_kt_log_head] = semi
	_kt_log_head = (_kt_log_head + 1) % KT_LOG_N


## 검증용: 최근 처치 똑딱 음(C6 기준 반음, 오래된 것부터, 강세는 뒤에 '!'). 예: "2,4,7,9,11,14,2!,4".
func kt_log_line(last_n: int = KT_LOG_N) -> String:
	var m: int = _kt_log.size()
	var out: PackedStringArray = PackedStringArray()
	var start: int = _kt_log_head if m >= KT_LOG_N else 0
	for k in m:
		if k < m - last_n:
			continue
		var v: int = _kt_log[(start + k) % m]
		out.append(("%d!" % (v - 100)) if v >= 100 else str(v))
	return ",".join(out)


## 검증 로그(HitFeedback 의 [juice] 줄에 붙는다). d* = 새 소리 id 를 찾았는가(Package H).
## hist = 가락 칸 D6/E6/G6/A6/B6/D7 별 횟수, wrap = D7→D6 강세 수, run_max = 한 연속(0.6초 창) 최장 음 수, held = 보이스가 차서 미룬 수.
func stats_line() -> String:
	return "kt plays=%d held=%d top=%d wrap=%d run_max=%d hist=%s last=[%s] mass_snd=%d ids[tick=%d mass=%d tal=%d vac=%d lvb=%d evb=%d]" % [
		stat_kt_plays, stat_kt_drop, stat_kt_top, stat_kt_wrap, stat_kt_run_max,
		"/".join(PackedStringArray(Array(stat_kt_hist).map(func(v: int) -> String: return str(v)))),
		kt_log_line(24), stat_mass_snd,
		1 if _d_ktick >= 0 else 0, 1 if _d_mass >= 0 else 0, 1 if _d_tal >= 0 else 0, 1 if _d_vac >= 0 else 0,
		1 if _d_lvb >= 0 else 0, 1 if _d_evb >= 0 else 0]


## M2-E 큰 무리 처치 '쿵'(Events.mass_kill(n, pos) 구독 — HitFeedback._mass_note 가 보낸다). 0.5초 안 두 번은 없음.
func mass_kill(pos: Vector2, n: int) -> void:
	var t: float = Audio.now()
	if t - _mass_snd_last < 0.5:
		return
	_mass_snd_last = t
	stat_mass_snd += 1
	var extra: float = minf(float(n - 15), 15.0) * 0.1
	if _d_mass >= 0:
		Audio.play_def(_d_mass, -1.0 + extra, 1.0, pos)
	elif _d_hanpa >= 0:
		Audio.play_def(_d_hanpa, 3.0 + extra, 0.6, pos, Audio.bank.named_stream(_d_hanpa, "__agg4"), &"", false)


## 중간보스 등장 스팅어. waves 가 예고 때 같은 스팅어를 music_cue 로 이미 울렸으면(8s 안) 생략.
func _on_midboss(_s: StringName) -> void:
	var d: int = Audio.def_of(&"stg_mboss_enter")
	if d >= 0 and Audio.now() - Audio._ext_t[d] < 8.0:
		return
	_snap_play(&"stg_mboss_enter", 0.0, true)


func _on_pullil(_h: int, _sp: StringName, pos: Vector2) -> void:
	var t: float = Audio.now()
	if t - _pullil_last < 0.06:
		return   # 같은 순간 다발 진입은 한 번(cap 6 과 별개로 기관총 방지)
	_pullil_last = t
	Audio.schedule(snap_delay(), _d_pullil, -2.0, 1.0, pos)


func _on_elite_spawned(_h: int, sp: StringName) -> void:
	_snap_play(StringName("sfx_" + _species_root(sp)), 0.0)


## 정예·중간보스·보스 패턴 예고: 피하라는 신호(비음정 '우웅-딱'). 예고 길이에 맞춰 '딱'이 발동 순간에 떨어지게 당긴다.
func _on_enemy_pattern(_h: int, _sp: StringName, _pat: StringName, pos: Vector2, tele: float) -> void:
	if tele <= 0.05:
		return
	var t: float = Audio.now()
	if t - _tele_last < 0.18:
		return
	_tele_last = t
	var d: int = Audio.def_of(&"sfx_trl_avatar_telegraph")
	if d >= 0:
		Audio.schedule(maxf(0.0, tele - 0.36), d, -3.0, 1.0, pos)


func _on_pickup(kind: StringName, _value: float, pos: Vector2) -> void:
	# M2-E 특수 픽업 사건음
	if kind == &"pick_byeoksa_bujeok":
		if _d_tal >= 0:
			Audio.play_def(_d_tal, 0.0, 1.0, Audio.NO_POS)
		else:
			if _d_gyeoldan >= 0:
				Audio.play_def(_d_gyeoldan, 1.0, 0.75, Audio.NO_POS, null, &"", false)
			if _d_hanpa >= 0:
				Audio.schedule(0.05, _d_hanpa, 2.0, 0.7, Audio.NO_POS, Audio.bank.named_stream(_d_hanpa, "__agg4"))
		return
	if kind == &"pick_chohon_bal":
		if _d_vac >= 0:
			Audio.play_def(_d_vac, -1.0, 1.0, Audio.NO_POS)
			return
		# 대신: 집음 소리 + 풍경 오름 5음(경토리 0..4, 0.1초 간격)
		var dc: int = Audio.def_of(&"sfx_pick_chohon_bal")
		if dc >= 0:
			Audio.play_def(dc, -2.0, 1.0, pos)
		if _d_pung >= 0:
			for k in 5:
				Audio.schedule(0.06 + 0.1 * float(k), _d_pung, -8.0 + float(k) * 0.5, _ladder_pitch(k), Audio.NO_POS)
		return
	# kind 는 KIND_IDS 그대로(pick_* · box_* · cur_*) → 정의 id: sfx_pick_* · sfx_box_* · cur_* 는 sfx_pick_*
	var sk: String = String(kind)
	var sid: String = "sfx_" + sk
	if sk.begins_with("cur_"):
		sid = "sfx_pick_" + sk.substr(4)
	var d: int = Audio.def_of(StringName(sid))
	if d < 0:
		d = Audio.def_of(StringName("sfx_pick_" + sk))   # 예전 규칙(호환)
	if d >= 0:
		Audio.play_def(d, -2.0, 1.0, pos)


func _on_xp(amount: float) -> void:
	_orb_n += 1
	_orb_amt += amount


func _on_player_damaged(amount: float, _src: StringName, _hp: float, _hpmax: float) -> void:
	if amount <= 0.0:
		_play(&"sfx_plr_hit_blocked")
		return
	_play(&"sfx_plr_hit")
	Audio.buses.duck(Buses.Duck.PLAYER_HIT)


func _on_player_died() -> void:
	_play(&"sfx_plr_death")
	Audio.schedule(0.35, Audio.def_of(&"stg_death"), 0.0)


# ─── 의식(해원·고리·신명·원귀) ────────────────────────────────────────────

func _on_gilbe_ready(closable: bool) -> void:
	if not closable:
		return
	var t: float = Audio.now()
	if t - _close_ready_last < 0.9:
		return
	_close_ready_last = t
	_play(&"sfx_sys_gilbe_close_ready", -3.0)


func _on_ring_closed(area: int, n: int, c: Vector2) -> void:
	var d: int = Audio.def_of(&"sfx_sys_gildakkeum")
	var s: AudioStream = null
	if area >= 80:
		s = Audio.bank.named_stream(d, "__l")
	elif area >= 30:
		s = Audio.bank.named_stream(d, "__m")
	Audio.play_def(d, 0.0, 1.0, Audio.NO_POS, s)
	Audio.buses.duck(Buses.Duck.GILDAKKEUM)
	if n > 0:
		_waterfall(c, n)
	if area >= _md_area and _d_doryang >= 0:
		Audio.schedule(0.35, _d_doryang, -3.0, 1.0, c)   # 오방 만다라 도량(ring_closure 와 같은 면적 기준) — 길닦음 '덩' 뒤


## 방울 폭포: i = 9 → 0 하행 아르페지오(45ms 간격), n ≥ 10 이면 0.5s 뒤 한 번 더(−4dB) + 풍경 세 겹.
func _waterfall(c: Vector2, n: int) -> void:
	var passes: int = 2 if n >= 10 else 1
	var notes: int = clampi(4 + n, 5, 10)
	for ps in passes:
		for k in notes:
			var i: int = notes - 1 - k
			var oct1: bool = i >= 5
			var stream: AudioStream = _hw_oct1 if (oct1 and _hw_oct1 != null) else null
			var pitch: float = _ladder_pitch(i) if (oct1 and _hw_oct1 != null) else pow(2.0, float(tori[i % 5] + (12 if i >= 5 else 0)) / 12.0)
			Audio.schedule(0.06 + float(ps) * 0.5 + float(k) * 0.045, _d_haewon, -6.0 - 4.0 * float(ps) - 0.4 * float(k), pitch, c, stream)
	for k in 3:
		Audio.schedule(0.10 + float(k) * 0.16, _d_pung, -5.0 - 2.0 * float(k), _ladder_pitch(4 - k * 2), c)


func _on_daehaewon(_bound: int, _mult: float, c: Vector2, count: int) -> void:
	var d: int = Audio.def_of(&"sfx_sys_gildakkeum")
	Audio.play_def(d, 2.0, 0.94, Audio.NO_POS, Audio.bank.named_stream(d, "__l"))
	Audio.buses.duck(Buses.Duck.GILDAKKEUM)
	_waterfall(c, maxi(count, 10))


func _on_boss_resolved(_h: int, kind: StringName, _n: float) -> void:
	if _dr_down:
		return   # 흑룡: 처치 연출이 끝난 뒤 바로 결과 화면 — 매듭 풀림 소리를 겹치지 않는다
	if kind == K.KIND_HAEWON:
		_play(&"sfx_boss_knot_untie")
		Audio.schedule(0.4, _d_haewon_elite, 2.0)
	else:
		Audio.play_def(_d_hanpa, 3.0, 0.7, Audio.NO_POS, Audio.bank.named_stream(_d_hanpa, "__agg4"))


func _on_settlement(route: StringName, _p: Dictionary) -> void:
	if route == &"saja_bow":
		_snap_play(&"sfx_chaser_saja_eup", 0.0)


## 정산 진행: 건마다 오는 신호를 0.25s 에 한 번만 — 천도 방울을 토리 사다리로 한 칸씩 올린다.
func _on_settlement_progress(_r: StringName, done: int, _total: int, _p: float) -> void:
	var t: float = Audio.now()
	if t - _settle_last < 0.25:
		return
	_settle_last = t
	_play(&"sfx_sys_cheondo", -4.0, _ladder_pitch(maxi(done, 0) % 5))


func _on_wongwi(threshold: int) -> void:
	var id: StringName = &"sfx_sys_wongwi_rise"
	if threshold >= 75:
		id = &"sfx_sys_wongwi_rise__75"
	elif threshold >= 50:
		id = &"sfx_sys_wongwi_rise__50"
	_play(id)
	Audio.buses.duck(Buses.Duck.WONGWI)


func _on_sinmyeong(v: float) -> void:
	# 25/50/75% 를 위로 넘을 때 장구 '기덕'(만충은 아래 sinmyeong_full 이 맡는다)
	if _d_tick >= 0 and v > _sm_prev and v < 0.999:
		var mark: int = 0
		for q: int in [75, 50, 25]:
			if _sm_prev < float(q) / 100.0 and v >= float(q) / 100.0:
				mark = q
				break
		if mark > 0:
			_snap_play(&"sfx_sys_sinmyeong_tick" if mark == 25 else StringName("sfx_sys_sinmyeong_tick__%d" % mark), -4.0)
	_sm_prev = v
	if v >= 0.999 and not _sinmyeong_full:
		_sinmyeong_full = true
		_snap_play(&"sfx_sys_sinmyeong_full", 0.0, true)
	elif v < 0.9:
		_sinmyeong_full = false


# ─── 시련 ────────────────────────────────────────────────────────────────

func _on_trial_start(_slot: int, _deity: StringName) -> void:
	_gauge_w = 0
	_gauge_g = 0
	_trial_t0 = Audio.now()
	_trial_warned = 0
	# 제한 시간은 시험마다 다르다(스테이지 시험 45초) — 감독이 정한 값을 읽는다
	var td: Node = trial_node()
	_trial_len = float(td.get(&"trial_dur_cur")) if td != null else Data.num("combat_core", "trial.duration_sec", 30.0)
	_play(&"sfx_trl_sinjangdae")   # 원 진입·확정 링·미소는 deities(trial_director)가 제 박자에 직접 울린다


func _on_trial_gauge(_slot: int, wieom: float, gaho: float) -> void:
	var w: int = int(floor(wieom * 10.0 + 1e-4))
	var g: int = int(floor(gaho * 10.0 + 1e-4))
	if w > _gauge_w:
		_gauge_w = w
		_snap_play_pitch(&"sfx_trl_wieom_step", -3.0, _ladder_pitch(mini(w - 1, 9)) * (2.0 if w > 5 else 1.0))
	if g > _gauge_g:
		_gauge_g = g
		_snap_play_pitch(&"sfx_trl_gaho_step", -3.0, _ladder_pitch(mini(g - 1, 9)) * (2.0 if g > 5 else 1.0))


func _snap_play_pitch(id: StringName, vol: float, pitch: float) -> void:
	var d: int = Audio.def_of(id)
	if d < 0:
		return
	var delay: float = snap_delay()
	if Audio.router_claim(d, delay):
		Audio.schedule(delay, d, vol, clampf(pitch, 0.5, 2.0))


func _on_trial_end(_slot: int, deity: StringName, winner: StringName) -> void:
	_trial_t0 = -1.0
	if winner == &"none":
		_play(&"sfx_trl_avatar_smile", -2.0)
		return
	var short: String = String(deity).trim_prefix("deity_")
	_snap_play(StringName("sfx_trl_bingui__" + short), 0.0, true)
	Audio.buses.duck(Buses.Duck.BINGUI)


func _on_pause_changed(paused: bool, reason: StringName) -> void:
	if reason == &"menu":
		_play(&"sfx_ui_pause_in" if paused else &"sfx_ui_pause_out")


# ─── 프레임 끝 정리(해원 화음·구슬·시련 경고) ─────────────────────────────

func flush(now: float) -> void:
	var fdt: float = clampf(now - _flush_last, 0.0, 0.1) if _flush_last >= 0.0 else 0.0
	_flush_last = now
	if Game.run_active and not Game.is_sim_paused():
		_tick_steps(fdt)
		if now >= _giun_next:
			_giun_next = now + 0.25
			_tick_giun()
		_tick_task()
	if _xf_d >= 0:
		_play_xf()
	if _hw_n > 0:
		_flush_haewon(now)
	if _orb_n > 0 and now - _orb_play_last >= 0.05:
		_flush_orbs(now)
	if _kt_n > 0 and now - _kt_last >= KT_GAP:
		_flush_kill_tick(now)
	if _trial_t0 > 0.0 and Game.run_active and not Game.is_sim_paused():
		# 남은 시간은 감독의 시뮬 시계(t_left)를 따른다 — 실시간으로 세면 수업 멈춤·배속에서 어긋난다
		var td2: Node = trial_node()
		var left: float = float(td2.get(&"t_left")) if td2 != null else _trial_len - (now - _trial_t0)
		if left <= 10.0 and left > 0.0 and _trial_warned < 10:
			var k: int = int(10.0 - left)
			if k >= _trial_warned:
				_trial_warned = k + 1
				_play(&"sfx_trl_timeout_warn", -6.0 + float(k) * 0.4)


func _flush_haewon(now: float) -> void:
	var n: int = _hw_n
	var pos: Vector2 = Vector2(_hw_x / n, _hw_y / n)
	_hw_n = 0
	_hw_x = 0.0
	_hw_y = 0.0
	if now - _hw_last > HW_RESET:
		_hw_c = -1
	_hw_last = now
	var delay: float = 0.0 if now - _hw_play_last > 0.1 else snap_delay()
	_hw_play_last = now + delay
	var play_n: int = mini(n, SAME_FRAME_CAP)
	var extra_db: float = minf(1.5 * float(n - play_n), 6.0)
	for k in play_n:
		_hw_c += 1
		var c: int = _hw_c
		var i: int = c if c <= 9 else (8 if (c % 2) == 0 else 9)   # 9 도달 후 8·9 떠는목
		var oct1: bool = i >= 5 and _hw_oct1 != null
		var stream: AudioStream = _hw_oct1 if oct1 else null
		var pitch: float = _ladder_pitch(i) if oct1 else pow(2.0, float(tori[i % 5] + (12 if i >= 5 else 0)) / 12.0)
		var vol: float = -2.0 - 2.0 * float(play_n - 1 - k) + (extra_db if k == play_n - 1 else 0.0)
		Audio.schedule(delay, _d_haewon, vol, pitch, pos, stream)
	# 풍경: 같은 사다리 음을 한 옥타브 위 바람종으로 한 겹 — 해원이 몰릴수록 맑게 번진다
	if _d_pung >= 0 and now - _pung_last >= 0.22:
		_pung_last = now
		var top: int = _hw_c if _hw_c <= 9 else 9
		Audio.schedule(delay + 0.03, _d_pung, -9.0 + minf(float(n), 6.0) * 0.6, _ladder_pitch(top), pos)


func _flush_orbs(now: float) -> void:
	var n: int = _orb_n
	_orb_n = 0
	_orb_amt = 0.0
	_orb_play_last = now
	if now - _orb_last > ORB_RESET:
		_orb_c = -1
	_orb_last = now
	_orb_c = mini(_orb_c + 1, 9)
	var s: AudioStream = null
	if n >= 6 and _orb_l != null:
		s = _orb_l
	elif n >= 2 and _orb_m != null:
		s = _orb_m
	Audio.play_def(_d_orb, -8.0 + minf(float(n - 1), 4.0) * 0.75, _ladder_pitch(_orb_c), Audio.NO_POS, s)


# ─── 무음 27종 연결(2026-11-24) ─────────────────────────────────────────

## 발소리: 이동 거리 누적 → 한 걸음(34px)마다 1테이크. 배경 질감(−10dB, 정의 반음·볼륨 랜덤).
func _tick_steps(dt: float) -> void:
	if _d_step < 0 or Game.player == null or dt <= 0.0:
		return
	var v: Variant = Game.player.get("vel")
	if not (v is Vector2):
		return
	var sp: float = (v as Vector2).length()
	if sp < STEP_MIN_SPEED:
		_step_acc = minf(_step_acc, STEP_STRIDE_PX * 0.6)   # 멈췄다 출발하면 첫 걸음이 곧 난다
		return
	_step_acc += sp * dt
	if _step_acc >= STEP_STRIDE_PX:
		_step_acc -= STEP_STRIDE_PX
		Audio.play_def(_d_step, -10.0)


## 굿판의 기운(넋 비율 N) 50% 경계 통과: 넋쪽 = 맑은 방울 한 점, 살쪽 = 낮은 바람. 처치 20 전에는 판정하지 않는다(초반 출렁임).
func _tick_giun() -> void:
	if _d_giun < 0 or Game.kills_toechi + Game.kills_haewon < 20:
		return
	var em: Object = Game.enemies
	if em == null or not em.has_method("n_ratio"):
		return
	var r: float = float(em.call("n_ratio"))
	var side: int = _giun_side
	if r >= 0.53:
		side = 1
	elif r <= 0.47:
		side = -1
	if side == _giun_side:
		return
	var first: bool = _giun_side == 0
	_giun_side = side
	if first:
		return
	_snap_play(&"sfx_sys_giun_cross" if side > 0 else &"sfx_sys_giun_cross__sal", -6.0)


## 적 기척: 일반 잡귀 종이 이번 판 처음 나오면 한 번 또렷하게(무엇이 왔는지 소리로 안다), 그 뒤로는 종당 6s·전체 1.5s 간격으로 옅게.
func _on_enemy_spawned(_h: int, sp: StringName, tier: StringName) -> void:
	if tier != K.TIER_COMMON or not Game.run_active:
		return
	var root: String = _species_root(sp)
	var t: float = Audio.now()
	var first: bool = not _enm_seen.has(root)
	if not first and (t - float(_enm_seen[root]) < ENM_SPECIES_GAP or t - _enm_last < ENM_GLOBAL_GAP):
		return
	var d: int = Audio.def_of(StringName("sfx_" + root))
	_enm_seen[root] = t
	if d < 0 or Audio.bank.bus[d] != &"SfxEnemy":
		return
	_enm_last = t
	Audio.play_def(d, -4.0 if first else -12.0)


## 뒷전 공물상 차림(맵 전역 1회): 놋그릇·제기 군집 + 잡귀 발 사락.
func _on_wave_event(id: StringName, _p: Dictionary) -> void:
	if _gongmul_done or not (id == &"geori_dwitjeon" or id == &"evt_sangcharim"):
		return
	_gongmul_done = true
	_snap_play(&"sfx_evt_gongmulsang", -2.0)


## run/Systems/TrialDirector(없으면 null). ambience 의 거점 유지 루프도 이것을 쓴다.
func trial_node() -> Node:
	if _td == null or not is_instance_valid(_td):
		_td = Game.run_root.get_node_or_null(^"Systems/TrialDirector") if Game.run_root != null else null
	return _td


func gaho_steps() -> int:
	return _gauge_g


## 시련 과제(deities trial_task.last_event)를 읽어 과제 소리: 별 = 꽹과리 토리 상행, 오방기 = '쿵' 토리 5음, 넋 도착 = 물방울·방울.
func _tick_task() -> void:
	if _trial_t0 <= 0.0:
		return
	if trial_node() == null:
		return
	var task: Variant = _td.get("task")
	if not (task is Object):
		return
	var tk: Object = task
	var et: float = float(tk.get("last_event_t"))
	if et == _task_ev_t:
		return
	_task_ev_t = et
	match StringName(tk.get("last_event")):
		&"star", &"round":   # 7번째 별은 같은 틱에 round 가 덮어쓴다 → 맨 윗음
			var i: int = 6 if StringName(tk.get("last_event")) == &"round" else maxi(0, int(tk.get("star_next")) - 1) % 7   # 7별 = 토리 상행 7음(0.75배에서 시작해 2배 상한 안)
			var semi: int = tori[i % 5] + (12 if i >= 5 else 0)
			_snap_play_pitch(&"sfx_trl_grm_connect_star", -4.0, 0.75 * pow(2.0, float(semi) / 12.0))
		&"flag":
			_snap_play_pitch(&"sfx_trl_grm_install", -3.0, _ladder_pitch(_task_flag_i))
			_task_flag_i += 1
		&"deliver", &"gate":
			_snap_play(&"sfx_trl_grm_escort_arrive", -3.0)
