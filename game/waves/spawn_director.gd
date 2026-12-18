class_name SpawnDirector
extends Node
## 스폰 디렉터 + 굿판 타임라인(스테이지 1 = 10:00 판 + 흑룡, docs/redesign/03). 소유: waves. 데이터: waves_stage1.json (+ spawn_tables.json 공통 규칙,
## combat_core.json run_end 정산 흐름). 시뮬(L2): run.gd 틱 6 에서 sim_step. 연출은 자식 WavePresenter(L3)가 Events 로 받는다.
##
## 흐름(08 7장·8.8):
##   RUN        분당 공급(target/floor/주기, 창 배율 시련·중간보스·합일, 살기 연속식, 첫 등장 게이트)
##              + 이벤트(예고 wave_warn → 발동 wave_event): 풀릴 기색 시범, 떼몰이, 창귀 행렬, 에워싸기, 상차림(뒷전)
##              + 정예 예약표(시련 창·중간보스 연기, 살기 추가 정예) + 10:00 중간보스(90초 제한)
##              + scripted(첫 무리·고리 가이드·합일·마지막 행렬·작두 강림) + lighting(ambient_changed)
##              + 18:35 작두 강림 40초(박마다 충격파, 정기 낮을수록 강함) + 19:15 뒷전 공물상 7 · 대해원
##              (위 시각들은 옛 20분 판. 스테이지 1 = 10:00 흑룡 판: 5:00 강철이 · 전조 · 9:30 도망 · 9:45 정리 — waves_stage1.json)
##   PRE_CLEAR  19:55 스폰 정지, 19:58 퇴송(풀릴 기색 = 해원, 나머지 = 물러남 + 구슬 50%)
##   SILENCE    보스 시각(스테이지 1 = 10:00) 정적 2초(금줄 굿청 형성) → BOSS 흑룡(enemies/dragon_boss.gd, 정산 없음)
##              — 옛 보스 역려(--boss-id 시험 판)는 진입 순간 넋 비율 N 으로 한형/살형
##   RESOLVED   보스 해결 → 손님 배송 2초 → SETTLE
##   SETTLE     N_final = N ± 0.10 ≥ 0.50 → 사자의 읍 / 미만 → 살 거둠(덩어리 3 × 30초, 원귀 저지) / 23:00 미해결 → 굿판 닫힘
##   DONE       Events.stage_finished(result) → core(run.gd) 가 Game.end_run(result.victory, result) → Events.run_ended
##
## 적 진형 이동(떼몰이 직진·에워싸기 수축·뒷전 공물 유인)은 EnemyManager.spawn opts 로 요청만 한다
## (march_dir/march_speed_u/march_sec, march_target/march_stop_u, event). 지원 전에는 일반 추적 AI 로 다가온다.
##
## ★ 재설계 M3-I(docs/redesign/03, 2026-12-10): 스테이지 1 = 10분 + 보스. 모든 시각은 waves_stage1 데이터(아래 기본값은 대체값,
##   duration_sec 에서 끌어낸다). 새 키: pickups_timed[](벽사 부적·초혼발) · omens[](용의 전조 → Events.omen + wave_event &"omen")
##   · banners[](→ Events.stage_banner) · hud_marks[](HUD 가 직접 읽음) · elites[].kind "chest_ghost"(빛나는 상자 귀신 → 처치 시 상자)
##   · midboss.han_mult · director.spawn_ring.mode "view_rect"(화면 가장자리 바로 밖에서 스폰).
##   9:30 omen flee_all = 정기 스폰 정지 + 모든 귀신 도망(EnemyManager.flee_all), 9:45 pre_clear = 남은 귀신 → 넋 구슬 → 전부 흡수.

const Formations := preload("res://waves/wave_formations.gd")
const HzScript := preload("res://enemies/enemy_hazards.gd")
const PresenterScript := preload("res://waves/wave_presenter.gd")
const SkyStageScript := preload("res://run/sky_stage.gd")        # 하늘 무대(기획 2026-12 3단계)
const SkyDragonScript := preload("res://enemies/sky_dragon.gd")  # 검은 청룡 시뮬
const GyeolgyeScript := preload("res://run/gyeolgye.gd")   # 결계(!귀신, 기획 2026-12 2단계)

enum Phase { RUN, PRE_CLEAR, SILENCE, BOSS, RESOLVED, SETTLE, DONE }
enum TrialSt { NONE, WARN, ACTIVE, POST }

const BUF_N: int = 2560

var enabled: bool = true
var phase: int = Phase.RUN

# ── 공통 규칙(director)
var cap_alive: int = 400
var event_cap_bonus: int = 80
var refill_per_tick: int = 12
var floor_ratio: float = 0.5
var stage_density: float = 1.0
var r_min: float = 12.5 * 32.0
var r_max: float = 15.0 * 32.0
var front_cone: float = deg_to_rad(60.0)
var w_front: float = 0.5
var w_side: float = 0.35
var idle_uniform_after: float = 2.0
var salgi_spawn_per_point: float = 0.005
var salgi_elite_per_point: float = 0.005
var salgi_han_per_point: float = 0.002
var wm_trial_warn: float = 0.8
var wm_trial: float = 0.6
var wm_post: float = 0.7
var wm_post_sec: float = 15.0
var wm_post_ramp: float = 10.0
var wm_midboss: float = 0.5
var elite_trial_excl: float = 10.0

# ── 분 표(컴파일): {min_alive, interval, batch, ids, w, gate, windows:[{from,to,min_alive,interval,batch,ids,w,gate}]}
var _minutes: Array[Dictionary] = []
var _first_appear: Dictionary = {}
var _boss_adds: Dictionary = {}

# 현재 공급 상태(틱마다 바뀌지 않으면 그대로)
var _cur_key: int = -999
var _cur_ids: Array[StringName] = []
var _cur_w: PackedFloat32Array = PackedFloat32Array()
var _cur_gate: PackedFloat32Array = PackedFloat32Array()
var _cur_min_alive: int = 12
var _cur_interval: float = 2.0
var _cur_batch: int = 1
var _interval_left: float = 0.0
var _minute: int = -1
var _started: bool = false
var _idle_t: float = 0.0
var _opts_common: Dictionary = {"han_mult": 1.0}

# ── 시련 창(Events)
var _trial_st: int = TrialSt.NONE
var _trial_t: float = 0.0
var _hapil_stop_until: float = -1.0
var window_mult: float = 1.0                 # 읽기 전용(HUD/디버그)

# ── 이벤트·정예·scripted·조명
var _events: Array[Dictionary] = []          # {t, id, params, cond, st(0 대기,1 예고,2 발동), warn, geo}
var _elites: Array[Dictionary] = []          # {t, id, count, placement, defer_trial, defer_mb, st, ang, extra...}
var _scripted: Array[Dictionary] = []
var _scr_idx: int = 0
var _lighting: Array[Dictionary] = []
var _light_idx: int = 0
var _signatures: PackedFloat32Array = PackedFloat32Array()
var _sig_window: float = 2.0
var _tele: Dictionary = {}
var _rt: Dictionary = {}

# ── 중간보스
var _mb_time: float = 300.0                  # 대체값(midboss.time_sec)
var _mb_limit: float = 90.0
var _mb_state: int = 0                       # 0 대기 1 예고 2 생존 3 끝
var _mb_h: int = -1
var _mb_species: StringName = &""
var _mb_ang: float = 0.0
var _mb_post_until: float = -1.0
var _mb_post_mult: float = 0.7
var sky_stage: SkyStageScript = null         # 하늘 무대 그림(자식). 10:00 에 켠다
var sky_dragon: SkyDragonScript = null       # 검은 청룡(EnemyManager "Bigs/Dragon"). 보스전 동안만
var _sky_id: StringName = &"boss_cheongryong"
var _sky_won: bool = false
var gyeolgye: GyeolgyeScript = null          # 결계 노드(자식). 5:00 !귀신과 함께 열리고 쓰러뜨리면 닫힌다

# ── 작두 강림(18:35)
var jakdu_active: bool = false
var _jk_start: float = 1115.0
var _jk_end: float = 1155.0
var _jk_beat_pending: bool = false
var _jk_beat_idx: int = 0
var jakdu_pulses: int = 0

# ── 뒷전(19:15) — 읽기 전용(WavePresenter)
var dw_active: bool = false
var dw_pos: PackedVector2Array = PackedVector2Array()
var dw_serv: PackedInt32Array = PackedInt32Array()
var dw_radius: float = 96.0
var dw_count: int = 0
var dw_t0: float = 0.0
var _dw_drain_left: float = 0.0

# ── 보스·정산 — 읽기 전용(WavePresenter)
var pre_clear_t: float = 585.0               # 대체값 — _load 가 boss.pre_clear_sec 으로 덮는다
var _spawn_stop_t: float = 570.0
var boss_time: float = 600.0
var _silence_sec: float = 2.0
var boss_h: int = -1
var boss_species: StringName = &"boss_yeokryeo"
var boss_form: StringName = &""
var boss_kind: StringName = &""
var arena_center: Vector2 = Vector2.ZERO
var arena_r: float = 11.0 * 32.0
var _arena_slowed: bool = false
var _forced_saja_t: float = 810.0
var n_at_boss: float = 0.5
var n_final: float = 0.5
var route: StringName = &""
var settle_t: float = 0.0
var _phase_t: float = 0.0
var lumps: PackedVector2Array = PackedVector2Array()
var lump_idx: int = 0
var lump_t: float = 0.0
var _lump_wongwi: PackedInt32Array = PackedInt32Array()
var lumps_done: int = 0
var wongwi_done: int = 0
var _prog_emit_left: float = 0.0
var _fallback_clear_at: float = -1.0
var saja_h: int = -1                         # enemies 가 저승사자 개체를 만들었으면 그 핸들
var _saja_done_at: float = -1.0              # 개체 저승사자가 정산 완료 신호를 낸 settle_t
var _result: Dictionary = {}

# ── 넋 비율 N(캐논 3.2.6a): 가중 해원 / (가중 해원 + 가중 퇴치)
var _nw_toechi: float = 0.0
var _toechi_by_sp: Dictionary = {}

var _buf: PackedInt32Array = PackedInt32Array()
var presenter: Node = null

# ── 자동 테스트 훅
var _dbg_n: float = -1.0                     # --waves-n=<0..1>: 넋 비율 강제(정산 경로 검증)
var _dbg_resolve: StringName = &""           # --waves-boss-resolve=haewon|toechi: 보스 등장 뒤 강제 해결
var _dbg_resolve_after: float = 6.0          # --waves-boss-resolve-after=<초>
var _dbg_respawn_after: float = -1.0         # --dragon-respawn-after=<초>(--autotest): 용 싸움 중 머리를 한 번 더 스폰(두 번째 머리 떼어 내기 검사, 재설계 M4 반복 2 B)
var _dbg_respawn_chk: float = -1.0           # 다시 스폰한 뒤 이 _phase_t 에 부위 수·노드 이름 검사 줄

# ── 첫 굿판 보조(waves_stage1.first_run_assist, onboarding first_gutpan_assist 의 값싼 부분)
var assist: bool = false                     # 읽기 전용: 이번 런에 보조가 켜졌나
var assist_no_wongwi: bool = false           # 읽기 전용: haewon 원귀 회귀를 끄라는 뜻(haewon 이 본다)
var _assist_until: float = 0.0
var _assist_mult: float = 1.0
var _assist_ramp_until: float = 0.0          # until_sec 이후 이 시각까지 _assist_mult → 1.0 선형 회복(첫 판 끝 절벽 방지)
var _first_run: bool = false
# 단계별 해금(design/19 §3, 처음 두 판 = 보조 판): 흰 무기(방울)를 받기 전엔 흰 테두리(풀릴 기색)를 내지 않고, 새 힘 고르기는 0:40 부터
var _jeomji_gate_until: float = -1.0
var _giun_hint_t: float = -1.0               # 이 시각 이후 hint_requested(&"giun") 한 번(ui 길잡이가 중복을 거른다)

# ── 재설계 M3-I: 10분 스테이지 1 시간표(waves_stage1)
var duration_sec: float = 600.0              # 읽기 전용(HUD 진행 바 등)
var _view_spawn: bool = false                # director.spawn_ring.mode == "view_rect": 화면 가장자리 바로 밖에서 스폰
var _view_hx: float = 10.0 * 32.0
var _view_hy: float = 5.625 * 32.0
var _view_m0: float = 1.0 * 32.0
var _view_m1: float = 2.5 * 32.0
var _omens: Array[Dictionary] = []           # {t, kind, params, st(0 대기, 2 끝), after_mb}
var _omen_q: Array[Dictionary] = []          # 이어지는 전조(불씨 2번째 비 등) — 처리 중 추가분
var _pk_timed: Array[Dictionary] = []        # {t, kind, where, dist_u, st}
var _banners: Array[Dictionary] = []         # {t, title, sub, style, sec, st}
var _chest: Array[Dictionary] = []           # 빛나는 상자 귀신 {h, sub}
var _mb_end_t: float = -1.0                  # 중간보스가 끝난(처치·이탈) 시각
var _mb_han_mult: float = 1.0
var _shadow: Dictionary = {}                 # 진행 중 용 그림자 {o, dir, spd, dur, t0, hw, body, lead, sc_sec, sc_sp}
var _shadow_acc: float = 0.0
var flee_t: float = -1.0                     # 읽기 전용: 9:30 모두 도망 시각(-1 = 아직)
var _vacuum_at: float = -1.0                 # 화면 정리 뒤 구슬 전부 흡수 시각
var _jk_on: bool = true
var _dw_on: bool = true
# 자동 테스트 기록(--autotest 만, 시뮬 무관): 분마다 화면 안 적 수(무당 기준 화면 직사각형)·받은 피해 출처·최저 정기
var _at_scr_acc: float = 0.0
# M4 흑룡(L, docs/redesign/05 §7.6): 처치 → 연출 → 마침. boss.dragon 이 있으면 정산을 건너뛴다.
var _dragon_id: StringName = &"boss_heukryong"
var _dragon_skip_settle: bool = true
var _dragon_route: StringName = &"dragon_ascend"
var _dragon_end: bool = false                 # 용 HP 0(dragon_died) → RESOLVED 에서 연출 끝을 기다림
var _dragon_seq_done: bool = false            # Events.dragon_sequence_done 받음(로그 전용 — 마침은 박 시계 _dragon_total 로만)
var _dragon_seq_bt: float = -1.0              # 그 신호를 받은 박 초(로그 전용)
var _dragon_total: float = 7.4                # 박 시계 초(boss_heukryong.death.total_beats): 처치 → 판 마침(결정론, 재설계 M4 반복 2 B)
var _dragon_safety: float = 10.0              # 박 시계 초(boss_heukryong.death.safety_timeout)
var _dragon_pull: float = 0.8 * 32.0          # 굿청 밖 안쪽 당김 px/s
var _dragon_out_mult: float = 0.5
var _boss_music_cue: String = ""
var _at_scr: PackedInt32Array = PackedInt32Array()
var _at_dmg: Dictionary = {}
var _at_hits: int = 0
var _at_hp_min: float = 1.0e9
var _at_next: float = 60.0


func _ready() -> void:
	_buf.resize(BUF_N)
	if Game.autotest:
		_q_set(DebugTools.arg("q-set"))
	_init_assist()
	_load()
	gyeolgye = GyeolgyeScript.new()
	gyeolgye.name = "Gyeolgye"
	add_child(gyeolgye)
	Game.gyeolgye = gyeolgye
	sky_stage = SkyStageScript.new()
	sky_stage.name = "SkyStage"
	add_child(sky_stage)
	Game.sky_stage = sky_stage
	if OS.is_debug_build():
		_lint_banned_words()
	Events.geori_changed.connect(_on_geori)
	Events.trial_warn.connect(func(_s: int, _d: StringName, _in: float) -> void: _set_trial(TrialSt.WARN))
	Events.trial_start.connect(func(_s: int, _d: StringName) -> void: _set_trial(TrialSt.ACTIVE))
	Events.trial_end.connect(func(_s: int, _d: StringName, _w: StringName) -> void: _set_trial(TrialSt.POST))
	Events.trial_phase_changed.connect(_on_trial_phase)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.beat.connect(_on_beat)
	Events.settlement_progress.connect(_on_settlement_progress)
	Events.dragon_died.connect(_on_dragon_died)
	Events.dragon_sequence_done.connect(_on_dragon_seq_done)
	if Game.autotest:
		var dn: String = DebugTools.arg("waves-n")
		if dn != "":
			_dbg_n = clampf(float(dn), 0.0, 1.0)
		_dbg_resolve = StringName(DebugTools.arg("waves-boss-resolve"))
		var da: String = DebugTools.arg("waves-boss-resolve-after")
		if da != "":
			_dbg_resolve_after = float(da)
		var dra: String = DebugTools.arg("dragon-respawn-after")
		if dra != "":
			_dbg_respawn_after = float(dra)
		Events.player_damaged.connect(_at_on_damaged)
	presenter = PresenterScript.new()
	presenter.name = "WavePresenter"
	presenter.set("director", self)
	add_child(presenter)


# ─── 데이터 ────────────────────────────────────────────────────────────

## 검사 전용(--autotest, 재설계 M5 Q 균형 실험): --q-set="<표>:<점 경로>=<JSON 값>[;...]" — 판이 시작되기 전에 메모리의 Data 표
## 값만 바꾼다(파일은 그대로). 경로 마디가 '#<id>' 면 배열에서 id 가 같은 항목. 예:
##   --q-set="boss_heukryong:pacing.gap_sec_by_phase=[1.2,1.0,0.8];waves_stage1:midboss.han_mult=0.08"
## 용·중간보스처럼 스폰·매 틱에 데이터를 읽는 곳에만 듣는다(EnemyManager 가 _ready 에 읽어 둔 종 반지름 등은 그대로). 같은 인자면 같은 판.
func _q_set(spec: String) -> void:
	if spec == "":
		return
	for item: String in spec.split(";", false):
		var c: int = item.find(":")
		var e: int = item.find("=")
		if c <= 0 or e <= c + 1:
			push_warning("[waves] q-set 형식 오류: %s" % item)
			continue
		var path: PackedStringArray = item.substr(c + 1, e - c - 1).split(".", false)
		var val: Variant = JSON.parse_string(item.substr(e + 1))
		var cur: Variant = Data.tables.get(item.substr(0, c), null)
		for k in path.size():
			var part: String = path[k]
			var last: bool = k == path.size() - 1
			if cur is Array and part.begins_with("#"):
				var found: int = -1
				for j in (cur as Array).size():
					if (cur as Array)[j] is Dictionary and String(((cur as Array)[j] as Dictionary).get("id", "")) == part.substr(1):
						found = j
						break
				part = str(found)
			if last:
				if cur is Dictionary:
					(cur as Dictionary)[part] = val
				elif cur is Array and part.is_valid_int() and int(part) >= 0 and int(part) < (cur as Array).size():
					(cur as Array)[int(part)] = val
				else:
					push_warning("[waves] q-set 경로 없음: %s" % item)
			elif cur is Dictionary:
				cur = (cur as Dictionary).get(part, null)
			elif cur is Array and part.is_valid_int() and int(part) >= 0 and int(part) < (cur as Array).size():
				cur = (cur as Array)[int(part)]
			else:
				cur = null
		print("[waves] q-set %s" % item)


func _load() -> void:
	var W: String = "waves_stage1"
	cap_alive = int(Data.num(W, "director.cap_alive", 400))
	event_cap_bonus = int(Data.num(W, "director.event_cap_bonus", 80))
	refill_per_tick = int(Data.num(W, "director.refill_per_tick", 12))
	floor_ratio = Data.num(W, "director.floor_ratio", 0.5)
	stage_density = Data.num(W, "multipliers.stage_density", 1.0)
	r_min = Data.num(W, "director.spawn_ring.r_min", 12.5) * K.UNIT_PX
	r_max = Data.num(W, "director.spawn_ring.r_max", 15.0) * K.UNIT_PX
	_view_spawn = String(Data.get_value(W, "director.spawn_ring.mode", "ring")) == "view_rect"
	var vh: Variant = Data.get_value(W, "director.spawn_ring.view_half_u", [10.0, 5.625])
	if vh is Array and (vh as Array).size() >= 2:
		_view_hx = float(vh[0]) * K.UNIT_PX
		_view_hy = float(vh[1]) * K.UNIT_PX
	var vm: Variant = Data.get_value(W, "director.spawn_ring.view_margin_u", [1.0, 2.5])
	if vm is Array and (vm as Array).size() >= 2:
		_view_m0 = float(vm[0]) * K.UNIT_PX
		_view_m1 = maxf(float(vm[1]) * K.UNIT_PX, _view_m0)
	front_cone = deg_to_rad(Data.num(W, "director.spawn_ring.dir_weights.front_cone_deg", 60.0))
	w_front = Data.num(W, "director.spawn_ring.dir_weights.front", 0.5)
	w_side = Data.num(W, "director.spawn_ring.dir_weights.side", 0.35)
	idle_uniform_after = Data.num(W, "director.spawn_ring.idle_uniform_after_sec", 2.0)
	salgi_spawn_per_point = Data.num(W, "director.salgi_continuous.spawn_per_point", 0.005)
	salgi_elite_per_point = Data.num(W, "director.salgi_continuous.elite_chance_per_point", 0.005)
	salgi_han_per_point = Data.num(W, "director.salgi_continuous.han_per_point", 0.002)
	wm_trial_warn = Data.num(W, "director.window_mult.trial_warn", 0.8)
	wm_trial = Data.num(W, "director.window_mult.trial", 0.6)
	wm_post = Data.num(W, "director.window_mult.post_trial", 0.7)
	wm_post_sec = Data.num(W, "director.window_mult.post_trial_sec", 15.0)
	wm_post_ramp = Data.num(W, "director.window_mult.post_trial_ramp_sec", 10.0)
	wm_midboss = Data.num(W, "director.window_mult.midboss", 0.5)
	elite_trial_excl = Data.num(W, "director.elite_trial_exclusion_sec", 10.0)
	_first_appear = Data.get_value(W, "first_appear_sec", {})
	_tele = Data.get_value(W, "telegraph", {})
	_rt = Data.get_value(W, "runtime", {})
	# 분 표 컴파일
	_minutes.clear()
	for mv: Variant in Data.get_value(W, "minutes", []):
		if not (mv is Dictionary):
			continue
		var m: Dictionary = mv
		var e: Dictionary = _compile_pool(m.get("pool", []))
		e["min_alive"] = int(m.get("min_alive", 20))
		e["interval"] = float(m.get("interval_sec", 1.0))
		e["batch"] = int(m.get("batch", 1))
		var wins: Array[Dictionary] = []
		var wv: Variant = m.get("pool_windows", [])
		if wv is Array:
			for w: Variant in wv:
				if w is Dictionary:
					var wd: Dictionary = w
					var c: Dictionary = _compile_pool(wd.get("pool", [])) if wd.has("pool") else {}
					c["from"] = float(wd.get("from_sec", 0))
					c["to"] = float(wd.get("to_sec", 0))
					c["min_alive"] = int(wd.get("min_alive", -1))
					c["interval"] = float(wd.get("interval_sec", -1.0))
					c["batch"] = int(wd.get("batch", -1))
					wins.append(c)
		e["windows"] = wins
		_minutes.append(e)
	var ad: Variant = Data.get_value(W, "boss.adds", {})
	if ad is Dictionary:
		_boss_adds = _compile_pool((ad as Dictionary).get("pool", []))
		_boss_adds["min_alive"] = int((ad as Dictionary).get("min_alive", 40))
		_boss_adds["interval"] = float((ad as Dictionary).get("interval_sec", 1.0))
		_boss_adds["batch"] = int((ad as Dictionary).get("batch", 3))
	# 이벤트
	_events.clear()
	for ev: Variant in Data.get_value(W, "events", []):
		if ev is Dictionary:
			var id: String = String(ev.get("id", ""))
			_events.append({"t": float(ev.get("time_sec", 0)), "id": StringName(id), "params": ev.get("params", {}),
				"cond": String(ev.get("condition", "")), "st": 0, "warn": _warn_sec(id), "geo": {}})
	_events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	# 정예
	var defer_all: bool = bool(Data.get_value(W, "director.elite_defer_if_in_trial", true))
	_elites.clear()
	for el: Variant in Data.get_value(W, "elites", []):
		if el is Dictionary:
			var d: Dictionary = (el as Dictionary).duplicate()
			d["t"] = float(d.get("time_sec", 0))
			d["st"] = 0
			d["defer_trial"] = defer_all or bool(d.get("defer_if_in_trial", false))
			d["defer_mb"] = bool(d.get("defer_if_midboss_alive", false))
			d["ang"] = 0.0
			if assist:
				_assist_replace_elite(d)
			_elites.append(d)
	_elites.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	# scripted / lighting
	_scripted.clear()
	for s: Variant in Data.get_value(W, "scripted", []):
		if s is Dictionary:
			_scripted.append(s)
	_scripted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("time_sec", 0)) < float(b.get("time_sec", 0)))
	_signatures.clear()
	for s: Dictionary in _scripted:
		if s.has("hero_window_sec"):
			_signatures.append(float(s.get("time_sec", 0)))
			_sig_window = float(s.get("hero_window_sec", 2.0))
	_lighting.clear()
	for l: Variant in Data.get_value(W, "lighting", []):
		if l is Dictionary:
			_lighting.append(l)
	_lighting.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("start_sec", 0)) < float(b.get("start_sec", 0)))
	# 중간보스·보스 — 시각은 모두 데이터. 코드 대체값은 판 길이(duration_sec)에서 끌어낸다.
	duration_sec = Data.num(W, "duration_sec", 600.0)
	boss_time = Data.num(W, "boss_time_sec", duration_sec)
	_mb_time = Data.num(W, "midboss.time_sec", boss_time * 0.5)
	_mb_limit = Data.num(W, "midboss.time_limit_sec", 75.0)
	_mb_post_mult = Data.num(W, "midboss.post_breather_mult", 0.7)
	_mb_han_mult = Data.num(W, "midboss.han_mult", 1.0)
	pre_clear_t = Data.num(W, "boss.pre_clear_sec", boss_time - 15.0)
	_spawn_stop_t = Data.num(W, "boss.spawn_stop_sec", boss_time - 30.0)
	_silence_sec = Data.num(W, "boss.silence_sec", 2.0)
	boss_species = StringName(String(Data.get_value(W, "boss.id", "boss_yeokryeo")))
	var bid: String = DebugTools.arg("boss-id")       # M4: --boss-id=<id> 로 옛 보스(boss_yeokryeo)를 고른다(디버그·정산 검사)
	if bid != "":
		boss_species = StringName(bid)
	arena_r = Data.num(W, "boss.arena.radius", 11.0) * K.UNIT_PX
	_dragon_id = StringName(String(Data.get_value("boss_heukryong", "id", "boss_heukryong")))
	_dragon_skip_settle = bool(Data.get_value(W, "boss.dragon.skip_settlement", true))
	_dragon_route = StringName(String(Data.get_value(W, "boss.dragon.route", "dragon_ascend")))
	_dragon_safety = Data.num("boss_heukryong", "death.safety_timeout", 10.0)
	_dragon_total = minf(Data.num("boss_heukryong", "death.total_beats", Data.num("boss_heukryong", "death.total", 7.4)), _dragon_safety)
	_dragon_pull = Data.num("boss_heukryong", "arena.pull_speed_u", 0.8) * K.UNIT_PX
	_dragon_out_mult = Data.num("boss_heukryong", "arena.outside_speed_mult", 0.5)
	_boss_music_cue = String(Data.get_value(W, "boss.music_cue", ""))
	_forced_saja_t = Data.num(W, "forced_saja_sec", boss_time + 210.0)
	_jk_on = bool(Data.get_value(W, "jakdu_ganglim.enabled", true))
	_jk_start = Data.num(W, "jakdu_ganglim.start_sec", boss_time - 85.0)
	_jk_end = _jk_start + Data.num(W, "jakdu_ganglim.duration_sec", 40.0)
	_dw_on = bool(Data.get_value(W, "geori_dwitjeon_rules.enabled", true))
	dw_radius = Data.num(W, "geori_dwitjeon_rules.effect_radius", 3.0) * K.UNIT_PX
	# M3-I 시간표: 전조·시각 픽업·배너
	_omens.clear()
	_omen_q.clear()
	for ov: Variant in Data.get_value(W, "omens", []):
		if ov is Dictionary:
			var od: Dictionary = ov
			var opv: Variant = od.get("params", {})
			var ot: float = float(od.get("time_sec", od.get("t", 0)))
			var okind: StringName = StringName(String(od.get("kind", "")))
			_omens.append({"t": ot, "kind": okind, "params": opv if opv is Dictionary else {}, "st": 0,
				"after_mb": float(od.get("after_midboss_sec", -1.0))})
			if okind == &"flee_all":
				_spawn_stop_t = minf(_spawn_stop_t, ot)    # 9:30 모두 도망 = 정기 스폰 정지
	_omens.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	_pk_timed.clear()
	for pv: Variant in Data.get_value(W, "pickups_timed", []):
		if pv is Dictionary:
			var pd: Dictionary = pv
			_pk_timed.append({"t": float(pd.get("time_sec", pd.get("t", 0))), "kind": StringName(String(pd.get("kind", "talisman_bomb"))),
				"where": String(pd.get("where", "near_player")), "dist_u": float(pd.get("dist_u", 3.0)), "st": 0})
	_banners.clear()
	for bv: Variant in Data.get_value(W, "banners", []):
		if bv is Dictionary:
			var bd: Dictionary = bv
			_banners.append({"t": float(bd.get("time_sec", bd.get("t", 0))), "title": String(bd.get("title_ko", "")),
				"sub": String(bd.get("sub_ko", "")), "style": StringName(String(bd.get("style", "act"))),
				"sec": float(bd.get("sec", 3.0)), "st": 0,
				"after_mb": float(bd.get("after_midboss_sec", -1.0)), "hold_max": float(bd.get("hold_max_sec", -1.0))})


## 표시 문자열 금지어 검사(디버그 빌드, 로드 1회): waves_stage1 의 *_ko 문자열에 loc_glossary banned_words.ko 가 있으면
## push_error → godot_check 실패. '~다' 동사는 어간으로 본다('죽이다' → '죽이지 말고'도 걸린다).
func _lint_banned_words() -> void:
	var bv: Variant = Data.get_value("narrative/loc_glossary", "banned_words.ko", [])
	if not (bv is Array):
		return
	var stems: PackedStringArray = PackedStringArray()
	for w: Variant in bv:
		var ws: String = String(w)
		if ws.length() >= 3 and ws.ends_with("다"):
			ws = ws.left(ws.length() - 1)
		if ws != "":
			stems.append(ws)
	_lint_walk(Data.tables.get("waves_stage1", {}), "waves_stage1", "", stems)


func _lint_walk(v: Variant, path: String, key: String, stems: PackedStringArray) -> void:
	if v is Dictionary:
		for k: Variant in (v as Dictionary).keys():
			_lint_walk((v as Dictionary)[k], path + "." + String(k), String(k), stems)
	elif v is Array:
		for i in (v as Array).size():
			_lint_walk((v as Array)[i], "%s[%d]" % [path, i], key, stems)
	elif v is String and (key.ends_with("_ko") or key == "ko"):
		for st: String in stems:
			if (v as String).contains(st):
				push_error("[waves] 금지어 '%s' in %s: %s" % [st, path, v])


## 첫 굿판 보조 판정: Save.first_run_pending() 또는 끝낸 판 수 < runs_done_lt. --waves-assist=on|off(autotest)로 강제.
func _init_assist() -> void:
	_first_run = Save.first_run_pending()
	var av: Variant = Data.get_value("waves_stage1", "first_run_assist", {})
	var A: Dictionary = av if av is Dictionary else {}
	var on: bool = bool(A.get("enabled", false)) and (_first_run or Save.runs_done() < int(A.get("runs_done_lt", 2)))
	if Game.autotest:
		var fa: String = DebugTools.arg("waves-assist")
		if fa == "on":
			on = true
		elif fa == "off":
			on = false
	assist = on
	assist_no_wongwi = on and bool(A.get("no_wongwi_return", true))
	_assist_until = float(A.get("until_sec", 180.0)) if on else 0.0
	_assist_mult = float(A.get("spawn_budget_mult", 0.8)) if on else 1.0
	_assist_ramp_until = maxf(_assist_until, float(A.get("ramp_until_sec", 0.0))) if on else 0.0
	_jeomji_gate_until = float(A.get("jeomji_gate_until_sec", -1.0)) if on else -1.0
	# 기운 안내: 첫 판은 기운 바가 열린 뒤(10:52), 이후 판은 120초(onboarding hint_giun)
	_giun_hint_t = Data.num("waves_stage1", "giun_hint.first_run_sec", 652.0) if _first_run 		else Data.num("waves_stage1", "giun_hint.later_sec", 120.0)


## 단계별 해금 시작(design/19 §3): 새 힘 고르기 문 닫기(0:40 까지). 연습 굿판은 손대지 않는다.
func _assist_unlock_begin(t: float) -> void:
	if Game.tutorial_mode:
		_jeomji_gate_until = -1.0
		return
	if _jeomji_gate_until > t:
		_set_jeomji_gate(false)
	else:
		_jeomji_gate_until = -1.0


func _set_jeomji_gate(open: bool) -> void:
	var rr: Node = Game.run_root
	if rr != null and "jeomji_gate" in rr:
		rr.set("jeomji_gate", open)
		_log("jeomji_gate %s t=%.1f" % ["open" if open else "closed", Game.stage_sec()])


## 보조 중 정예 대체(어둑시니 → 거구귀): 처음 하는 사람에게 시야 가림 정예를 늦춘다.
func _assist_replace_elite(d: Dictionary) -> void:
	var rv: Variant = Data.get_value("waves_stage1", "first_run_assist.replace_elites", {})
	if not (rv is Dictionary):
		return
	var rid: String = Data.resolve_id(String(d.get("id", "")))
	for k: Variant in (rv as Dictionary).keys():
		if Data.resolve_id(String(k)) != rid:
			continue
		var to: String = Data.resolve_id(String((rv as Dictionary)[k]))
		if Data.enemy(to).is_empty():
			return
		d["id"] = to
		d.erase("variant")
		d.erase("fallback")
		d.erase("tutorial_card")
		d["placement"] = "ring"
		return


func _compile_pool(pool: Variant) -> Dictionary:
	var ids: Array[StringName] = []
	var w: PackedFloat32Array = PackedFloat32Array()
	var gate: PackedFloat32Array = PackedFloat32Array()
	# 재가집 의뢰 종 출현 배율(meta Save.active_uiroe_mods().species_weight) — core 통합(meta 요청)
	var uw: Dictionary = {}
	var um: Variant = Save.active_uiroe_mods().get("species_weight", {})
	if um is Dictionary:
		uw = um
	if pool is Array:
		for pv: Variant in pool:
			if not (pv is Dictionary):
				continue
			var id: String = Data.resolve_id(String(pv.get("id", "")))
			if id == "" or Data.enemy(id).is_empty():
				continue
			ids.append(StringName(id))
			w.append(float(pv.get("weight", 1)) * float(uw.get(id, 1.0)))
			gate.append(maxf(float(pv.get("from_sec", 0)), float(_first_appear.get(id, 0))))
	return {"ids": ids, "w": w, "gate": gate}


func _warn_sec(id: String) -> float:
	var evs: Dictionary = _tele.get("events", {})
	if evs.has(id):
		return float((evs[id] as Dictionary).get("warn_sec", _tele.get("default_warn_sec", 3.0)))
	return float(_tele.get("default_warn_sec", 3.0))


func _tele_text(id: String) -> Dictionary:
	var evs: Dictionary = _tele.get("events", {})
	if evs.has(id):
		return evs[id]
	var sc: Dictionary = _tele.get("scripted", {})
	return sc.get(id, {})


func _rtf(path: String, default: float) -> float:
	return Data.num("waves_stage1", "runtime." + path, default)


# ─── 신호 ──────────────────────────────────────────────────────────────

func _on_geori(geori_id: StringName, _bpm: float, _j: StringName) -> void:
	if String(geori_id) == "geori_myeongbu":
		return  # 보스 음악은 형태가 정해진 뒤(_spawn_boss)
	for g: Variant in Data.get_value("waves_stage1", "geori", []):
		if g is Dictionary and String(g.get("id", "")) == String(geori_id) and g.has("bgm_cue"):
			if _mb_state == 2:
				return  # 중간보스 음악 유지
			Events.music_cue.emit(StringName(String(g["bgm_cue"])))


func _set_trial(st: int) -> void:
	if st == _trial_st:
		return
	if st == TrialSt.POST and _trial_st == TrialSt.NONE:
		return
	_trial_st = st
	_trial_t = 0.0


func _on_trial_phase(_slot: int, _deity: StringName, ph: StringName) -> void:
	match ph:
		&"omen":
			_set_trial(TrialSt.WARN)
		&"descend", &"confirm", &"clear", &"trial", &"resolve", &"possession", &"jeomji", &"afterglow":
			_set_trial(TrialSt.ACTIVE)
		&"dormant":
			if _trial_st == TrialSt.ACTIVE or _trial_st == TrialSt.WARN:
				_set_trial(TrialSt.POST)


func _on_beat(idx: int, _down: bool) -> void:
	_jk_beat_pending = true
	_jk_beat_idx = idx


func _on_enemy_killed(h: int, sp: StringName, _pos: Vector2, kind: StringName, _cause: StringName, tier: StringName) -> void:
	if h == boss_h and boss_h >= 0:
		if phase == Phase.BOSS:
			boss_kind = kind
			_resolve_boss()
		return
	if not _chest.is_empty():
		_chest_killed(h, _pos, kind)
	if h == _mb_h and _mb_h >= 0 and _mb_state == 2:
		_close_gyeolgye()
		_mb_state = 3
		_mb_end_t = Game.stage_sec()
		_log("midboss resolved %s kind=%s in %.1fs" % [String(sp), String(kind), Game.stage_sec() - _mb_time])
		_mb_post_until = Game.stage_sec() + Data.num("waves_stage1", "midboss.post_breather_sec", 20.0)
		_restore_geori_music()
	for k in _lump_wongwi.size():
		if _lump_wongwi[k] == h:
			_lump_wongwi[k] = -1
			wongwi_done += 1
	var w: float = 0.0
	match tier:
		K.TIER_COMMON, K.TIER_MINION:
			w = 1.0
		K.TIER_ELITE:
			w = 5.0
		K.TIER_MBOSS:
			w = 20.0
	if w <= 0.0:
		return
	_nw_toechi += w
	_toechi_by_sp[sp] = int(_toechi_by_sp.get(sp, 0)) + 1


## 넋 비율: 해원이 없어 늘 중립 0.5(보스 형태·정산 경로가 한쪽으로 쏠리지 않게). 디버그 --waves-n 만 바꾼다.
func neok_ratio() -> float:
	if _dbg_n >= 0.0:
		return _dbg_n
	var em: EnemyManager = Game.enemies as EnemyManager
	if em != null and em.has_method("n_ratio"):
		return float(em.call("n_ratio"))
	return 0.5


# ─── 자동 테스트 기록(M3-I 밀도·생존 맞춤용, 시뮬 상태를 바꾸지 않는다) ───────────

func _at_on_damaged(amount: float, src: StringName, hp: float, _hpm: float) -> void:
	_at_dmg[src] = float(_at_dmg.get(src, 0.0)) + amount
	_at_hits += 1
	_at_hp_min = minf(_at_hp_min, hp)


## 1초마다 화면 안(무당 기준 640×360) 적 수를 재고, 60초마다 한 줄: [waves] mm:ss scr avg/min/max · 월드 수 · 피해 출처 상위 · 최저 정기.
func _at_step(t: float, dt: float, em: EnemyManager) -> void:
	_at_scr_acc -= dt
	if _at_scr_acc <= 0.0:
		_at_scr_acc = 1.0
		var pp: Vector2 = Game.player.global_position
		var n: int = 0
		var fl: PackedInt32Array = em.flags
		var ex: PackedFloat32Array = em.px
		var ey: PackedFloat32Array = em.py
		var act: PackedInt32Array = em.active
		for k in em.active_count:
			var i: int = act[k]
			if (fl[i] & (EnemyManager.F_DYING | EnemyManager.F_HIDDEN)) != 0:
				continue
			if absf(ex[i] - pp.x) <= _view_hx and absf(ey[i] - pp.y) <= _view_hy:
				n += 1
		_at_scr.append(n)
	if t < _at_next:
		return
	_at_next += 60.0
	var mn: int = 99999
	var mx: int = 0
	var sm: int = 0
	for v: int in _at_scr:
		mn = mini(mn, v)
		mx = maxi(mx, v)
		sm += v
	var avg: float = float(sm) / maxf(1.0, float(_at_scr.size()))
	var keys: Array = _at_dmg.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return float(_at_dmg[a]) > float(_at_dmg[b]))
	var top: PackedStringArray = PackedStringArray()
	var tot: float = 0.0
	for kk: Variant in keys:
		tot += float(_at_dmg[kk])
	for j in mini(4, keys.size()):
		top.append("%s:%.0f" % [String(keys[j]).trim_prefix("enm_"), float(_at_dmg[keys[j]])])
	print("[waves] %s scr avg=%.0f min=%d max=%d world=%d | dmg=%.0f hits=%d hp_min=%s top=[%s]" % [K.fmt_time(t), avg, mn if mn < 99999 else 0, mx,
		em.active_count, tot, _at_hits, ("%.0f" % _at_hp_min) if _at_hp_min < 1e8 else "-", ",".join(top)])
	var hist: Dictionary = {}                                 # 종별 살아 있는 수(자동 시험 로그 전용)
	for k in em.active_count:
		var sn: String = String(em.sp_ids[em.species[em.active[k]]]).trim_prefix("enm_")
		hist[sn] = int(hist.get(sn, 0)) + 1
	print("[waves] %s alive %s target=%d" % [K.fmt_time(t), str(hist), int(float(_cur_min_alive) * stage_density * window_mult)])
	_at_scr.clear()
	_at_dmg.clear()
	_at_hits = 0
	_at_hp_min = 1.0e9


# ─── 틱 6 ──────────────────────────────────────────────────────────────

func sim_step(dt: float) -> void:
	if not enabled:
		return
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null or Game.player == null:
		return
	var t: float = Game.stage_sec()
	if not _started:
		_started = true
		_skip_past(t, em)
		if assist:
			Events.wave_event.emit(&"first_run_assist", {"until_sec": _assist_until, "spawn_mult": _assist_mult,
				"no_wongwi_return": assist_no_wongwi})
			_log("first_run_assist on until=%.0f ramp=%.0f mult=%.2f" % [_assist_until, _assist_ramp_until, _assist_mult])
			_assist_unlock_begin(t)
	if _jeomji_gate_until >= 0.0 and t >= _jeomji_gate_until:
		_jeomji_gate_until = -1.0
		_set_jeomji_gate(true)
	if _giun_hint_t >= 0.0 and t >= _giun_hint_t and phase == Phase.RUN and _trial_st != TrialSt.ACTIVE 			and _trial_st != TrialSt.WARN and _mb_state != 2:
		_giun_hint_t = -1.0
		Events.hint_requested.emit(&"giun")
	var m: int = int(t / 60.0)
	if m != _minute:
		_minute = m
		Events.minute_changed.emit(m)
	_update_trial(dt)
	_update_idle(dt)
	_run_lighting(t)
	_run_scripted(t, em)
	if phase != Phase.DONE and phase != Phase.SETTLE:
		_run_omens(t, em)
		_run_banners(t)
		_shadow_step(t, dt, em)
	if Game.autotest:
		_at_step(t, dt, em)
	_phase_t += dt
	match phase:
		Phase.RUN:
			window_mult = _window_mult(t)
			if t < _spawn_stop_t:
				_select_entry(t)
				_supply(dt, em, window_mult, _cur_ids, _cur_w, _cur_gate, _cur_min_alive, _cur_interval, _cur_batch, t)
			_run_events(t, em)
			_run_elites(t, em)
			_run_midboss(t, em)
			_run_pickups_timed(t)
			_run_jakdu(t, em)
			_run_dwitjeon(t, dt, em)
			if t >= boss_time - _warn_sec("boss") and not _boss_warned:
				_boss_warned = true
				_emit_warn(&"boss", _warn_sec("boss"), {"species": boss_species})
				Events.boss_incoming.emit(boss_species)
			if t >= pre_clear_t:
				_pre_clear(em)
		Phase.PRE_CLEAR:
			_run_dwitjeon(t, dt, em)
			var pkq: PickupManager = Game.pickups as PickupManager
			if _vacuum_at >= 0.0 and t >= _vacuum_at and (pkq == null or pkq.queued_orbs() <= 0):   # 정리 구슬 줄이 다 놓인 뒤
				_vacuum_at = -1.0
				var pk: PickupManager = Game.pickups as PickupManager
				if pk != null:
					pk.pull_all()
				_emit_omen(&"absorb_all", {"time_sec": t, "orbs": pk.count if pk != null else 0})
			if _fallback_clear_at > 0.0 and t >= _fallback_clear_at:
				_fallback_clear_at = -1.0
				em.clear_all()
			if t >= boss_time:
				_begin_silence()
		Phase.SILENCE:
			if t >= boss_time + _silence_sec:
				_spawn_boss(em)
		Phase.BOSS:
			if sky_dragon != null:
				_sky_step(dt, em)                       # 검은 청룡(하늘 무대): 귀신 공급·굿청 없음
				return
			var dr: DragonBoss = DragonBoss.active() if boss_species == _dragon_id else null
			if dr != null:
				# 흑룡: 굿청 반지름·가운데는 용이 정한다(싸움 전 0). 소환은 페이즈별 최소 수(등장·전환·P2 는 0).
				arena_r = dr.arena_radius()
				arena_center = dr.arena_center()
				_dragon_supply(dt, em, dr, t)
			else:
				_supply(dt, em, 1.0, _boss_adds.get("ids", _cur_ids), _boss_adds.get("w", _cur_w), _boss_adds.get("gate", _cur_gate),
					int(_boss_adds.get("min_alive", 40)), float(_boss_adds.get("interval", 1.0)), int(_boss_adds.get("batch", 3)), t)
			_arena_step(dt, dr != null)
			if dr != null and _dbg_respawn_after >= 0.0 and _phase_t >= _dbg_respawn_after:
				_dbg_respawn_after = -1.0
				_dbg_respawn_chk = 6.0
				_log("debug dragon respawn (second head) old_h=%d" % boss_h)
				_spawn_boss(em)                         # 두 번째 머리: enemy_bigs.attach 가 옛 용을 떼어 낸다
			elif _dbg_respawn_chk >= 0.0 and _phase_t >= _dbg_respawn_chk:
				_dbg_respawn_chk = -1.0
				_dbg_twice_check(em)
			if dr != null and _dbg_resolve != &"" and _phase_t >= _dbg_resolve_after:
				_dbg_resolve_after = 1e9
				dr.debug_kill()                         # 용은 늘 해원: 머리 HP 0 → 처치 연출 전체
			elif _dbg_resolve != &"" and _phase_t >= _dbg_resolve_after and boss_h >= 0 and em.slot_of(boss_h) >= 0:
				var bs: int = em.slot_of(boss_h)
				_dbg_resolve_after = 1e9
				em.force_toechi(bs, &"debug")
			elif boss_h >= 0 and em.slot_of(boss_h) < 0 and boss_kind == &"":
				boss_kind = K.KIND_TOECHI  # 신호를 놓친 경우(외부 clear 등)
				_resolve_boss()
			elif t >= _forced_saja_t:
				_begin_settlement(&"timeout")
		Phase.RESOLVED:
			if _dragon_end:
				_dragon_wait()
			elif _phase_t >= _rtf("settlement.sonnim_baesong_sec", 2.0):
				_begin_settlement(&"saja_bow" if n_final >= 0.5 else &"sal_geodum")
		Phase.SETTLE:
			_settle_step(dt, t, em)
		_:
			pass


var _boss_warned: bool = false


## --start-sec 로 중간에서 시작하면 지난 예약은 건너뛴다(한꺼번에 발동하지 않게).
func _skip_past(t: float, em: EnemyManager) -> void:
	if t < 1.0:
		return
	for e: Dictionary in _events:
		if float(e["t"]) < t - 0.5:
			e["st"] = 2
	for e: Dictionary in _elites:
		if float(e["t"]) < t - 0.5:
			e["st"] = 2
	while _scr_idx < _scripted.size() and float(_scripted[_scr_idx].get("time_sec", 0)) < t - 0.5:
		var s: Dictionary = _scripted[_scr_idx]
		_scr_idx += 1
		if String(s.get("id", "")) == "jakdu_ganglim" and t < _jk_end and _jk_on:
			_jakdu_begin()
	if t > _mb_time + _mb_limit:
		_mb_state = 3
	for o: Dictionary in _omens:
		if float(o["t"]) < t - 0.5:
			o["st"] = 2
			if StringName(o["kind"]) == &"flee_all":
				_spawn_stop_t = minf(_spawn_stop_t, t)
	for e2: Dictionary in _pk_timed:
		if float(e2["t"]) < t - 0.5:
			e2["st"] = 2
	for b: Dictionary in _banners:
		if float(b["t"]) < t - 0.5:
			b["st"] = 2
	var dws: float = Data.num("waves_stage1", "geori_dwitjeon_rules.start_sec", boss_time - 45.0)
	if _dw_on and t >= dws and t < pre_clear_t:
		_dwitjeon_begin(em)
	if t >= pre_clear_t:
		_boss_warned = true
	if t >= boss_time:
		boss_time = t
		_begin_silence()
		boss_time = t - _silence_sec   # 다음 틱에 바로 보스


func _update_trial(dt: float) -> void:
	if _trial_st == TrialSt.NONE:
		return
	if _trial_st == TrialSt.POST and Game.has_stage_hold(&"trial"):
		return                         # 신령의 시험: 무대가 걷히고 굿판 시계가 다시 흐를 때부터 천천히 되살린다
	_trial_t += dt
	if _trial_st == TrialSt.POST and _trial_t >= wm_post_sec + wm_post_ramp:
		_trial_st = TrialSt.NONE
	elif _trial_st == TrialSt.ACTIVE and _trial_t > 75.0:
		_set_trial(TrialSt.POST)  # 종료 신호 유실 안전장치(시련 묶음 최대 54초)
	elif _trial_st == TrialSt.WARN and _trial_t > 30.0:
		_set_trial(TrialSt.ACTIVE)


func _update_idle(dt: float) -> void:
	var p: Player = Game.player as Player
	if p != null and p.vel.length_squared() > 4.0:
		_idle_t = 0.0
	else:
		_idle_t += dt


func _in_trial_window() -> bool:
	return _trial_st == TrialSt.ACTIVE or (_trial_st == TrialSt.POST and _trial_t < elite_trial_excl)


func _window_mult(t: float) -> float:
	if Game.is_stage_held():             # 굿판 시계가 멈춤(첫 판 '해 보기'·신령의 시험): 새 귀신이 오지 않는다
		return 0.0
	if t < _hapil_stop_until:
		return 0.0
	var m: float = 1.0
	match _trial_st:
		TrialSt.WARN:
			m = wm_trial_warn
		TrialSt.ACTIVE:
			m = wm_trial
		TrialSt.POST:
			if _trial_t < wm_post_sec:
				m = wm_post
			else:
				m = lerpf(wm_post, 1.0, clampf((_trial_t - wm_post_sec) / maxf(0.01, wm_post_ramp), 0.0, 1.0))
	if _mb_state == 2:
		m = minf(m, wm_midboss)
	elif t < _mb_post_until:
		m = minf(m, _mb_post_mult)
	if assist and t < _assist_until:
		m *= _assist_mult
	elif assist and t < _assist_ramp_until:
		m *= lerpf(_assist_mult, 1.0, (t - _assist_until) / maxf(0.01, _assist_ramp_until - _assist_until))
	return m


func _select_entry(t: float) -> void:
	if _minutes.is_empty():
		return
	var mi: int = clampi(int(t / 60.0), 0, _minutes.size() - 1)
	var e: Dictionary = _minutes[mi]
	var wi: int = -1
	var wins: Array[Dictionary] = e["windows"]
	for k in wins.size():
		if t >= float(wins[k]["from"]) and t < float(wins[k]["to"]):
			wi = k
			break
	var key: int = mi * 16 + wi + 1
	if key == _cur_key:
		return
	_cur_key = key
	_cur_ids = e["ids"]
	_cur_w = e["w"]
	_cur_gate = e["gate"]
	_cur_min_alive = int(e["min_alive"])
	_cur_interval = float(e["interval"])
	_cur_batch = int(e["batch"])
	if wi >= 0:
		var w: Dictionary = wins[wi]
		if w.has("ids") and not (w["ids"] as Array).is_empty():
			_cur_ids = w["ids"]
			_cur_w = w["w"]
			_cur_gate = w["gate"]
		if int(w["min_alive"]) >= 0:
			_cur_min_alive = int(w["min_alive"])
		if float(w["interval"]) > 0.0:
			_cur_interval = float(w["interval"])
		if int(w["batch"]) > 0:
			_cur_batch = int(w["batch"])


## 08 5.1: target = min_alive × 밀도 × 살기 × 창, floor = target × 0.5 즉시 보충(틱당 12), 주기 공급(alive ≥ target 이면 생략).
func _supply(dt: float, em: EnemyManager, wmult: float, ids: Array[StringName], w: PackedFloat32Array, gate: PackedFloat32Array,
		min_alive: int, interval: float, batch: int, t: float) -> void:
	if wmult <= 0.0 or ids.is_empty():
		return
	var salgi: float = Game.salgi
	_opts_common["han_mult"] = 1.0 + salgi_han_per_point * salgi
	var target: int = mini(int(float(min_alive) * stage_density * (1.0 + salgi_spawn_per_point * salgi) * wmult), cap_alive)
	var floor_n: int = int(float(target) * floor_ratio)
	var alive: int = em.active_count
	if alive < floor_n:
		var n: int = mini(floor_n - alive, refill_per_tick)
		for k in n:
			_spawn_pick(em, ids, w, gate, t)
	_interval_left -= dt
	if _interval_left <= 0.0:
		_interval_left = maxf(0.05, interval / wmult)
		if em.active_count < target:
			for b in batch:
				_spawn_pick(em, ids, w, gate, t)


func _spawn_pick(em: EnemyManager, ids: Array[StringName], w: PackedFloat32Array, gate: PackedFloat32Array, t: float) -> void:
	var sum: float = 0.0
	for k in w.size():
		if t >= gate[k]:
			sum += w[k]
	if sum <= 0.0:
		return
	var r: float = Rng.randf_s(&"spawn") * sum
	var pick: int = -1
	for k in w.size():
		if t >= gate[k]:
			pick = k
			r -= w[k]
			if r < 0.0:
				break
	if pick >= 0:
		em.spawn(ids[pick], ring_point(), _opts_common)


## 스폰 링 위 한 점(이동 방향 앞쪽 가중, 2초 이상 정지면 균등).
## view_rect(M3-I): 같은 방향으로 화면 직사각형(무당 기준 반폭) 가장자리까지 + 여유 view_margin_u — 들어오자마자 보인다.
func ring_point() -> Vector2:
	var a: float = _ring_angle()
	if _view_spawn:
		var dv: Vector2 = Vector2.from_angle(a)
		var tx: float = _view_hx / maxf(absf(dv.x), 0.0001)
		var ty: float = _view_hy / maxf(absf(dv.y), 0.0001)
		return Game.player.global_position + dv * (minf(tx, ty) + Rng.range_s(&"spawn", _view_m0, _view_m1))
	return Game.player.global_position + Vector2.from_angle(a) * Rng.range_s(&"spawn", r_min, r_max)


func _ring_angle() -> float:
	var p: Player = Game.player as Player
	var fwd: float = p.last_move_dir.angle() if p != null else 0.0
	if _idle_t >= idle_uniform_after:
		return Rng.range_s(&"spawn", 0.0, TAU)
	var roll: float = Rng.randf_s(&"spawn")
	if roll < w_front:
		return fwd + Rng.range_s(&"spawn", -front_cone * 0.5, front_cone * 0.5)
	elif roll < w_front + w_side:
		var side: float = 1.0 if Rng.randf_s(&"spawn") < 0.5 else -1.0
		return fwd + side * Rng.range_s(&"spawn", front_cone * 0.5, PI * 0.75)
	return fwd + PI + Rng.range_s(&"spawn", -PI * 0.25, PI * 0.25)


func _fwd() -> Vector2:
	var p: Player = Game.player as Player
	var f: Vector2 = p.last_move_dir if p != null else Vector2.DOWN
	return f.normalized() if f.length_squared() > 0.0001 else Vector2.DOWN


func _event_room(em: EnemyManager) -> int:
	return maxi(0, cap_alive + event_cap_bonus - em.active_count)


## 주인공 창(7장): 시그니처 시작 후 2초 안에는 대형 이벤트를 시작하지 않는다 → 창 끝으로 민다.
func _hero_delay(t: float) -> float:
	for s: float in _signatures:
		if t >= s and t < s + _sig_window:
			return s + _sig_window
	return t


func _emit_warn(id: StringName, in_sec: float, geo: Dictionary) -> void:
	var p: Dictionary = geo.duplicate()
	var tx: Dictionary = _tele_text(String(id))
	p["title_ko"] = String(tx.get("title_ko", ""))
	p["hint_ko"] = String(tx.get("hint_ko", ""))
	Events.wave_warn.emit(id, in_sec, p)
	_log("warn %s in %.1fs" % [id, in_sec])


func _log(msg: String) -> void:
	if Game.autotest:
		print("[waves] %s %s" % [K.fmt_time(Game.stage_sec()), msg])


# ─── 이벤트 ────────────────────────────────────────────────────────────

func _run_events(t: float, em: EnemyManager) -> void:
	for e: Dictionary in _events:
		var st: int = int(e["st"])
		if st == 2:
			continue
		var at: float = float(e["t"])
		var warn: float = float(e["warn"])
		if st == 0:
			if t < at - warn:
				break
			var id: StringName = e["id"]
			if _is_major(id):
				var nt: float = _hero_delay(at)
				if nt != at:
					e["t"] = nt
					continue
			e["geo"] = _event_geometry(id, e["params"])
			e["st"] = 1
			if warn > 0.0:
				_emit_warn(id, at - t, e["geo"])
			st = 1
		if st == 1 and t >= float(e["t"]):
			e["st"] = 2
			_fire_event(e, em)


func _is_major(id: StringName) -> bool:
	return id == &"evt_ttemolli" or id == &"evt_ewossagi" or id == &"evt_changgwi_haengnyeol"


## 예고 시점에 방향을 정한다(플레이어 기준 상대 기하 — 발동 시 그때의 플레이어 위치에 놓는다).
func _event_geometry(id: StringName, params: Dictionary) -> Dictionary:
	var fwd: Vector2 = _fwd()
	match id:
		&"evt_ttemolli":
			var groups: Array = params.get("groups", [])
			var dirs: PackedVector2Array = PackedVector2Array()
			var starts: PackedVector2Array = PackedVector2Array()
			var widths: PackedFloat32Array = PackedFloat32Array()
			var speeds: PackedFloat32Array = PackedFloat32Array()
			var side: float = 1.0 if Rng.randf_s(&"event") < 0.5 else -1.0
			var perp: Vector2 = Vector2(-fwd.y, fwd.x) * side
			var sd: float = _rtf("ttemolli.start_dist_u", 18.0) * K.UNIT_PX
			var fo: float = _rtf("ttemolli.fwd_offset_u", 4.0) * K.UNIT_PX
			var stg: float = _rtf("ttemolli.group_fwd_stagger_u", 2.5) * K.UNIT_PX
			for gi in groups.size():
				var g: Dictionary = groups[gi]
				var d: Vector2 = perp
				var dn: String = String(g.get("direction", ""))
				if g.has("direction_deg"):
					d = Formations.dir_from_deg(float(g["direction_deg"]))
				elif dn == "perp_opposite":
					d = -perp
				var off: Vector2 = fwd * (fo + stg * float(gi)) - d * sd
				dirs.append(d)
				starts.append(off)
				widths.append(float(g.get("width", 4.0)) * K.UNIT_PX)
				speeds.append(float(g.get("speed", 2.2)) * K.UNIT_PX)
			return {"kind": &"band", "dirs": dirs, "starts": starts, "widths": widths, "speeds": speeds,
				"cross_px": _shown_cross(_rtf("ttemolli.cross_len_u", 36.0) * K.UNIT_PX, sd)}
		&"evt_ewossagi":
			var gaps: PackedFloat32Array = PackedFloat32Array()
			var ng: int = int(params.get("gaps", 1))
			var cone: float = deg_to_rad(_rtf("ewossagi.gap_cone_deg", 30.0))
			gaps.append(fwd.angle() + Rng.range_s(&"event", -cone, cone))
			for k in range(1, ng):
				gaps.append(gaps[0] + TAU * float(k) / float(ng) + Rng.range_s(&"event", -0.4, 0.4))
			var R: float = float(params.get("radius", 9.0)) * K.UNIT_PX
			return {"kind": &"ring", "radius_px": R, "gaps": gaps,
				"gap_half": (float(params.get("gap_width", 2.5)) * K.UNIT_PX * 0.5) / R,
				"stop_px": float(params.get("stop_radius", 3.0)) * K.UNIT_PX,
				"shrink_px": float(params.get("shrink_speed", 0.8)) * K.UNIT_PX}
		&"evt_changgwi_haengnyeol":
			var d2: Vector2 = Formations.dir_from_deg(float(params.get("direction_deg", 270)))
			var from: Vector2 = Formations.dir_from_name(String(params.get("from", "north")))
			if from == Vector2.ZERO:
				from = -d2
			var dist: float = _rtf("changgwi.shield_dist_u", 13.0) * K.UNIT_PX
			var dirs2: PackedVector2Array = PackedVector2Array([d2])
			var starts2: PackedVector2Array = PackedVector2Array([from * dist])
			return {"kind": &"column", "dirs": dirs2, "starts": starts2,
				"widths": PackedFloat32Array([4.0 * K.UNIT_PX]),
				"speeds": PackedFloat32Array([float(params.get("speed", 1.8)) * K.UNIT_PX]), "cross_px": _shown_cross(dist * 2.0, dist)}
		&"evt_sangcharim":
			return {"kind": &"none"}
	return {"kind": &"none"}


## 떼 진로 표시 길이. EnemyManager 가 진형 직진(march_* opts)을 지원하면 화면 횡단 전체, 아니면 일반 추적 AI 로
## 플레이어에게 모여드므로 '출발점 → 플레이어 옆'까지만 그린다(지키지 못할 진로를 보여 주지 않는다).
## TODO(enemies): spawn opts march_dir/march_speed_u/march_sec(직진)·march_target/march_stop_u(수축) 지원 + supports_march() -> true.
func _shown_cross(full_px: float, start_dist_px: float) -> float:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em != null and em.has_method("supports_march") and bool(em.call("supports_march")):
		return full_px
	return minf(full_px, start_dist_px + _rtf("march_fallback_extra_u", 3.0) * K.UNIT_PX)


func _fire_event(e: Dictionary, em: EnemyManager) -> void:
	var id: StringName = e["id"]
	var params: Dictionary = e["params"]
	var geo: Dictionary = e["geo"]
	var pp: Vector2 = Game.player.global_position
	var out: Dictionary = params.duplicate()
	out.merge(geo, true)
	out["origin"] = pp
	var spawned: int = 0
	match id:
		&"evt_ttemolli":
			spawned = _evt_ttemolli(params, geo, pp, em)
		&"evt_ewossagi":
			spawned = _evt_ewossagi(params, geo, pp, em)
		&"evt_changgwi_haengnyeol":
			spawned = _evt_changgwi(params, geo, pp, em)
		&"evt_sangcharim":
			_dwitjeon_begin(em)
			out["tables"] = dw_pos
			out["radius_px"] = dw_radius
	out["spawned"] = spawned
	var tx: Dictionary = _tele_text(String(id))
	out["title_ko"] = String(tx.get("title_ko", ""))
	out["hint_ko"] = String(tx.get("hint_ko", ""))
	Events.wave_event.emit(id, out)
	_log("event %s spawned=%d alive=%d" % [id, spawned, em.active_count])


func _spawn_list(em: EnemyManager, species: Array, pts: PackedVector2Array, opts: Dictionary) -> int:
	var room: int = _event_room(em)
	var n: int = 0
	# 성능(M3 반복 2): 종 id 는 목록 칸마다 한 번만 푼다(예전: 스폰마다 resolve_id + StringName — 같은 결과)
	var ns: int = species.size()
	var ids: Array[StringName] = []
	for q in ns:
		ids.append(StringName(Data.resolve_id(String(species[q]))))
	for k in pts.size():
		if n >= room:
			break
		if em.spawn(ids[k % ns], pts[k], opts) >= 0:
			n += 1
	return n


## 떼몰이(5.4.1): 진행 방향 직교로 화면을 가로지르는 떼. 수명 = 횡단 거리/속도 + 2초.
func _evt_ttemolli(params: Dictionary, geo: Dictionary, pp: Vector2, em: EnemyManager) -> int:
	var groups: Array = params.get("groups", [])
	var dirs: PackedVector2Array = geo.get("dirs", PackedVector2Array())
	var starts: PackedVector2Array = geo.get("starts", PackedVector2Array())
	var spacing: float = _rtf("ttemolli.spacing_u", 0.9) * K.UNIT_PX
	var jit: float = _rtf("ttemolli.jitter_u", 0.2) * K.UNIT_PX
	var cross: float = float(geo.get("cross_px", 36.0 * K.UNIT_PX))
	var total: int = 0
	for gi in mini(groups.size(), dirs.size()):
		var g: Dictionary = groups[gi]
		var d: Vector2 = dirs[gi]
		var spd_u: float = float(g.get("speed", 2.2))
		var pts: PackedVector2Array = Formations.band(pp + starts[gi], d, float(g.get("width", 4.0)) * K.UNIT_PX,
			int(g.get("count", 20)), spacing, jit, &"event")
		var opts: Dictionary = {"no_recycle": true, "event": true, "march_dir": d, "march_speed_u": spd_u,
			"march_sec": cross / (spd_u * K.UNIT_PX) + _rtf("ttemolli.lifetime_pad_sec", 2.0), "han_mult": _opts_common["han_mult"]}
		if g.has("homing"):
			opts["march_home"] = float(g["homing"])
		total += _spawn_list(em, g.get("species", ["enm_dalgyal_gwisin"]), pts, opts)
	return total


## 에워싸기(5.4.2): 반경 R 원 + 진행 방향 틈. 수축 v 로 stop_radius 까지.
func _evt_ewossagi(params: Dictionary, geo: Dictionary, pp: Vector2, em: EnemyManager) -> int:
	var R: float = float(geo.get("radius_px", 9.0 * K.UNIT_PX))
	var pts: PackedVector2Array = Formations.ring_with_gaps(pp, R, int(params.get("count", 28)), geo.get("gaps", PackedFloat32Array()),
		float(geo.get("gap_half", 0.14)), _rtf("ewossagi.ring_jitter_u", 0.15) * K.UNIT_PX, &"event")
	var v_u: float = float(params.get("shrink_speed", 0.8))
	var stop_u: float = float(params.get("stop_radius", 3.0))
	var opts: Dictionary = {"no_recycle": true, "event": true, "march_target": pp, "march_speed_u": v_u, "march_stop_u": stop_u,
		"march_sec": (R / K.UNIT_PX - stop_u) / maxf(0.1, v_u) + 1.0, "han_mult": _opts_common["han_mult"]}
	return _spawn_list(em, params.get("species", ["enm_yeongsan"]), pts, opts)


## 창귀 행렬(선바위 굿당 고유): 앞줄 잡귀(방패) + 뒷줄 호식 원혼이 고정 방향(산 쪽)에서 내려온다.
func _evt_changgwi(params: Dictionary, geo: Dictionary, pp: Vector2, em: EnemyManager) -> int:
	var d: Vector2 = (geo.get("dirs", PackedVector2Array([Vector2.DOWN])) as PackedVector2Array)[0]
	var start: Vector2 = pp + (geo.get("starts", PackedVector2Array([Vector2.UP * 13.0 * K.UNIT_PX])) as PackedVector2Array)[0]
	var spd_u: float = float(params.get("speed", 1.8))
	var life: float = 30.0 * K.UNIT_PX / (spd_u * K.UNIT_PX) + 2.0
	var spacing: float = _rtf("changgwi.spacing_u", 0.9) * K.UNIT_PX
	var shield_n: int = int(params.get("shield_count", 16))
	var lead_n: int = int(params.get("leader_count", 4))
	var opts: Dictionary = {"no_recycle": true, "event": true, "march_dir": d, "march_speed_u": spd_u, "march_sec": life,
		"han_mult": _opts_common["han_mult"]}
	var shield_w: float = ceil(sqrt(float(shield_n))) * spacing
	var pts: PackedVector2Array = Formations.band(start, d, shield_w, shield_n, spacing, spacing * 0.15, &"event")
	var n: int = _spawn_list(em, [String(params.get("shield", "enm_dalgyal_gwisin"))], pts, opts)
	var back: Vector2 = start - d * (_rtf("changgwi.leader_back_u", 2.5) * K.UNIT_PX + shield_w * 0.5)
	var lpts: PackedVector2Array = Formations.band(back, d, float(lead_n - 1) * _rtf("changgwi.leader_spacing_u", 1.6) * K.UNIT_PX,
		lead_n, _rtf("changgwi.leader_spacing_u", 1.6) * K.UNIT_PX, 0.0, &"event")
	n += _spawn_list(em, [String(params.get("leader", "enm_hosik_wonhon"))], lpts, opts)
	return n


# ─── 정예 ──────────────────────────────────────────────────────────────

func _elite_blocked(e: Dictionary) -> bool:
	if bool(e["defer_trial"]) and _in_trial_window():
		return true
	if bool(e["defer_mb"]) and _mb_state == 2:
		return true
	return false


func _run_elites(t: float, em: EnemyManager) -> void:
	var warn: float = _warn_sec("elite")
	for e: Dictionary in _elites:
		var st: int = int(e["st"])
		if st == 2:
			continue
		var at: float = float(e["t"])
		if st == 0 and t >= at - warn:
			var nt: float = _hero_delay(at)
			if _elite_blocked(e) or nt != at:
				e["t"] = maxf(nt, t + warn + 0.5)
				continue
			e["ang"] = _elite_angle(String(e.get("placement", "ring")))
			e["st"] = 1
			var sid: StringName = _elite_species(e)
			var wid: StringName = &"chest_ghost" if String(e.get("kind", "")) == "chest_ghost" else &"elite"
			_emit_warn(wid, maxf(0.0, at - t), {"species": sid, "ang": float(e["ang"]),
				"name_ko": String(Data.enemy(String(sid)).get("name", "")), "tutorial": String(e.get("tutorial_card", ""))})
		elif st == 1 and t >= at:
			if _elite_blocked(e):
				e["st"] = 0
				e["t"] = t + warn + 0.5
				continue
			e["st"] = 2
			_spawn_elite(e, em)


func _elite_species(e: Dictionary) -> StringName:
	var id: String = Data.resolve_id(String(e.get("variant", e.get("id", ""))))
	if Data.enemy(id).is_empty():
		id = Data.resolve_id(String(e.get("fallback", e.get("id", ""))))
	return StringName(id)


func _elite_angle(placement: String) -> float:
	var fwd: float = _fwd().angle()
	if placement == "darkest_fog_edge":
		# TODO(waves): 광원·안개 연동 전에는 '무당 등 뒤' 원뿔 = 가장 어두운 쪽으로 본다
		var c: float = deg_to_rad(_rtf("elite.dark_edge_back_cone_deg", 50.0))
		return fwd + PI + Rng.range_s(&"spawn", -c * 0.5, c * 0.5)
	return _ring_angle()


func _spawn_elite(e: Dictionary, em: EnemyManager) -> void:
	var sid: StringName = _elite_species(e)
	if Data.enemy(String(sid)).is_empty():
		_log("elite %s missing" % sid)
		return
	if String(e.get("kind", "")) == "chest_ghost":
		_spawn_chest_ghost(e, sid, em)
		return
	var n: int = int(e.get("count", 1))
	if Rng.chance(&"spawn", clampf(salgi_elite_per_point * Game.salgi, 0.0, 1.0)):
		n += 1  # 살기 추가 정예(08 5.5)
	var dist: float = _rtf("elite.ring_u", 13.0) * K.UNIT_PX
	var ang: float = float(e["ang"])
	var pp: Vector2 = Game.player.global_position
	var hs: Array[int] = []
	for k in n:
		var a: float = ang + (float(k) - float(n - 1) * 0.5) * 0.35
		var h: int = em.spawn(sid, pp + Vector2.from_angle(a) * dist, {"han_mult": _opts_common["han_mult"]})
		if h >= 0:
			hs.append(h)
	Events.wave_event.emit(&"elite", {"species": sid, "count": hs.size(), "handles": hs, "ang": ang,
		"gongsu_key": String(e.get("gongsu_key", "")), "tutorial": String(e.get("tutorial_card", ""))})
	_log("elite %s x%d" % [sid, hs.size()])


# ─── 중간보스 ──────────────────────────────────────────────────────────

func _run_midboss(t: float, em: EnemyManager) -> void:
	match _mb_state:
		0:
			var warn: float = _warn_sec("midboss")
			if t >= _mb_time - warn:
				var pool: Variant = Data.get_value("waves_stage1", "midboss.pool", ["mboss_daegwi"])
				var ws: Variant = Data.get_value("waves_stage1", "midboss.weights", [])
				var items: Array = []
				if pool is Array:
					for k in (pool as Array).size():
						var wv: float = float((ws as Array)[k]) if ws is Array and k < (ws as Array).size() else 1.0
						items.append({"id": String(pool[k]), "weight": wv})
				var idx: int = Rng.pick_weighted_index(&"mboss", items)
				_mb_species = StringName(String(items[idx]["id"])) if idx >= 0 else &"mboss_daegwi"
				var mfix: String = String(Save.active_uiroe_mods().get("mboss_fixed", ""))   # 재가집 의뢰 중간보스 고정(core 통합)
				if mfix != "" and not Data.enemy(mfix).is_empty():
					_mb_species = StringName(mfix)
				_mb_ang = _fwd().angle()
				_mb_state = 1
				_emit_warn(&"midboss", maxf(0.0, _mb_time - t), {"species": _mb_species, "ang": _mb_ang,
					"name_ko": String(Data.enemy(String(_mb_species)).get("name", ""))})
				var stg: String = String(Data.get_value("waves_stage1", "midboss.stinger", ""))
				if stg != "":
					Events.music_cue.emit(StringName(stg))
		1:
			if t >= _mb_time:
				var pp: Vector2 = Game.player.global_position
				var mpos: Vector2 = pp + Vector2.from_angle(_mb_ang) * _rtf("midboss.spawn_dist_u", 9.0) * K.UNIT_PX
				if bool(Data.get_value("waves_stage1", "midboss.barrier.enabled", false)):
					mpos = _open_gyeolgye(pp)
				_mb_h = em.spawn(_mb_species, mpos, {"no_recycle": true, "han_mult": _mb_han_mult})
				_mb_state = 2 if _mb_h >= 0 else 3
				if _mb_h < 0:
					_close_gyeolgye()
				Events.midboss_incoming.emit(_mb_species)
				var cues: Variant = Data.get_value("waves_stage1", "midboss.bgm_cue", {})
				if cues is Dictionary and (cues as Dictionary).has(String(_mb_species)):
					Events.music_cue.emit(StringName(String(cues[String(_mb_species)])))
				Events.wave_event.emit(&"midboss", {"species": _mb_species, "handle": _mb_h, "limit_sec": _mb_limit,
					"no_bar": bool(Data.get_value("waves_stage1", "midboss.hide_bar", false))})
				_log("midboss %s h=%d" % [_mb_species, _mb_h])
		2:
			if gyeolgye != null:
				gyeolgye.step(K.TICK_DT)
			if em.slot_of(_mb_h) < 0:
				_close_gyeolgye()
				_mb_state = 3
				_mb_end_t = t
				_mb_post_until = t + Data.num("waves_stage1", "midboss.post_breather_sec", 20.0)
				_restore_geori_music()
			elif t >= _mb_time + _mb_limit:
				# 미해결: 화면 밖으로 퇴장(보상·살기 변화 없음). despawn 지원 전에는 남겨 두고 웨이브만 정상화.
				# 진화 보장(growth_guard.midboss_exit_box): 아직 진화가 하나도 없으면 물러가며 상자는 두고 간다 — 첫 진화 길이 8:00 까지 끊기지 않게.
				_midboss_exit_box(em)
				_vanish(em, em.slot_of(_mb_h))
				_close_gyeolgye()
				_mb_state = 3
				_mb_end_t = t
				Events.wave_event.emit(&"midboss_exit", {"species": _mb_species, "line_key": String(Data.get_value("waves_stage1", "midboss.unresolved.line_key", ""))})
				_restore_geori_music()
				_log("midboss unresolved exit")


func _exit_tree() -> void:
	if Game.gyeolgye == gyeolgye:
		Game.gyeolgye = null
	if Game.sky_stage == sky_stage:
		Game.sky_stage = null


## 결계를 연다(기획 2026-12 2단계) → !귀신이 설 자리를 돌려준다.
## 가운데 = 무당 자리(벽 가까이면 처음 결계가 맵 안에 들어오게 안쪽으로). 처음 반지름은 무당이 반드시 안에 있도록 잡는다.
func _open_gyeolgye(pp: Vector2) -> Vector2:
	var u: float = K.UNIT_PX
	var r0: float = Data.num("waves_stage1", "midboss.barrier.start_u", 10.0) * u
	var rmin: float = Data.num("waves_stage1", "midboss.barrier.min_u", 5.5) * u
	var c: Vector2 = Game.clamp_to_map(pp, r0)           # 처음 결계가 맵 안에 다 들어오게(벽 가까이면 안쪽으로 옮긴다)
	r0 = maxf(r0, pp.distance_to(c) + 2.0 * u)           # 그래서 무당이 가운데에서 멀면 그만큼 크게 연다
	if gyeolgye != null:
		gyeolgye.open(c, r0, rmin, Data.num("waves_stage1", "midboss.barrier.shrink_u_per_s", 0.06) * u, Data.num("waves_stage1", "midboss.barrier.delay_s", 3.0),
			Data.num("waves_stage1", "midboss.barrier.knock_u", 1.2) * u)
	_log("gyeolgye open c=(%.0f,%.0f) r=%.1fu min=%.1fu" % [c.x, c.y, r0 / u, rmin / u])
	# !귀신: 무당에게서 spawn_dist_u 떨어진 결계 안. 무당이 가운데에서 벗어나 있으면 가운데 쪽, 아니면 예고한 방향
	var dist: float = _rtf("midboss.spawn_dist_u", 9.0) * u
	var dv: Vector2 = (c - pp).normalized() if pp.distance_to(c) > 2.0 * u else Vector2.from_angle(_mb_ang)
	var q: Vector2 = pp + dv * dist
	var lim: float = maxf(u, r0 - 3.0 * u)
	if q.distance_to(c) > lim:
		q = c + (q - c).normalized() * lim
	return Game.clamp_to_map(q, 2.0 * u)


func _close_gyeolgye() -> void:
	if gyeolgye != null and gyeolgye.on:
		gyeolgye.close()
		_log("gyeolgye closed")


## 중간보스가 제한 시간까지 버티고 물러갈 때: 진화가 하나도 없는 사람에게만 상자(sub 2)를 남긴다. 엽전 정산은 정예 상자 값.
func _midboss_exit_box(em: EnemyManager) -> void:
	if not bool(Data.get_value("waves_stage1", "growth_guard.midboss_exit_box", false)):
		return
	var wm: WeaponManager = Game.weapons as WeaponManager
	var pk: PickupManager = Game.pickups as PickupManager
	var s: int = em.slot_of(_mb_h)
	if wm == null or pk == null or s < 0 or wm.evolution_count() > 0:
		return
	# 무당 곁(중간보스 쪽 3u)으로 던져 두고 간다 — 멀리 떨어져 1분 뒤에 줍던 것(무작위 봇 7번 7:07)
	var pp: Vector2 = Game.player.global_position
	var pos: Vector2 = pp + (Vector2(em.px[s], em.py[s]) - pp).limit_length(3.0 * K.UNIT_PX)
	pk.spawn_box(&"box_gilhyung", pos, Data.num("meta_economy", "income.yeopjeon_sources.box_gilhyung_elite", 330.0), 2)
	_log("midboss left a box (no evolution yet)")


## 보상·신호 없이 조용히 없앤다(퇴송·중간보스 이탈). EnemyManager.vanish(07) 우선. 없으면 false.
func _vanish(em: EnemyManager, slot: int) -> bool:
	if em.has_method("vanish"):
		em.call("vanish", slot)
		return true
	if em.has_method("despawn"):
		em.call("despawn", slot)
		return true
	return false


func _restore_geori_music() -> void:
	var t: float = Game.stage_sec()
	for g: Variant in Data.get_value("waves_stage1", "geori", []):
		if g is Dictionary and t >= float(g.get("start_sec", 0)) and (g.get("end_sec") == null or t < float(g.get("end_sec"))):
			if String(g.get("id", "")) != "geori_myeongbu":
				Events.music_cue.emit(StringName(String(g.get("bgm_cue", ""))))
			return


# ─── 빛나는 상자 귀신(M3-I, 1:00 첫 상자) ─────────────────────────────────
## elites[] 의 kind "chest_ghost": 일반 종을 정예급 표시(elite_plus = 머리 위 체력 바·재배치 없음)로 키워 내보내고,
## 쓰러지면(퇴치·해원 모두) 상자를 떨군다. 일반 종이라 pickups 가 정예 상자를 주지 않으므로 여기서 준다.
func _spawn_chest_ghost(e: Dictionary, sid: StringName, em: EnemyManager) -> void:
	var dist: float = _rtf("elite.ring_u", 13.0) * K.UNIT_PX
	if e.has("dist_u"):
		dist = float(e["dist_u"]) * K.UNIT_PX
	var pp: Vector2 = Game.player.global_position
	var opts: Dictionary = {"elite_plus": true, "no_variant": true, "no_recycle": true,
		"han_mult": float(e.get("han_mult", 6.0)) * float(_opts_common["han_mult"])}
	var hs: Array[int] = []
	for k in int(e.get("count", 1)):
		var a: float = float(e["ang"]) + float(k) * 0.35
		var h: int = em.spawn(sid, pp + Vector2.from_angle(a) * dist, opts)
		if h >= 0:
			hs.append(h)
			_chest.append({"h": h, "sub": int(e.get("box_sub", 0))})
	Events.wave_event.emit(&"chest_ghost", {"species": sid, "count": hs.size(), "handles": hs, "ang": float(e["ang"])})
	_log("chest_ghost %s x%d" % [sid, hs.size()])


func _chest_killed(h: int, pos: Vector2, kind: StringName) -> void:
	for k in _chest.size():
		if int(_chest[k]["h"]) != h:
			continue
		var sub: int = int(_chest[k]["sub"])
		_chest.remove_at(k)
		var pk: PickupManager = Game.pickups as PickupManager
		if pk == null:
			return
		pk.spawn_box(&"box_gilhyung", pos + Vector2(0, 6), Data.num("meta_economy", "income.yeopjeon_sources.box_gilhyung_elite", 330.0), sub)
		Events.wave_event.emit(&"chest_ghost_drop", {"pos": pos, "kind": kind})
		_log("chest_ghost box (%s)" % kind)
		return


# ─── 시각 픽업 · 배너(M3-I) ─────────────────────────────────────────────

## pickups_timed[]: 벽사 부적(talisman_bomb)·초혼발(vacuum)을 정한 시각에 무당 곁(near_player) 또는 진행 방향 앞(ahead)에 놓는다.
func _run_pickups_timed(t: float) -> void:
	for e: Dictionary in _pk_timed:
		if int(e["st"]) != 0 or t < float(e["t"]):
			continue
		e["st"] = 2
		var pk: PickupManager = Game.pickups as PickupManager
		if pk == null:
			continue
		var pp: Vector2 = Game.player.global_position
		var dist: float = float(e["dist_u"]) * K.UNIT_PX
		var pos: Vector2 = pp + _fwd() * dist
		if String(e["where"]) != "ahead":
			pos = pp + Vector2.from_angle(Rng.range_s(&"event", 0.0, TAU)) * dist
		var idx: int = pk.spawn_special(StringName(e["kind"]), pos)
		Events.wave_event.emit(&"pickup_drop", {"kind": e["kind"], "pos": pos, "index": idx})
		_log("pickup %s at %.1fu (%s)" % [e["kind"], dist / K.UNIT_PX, e["where"]])


## after_midboss_sec ≥ 0(재설계 M5 Q): 정한 시각에 중간보스가 아직 예고·싸움 중이면 끝나고(처치·이탈) 그 초 뒤로 미룬다.
## 먼저 끝났으면 정한 시각 그대로(앞당기지 않음 — 막 구분은 시계에 붙어 있다). hold_max_sec ≥ 0 이면 그 시각에는 싸움 중이어도 띄운다.
## 판단은 시뮬 틱 안의 _mb_state·_mb_end_t 로만 하므로 결정론.
func _run_banners(t: float) -> void:
	for b: Dictionary in _banners:
		if int(b["st"]) != 0 or t < float(b["t"]):
			continue
		var amb: float = float(b.get("after_mb", -1.0))
		if amb >= 0.0:
			var cap: float = float(b.get("hold_max", -1.0))
			var capped: bool = cap >= 0.0 and t >= cap
			if not capped:
				if _mb_state == 1 or _mb_state == 2:
					continue
				if _mb_end_t >= float(b["t"]) - amb and t < _mb_end_t + amb:
					continue
			if t - float(b["t"]) >= K.TICK_DT:
				_log("banner %s held %.1fs (midboss)" % [b["title"], t - float(b["t"])])
		b["st"] = 2
		Events.stage_banner.emit(String(b["title"]), String(b["sub"]), StringName(b["style"]), float(b["sec"]))
		_log("banner %s" % b["title"])


## 시각 t0 의 막 배너가 중간보스 때문에 미뤄져 있는가(M5 반복 2 D) — 음악 감독이 막 장단·스팅어를 배너와 같은 순간에 바꾸려고 묻는다(읽기 전용).
## _run_banners 와 같은 규칙. 배너가 뜨는 틱에는 st 가 먼저 2 가 되므로 stage_banner 신호 안에서 물으면 false.
func act_banner_held(t0: float) -> bool:
	var t: float = Game.stage_sec()
	for b: Dictionary in _banners:
		if int(b["st"]) != 0 or absf(float(b["t"]) - t0) > 0.5:
			continue
		var amb: float = float(b.get("after_mb", -1.0))
		if amb < 0.0:
			continue
		var cap: float = float(b.get("hold_max", -1.0))
		if cap >= 0.0 and t >= cap:
			return false
		return _mb_state == 1 or _mb_state == 2 or (_mb_end_t >= float(b["t"]) - amb and t < _mb_end_t + amb)
	return false


# ─── 용의 전조(M3-I, waves_stage1.omens[]) ──────────────────────────────
## 종류: roar_far · shadow_pass(그림자 길목 귀신 흩어짐) · scorch · fire_rain(자홍 예고 원 → 불덩이) · flee_all(정기 스폰 정지 +
## 모두 도망) · heartbeat · pre_clear(보스 전 화면 정리를 이 시각에). after_midboss_sec ≥ 0 이면 중간보스가 끝나고 그 초 뒤
## (정한 시각보다 먼저 끝나면 앞당김, 정한 시각에 아직 싸우는 중이면 끝날 때까지 미룸).
func _run_omens(t: float, em: EnemyManager) -> void:
	for o: Dictionary in _omens:
		if int(o["st"]) != 0:
			continue
		var at: float = float(o["t"])
		var amb: float = float(o["after_mb"])
		if amb >= 0.0:
			if _mb_end_t >= 0.0:
				at = _mb_end_t + amb if at <= _mb_end_t else minf(at, _mb_end_t + amb)
			elif _mb_state == 1 or _mb_state == 2:
				continue
		if t < at:
			continue
		o["st"] = 2
		_fire_omen(StringName(o["kind"]), o["params"], t, em)
	if not _omen_q.is_empty():
		var keep: Array[Dictionary] = []
		var due: Array[Dictionary] = []
		for q: Dictionary in _omen_q:
			if t >= float(q["t"]):
				due.append(q)
			else:
				keep.append(q)
		_omen_q = keep
		for q2: Dictionary in due:
			_fire_omen(StringName(q2["kind"]), q2["params"], t, em)


func _fire_omen(kind: StringName, params: Dictionary, t: float, em: EnemyManager) -> void:
	var p: Dictionary = params.duplicate()
	p["time_sec"] = t
	match kind:
		&"shadow_pass":
			_shadow_begin(p, t)
		&"fire_rain":
			_fire_rain(p, t, em)
		&"flee_all":
			var sec: float = float(p.get("sec", 15.0))
			var n: int = em.flee_all(sec, float(p.get("speed_u", 5.5)) * K.UNIT_PX, float(p.get("stop_u", 16.0)) * K.UNIT_PX)
			_spawn_stop_t = minf(_spawn_stop_t, t)
			flee_t = t
			p["sec"] = sec
			p["fled"] = n
			# 모두 도망칠 때 남은 예고·장판도 거둔다(재설계 M4 반복 2 심사 10: 주인이 떠난 자홍 장판이 '무언가 다가온다…' 정적 내내
			# 무당 곁에 남았다). 이로운 표지는 그대로(cancel_all_threats). 시뮬 틱 안 · 정한 시각 → 결정론.
			var hz_f: Node = em.hazards
			if hz_f != null and hz_f.has_method(&"cancel_all_threats"):
				p["threats_cleared"] = int(hz_f.call(&"cancel_all_threats"))
		&"pre_clear":
			if phase == Phase.RUN:
				_pre_clear(em)                       # 자기 전조(pre_clear)를 직접 낸다
			return
	_emit_omen(kind, p)


func _emit_omen(kind: StringName, p: Dictionary) -> void:
	Events.omen.emit(kind, p)
	var w: Dictionary = p.duplicate()
	w["kind"] = kind
	Events.wave_event.emit(&"omen", w)
	_log("omen %s" % kind)


## 용 그림자: 월드에 고정된 길(무당을 가로지름)을 dur 초 동안 speed 로 지나간다. 머리 근처 띠 안 일반 잡귀가 옆으로 흩어진다.
func _shadow_begin(p: Dictionary, t: float) -> void:
	var dir: Vector2 = Vector2.from_angle(Rng.range_s(&"event", 0.0, TAU))
	if p.has("dir_deg"):
		dir = Formations.dir_from_deg(float(p["dir_deg"]))
	var spd: float = float(p.get("speed_u", 12.0)) * K.UNIT_PX
	var dur: float = maxf(0.1, float(p.get("dur", 2.5)))
	var length: float = spd * dur
	var nrm: Vector2 = Vector2(-dir.y, dir.x)
	var start: Vector2 = Game.player.global_position - dir * length * 0.5 + nrm * float(p.get("offset_u", 0.0)) * K.UNIT_PX
	var w: float = float(p.get("width_u", 6.0)) * K.UNIT_PX
	_shadow = {"o": start, "dir": dir, "spd": spd, "dur": dur, "t0": t, "hw": w * 0.5,
		"body": float(p.get("body_u", p.get("width_u", 6.0))) * K.UNIT_PX, "lead": float(p.get("lead_u", 2.0)) * K.UNIT_PX,
		"sc_sec": float(p.get("scatter_sec", 1.5)), "sc_sp": float(p.get("scatter_speed_u", 4.5)) * K.UNIT_PX, "n": 0}
	_shadow_acc = 0.0
	p["dir"] = dir
	p["start"] = start
	p["length_u"] = length / K.UNIT_PX
	p["dur"] = dur


func _shadow_step(t: float, dt: float, em: EnemyManager) -> void:
	if _shadow.is_empty():
		return
	var e: float = t - float(_shadow["t0"])
	if e > float(_shadow["dur"]):
		_log("shadow end scattered=%d" % int(_shadow["n"]))
		_shadow = {}
		return
	_shadow_acc -= dt
	if _shadow_acc > 0.0:
		return
	_shadow_acc = _rtf("omen.shadow_scan_sec", 0.1)
	var head: float = float(_shadow["spd"]) * e
	var body: float = float(_shadow["body"])
	var n: int = em.scatter_band(_shadow["o"], _shadow["dir"], head - body * 0.5, head + body * 0.5 + float(_shadow["lead"]),
		float(_shadow["hw"]), float(_shadow["sc_sec"]), float(_shadow["sc_sp"]))
	_shadow["n"] = int(_shadow["n"]) + n


## 용의 불씨: 무당 둘레에 자홍 예고 원 count 개(첫 개는 무당 자리) → telegraph_sec 뒤 불덩이(판정). EnemyHazards 기존 API.
## volleys > 1 이면 volley_gap_sec 마다 다시.
func _fire_rain(p: Dictionary, t: float, em: EnemyManager) -> void:
	var hz: Node = em.hazards
	var pp: Vector2 = Game.player.global_position
	var n: int = int(p.get("count", 6))
	var r: float = float(p.get("radius_u", 1.3)) * K.UNIT_PX
	var tele: float = maxf(0.8, float(p.get("telegraph_sec", 1.0)))
	var dmg: float = float(p.get("damage", 8.0))
	var rmin: float = float(p.get("ring_min_u", 2.0))
	var rmax: float = float(p.get("ring_max_u", 6.0))
	var pts: PackedVector2Array = PackedVector2Array()
	var a0: float = Rng.range_s(&"event", 0.0, TAU)
	for k in n:
		var c: Vector2 = pp
		if k > 0 or not bool(p.get("aim_first", true)):
			var a: float = a0 + TAU * float(k) / float(maxi(1, n - 1)) + Rng.range_s(&"event", -0.35, 0.35)
			c = pp + Vector2.from_angle(a) * Rng.range_s(&"event", rmin, rmax) * K.UNIT_PX
		pts.append(c)
		if hz != null:
			hz.call("add_tg", HzScript.Shape.CIRCLE, c, Vector2.RIGHT, r, 0.0, tele, dmg, -1, HzScript.Act.HIT)
	p["points"] = pts
	p["radius_px"] = r
	p["telegraph_sec"] = tele
	# 소리(M3 통합, K 요청: 불씨는 음악·분위기 반응이 없다 → 예고·낙하 소리는 여기서). 데이터 params.sfx_tele/sfx_hit, 빈 문자열이면 끔.
	# 낙하는 예고 끝(게임 초)에 맞춰 실시간으로 예약한다(배속이면 나눔) — 연출 전용, 시뮬 무관.
	var st_id: StringName = StringName(String(p.get("sfx_tele", "sfx_dragon_breath_charge")))
	var sh_id: StringName = StringName(String(p.get("sfx_hit", "sfx_dragon_breath")))
	if st_id != &"":
		Audio.play_sfx_at(st_id, pp, float(p.get("sfx_tele_db", -6.0)))
	if sh_id != &"":
		Audio.schedule(tele / maxf(1.0, float(Game.sim_speed)), Audio.def_of(sh_id), float(p.get("sfx_hit_db", -4.0)),
			float(p.get("sfx_hit_pitch", 0.8)), pp)
	var vol: int = int(p.get("volley", 1))
	p["volley"] = vol
	if vol < int(p.get("volleys", 1)):
		var q: Dictionary = p.duplicate()
		q.erase("points")
		q["volley"] = vol + 1
		_omen_q.append({"t": t + float(p.get("volley_gap_sec", 4.0)), "kind": &"fire_rain", "params": q})


# ─── scripted · 조명 ───────────────────────────────────────────────────

func _run_lighting(t: float) -> void:
	while _light_idx < _lighting.size() and t >= float(_lighting[_light_idx].get("start_sec", 0)):
		var l: Dictionary = _lighting[_light_idx]
		var fade: float = 0.0 if _light_idx == 0 else (0.6 if float(l.get("start_sec", 0)) < 10.0 else 2.0)
		_light_idx += 1
		Events.ambient_changed.emit(float(l.get("ambient", 0.3)), fade)


func _run_scripted(t: float, em: EnemyManager) -> void:
	while _scr_idx < _scripted.size() and t >= float(_scripted[_scr_idx].get("time_sec", 0)):
		var s: Dictionary = _scripted[_scr_idx]
		_scr_idx += 1
		var id: String = String(s.get("id", ""))
		var p: Dictionary = s.duplicate()
		match id:
			"first_spawn":
				var pts: PackedVector2Array = Formations.arc(Game.player.global_position, _fwd().angle(),
					deg_to_rad(_rtf("first_spawn.arc_deg", 100.0)), float(s.get("distance", 9.0)) * K.UNIT_PX, int(s.get("count", 8)))
				p["spawned"] = _spawn_list(em, [String(s.get("species", "enm_agwi"))], pts, {"event": true})
			"hapil":
				_hapil_stop_until = t + _rtf("hapil_spawn_stop_sec", 1.2)
			"jakdu_ganglim":
				if _jk_on:
					_jakdu_begin()
			"stinger":
				Events.music_cue.emit(StringName(String(s.get("cue", ""))))
		var tx: Dictionary = _tele_text(id)
		p["title_ko"] = String(tx.get("title_ko", ""))
		p["hint_ko"] = String(tx.get("hint_ko", ""))
		Events.wave_event.emit(StringName(id), p)
		_log("scripted %s" % id)


# ─── 작두 강림(18:35, 40초) ────────────────────────────────────────────

func _jakdu_begin() -> void:
	jakdu_active = true
	jakdu_pulses = 0
	_jk_beat_pending = false


func _run_jakdu(t: float, em: EnemyManager) -> void:
	if not jakdu_active:
		return
	if t >= _jk_end:
		jakdu_active = false
		Events.wave_event.emit(&"jakdu_end", {"pulses": jakdu_pulses})
		_log("jakdu end pulses=%d" % jakdu_pulses)
		return
	if not _jk_beat_pending:
		return
	_jk_beat_pending = false
	var every: int = maxi(1, int(Data.num("waves_stage1", "jakdu_ganglim.pulse_beats", 2)))
	if _jk_beat_idx % every != 0:
		return
	var J: String = "waves_stage1"
	var pp: Vector2 = Game.player.global_position
	var r: float = Data.num(J, "jakdu_ganglim.radius_u", 4.5) * K.UNIT_PX
	var hp_ratio: float = clampf(Game.hp / maxf(1.0, Game.hp_max), 0.0, 1.0)
	# 캐논 3.4 '정기 비례 역보정': 정기가 낮을수록 강하다(0 → ×low_hp_bonus_max)
	var mult: float = 1.0 + (Data.num(J, "jakdu_ganglim.low_hp_bonus_max", 1.5) - 1.0) * (1.0 - hp_ratio)
	var dmg: float = Data.num(J, "jakdu_ganglim.damage", 45.0) * mult
	var kb: float = Data.num(J, "jakdu_ganglim.knockback_u", 1.4)
	var n: int = em.query_circle(pp, r, _buf, BUF_N)
	for k in n:
		var s: int = _buf[k]
		if not em.is_alive(s):
			continue
		var d: Vector2 = em.pos_of(s) - pp
		em.queue_hit(s, dmg, K.DmgColor.RED, false, d.normalized() if d.length_squared() > 1.0 else Vector2.RIGHT, kb)
	var p: Player = Game.player as Player
	if p != null and p.hit != null:
		p.hit.iframe_left = maxf(p.hit.iframe_left, Data.num(J, "jakdu_ganglim.iframe_sec", 0.25))
	jakdu_pulses += 1
	Events.wave_event.emit(&"jakdu_pulse", {"pos": pp, "radius_px": r, "mult": mult, "hits": n, "index": jakdu_pulses})


# ─── 뒷전 풀어먹이기(옛 20분 판 19:15~20:00, 스테이지 1 에는 없음) ──────────────────────────────────────

func _dwitjeon_begin(_em: EnemyManager) -> void:
	if dw_active:
		return
	var D: String = "waves_stage1"
	var fwd: Vector2 = _fwd()
	var c: Vector2 = Game.player.global_position + fwd * Data.num(D, "geori_dwitjeon_rules.center_offset_forward", 5.0) * K.UNIT_PX
	dw_pos = Formations.hex7(c, Data.num(D, "geori_dwitjeon_rules.spacing", 3.5) * K.UNIT_PX, fwd.angle())
	dw_serv.resize(dw_pos.size())
	dw_serv.fill(int(Data.num(D, "geori_dwitjeon_rules.servings_per_gongmulsang", 2)))
	dw_count = 0
	dw_t0 = Game.stage_sec()
	_dw_drain_left = 0.0
	dw_active = true
	_log("dwitjeon tables=%d" % dw_pos.size())


func _run_dwitjeon(_t: float, dt: float, em: EnemyManager) -> void:
	if not dw_active:
		return
	_dw_drain_left -= dt
	if _dw_drain_left > 0.0:
		return
	var tick: float = _rtf("dwitjeon.drain_tick_sec", 1.0)
	_dw_drain_left = tick
	var drain: float = Data.num("waves_stage1", "geori_dwitjeon_rules.han_drain_per_sec", 0.05) * tick
	for i in dw_pos.size():
		if dw_serv[i] <= 0:
			continue
		var n: int = em.query_circle(dw_pos[i], dw_radius, _buf, 256)
		for k in n:
			var s: int = _buf[k]
			if not em.is_alive(s) or (em.flags[s] & EnemyManager.F_PULLIL) != 0:
				continue
			var tier: StringName = em.tier_of(s)
			if tier != K.TIER_COMMON and tier != K.TIER_MINION:
				continue
			em.queue_hit(s, em.han_max[s] * drain, K.DmgColor.WHITE)


# ─── 퇴송 → 정적 → 보스 ────────────────────────────────────────────────

## 19:58 보스전 화면 정리: 풀릴 기색 = 해원, 나머지 = 퇴송(연기처럼 물러남, 원혼 구슬 50%, 살 없음).
func _pre_clear(em: EnemyManager) -> void:
	phase = Phase.PRE_CLEAR
	_phase_t = 0.0
	if _mb_state == 2:                       # !귀신을 못 잡은 채 용의 시간이 왔다: 결계를 풀고 물러간다
		_vanish(em, em.slot_of(_mb_h))
		_mb_state = 3
		_mb_end_t = Game.stage_sec()
		_restore_geori_music()
		_log("midboss left before the boss")
	_close_gyeolgye()
	var swept: Vector2i = sweep_crowd(em, Data.num("waves_stage1", "boss.pre_clear_rule.toesong_orb_ratio", 0.5))
	var n_h: int = swept.x
	var n_t: int = swept.y
	if not em.has_method("vanish") and not em.has_method("despawn"):
		_fallback_clear_at = Game.stage_sec() + _rtf("pre_clear.fallback_clear_after_sec", 0.6)
	if dw_active:
		dw_active = false
	var vd: float = Data.num("waves_stage1", "boss.pre_clear_rule.vacuum_delay_sec", 0.8)
	if vd >= 0.0:
		_vacuum_at = Game.stage_sec() + vd           # 넋 구슬이 흩어진 뒤 전부 흡수(몰아주기 레벨업)
	Events.wave_event.emit(&"pre_clear", {"haewon": n_h, "toesong": n_t})
	var op: Dictionary = {"time_sec": Game.stage_sec(), "haewon": n_h, "toesong": n_t, "vacuum_delay_sec": vd}
	Events.omen.emit(&"pre_clear", op)
	_log("pre_clear haewon=%d toesong=%d" % [n_h, n_t])


## 신령의 시험이 지금 시작해도 되는가(재설계 M6): 상자 귀신·강철이가 없고, 귀신 떼·포위·강한 귀신 예고가 떠 있지 않을 때.
func trial_may_begin(em: EnemyManager) -> bool:
	if _mb_state == 1 or _mb_state == 2:
		return false
	for c: Dictionary in _chest:
		var s: int = em.slot_of(int(c["h"]))
		if s >= 0 and em.is_alive(s):
			return false
	for e: Dictionary in _events:
		if int(e["st"]) == 1:
			return false
	for e2: Dictionary in _elites:
		if int(e2["st"]) == 1:
			return false
	return true


## 신령의 시험이 열릴 때 아직 서 있는 강한 귀신·상자 귀신·강철이: 상자를 남기고 물러난다(조용히 사라지지 않는다).
## 상자는 무대 안(무당에게서 max_r 안)에 떨어진다 — 화면 밖에 두고 잃지 않게.
func _sweep_payout(em: EnemyManager, s: int, pp: Vector2, max_r: float) -> void:
	var h: int = em.handle_of(s)
	var rel: Vector2 = em.pos_of(s) - pp
	if rel.length() > max_r:
		var q: Vector2 = pp + rel.limit_length(max_r)
		em.px[s] = q.x
		em.py[s] = q.y
	# 강한 귀신은 상자만 두고 물러난다
	var pk: PickupManager = Game.pickups as PickupManager
	if pk != null:
		pk.spawn_box(&"box_neokham", em.pos_of(s), Data.num("meta_economy", "income.neok_sources.box_neokham_elite", 60.0), 2 if h == _mb_h else 0)
	_vanish(em, s)
	if h == _mb_h and _mb_state == 2:
		_mb_state = 3
		_mb_end_t = Game.stage_sec()
		_restore_geori_music()
		_log("midboss left for the trial (box)")


## 둘레 귀신을 걷는다(용 앞 정리 · 신령의 시험): 물러남(구슬 xp × ratio). 반환 (상자를 남긴 강한 귀신 수, 물러난 수).
## payout_r > 0(신령의 시험): 강한 귀신은 사라지지 않고 상자를 남긴다(_sweep_payout, 무당에게서 payout_r 안).
func sweep_crowd(em: EnemyManager, ratio: float, payout_r: float = 0.0) -> Vector2i:
	var pp: Vector2 = Game.player.global_position
	var n: int = em.query_circle(pp, 40.0 * K.UNIT_PX, _buf, BUF_N)
	var vfx_id: StringName = StringName(String(_rt.get("pre_clear", {}).get("toesong_vfx", "vfx_eodukssini_vanish")))
	var vfx_cap: int = int(_rtf("pre_clear.toesong_vfx_cap", 40))
	var has_vanish: bool = em.has_method("vanish")
	var can_despawn: bool = has_vanish or em.has_method("despawn")
	var vp: VfxPlayer = Game.vfx as VfxPlayer
	var pk: PickupManager = Game.pickups as PickupManager
	var n_h: int = 0
	var n_t: int = 0
	var shown: int = 0
	var xp_of: Dictionary = {}                      # 성능(M3 반복 2): 종 id → xp (한 번에 수백 마리 — 종마다 한 번만 찾는다)
	for k in n:
		var s: int = _buf[k]
		if not em.is_alive(s):
			continue
		if payout_r > 0.0 and (em.flags[s] & EnemyManager.F_ELITE_PLUS) != 0:
			_sweep_payout(em, s, pp, payout_r)
			n_h += 1
			continue
		var pos: Vector2 = em.pos_of(s)
		var sid: StringName = em.species_id_of(s)
		var xpv: Variant = xp_of.get(sid)
		if xpv == null:
			xpv = float(Data.enemy(String(sid)).get("xp", 1))
			xp_of[sid] = xpv
		var xp: float = xpv
		if pk != null:
			pk.queue_orb(pos, xp * ratio)          # 한 틱에 수백 개 대신 줄 → 틱마다 나눠 놓는다(P2 요청 6, 재설계 M4 반복 2 B)
		if vp != null and shown < vfx_cap and absf(pos.x - pp.x) < 11.0 * K.UNIT_PX and absf(pos.y - pp.y) < 7.0 * K.UNIT_PX:
			vp.play(vfx_id, pos)
			shown += 1
		if has_vanish:
			em.vanish(s)
		elif can_despawn:
			_vanish(em, s)
		n_t += 1
	return Vector2i(n_h, n_t)


func _begin_silence() -> void:
	phase = Phase.SILENCE
	_phase_t = 0.0
	n_at_boss = neok_ratio()
	boss_form = _decide_form(n_at_boss)
	arena_center = Game.player.global_position
	if arena_r > 0.0:
		arena_center = Game.clamp_to_map(arena_center, arena_r + K.UNIT_PX)   # 굿청이 맵 벽을 넘지 않게
	Audio.stop_music()
	if boss_species == _sky_id and sky_stage != null:
		sky_stage.fade_out(maxf(0.3, _silence_sec))        # 하늘로: 흰 빛이 화면을 덮는다
	Events.wave_event.emit(&"boss_silence", {"sec": _silence_sec, "form": boss_form, "n": n_at_boss, "arena_center": arena_center, "arena_r": arena_r})
	# 정적 세기(연출 전용): screen_fx 가 desat·vignette 를 읽는다(데이터 boss.silence_desat · silence_vignette, 없으면 screen_fx 기본값)
	var sp: Dictionary = {"time_sec": Game.stage_sec(), "sec": _silence_sec, "arena_center": arena_center, "arena_r": arena_r}
	var sd: Dictionary = Data.get_value("waves_stage1", "boss", {}) as Dictionary
	if sd.has("silence_desat"):
		sp["desat"] = float(sd["silence_desat"])
	if sd.has("silence_vignette"):
		sp["vignette"] = float(sd["silence_vignette"])
	Events.omen.emit(&"silence", sp)
	_log("silence N=%.3f form=%s" % [n_at_boss, boss_form])


## 캐논 3.4: N ≥ 0.55 한형, ≤ 0.45 살형, 그 사이 살기 ≥ 50 이면 살형.
func _decide_form(n: float) -> StringName:
	var B: String = "waves_stage1"
	if n >= Data.num(B, "boss.form_rule.han_if_neok_ratio_gte", 0.55):
		return &"han"
	if n <= Data.num(B, "boss.form_rule.sal_if_neok_ratio_lte", 0.45):
		return &"sal"
	return &"sal" if Game.salgi >= Data.num(B, "boss.form_rule.tiebreak_salgi_gte_for_sal", 50.0) else &"han"


func _spawn_boss(em: EnemyManager) -> void:
	if boss_species == _sky_id:
		_spawn_sky_boss(em)
		return
	phase = Phase.BOSS
	_phase_t = 0.0
	var pos: Vector2 = Game.player.global_position + _fwd() * Data.num("waves_stage1", "boss.spawn_dist_u", 8.0) * K.UNIT_PX
	boss_h = em.spawn(boss_species, pos, {"form": boss_form, "no_recycle": true})
	if em.has_method("boss_form_of"):
		# enemies(bigs) 가 형태를 정하고 boss_spawned 를 낸다 — 그쪽 값을 따른다
		var f: StringName = StringName(em.call("boss_form_of", em.slot_of(boss_h))) if boss_h >= 0 else &""
		if f != &"":
			boss_form = f
	else:
		Events.boss_spawned.emit(boss_h, boss_species, boss_form)
	if _boss_music_cue != "" and boss_species == _dragon_id:
		Events.music_cue.emit(StringName(_boss_music_cue))      # M4: boss.music_cue(용 전용 곡이 생기면 데이터로)
	else:
		Events.music_cue.emit(StringName("mus_boss_yeokryeo_%s" % boss_form))
	var ent: float = Data.num("waves_stage1", "boss.entrance_sec", 3.0)
	Events.wave_event.emit(&"boss", {"species": boss_species, "form": boss_form, "handle": boss_h, "arena_center": arena_center, "arena_r": arena_r,
		"entrance_sec": ent, "dragon": boss_species == _dragon_id})
	Events.omen.emit(&"boss_entrance", {"time_sec": Game.stage_sec(), "sec": ent, "species": boss_species, "handle": boss_h, "pos": pos,
		"arena_center": arena_center, "arena_r": arena_r})
	_log("boss %s form=%s h=%d" % [boss_species, boss_form, boss_h])
	if boss_h < 0:
		boss_kind = K.KIND_TOECHI
		_resolve_boss()


func _arena_step(dt: float = K.TICK_DT, dragon: bool = false) -> void:
	var p: Player = Game.player as Player
	if p == null:
		return
	if arena_r <= 0.0:                  # 흑룡 등장 중(굿청 아직 없음)
		_release_arena()
		return
	var rel: Vector2 = p.global_position - arena_center
	var outside: bool = rel.length() > arena_r
	if outside != _arena_slowed:
		_arena_slowed = outside
		var om: float = _dragon_out_mult if dragon else Data.num("waves_stage1", "boss.arena.outside_speed_mult", 0.5)
		p.speed_mult_ext = om if outside else 1.0
	if outside and dragon and _dragon_pull > 0.0:
		# 흑룡 굿청(05 §2): 밖이면 감속 + 부드럽게 안으로 당김(피해 없음)
		p.global_position -= rel.normalized() * minf(_dragon_pull * dt, rel.length() - arena_r + 0.5)


func _release_arena() -> void:
	if _arena_slowed:
		_arena_slowed = false
		var p: Player = Game.player as Player
		if p != null:
			p.speed_mult_ext = 1.0


# ─── 흑룡(M4 L, docs/redesign/05 §7.6) ───────────────────────────────

## 흑룡 소환: boss.adds 공급 규칙(풀·간격·묶음) + 최소 수는 용 페이즈별(summons.min_alive_by_phase), 최대 summons.max_alive.
## 화면 가장자리(ring_point)에서. 용 부위(19 슬롯)는 셈에서 뺀다.
func _dragon_supply(dt: float, em: EnemyManager, dr: DragonBoss, t: float) -> void:
	var base: int = dr.summon_target()
	if base <= 0:
		_interval_left = 0.0
		return
	var ids: Array[StringName] = _boss_adds.get("ids", _cur_ids)
	if ids.is_empty():
		return
	var w: PackedFloat32Array = _boss_adds.get("w", _cur_w)
	var gate: PackedFloat32Array = _boss_adds.get("gate", _cur_gate)
	var salgi: float = Game.salgi
	_opts_common["han_mult"] = 1.0 + salgi_han_per_point * salgi
	var target: int = mini(int(float(base) * stage_density * (1.0 + salgi_spawn_per_point * salgi)), dr.summon_max())
	var alive: int = em.active_count - dr.parts_alive()
	var floor_n: int = int(float(target) * floor_ratio)
	if alive < floor_n:
		for k in mini(floor_n - alive, refill_per_tick):
			_spawn_pick(em, ids, w, gate, t)
		alive = em.active_count - dr.parts_alive()
	_interval_left -= dt
	if _interval_left <= 0.0:
		_interval_left = maxf(0.05, float(_boss_adds.get("interval", 1.2)))
		var room: int = mini(int(_boss_adds.get("batch", 3)), target - alive)
		for b in room:
			_spawn_pick(em, ids, w, gate, t)


## 디버그(--dragon-respawn-after): 두 번째 머리를 붙인 뒤 Bigs 아래 용 노드 이름과 EM 에 남은 용 부위(F_EXT_DRAW) 수를 찍는다.
## 기대: 노드 "Dragon" 하나, 부위 19(머리 1 + 마디 18) — 옛 마디 슬롯이 남지 않고 이름이 겹치지 않음(리뷰 지적, M4 반복 1).
func _dbg_twice_check(em: EnemyManager) -> void:
	var names: PackedStringArray = PackedStringArray()
	var bigs: Node = em.get_node_or_null(^"Bigs")
	if bigs != null:
		for c: Node in bigs.get_children():
			if String(c.name).begins_with("Dragon"):
				names.append("%s%s" % [c.name, "(freeing)" if c.is_queued_for_deletion() else ""])
	var parts: int = 0
	for q in em.active_count:
		var j: int = em.active[q]
		if (em.flags[j] & EnemyManager.F_EXT_DRAW) != 0 and em.is_alive(j):
			parts += 1
	var dr: DragonBoss = DragonBoss.active()
	_log("debug dragon twice check nodes=[%s] ext_draw_parts=%d dragon_parts=%d head_h=%d boss_h=%d" % [",".join(names), parts,
		dr.parts_alive() if dr != null else -1, dr.head_handle() if dr != null else -1, boss_h])


## 용 HP 0(dragon_died, 시뮬 틱 안): 국면 RESOLVED(레벨업 카드 보류) + 굿청 풀기 + 공급 정지. boss_resolved 는 연출이 끝난 뒤.
func _on_dragon_died(_pos: Vector2) -> void:
	if phase != Phase.BOSS:
		return
	phase = Phase.RESOLVED
	_phase_t = 0.0
	_dragon_end = true
	_dragon_seq_done = false
	_dragon_seq_bt = -1.0
	_release_arena()
	_log("dragon died -> finish at bt=%.2f (beat clock)" % _dragon_total)


## 연출(N/D, 렌더 _process)이 끝을 알림 — 로그만. 마침 시각은 이 신호가 아니라 박 시계(_dragon_total)로 정한다(재설계 M4 반복 2 B:
## 렌더 프레임에 묶인 신호로 판을 끝내면 배속·창/헤드리스에 따라 마침 틱이 갈렸다).
func _on_dragon_seq_done() -> void:
	if _dragon_seq_done:
		return
	_dragon_seq_done = true
	var dr: DragonBoss = DragonBoss.active()
	_dragon_seq_bt = dr.death_t() if dr != null else -1.0
	if Game.autotest:
		print("[dragon] %s sequence done bt=%.2f by=cine" % [K.fmt_time(Game.stage_sec()), _dragon_seq_bt])


## RESOLVED 에서 매 틱: 박 시계가 death.total_beats 에 닿으면(연출 신호와 무관, 결정론) → 머리 처치 → 해결 → (정산 건너뜀) 마침.
func _dragon_wait() -> void:
	var dr: DragonBoss = DragonBoss.active()
	var bt: float = dr.death_t() if dr != null else _dragon_total
	if bt < _dragon_total - 0.0001:
		return
	_dragon_end = false
	if Game.autotest:
		print("[dragon] %s finish bt=%.2f by=beats cine=%s" % [K.fmt_time(Game.stage_sec()), bt,
			("%.2f" % _dragon_seq_bt) if _dragon_seq_done else "-"])
	boss_kind = K.KIND_TOECHI
	if dr != null:
		dr.finish_kill()
	_resolve_boss()
	if _dragon_skip_settle:
		route = _dragon_route
		_finish(true)


# ─── 검은 청룡(기획 2026-12 3단계) ─────────────────────────────────────

## 10:00: 하늘 무대로 옮긴다. 무대 = 화면 크기(구름 위), 시점은 맵 고정, 귀신은 나오지 않는다. 보스 체력바는 처음부터.
func _spawn_sky_boss(em: EnemyManager) -> void:
	phase = Phase.BOSS
	_phase_t = 0.0
	_release_arena()
	_close_gyeolgye()
	var u: float = K.UNIT_PX
	var cam: GameCamera = Game.camera as GameCamera
	var half: Vector2 = cam.view_half() if cam != null else Vector2(400.0, 225.0)
	var c: Vector2 = Vector2(Data.num("waves_stage1", "boss.sky.center_x_u", 0.0), Data.num("waves_stage1", "boss.sky.center_y_u", -300.0)) * u
	var rect: Rect2 = Rect2(c - half, half * 2.0)
	# 땅의 것은 두고 간다
	em.clear_all()
	if em.hazards != null:
		em.hazards.call("clear_all")
	var pk: PickupManager = Game.pickups as PickupManager
	if pk != null:
		pk.clear_all()
	Game.sky_on = true
	Game.sky_rect = rect
	var p: Player = Game.player as Player
	if p != null:
		p.global_position = c + Vector2(0.0, half.y * 0.5)
		p.vel = Vector2.ZERO
		p.knock = Vector2.ZERO
		p.store_prev()
	if cam != null:
		cam.lock_pos = c
		cam.lock_on = true
	arena_center = c
	arena_r = 0.0
	if sky_stage != null:
		sky_stage.begin(rect, 0.8)
	boss_form = &"sal"
	boss_h = em.spawn(boss_species, c + Vector2(half.x * 1.4, -half.y * 1.7), {"no_recycle": true})
	var s: int = em.slot_of(boss_h)
	if s < 0:
		boss_kind = K.KIND_TOECHI
		_resolve_boss()
		return
	sky_dragon = SkyDragonScript.new()
	em.get_node(^"Bigs").add_child(sky_dragon)
	em.bigs.set("sky", sky_dragon)
	sky_dragon.setup(em, s, boss_h, rect, sky_stage)
	Events.music_cue.emit(StringName(String(Data.get_value("waves_stage1", "boss.sky.music_cue", "mus_boss_yeokryeo_sal"))))
	Events.wave_event.emit(&"boss", {"species": boss_species, "form": boss_form, "handle": boss_h, "arena_center": c, "arena_r": 0.0,
		"entrance_sec": 3.0, "dragon": false, "sky": true})
	_log("sky boss %s h=%d rect=%s" % [boss_species, boss_h, str(rect)])


func _sky_step(dt: float, em: EnemyManager) -> void:
	var p: Node2D = Game.player
	if p == null or sky_dragon == null:
		return
	sky_dragon.tick(dt, p.global_position)
	if _dbg_resolve != &"" and _phase_t >= _dbg_resolve_after:
		_dbg_resolve_after = 1e9
		sky_dragon.debug_kill()
	if sky_dragon.done:
		_sky_finish(em)


## 처치 이야기가 끝났다: 머리 슬롯 처치(기록·넋) → 정산 없이 판 마침(ending = cheongryong, 보상 '청룡의 혼').
func _sky_finish(em: EnemyManager) -> void:
	var sd: SkyDragonScript = sky_dragon
	sky_dragon = null
	em.bigs.set("sky", null)
	if sd != null:
		sd.queue_free()
	_sky_won = true
	var s: int = em.slot_of(boss_h)
	if s >= 0:
		em.kill_now(s, K.KIND_TOECHI, &"sky")      # → _on_enemy_killed → _resolve_boss(국면 RESOLVED)
	if phase == Phase.BOSS:
		boss_kind = K.KIND_TOECHI
		_resolve_boss()
	route = &"cheongryong"
	_finish(true)


func _resolve_boss() -> void:
	phase = Phase.RESOLVED
	_phase_t = 0.0
	_release_arena()
	var nr: float = neok_ratio()
	n_final = nr
	Events.boss_resolved.emit(boss_h, boss_kind, n_final)
	Events.wave_event.emit(&"boss_resolved", {"kind": boss_kind, "n": nr, "n_final": n_final})
	_log("boss resolved kind=%s N=%.3f N_final=%.3f in %.1fs" % [boss_kind, nr, n_final, Game.stage_sec() - boss_time])


# ─── 정산 ──────────────────────────────────────────────────────────────

func _begin_settlement(r: StringName) -> void:
	_release_arena()
	route = r
	phase = Phase.SETTLE
	_phase_t = 0.0
	settle_t = 0.0
	lump_idx = 0
	lump_t = 0.0
	lumps_done = 0
	wongwi_done = 0
	lumps.clear()
	_saja_done_at = -1.0
	# 저승사자: enemies(bigs)가 개체를 지원하면 개체가 정산을 맡는다 — 덩어리·원귀 깨움·settlement_started/progress 를
	# bigs 가 낸다(같은 일을 여기서 또 하면 덩어리·배너·음악 큐가 두 번 난다). 디렉터는 완료 신호를 기다려 마무리만 한다.
	saja_h = -1
	var em: EnemyManager = Game.enemies as EnemyManager
	if r == &"timeout" and em != null and boss_h >= 0 and em.slot_of(boss_h) >= 0:
		var drl: DragonBoss = DragonBoss.active()
		if drl != null:
			drl.leave(&"timeout")         # 흑룡: 몸마디·예고·장판을 먼저 지우고 dragon_left(&"timeout")
		_vanish(em, em.slot_of(boss_h))  # 굿판이 닫힌다: 보스는 보상·결말 없이 물러난다(스테이지 1 = 13:30 흑룡, 사자가 오는 동안 맞지 않게)
	if em != null and em.has_method("boss_form_of"):
		var ro: StringName = &"bow" if r == &"saja_bow" else (&"forced" if r == &"timeout" else &"sal_geodum")
		var sp: Vector2 = Game.player.global_position + Vector2(0, -2.0 * K.UNIT_PX)
		saja_h = em.spawn(StringName(String(Data.get_value("waves_stage1", "settlement.saja_id", "chaser_jeoseung_saja"))), sp,
			{"route": ro, "no_recycle": true})
	if saja_h >= 0:
		_log("settlement %s (saja h=%d)" % [r, saja_h])
		return
	var params: Dictionary = {"route": r, "n_final": n_final, "n": n_at_boss, "form": boss_form}
	if r == &"sal_geodum":
		var E: String = "combat_core"
		var nl: int = int(Data.num(E, "run_end.E3_sal_geodum.lumps", 3))
		var rr: float = Data.num(E, "run_end.E3_sal_geodum.lump_ring_radius_u", 9.0) * K.UNIT_PX
		var a0: float = _fwd().angle()
		lumps.clear()
		for k in nl:
			lumps.append(Game.player.global_position + Vector2.from_angle(a0 + TAU * float(k) / float(nl)) * rr)
		_lump_wongwi.resize(nl)
		_lump_wongwi.fill(-1)
		params["lumps"] = lumps
		_lump_begin(0)
	# 개체 저승사자가 없으면 WavePresenter 가 저승사자를 그리고 덩어리는 여기서 돌린다
	params["saja_handle"] = saja_h
	var tx: Dictionary = _tele_text(String(r))
	params["title_ko"] = String(tx.get("title_ko", ""))
	params["hint_ko"] = String(tx.get("hint_ko", ""))
	Events.settlement_started.emit(r, params)
	_log("settlement %s" % r)


func _lump_begin(k: int) -> void:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null or k >= lumps.size():
		return
	lump_idx = k
	lump_t = 0.0
	var E: String = "combat_core"
	var nw: int = int(Data.num(E, "run_end.E3_sal_geodum.wongwi_per_lump", 1))
	var ne: int = int(Data.num(E, "run_end.E3_sal_geodum.escort_per_lump", 8))
	var top: StringName = _top_toechi_species(k)
	var c: Vector2 = lumps[k]
	for i in nw:
		var h: int = em.spawn(top, c, {"wongwi": true, "elite_plus": true, "no_recycle": true, "han_mult": _rtf("settlement.wongwi_han_mult", 6.0)})
		if i == 0:
			_lump_wongwi[k] = h
	var pts: PackedVector2Array = Formations.ring_with_gaps(c, 1.6 * K.UNIT_PX, ne, PackedFloat32Array(), 0.0, 4.0, &"event")
	_spawn_list(em, [String(top)], pts, {"no_recycle": true, "event": true})
	Events.wave_event.emit(&"sal_lump", {"index": k, "pos": c, "wongwi": top})


## 원귀 원종: 이번 런 퇴치 수 상위 종(07 elite_wongwi.from_species). k 번째 덩어리 = k 번째 순위.
func _top_toechi_species(k: int) -> StringName:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em != null and em.has_method("top_toechi_species"):
		return StringName(em.call("top_toechi_species", k))
	var arr: Array = []
	for sp: Variant in _toechi_by_sp.keys():
		if String(sp).begins_with("enm_"):
			arr.append([int(_toechi_by_sp[sp]), sp])
	arr.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	if arr.is_empty():
		return &"enm_dalgyal_gwisin"
	return StringName(String(arr[mini(k, arr.size() - 1)][1]))


## bigs 저승사자의 진행 신호: done == total 이고 progress 1 이면 정산 끝(사자가 물러나는 동안 기다렸다 마무리).
func _on_settlement_progress(r: StringName, done: int, total: int, progress: float) -> void:
	if phase != Phase.SETTLE or saja_h < 0 or r != route:
		return
	if route == &"sal_geodum":
		lumps_done = done
	if done >= total and progress >= 1.0 and _saja_done_at < 0.0:
		_saja_done_at = settle_t
		_log("settlement %s done by saja (%d/%d)" % [r, done, total])


func _settle_step(dt: float, t: float, em: EnemyManager) -> void:
	settle_t += dt
	if saja_h >= 0:
		if route == &"sal_geodum" and _saja_done_at < 0.0:
			_supply(dt, em, 1.0, _boss_adds.get("ids", _cur_ids), _boss_adds.get("w", _cur_w), _boss_adds.get("gate", _cur_gate),
				int(_rtf("settlement.sal_geodum_trickle_min_alive", 16)), 1.5, 2, t)
		var gone: bool = em.slot_of(saja_h) < 0
		var win: bool = route != &"timeout"
		if _saja_done_at >= 0.0 and (gone or settle_t - _saja_done_at >= _rtf("settlement.saja_exit_wait_sec", 3.2)):
			_finish(win)
		elif gone and _saja_done_at < 0.0:
			_finish(win)  # 사자가 신호 없이 사라짐(외부 정리)
		else:
			var cap: float = _rtf("settlement.saja_max_sec_" + String(route), 150.0 if route == &"sal_geodum" else 20.0)
			if settle_t >= cap:
				_log("settlement %s safety timeout" % route)
				_finish(win)
		return
	match route:
		&"saja_bow":
			if settle_t >= _rtf("settlement.saja_bow_sec", 6.5):
				_finish(true)
		&"timeout":
			if settle_t >= _rtf("settlement.timeout_sec", 3.0):
				_finish(false)
		&"sal_geodum":
			var per: float = Data.num("combat_core", "run_end.E3_sal_geodum.collect_sec_per_lump", 30.0)
			if lump_idx < lumps.size():
				var trickle: int = int(_rtf("settlement.sal_geodum_trickle_min_alive", 16))
				_supply(dt, em, 1.0, _boss_adds.get("ids", _cur_ids), _boss_adds.get("w", _cur_w), _boss_adds.get("gate", _cur_gate),
					trickle, 1.5, 2, t)
				lump_t += dt
				var killed: bool = bool(Data.get_value("combat_core", "run_end.E3_sal_geodum.kill_wongwi_completes_lump", true)) \
					and _lump_wongwi[lump_idx] == -1 and lump_t > 1.0
				var prog: float = clampf(lump_t / per, 0.0, 1.0)
				if killed:
					prog = 1.0
				_prog_emit_left -= dt
				if _prog_emit_left <= 0.0 or prog >= 1.0:
					_prog_emit_left = _rtf("settlement.progress_emit_sec", 0.25)
					Events.settlement_progress.emit(route, lumps_done, lumps.size(), prog)
				if prog >= 1.0:
					lumps_done += 1
					Events.wave_event.emit(&"sal_lump_done", {"index": lump_idx, "pos": lumps[lump_idx]})
					if lumps_done < lumps.size():
						_lump_begin(lumps_done)
					else:
						lump_idx = lumps.size()
						settle_t = 0.0
			elif settle_t >= 3.0:
				_finish(true)


func _finish(victory: bool) -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	_release_arena()
	_result = {
		"victory": victory, "ending": route, "boss_form": boss_form, "boss_kind": boss_kind,
		"n_ratio": n_at_boss, "n_final": n_final, "time_sec": Game.stage_sec(),
		"daehaewon": dw_count, "lumps_done": lumps_done, "wongwi_done": wongwi_done,
		"jakdu_pulses": jakdu_pulses,
	}
	if _sky_won and victory:
		_result["soul"] = "cheongryong"           # 보상: 청룡의 혼(autoload/save.gd 가 프로필 souls 에 더한다)
	Events.stage_finished.emit(_result)
	_log("stage_finished %s" % str(_result))
	_bridge_run_end.call_deferred(victory)


## 안전망: run.gd 가 stage_finished 를 받아 Game.end_run 한다. 신호 처리 뒤에도 런이 열려 있으면(구독 누락) 여기서 닫는다.
func _bridge_run_end(victory: bool) -> void:
	if not Game.run_active:
		return
	var rr: Node = Game.run_root
	if rr != null and is_instance_valid(rr) and rr.has_method("_finish"):
		rr.call("_finish", victory, _result)
	else:
		Game.end_run(victory, _result)
