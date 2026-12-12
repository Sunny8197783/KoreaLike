extends Node
## 가시성 기준 캡처(디버그 빌드 전용, `--vis-stats`). DebugTools 가 인자를 보면 붙인다. 소유: 가시성 캡처 담당.
## 게임 규칙·연출은 건드리지 않는다. 하는 일은 두 가지뿐:
##   1) 지정 게임 시각 근처(lead 초 전부터)만 배속을 1로 낮췄다가(--speed 빨리감기 → 1배속 화면) 창이 끝나면 되돌린다.
##   2) step 초(게임 시각)마다 화면을 PNG 로 저장하고 그 순간 화면 수치를 [vis] 줄 + vis_stats.jsonl 로 남긴다.
## 인자(`--` 뒤):
##   --vis-stats                켜기
##   --vis-at=180,480,...       캡처 시각(게임 초, 오름차순)
##   --vis-dur=4 --vis-step=0.5 --vis-lead=2   창 길이·간격·앞당김(초)
##   --vis-out=<절대 경로>       출력 폴더(<out>/<mmss>/shot_NN.png)
##   --vis-scale=3              저장 배율(640×360 내부 화면을 최근접 ×3 = 1920×1080 창과 같은 픽셀)
##   --vis-zone=1               (재설계 M1 반복 2 검사용) 창이 열릴 때 무당 자리에 위험 장판(흉살, 해칭)·원 예고(피해 0)를,
##                              옆에 이로운 땅(맑은 물)을 놓는다 — '자홍 장판 안의 무당'·'이로운 땅 색'을 늘 같은 조건으로 찍는다.
##                              이 인자를 줄 때만 시뮬이 바뀐다(검사 전용).
##   --vis-stress=N             (재설계 M2 반복 2 최악 성능 검사) 캡처 시각(target)에 9:00 풀의 일반 잡귀 N 마리를 화면을 덮는
##                              타원 해바라기 꼴(가로 ±9.5u·세로 ±5.4u, 가운데 1.4u 비움)로 소환하고, +0.5초에 벽사 부적 폭발
##                              (PickupManager.spawn_special(&"talisman_bomb") 을 튐 끝난 채 발밑에)과 레벨업 사건(run._level_burst(2):
##                              0.45초 0.25배 슬로모션 + 밀어내기 + PowerFx 충격파)을 함께 건다 = 꽉 찬 화면 + 떼 처치 + 부적 + 레벨업 슬로.
##   --vis-stress-fx=0.5        소환 → 부적·레벨업 사건 간격(게임 초). 프로파일에서 '산 무리' 구간을 길게 볼 때 늘린다.
##                              --vis-zone=1 과 같이 주면 자홍 장판·예고도 깔린다. 이 인자를 줄 때만 시뮬이 바뀐다(검사 전용).
##   --vis-noshot               (재설계 M3-G2 측정) PNG 를 저장하지 않고 수치만 남긴다 — 헤드리스(--headless)에서도 돈다.
##   --vis-cover=1              (재설계 M3-G2) 창(target ~ target+dur) 안 매 프레임 공격 덮음을 재서 평균·최대를 낸다:
##                              [vis] cover 한 줄 + <out>/vis_cover.jsonl. 무구별 값은 그 무구의 탄(ProjectilePool, 칸 wslot)까지 합친 것.
##                              --wpn=clear,<id>:<lv> --wpn-lock(weapon_manager) 과 같이 쓰면 무구 하나·레벨 하나의 덮음 예산을 잰다.
##   --vis-on=<사건>[@<첫 인자>]:<초>[+<초>...][,...]   (재설계 M4 통합) 사건 캡처 — 시각이 판마다 달라지는 순간(용 등장·전환·처치)을
##                              잡는다. 사건 신호가 오면 그 자리에서 1배속으로 낮추고 신호 시각 + 각 초(게임 초)에 한 장씩, 마지막 장 뒤 배속을 되돌린다.
##                              <사건> = Events 신호 이름, 줄임말 dragon_phase = dragon_phase_changed. @<첫 인자> 를 주면 첫 인자(str)가 같을 때만
##                              (예: dragon_entrance@1, dragon_phase@3, dragon_pattern@dr_coil). 장은 <out>/<사건>_<n>/shot_NN.png —
##                              n = 첫 인자가 정수면 그 값(단계·페이즈), 아니면 몇 번째인지. 판이 끝난 뒤(결과 화면, 게임 시계 멈춤)에는 처리 시계 초로 센다
##                              (예: run_ended:0.8+2.5 와 --result-hold=4). 사건 창(첫 신호 ~ 예약 장 모두 찍힘)도 [vis] window 줄을 낸다(at=<사건>_<n>).
##   --vis-stress-on=<사건>[@<첫 인자>]  --vis-stress=N 을 정한 시각 대신 그 사건 + --vis-stress-delay(기본 0.3초)에 건다(한 번).
## 흑룡(재설계 M4 통합): 장마다 dragon=페이즈/체력%/패턴 · dr_sim_us(지난 틱 시뮬) · dr_render_ms · dr_cine_us, 창 줄에 dr_sim/dr_render/dr_cine 평균·최대.
## 성능 수치(모든 캡처): 앞 장 이후 프레임(캡처 프레임·그 다음 프레임 제외)의 frame_ms_avg/p95/max·fps_clean·proc_ms_avg.
##   창이 끝나면 [vis] window 한 줄 + <out>/vis_window.jsonl 한 줄: 창 전체(target 부터) 프레임 시간 avg/p95/p99/max, 장별 fps_clean
##   최소, draw call·화면 안 적·이펙트·입자 방출기·피해 숫자 최댓값(--vis-stress 면 stress=N, 실제 소환 수).
##   [vis] window_split 한 줄: 적 몸 그리기 준비(EnemyManager.render, stat_render_us)·구슬(PickupManager._process) ms avg/max,
##   무구 층 그리기(WeaponManager.stat_draw_us: 본 층·바닥 층·가산 층·TierFx _draw 합, M3 반복 2) wm_draw_ms avg/max,
##   뷰포트 렌더 CPU·GPU ms(RenderingServer 측정). 장별 [vis] 줄의 kt=[..] = 최근 처치 똑딱 음(C6 기준 반음, '!' = D7→D6 강세).
## 화면 글 분류(design/18 §5 표 아래, 11-25 갱신 — 위치 기준):
##   글 주인이 그린 프레임의 사각형(vis_rects, 640×360)을 읽는다. 'pos:' 키(붓 슬램·힌트 줄)는 위치로 가른다:
##   가운데 상자(x 0.25~0.75W, y 0.2~0.75H) 안에 사각형 중심 → center, 그 밖에서 x 가 좌우 25% → edge, 위 → top, 아래 → bottom.
##   top = 위 띠/레인·시련 안내판, center = 가운데 큰 글(거리 카드·시련 큰 글자·거리 슬램·레벨업·가운데 붓), edge = 가장자리 레인·붓·힌트,
##   M5 반복 2: top:wave_slot = 위 글 칸(waves 의 한 칸), center:wave_act = 막 붓 글(0.8초), bottom:story = 아래 이야기 줄(ui/story_lane).
##   world = 월드 이름표(화신 원 카드는 world 이지만 예전과 비교하려고 center_n 에 1로 센다).
##   safe_n = 플레이어 안전 상자(플레이어 화면 좌표 x±72, y−72~+16) 와 겹치는 화면 공간 글 수(world 제외).
##   goal(목표 줄, design/19 §1.3)은 위치와 무관하게 top:goal 로 센다(가운데 슬롯 아님). goal_on = 이번 프레임 목표 줄이 그려졌는가.
## design/19 §8.2 지표(그림 수치는 tools/vis_measure.py): held_n = 손에 든 무기 수(HeldWeapon 이 이번 프레임 그린 것),
##   pl_hidden = 무적 점멸 숨김 틱(몸 대신 실루엣 — 최소값 계산에서 뺀다), streak = Juice.kill_streak, fx_crowd = Juice.fx_crowd.

const EM_ALIVE: int = 1
const EM_PULLIL: int = 2
const EM_WONGWI: int = 16
const EM_DYING: int = 64
const EM_NONHOSTILE: int = 65536
const EM_HIDDEN: int = 262144
const PR_ALIVE: int = 1
const PR_ENEMY: int = 2

var _at: PackedFloat32Array = PackedFloat32Array()
var _idx: int = 0
var _dur: float = 4.0
var _step: float = 0.5
var _lead: float = 2.0
var _out: String = ""
var _scale: int = 3
var _fast: int = 1
var _in_win: bool = false
var _next_shot: float = 0.0
var _shot_n: int = 0
var _busy: bool = false
var _nodes: Dictionary = {}
var _zone_test: bool = false
const HZ = preload("res://enemies/enemy_hazards.gd")
# --vis-stress=N(재설계 M2 반복 2): 9:00 분 풀(waves_stage1 minutes[9]) 일반 잡귀를 차례로 돌려 쓴다(무작위 아님).
const STRESS_POOL: Array[StringName] = [&"enm_dalgyal_gwisin", &"enm_gaekgwi", &"enm_cheonyeo_gwisin", &"enm_mongdal_gwisin",
	&"enm_mul_gwisin", &"enm_hosik_wonhon", &"enm_dokkaebi_bul", &"enm_yeongsan", &"enm_sangmun"]
const STRESS_RX_U: float = 9.5
const STRESS_RY_U: float = 5.4
const STRESS_HOLE: float = 0.15         # 정규 반지름 0.15 안은 비움(무당 몸 둘레 ≈1.4u)
var _stress_fx_at: float = 0.5         # 소환 뒤 부적·레벨업 사건까지(게임 초, --vis-stress-fx=초 로 바꿈 — 프로파일용으로 산 무리 구간을 늘릴 때)
var _stress_n: int = 0
var _stress_ph: int = 0                 # 0 대기 · 1 소환함 · 2 부적·레벨업 걸음
var _stress_got: int = 0
var _noshot: bool = false
var _cov_on: bool = false
# 창 안 매 프레임 덮음 누적(--vis-cover): 합·합집합·무구별(키 = atk_by 의 이름)
var _cv_n: int = 0
var _cv_sum: float = 0.0
var _cv_max: float = 0.0
var _cv_uni: float = 0.0
var _cv_uni_max: float = 0.0
var _cv_by: Dictionary = {}          # name -> [합, 최대]
var _cv_en: int = 0
# 사건 캡처(--vis-on, 재설계 M4 통합)
var _ev_specs: Array[Dictionary] = []   # {ev, sig, filt, offs, n}
var _ev_q: Array[Dictionary] = []       # 예약 장 {t 게임 초, rt 실시간 초, tag, off, n}
var _log_q: PackedStringArray = PackedStringArray()   # 처리기 안 로그 줄 → _process 에서 찍음
var _ev_win: String = ""                # 지금 재는 사건 창(첫 사건 tag) — 예약 장이 다 찍히면 [vis] window
var _ev_used: Dictionary = {}           # tag -> 쓴 횟수(같은 tag 되풀이 → _2, _3)
var _ev_sigs: Dictionary = {}           # 이어 둔 신호
var _stress_on: String = ""             # --vis-stress-on 사건 spec(<사건>[@인자])
var _stress_delay: float = 0.3
var _stress_ev_t: float = -1.0          # 사건 스트레스 소환 게임 시각(-1 = 없음)
var _proc_t: float = 0.0                # 처리 시계(_process delta 합 — --fixed-fps 면 프레임 × 1/60, 결과 화면 타이머와 같은 시계)
# 흑룡 창 통계(지난 틱 시뮬 µs · 렌더 ms · 연출 µs)
var _w_dr_n: int = 0
var _w_dr_sim: float = 0.0
var _w_dr_sim_max: float = 0.0
var _w_dr_ren: float = 0.0
var _w_dr_ren_max: float = 0.0
var _w_dr_cine: float = 0.0
var _w_dr_cine_max: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for s: String in DebugTools.arg("vis-at", "").split(",", false):
		_at.append(float(s))
	_dur = float(DebugTools.arg("vis-dur", "4"))
	_step = maxf(0.05, float(DebugTools.arg("vis-step", "0.5")))
	_lead = float(DebugTools.arg("vis-lead", "2"))
	_scale = maxi(1, int(DebugTools.arg("vis-scale", "3")))
	_out = DebugTools.arg("vis-out", "")
	if _out == "":
		_out = ProjectSettings.globalize_path("res://captures/vis")
	_fast = maxi(1, int(DebugTools.arg("speed", "1")))
	_zone_test = DebugTools.arg("vis-zone", "0") != "0"
	_stress_n = maxi(0, int(DebugTools.arg("vis-stress", "0")))
	_stress_fx_at = maxf(0.0, float(DebugTools.arg("vis-stress-fx", "0.5")))
	_noshot = DebugTools.arg("vis-noshot", "0") != "0"
	_cov_on = DebugTools.arg("vis-cover", "0") != "0"
	DirAccess.make_dir_recursive_absolute(_out)
	_parse_events(DebugTools.arg("vis-on", ""))
	_stress_on = DebugTools.arg("vis-stress-on", "")
	_stress_delay = maxf(0.0, float(DebugTools.arg("vis-stress-delay", "0.3")))
	if _stress_on != "":
		_connect_sig(_sig_of(_stress_on.get_slice("@", 0)))
	# 렌더 시간 측정(뷰포트 CPU·GPU ms) — 창 요약의 GPU/CPU 나눔용
	_vp_rid = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp_rid, true)
	# 창은 autoload/bg_window.gd 가 화면 밖 보통 창으로 보낸다(화면 밖이어도 그리기 계속 — 최소화만 멈춤).
	# 항상 위·포커스 금지는 사람 화면을 덮고 닫기·최소화 클릭을 버리므로 기본 끔. 눈으로 볼 때만 --vis-ontop=1.
	if DebugTools.arg("vis-ontop", "0") != "0" and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	# --vis-win=1920x1080(재설계 M4 반복 2 최악 FPS): 화면 밖 자동 창(BgWindow)일 때만 창 크기를 바꾼다. 위치는 그대로(화면 밖 왼쪽 위
	# 기준이라 커져도 화면 밖), 크기 바꿈은 MoveWindow 라 활성화·포커스 없음. 엔진 --resolution 은 시작 창이 화면 구석에 1/3 보여 쓰지 않는다.
	var vw: PackedStringArray = DebugTools.arg("vis-win", "").split("x", false)
	if vw.size() == 2 and DisplayServer.get_name() != "headless" and BgWindow.is_auto():
		var wpos: Vector2i = DisplayServer.window_get_position()
		DisplayServer.window_set_size(Vector2i(int(vw[0]), int(vw[1])))
		DisplayServer.window_set_position(wpos)
		print("[vis] window size=%s pos=%s" % [str(DisplayServer.window_get_size()), str(DisplayServer.window_get_position())])
	print("[vis] probe on at=%s dur=%.2f step=%.2f lead=%.2f scale=%d fast=%d stress=%d zone=%s out=%s" % [
		str(_at), _dur, _step, _lead, _scale, _fast, _stress_n, str(_zone_test), _out])


var _pf_last: int = 0          # 성능: 장 사이 프레임 시간·스크립트 시간 누적(캡처 프레임 제외)
var _pf_n: int = 0
var _pf_us: int = 0
var _pf_max: int = 0
var _pf_proc: float = 0.0
var _pf_list: PackedInt32Array = PackedInt32Array()   # 앞 장 이후 프레임 간격(us) — p95
# 창 전체(target ~ 끝) 요약 — [vis] window 줄·vis_window.jsonl
var _w_list: PackedInt32Array = PackedInt32Array()
var _w_fps_min: float = 1.0e9
var _w_dc_max: int = 0
var _w_en_max: int = 0
var _w_vfx_max: int = 0
var _w_part_max: int = 0
var _w_dn_max: int = 0
var _w_dying_max: int = 0
var _w_eproj_max: int = 0
var _w_shots: int = 0
# 프레임 나눔(창 target~끝, 측정 프레임만): 적 몸 그리기 준비(EnemyManager.render)·구슬 그리기 준비(PickupManager._process)·
# 뷰포트 렌더 CPU·GPU(ms 합/최대). Performance.TIME_PROCESS·TIME_PHYSICS_PROCESS 는 1초 창의 최댓값이라 프레임별 값으로 쓰지 않는다.
var _w_er: float = 0.0
var _w_er_max: float = 0.0
var _w_or: float = 0.0
var _w_or_max: float = 0.0
var _w_rcpu: float = 0.0
var _w_gpu: float = 0.0
var _w_gpu_max: float = 0.0
# 무구 층 그리기 비용(재설계 M3 반복 2, WeaponManager.stat_draw_us = 본 층·바닥 층·가산 층·TierFx _draw 합, 지난 완성 프레임)
var _w_wd: float = 0.0
var _w_wd_max: float = 0.0
var _w_wdp: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])   # 나눔 합(ms): 붓 획 · 본 층 · 바닥 층 · TierFx+가산
var _vp_rid: RID = RID()


func _process(delta: float) -> void:
	_proc_t += delta
	if not _log_q.is_empty():          # 신호 처리기가 쌓은 줄(처리기 안 print 는 0.8ms — 시뮬 틱 계측을 흐린다)
		for ln: String in _log_q:
			print(ln)
		_log_q.clear()
	var now_us: int = Time.get_ticks_usec()
	if (_in_win or _ev_win != "") and not _busy and _pf_last > 0:
		var dt_us: int = now_us - _pf_last
		_pf_n += 1
		_pf_us += dt_us
		_pf_max = maxi(_pf_max, dt_us)
		_pf_proc += Performance.get_monitor(Performance.TIME_PROCESS)
		_pf_list.append(dt_us)
		if _ev_win != "" or (_idx < _at.size() and Game.time_sec() >= _at[_idx]):
			_w_list.append(dt_us)
			_dragon_sample()
			var er: float = float(_g(Game.enemies, "stat_render_us", 0)) / 1000.0
			var orr: float = float(_g(Game.pickups, "stat_render_us", 0)) / 1000.0
			_w_er += er
			_w_er_max = maxf(_w_er_max, er)
			_w_or += orr
			_w_or_max = maxf(_w_or_max, orr)
			var wd: float = float(_g(Game.weapons, "stat_draw_us", 0)) / 1000.0
			_w_wd += wd
			_w_wd_max = maxf(_w_wd_max, wd)
			var wp: Variant = _g(Game.weapons, "stat_draw_part", null)
			if wp is PackedInt32Array and (wp as PackedInt32Array).size() >= 4:
				for q in 4:
					_w_wdp[q] += float((wp as PackedInt32Array)[q]) / 1000.0
			if _vp_rid.is_valid():
				var g: float = RenderingServer.viewport_get_measured_render_time_gpu(_vp_rid)
				_w_rcpu += RenderingServer.viewport_get_measured_render_time_cpu(_vp_rid)
				_w_gpu += g
				_w_gpu_max = maxf(_w_gpu_max, g)
	_pf_last = now_us
	if _busy:
		return
	if _stress_ev_t >= 0.0 and Game.run_active:
		var ts: float = Game.time_sec()
		if _stress_ph == 0 and ts >= _stress_ev_t:
			_stress_spawn()
		elif _stress_ph == 1 and ts >= _stress_ev_t + _stress_fx_at:
			_stress_fx()
			_stress_ev_t = -1.0
	if _ev_step():
		return
	if _ev_win != "" and _ev_q.is_empty():
		_ev_close()
	if _idx >= _at.size() or not Game.run_active:
		return
	var t: float = Game.time_sec()
	var target: float = _at[_idx]
	if not _in_win:
		if t >= target - _lead:
			Game.set_sim_speed(1)
			_in_win = true
			_next_shot = maxf(target, t)
			_shot_n = 0
			_nodes.clear()
			if _ev_win == "":
				_win_reset()
			if _zone_test:
				_place_test_zones()
		return
	if _cov_on and t >= target:
		_cover_sample()
	if t >= target + _dur + 0.001:
		_win_report(target)
		if _cov_on:
			_cover_report(target)
		_in_win = false
		_idx += 1
		if _ev_q.is_empty():
			Game.set_sim_speed(_fast)
		return
	if _stress_n > 0 and _stress_on == "":
		if _stress_ph == 0 and t >= target:
			_stress_spawn()
		elif _stress_ph == 1 and t >= target + _stress_fx_at:
			_stress_fx()
	if t >= _next_shot:
		_next_shot += _step
		_busy = true
		_capture(_mmss(target), t, _shot_n, false)


## --vis-zone: 무당 발밑 위험 장판(흉살 r 3u, 해칭) + 원 예고(r 2u, 피해 0, 창 끝까지 차오름) + 왼쪽 아래 맑은 물(r 1.6u).
func _place_test_zones() -> void:
	var em: Node = Game.enemies
	var hz: Node = em.get("hazards") as Node if em != null else null
	var pl: Node2D = Game.player
	if hz == null or pl == null:
		return
	var p: Vector2 = pl.global_position
	var life: float = _lead + _dur + 0.5
	hz.call("add_zone", HZ.ZKind.HYUNGSAL, p, 3.0 * K.UNIT_PX, life, 1.0, -1, 0.0)
	hz.call("add_tg", HZ.Shape.CIRCLE, p + Vector2(24, 8), Vector2.RIGHT, 2.0 * K.UNIT_PX, 0.0, life, 0.0, -1, HZ.Act.NONE)
	hz.call("add_zone", HZ.ZKind.MUL_CLEAR, p + Vector2(-120, 48), 1.6 * K.UNIT_PX, life, 0.0, -1, 0.0)
	print("[vis] test zones at %s t=%s" % [str(p.round()), K.fmt_time(Game.time_sec())])


## --vis-stress: 무당 둘레 화면을 덮는 타원 해바라기(황금각) 자리에 일반 잡귀 N 마리. EnemyManager.spawn(웨이브와 같은 API).
func _stress_spawn() -> void:
	_stress_ph = 1
	var em: EnemyManager = Game.enemies as EnemyManager
	var pl: Node2D = Game.player
	if em == null or pl == null:
		return
	var p: Vector2 = pl.global_position
	var ga: float = PI * (3.0 - sqrt(5.0))
	var got: int = 0
	for k in _stress_n:
		var rn: float = lerpf(STRESS_HOLE, 1.0, sqrt((float(k) + 0.5) / float(_stress_n)))
		var a: float = float(k) * ga
		var q: Vector2 = p + Vector2(cos(a) * STRESS_RX_U, sin(a) * STRESS_RY_U) * rn * K.UNIT_PX
		if em.spawn(STRESS_POOL[k % STRESS_POOL.size()], q) >= 0:
			got += 1
	_stress_got = got
	print("[vis] stress spawn n=%d got=%d active=%d t=%s" % [_stress_n, got, em.active_count, K.fmt_time(Game.time_sec())])


## --vis-stress +0.5초: 벽사 부적(튐 끝난 채 발밑 → 다음 틱에 주워 충격파) + 레벨업 사건(슬로모션·밀어내기·PowerFx).
func _stress_fx() -> void:
	_stress_ph = 2
	var pl: Node2D = Game.player
	if pl == null:
		return
	var p: Vector2 = pl.global_position
	var pm: PickupManager = Game.pickups as PickupManager
	var ti: int = -1
	if pm != null:
		ti = pm.spawn_special(&"talisman_bomb", p + Vector2(4, 0))
		if ti >= 0:
			pm.s_born[ti] = Game.game_tick - PickupManager.POP_TICKS
	var run: Node = _find("res://run/run.gd")
	var lv: bool = run != null and run.has_method(&"_level_burst")
	if lv:
		run.call(&"_level_burst", 2)
	print("[vis] stress fx talisman=%d level_burst=%s t=%s" % [ti, str(lv), K.fmt_time(Game.time_sec())])


func _win_reset() -> void:
	_stress_ph = 0
	_stress_got = 0
	_w_list.clear()
	_w_fps_min = 1.0e9
	_w_dc_max = 0
	_w_en_max = 0
	_w_vfx_max = 0
	_w_part_max = 0
	_w_dn_max = 0
	_w_dying_max = 0
	_w_eproj_max = 0
	_w_shots = 0
	_w_er = 0.0
	_w_er_max = 0.0
	_w_or = 0.0
	_w_or_max = 0.0
	_w_wd = 0.0
	_w_wd_max = 0.0
	_w_wdp = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	_w_rcpu = 0.0
	_w_gpu = 0.0
	_w_gpu_max = 0.0
	_cv_n = 0
	_cv_sum = 0.0
	_cv_max = 0.0
	_cv_uni = 0.0
	_cv_uni_max = 0.0
	_cv_by.clear()
	_cv_en = 0
	_w_dr_n = 0
	_w_dr_sim = 0.0
	_w_dr_sim_max = 0.0
	_w_dr_ren = 0.0
	_w_dr_ren_max = 0.0
	_w_dr_cine = 0.0
	_w_dr_cine_max = 0.0


## --vis-cover: 이번 프레임 화면 덮음(합·합집합·무구별)을 누적한다. 렌더 전용 읽기.
func _cover_sample() -> void:
	var view: Rect2 = _view_rect()
	var cov: Vector2 = atk_coverage(view)
	_cv_n += 1
	_cv_sum += cov.x
	_cv_max = maxf(_cv_max, cov.x)
	_cv_uni += cov.y
	_cv_uni_max = maxf(_cv_uni_max, cov.y)
	for part: String in _cov_by.split(",", false):
		var nm: String = part.get_slice(":", 0)
		var v: float = float(part.get_slice(":", 1))
		var a: Array = _cv_by.get(nm, [0.0, 0.0])
		a[0] = float(a[0]) + v
		a[1] = maxf(float(a[1]), v)
		_cv_by[nm] = a
	var em: Node = Game.enemies
	if em != null:
		var fl: PackedInt32Array = em.get("flags")
		var ex: PackedFloat32Array = em.get("px")
		var ey: PackedFloat32Array = em.get("py")
		var r: Rect2 = view.grow(8.0)
		var en: int = 0
		for i in fl.size():
			if (fl[i] & EM_ALIVE) != 0 and (fl[i] & EM_HIDDEN) == 0 and r.has_point(Vector2(ex[i], ey[i])):
				en += 1
		_cv_en += en


func _cover_report(target: float) -> void:
	var tag: String = "%02d%02d" % [int(target) / 60, int(target) % 60]
	var n: float = float(maxi(1, _cv_n))
	var by: Dictionary = {}
	var parts: PackedStringArray = PackedStringArray()
	for nm: String in _cv_by:
		var a: Array = _cv_by[nm]
		by[nm] = [snappedf(float(a[0]) / n, 0.001), snappedf(float(a[1]), 0.001)]
		parts.append("%s:%.3f/%.3f" % [nm, float(a[0]) / n, float(a[1])])
	var d: Dictionary = {"at": tag, "frames": _cv_n, "cover_avg": snappedf(_cv_sum / n, 0.001), "cover_max": snappedf(_cv_max, 0.001),
		"union_avg": snappedf(_cv_uni / n, 0.001), "union_max": snappedf(_cv_uni_max, 0.001), "by": by,
		"en_screen_avg": snappedf(float(_cv_en) / n, 0.1), "lv": Game.level, "t": snappedf(Game.time_sec(), 0.01)}
	var path: String = _out.path_join("vis_cover.jsonl")
	var f: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(JSON.stringify(d))
		f.close()
	print("[vis] cover at=%s frames=%d avg=%.3f max=%.3f union_avg=%.3f union_max=%.3f en_screen_avg=%.1f by=%s" % [
		tag, _cv_n, float(d.cover_avg), _cv_max, float(d.union_avg), _cv_uni_max, float(d.en_screen_avg), ",".join(parts)])


## 화면 사각형(월드 좌표) — 캔버스 변환의 역으로 화면 네 귀퉁이를 월드로. 헤드리스 창은 크기가 달라 stretch expand 로
## 보이는 칸이 넓어지므로, 기준 화면(프로젝트 viewport_width × height = 640×360)과 다르면 같은 가운데의 기준 크기로 자른다.
func _view_rect() -> Rect2:
	var vp: Viewport = get_viewport()
	var inv: Transform2D = vp.get_canvas_transform().affine_inverse()
	var vs: Vector2 = vp.get_visible_rect().size
	var a: Vector2 = inv * Vector2.ZERO
	var b: Vector2 = inv * vs
	var r: Rect2 = Rect2(a, b - a).abs()
	var base: Vector2 = Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width", 640)),
		float(ProjectSettings.get_setting("display/window/size/viewport_height", 360)))
	if absf(r.size.x - base.x) > 1.0 or absf(r.size.y - base.y) > 1.0:
		r = Rect2(r.get_center() - base * 0.5, base)
	return r


func _pct(sorted_us: PackedInt32Array, q: float) -> float:
	if sorted_us.is_empty():
		return 0.0
	return float(sorted_us[clampi(int(ceil(q * float(sorted_us.size()))) - 1, 0, sorted_us.size() - 1)]) / 1000.0


## 창 끝: 창 전체(target 부터) 프레임 시간 분포와 장별 최댓값 요약.
func _win_report(target: float) -> void:
	_win_report_tag(_mmss(target))


func _mmss(target: float) -> String:
	return "%02d%02d" % [int(target) / 60, int(target) % 60]


func _win_report_tag(tag: String) -> void:
	var srt: PackedInt32Array = _w_list.duplicate()
	srt.sort()
	var sum: int = 0
	for v: int in srt:
		sum += v
	var nfr: int = srt.size()
	var avg_ms: float = float(sum) / float(maxi(1, nfr)) / 1000.0
	var d: Dictionary = {"at": tag, "stress": _stress_n, "stress_got": _stress_got, "zone": _zone_test, "frames": nfr, "shots": _w_shots,
		"frame_ms_avg": snappedf(avg_ms, 0.01), "frame_ms_p95": snappedf(_pct(srt, 0.95), 0.01), "frame_ms_p99": snappedf(_pct(srt, 0.99), 0.01),
		"frame_ms_max": snappedf(_pct(srt, 1.0), 0.01), "fps_avg": snappedf(1000.0 / maxf(0.001, avg_ms), 0.1),
		"fps_min_shot": snappedf(_w_fps_min if _w_fps_min < 1.0e8 else 0.0, 0.1),
		"over_16_7": nfr - srt.bsearch(16700, false), "over_33_3": nfr - srt.bsearch(33300, false),
		"dc_max": _w_dc_max, "en_screen_max": _w_en_max, "vfx_max": _w_vfx_max, "particles_max": _w_part_max,
		"dmgnum_max": _w_dn_max, "dying_max": _w_dying_max, "eproj_max": _w_eproj_max,
		"en_render_ms_avg": snappedf(_w_er / float(maxi(1, nfr)), 0.001), "en_render_ms_max": snappedf(_w_er_max, 0.001),
		"orb_render_ms_avg": snappedf(_w_or / float(maxi(1, nfr)), 0.001), "orb_render_ms_max": snappedf(_w_or_max, 0.001),
		"wm_draw_ms_avg": snappedf(_w_wd / float(maxi(1, nfr)), 0.001), "wm_draw_ms_max": snappedf(_w_wd_max, 0.001),
		"wm_draw_split_ms": [snappedf(_w_wdp[0] / float(maxi(1, nfr)), 0.001), snappedf(_w_wdp[1] / float(maxi(1, nfr)), 0.001),
			snappedf(_w_wdp[2] / float(maxi(1, nfr)), 0.001), snappedf(_w_wdp[3] / float(maxi(1, nfr)), 0.001)],
		"render_cpu_ms_avg": snappedf(_w_rcpu / float(maxi(1, nfr)), 0.01),
		"gpu_ms_avg": snappedf(_w_gpu / float(maxi(1, nfr)), 0.01), "gpu_ms_max": snappedf(_w_gpu_max, 0.01)}
	if _w_dr_n > 0:
		var dn: float = float(_w_dr_n)
		d["dr_frames"] = _w_dr_n
		d["dr_sim_ms_avg"] = snappedf(_w_dr_sim / dn, 0.001)
		d["dr_sim_ms_max"] = snappedf(_w_dr_sim_max, 0.001)
		d["dr_render_ms_avg"] = snappedf(_w_dr_ren / dn, 0.001)
		d["dr_render_ms_max"] = snappedf(_w_dr_ren_max, 0.001)
		d["dr_cine_ms_avg"] = snappedf(_w_dr_cine / dn, 0.001)
		d["dr_cine_ms_max"] = snappedf(_w_dr_cine_max, 0.001)
	var path: String = _out.path_join("vis_window.jsonl")
	var f: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(JSON.stringify(d))
		f.close()
	print("[vis] window at=%s stress=%d got=%d frames=%d fps_avg=%.1f fps_min_shot=%.1f frame_ms avg=%.2f p95=%.2f p99=%.2f max=%.2f over16.7=%d over33.3=%d dc_max=%d en_screen_max=%d vfx_max=%d particles_max=%d dmgnum_max=%d dying_max=%d eproj_max=%d" % [
		tag, _stress_n, _stress_got, nfr, float(d.fps_avg), float(d.fps_min_shot), float(d.frame_ms_avg), float(d.frame_ms_p95),
		float(d.frame_ms_p99), float(d.frame_ms_max), int(d.over_16_7), int(d.over_33_3), _w_dc_max, _w_en_max, _w_vfx_max,
		_w_part_max, _w_dn_max, _w_dying_max, _w_eproj_max])
	print("[vis] window_split at=%s en_render_ms avg=%.3f max=%.3f orb_render_ms avg=%.3f max=%.3f wm_draw_ms avg=%.3f max=%.3f split=%s render_cpu_ms avg=%.2f gpu_ms avg=%.2f max=%.2f" % [
		tag, float(d.en_render_ms_avg), float(d.en_render_ms_max), float(d.orb_render_ms_avg), float(d.orb_render_ms_max),
		float(d.wm_draw_ms_avg), float(d.wm_draw_ms_max), str(d.wm_draw_split_ms), float(d.render_cpu_ms_avg), float(d.gpu_ms_avg), float(d.gpu_ms_max)])
	if _w_dr_n > 0:
		print("[vis] window_dragon at=%s frames=%d dr_sim_ms avg=%.3f max=%.3f dr_render_ms avg=%.3f max=%.3f dr_cine_ms avg=%.3f max=%.3f" % [
			tag, _w_dr_n, float(d.dr_sim_ms_avg), float(d.dr_sim_ms_max), float(d.dr_render_ms_avg), float(d.dr_render_ms_max),
			float(d.dr_cine_ms_avg), float(d.dr_cine_ms_max)])


var _post_drawn: bool = false


func _on_post_draw() -> void:
	_post_drawn = true


func _capture(tag: String, t_req: float, n: int, ev: bool) -> void:
	# 창이 가려지거나 최소화되면 frame_post_draw 가 오지 않아 캡처가 영원히 멈춘다(12-10 before_redesign).
	# 그려진 프레임을 최대 30 프레임까지 기다리고, 그래도 없으면 마지막 화면으로 찍고 넘어간다.
	if _noshot:
		_capture_stats_only(tag, t_req, n, ev)
		return
	_post_drawn = false
	if not RenderingServer.frame_post_draw.is_connected(_on_post_draw):
		RenderingServer.frame_post_draw.connect(_on_post_draw)
	var waited: int = 0
	while not _post_drawn and waited < 30:
		await get_tree().process_frame
		waited += 1
	if not _post_drawn:
		print("[vis] warn: no frame drawn in 30 frames (window hidden?) at t=%s" % K.fmt_time(Game.time_sec()))
	var dir: String = _out.path_join(tag)
	DirAccess.make_dir_recursive_absolute(dir)
	var img: Image = get_viewport().get_texture().get_image()
	var raw: Vector2i = img.get_size()
	if _scale > 1:
		img.resize(raw.x * _scale, raw.y * _scale, Image.INTERPOLATE_NEAREST)
	var fname: String = "shot_%02d.png" % n
	img.save_png(dir.path_join(fname))
	var st: Dictionary = _stats()
	st["at"] = tag
	st["n"] = n
	st["ev"] = ev
	st["file"] = tag + "/" + fname
	st["t"] = snappedf(Game.time_sec(), 0.01)
	st["t_req"] = snappedf(t_req, 0.01)
	st["raw"] = [raw.x, raw.y]
	st["scale"] = _scale
	_record_shot(tag, st)


## --vis-noshot: PNG 없이 같은 수치 줄만(헤드리스 측정).
func _capture_stats_only(tag: String, t_req: float, n: int, ev: bool) -> void:
	var st: Dictionary = _stats()
	st["at"] = tag
	st["n"] = n
	st["ev"] = ev
	st["file"] = ""
	st["t"] = snappedf(Game.time_sec(), 0.01)
	st["t_req"] = snappedf(t_req, 0.01)
	_record_shot(tag, st)


func _record_shot(tag: String, st: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(_out.path_join("vis_stats.jsonl"), FileAccess.READ_WRITE if FileAccess.file_exists(_out.path_join("vis_stats.jsonl")) else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(JSON.stringify(st))
		f.close()
	_w_shots += 1
	if st.has("fps_clean"):
		_w_fps_min = minf(_w_fps_min, float(st.fps_clean))
	_w_dc_max = maxi(_w_dc_max, int(st.draw_calls))
	_w_en_max = maxi(_w_en_max, int(st.en_screen))
	_w_vfx_max = maxi(_w_vfx_max, int(st.vfx))
	_w_part_max = maxi(_w_part_max, int(st.particles))
	_w_dn_max = maxi(_w_dn_max, int(st.dmgnum))
	_w_dying_max = maxi(_w_dying_max, int(st.dying))
	_w_eproj_max = maxi(_w_eproj_max, int(st.eproj))
	print("[vis] at=%s n=%02d t=%s%s frame_ms=%s/%s/%s fps_clean=%s kt=[%s] atk_cover=%.3f atk_union=%.3f atk_by=%s en_screen=%d near32=%d near64=%d wongwi=%d pullil=%d dying=%d eproj=%d pproj=%d vfx=%d particles=%d dmgnum=%d dmglabel=%d yeongga=%d texts=%d center=%d safe=%d fps=%d dc=%d owner=%s [%s]" % [
		tag, int(st.n), K.fmt_time(Game.time_sec()), (" dragon=%s" % str(st.get("dragon", ""))) if st.has("dragon") else "", str(st.get("frame_ms_avg", "-")), str(st.get("frame_ms_p95", "-")), str(st.get("frame_ms_max", "-")),
		str(st.get("fps_clean", "-")), str(st.get("kt", "")), st.atk_cover, st.atk_union, st.atk_by, st.en_screen, st.near32, st.near64, st.wongwi, st.pullil, st.dying,
		st.eproj, st.pproj, st.vfx, st.particles, st.dmgnum, st.dmglabel, st.yeongga, st.texts_n, st.center_n,
		st.safe_n, int(st.fps), int(st.draw_calls), st.center_owner,
		" / ".join(PackedStringArray(st.texts))])
	if not bool(st.get("ev", false)):
		_shot_n += 1
	_busy = false
	_pf_last = 0                 # 다음 프레임 시간에 캡처 정지를 넣지 않는다


## 공격 덮음(재설계 M2-F): 무구 발자국(WeaponBase.footprint) + 내 탄 발자국(ProjectilePool.footprint)을 화면 사각형(월드 좌표)으로 잰다.
## 화면에 그리는 TierFx 는 건드리지 않고 측정용 TierFx(트리 밖) 하나로 잰다. 렌더 전용 읽기. 반환 [합, 합집합], _cov_by = 무구별 합.
var _meter: TierFx = null
var _cov_by: String = ""


func atk_coverage(view: Rect2) -> Vector2:
	var wm: WeaponManager = Game.weapons as WeaponManager
	if wm == null:
		return Vector2.ZERO
	if _meter == null:
		_meter = TierFx.new()
		_meter._ready()
		_meter.record_m = true
	var parts: PackedStringArray = PackedStringArray()
	# 내 탄은 칸(wslot)별로 나눠 그 무구 몫에 더한다(재설계 M3-G2 — 예전 'proj:' 묶음 한 칸 대신). 모양은 ProjectilePool.footprint 와 같다.
	var nsl: int = wm.slot_count()
	var xc_by: Array = []
	var xs_by: Array = []
	for _k in nsl:
		xc_by.append(PackedVector3Array())
		xs_by.append(PackedFloat32Array())
	var xc: PackedVector3Array = PackedVector3Array()
	var xs: PackedFloat32Array = PackedFloat32Array()
	var pool: ProjectilePool = Game.projectiles as ProjectilePool
	if pool != null:
		_proj_fp(pool, wm, view, xc_by, xs_by)
		for k2 in nsl:
			xc.append_array(xc_by[k2])
			xs.append_array(xs_by[k2])
	for i in nsl:
		var w: WeaponBase = wm.weapon_at(i)
		if w == null:
			continue
		_meter.begin()
		w.footprint(_meter)
		for sw in w.subs:
			sw.footprint(_meter)
		parts.append("%s%d:%.3f" % [String(w.id).trim_prefix("wpn_").trim_prefix("evo_"), w.level, _meter.measure(view, xc_by[i], xs_by[i]).x])
	_meter.begin()
	for i2 in nsl:
		var w2: WeaponBase = wm.weapon_at(i2)
		if w2 == null:
			continue
		w2.footprint(_meter)
		for sw2 in w2.subs:
			sw2.footprint(_meter)
	_cov_by = ",".join(parts)
	return _meter.measure(view, xc, xs)


## ProjectilePool.footprint 와 같은 모양(그림 원 vis_r + 잔상 띠)을 칸별로 나눠 담는다. 렌더 전용 읽기.
func _proj_fp(pool: ProjectilePool, wm: WeaponManager, view: Rect2, out_c: Array, out_s: Array) -> void:
	var g: Rect2 = view.grow(24.0)
	var pa: int = pool.player_alive
	var cap: int = (6 if pa <= 60 else 2) if pa <= 120 else 0
	var left: int = pa
	for i in ProjectilePool.CAPACITY:
		if left <= 0:
			break
		var f: int = pool.flags[i]
		if (f & ProjectilePool.F_ALIVE) == 0 or (f & ProjectilePool.F_ENEMY) != 0:
			continue
		left -= 1
		var ws: int = pool.wslot[i]
		if ws < 0 or ws >= out_c.size():
			continue
		var p: Vector2 = Vector2(pool.px[i], pool.py[i])
		if not g.has_point(p):
			continue
		var vis: Dictionary = pool._visual(ws, pool.ptag[i], wm)
		var vr: float = maxf(float(vis.get("vis_r", 8.0)), pool.rad[i] * 0.5)
		var pc: PackedVector3Array = out_c[ws]
		pc.append(Vector3(p.x, p.y, vr))
		out_c[ws] = pc
		var gn: int = mini(int(vis.get("ghosts_t", 0)), cap)
		var vv: Vector2 = Vector2(pool.vx[i], pool.vy[i])
		if gn > 0 and vv.length_squared() > 1.0:
			var stp: float = maxf(3.0, vv.length() / float(K.TICK_HZ))
			var q: Vector2 = p - vv.normalized() * stp * float(gn)
			var ps: PackedFloat32Array = out_s[ws]
			ps.append_array(PackedFloat32Array([q.x, q.y, p.x, p.y, vr * 1.4]))
			out_s[ws] = ps


func _exit_tree() -> void:
	if _meter != null:
		_meter.free()
		_meter = null


func _find(path: String) -> Node:
	if _nodes.has(path) and is_instance_valid(_nodes[path]):
		return _nodes[path]
	var n: Node = _walk(get_tree().root, path)
	_nodes[path] = n
	return n


func _walk(n: Node, path: String) -> Node:
	var sc: Variant = n.get_script()
	if sc is Script and (sc as Script).resource_path == path:
		return n
	for c: Node in n.get_children():
		var r: Node = _walk(c, path)
		if r != null:
			return r
	return null


func _count_particles(n: Node) -> int:
	var k: int = 0
	if (n is GPUParticles2D and (n as GPUParticles2D).emitting) or (n is CPUParticles2D and (n as CPUParticles2D).emitting):
		if (n as CanvasItem).is_visible_in_tree():
			k += 1
	for c: Node in n.get_children():
		k += _count_particles(c)
	return k


func _g(n: Node, prop: String, def: Variant) -> Variant:
	if n == null or not is_instance_valid(n):
		return def
	var v: Variant = n.get(prop)
	return def if v == null else v


func _stats() -> Dictionary:
	var vp: Viewport = get_viewport()
	var vs: Vector2 = vp.get_visible_rect().size
	var vrect: Rect2 = _view_rect()
	var a: Vector2 = vrect.position
	var b: Vector2 = vrect.end
	var rect: Rect2 = vrect.grow(8.0)
	var pp: Vector2 = Game.player.global_position if Game.player != null else Vector2.ZERO
	var ps: Vector2 = vp.get_canvas_transform() * pp
	var d: Dictionary = {"player_world": [roundi(pp.x), roundi(pp.y)], "player_screen": [roundi(ps.x), roundi(ps.y)],
		"fps": Engine.get_frames_per_second()}
	# 적: 화면 안·플레이어 주변
	var en: int = 0
	var n32: int = 0
	var n64: int = 0
	var wg: int = 0
	var pl: int = 0
	var dy: int = 0
	var nh: int = 0
	var em: Node = Game.enemies
	if em != null:
		var fl: PackedInt32Array = em.get("flags")
		var ex: PackedFloat32Array = em.get("px")
		var ey: PackedFloat32Array = em.get("py")
		for i in fl.size():
			var f: int = fl[i]
			if (f & EM_ALIVE) == 0 or (f & EM_HIDDEN) != 0:
				continue
			var p: Vector2 = Vector2(ex[i], ey[i])
			if not rect.has_point(p):
				continue
			en += 1
			var dd: float = p.distance_squared_to(pp)
			if dd < 32.0 * 32.0:
				n32 += 1
			if dd < 64.0 * 64.0:
				n64 += 1
			if (f & EM_WONGWI) != 0:
				wg += 1
			if (f & EM_PULLIL) != 0:
				pl += 1
			if (f & EM_DYING) != 0:
				dy += 1
			if (f & EM_NONHOSTILE) != 0:
				nh += 1
	d["en_screen"] = en
	d["near32"] = n32
	d["near64"] = n64
	d["wongwi"] = wg
	d["pullil"] = pl
	d["dying"] = dy
	d["nonhostile"] = nh
	d["en_active"] = int(_g(em, "active_count", 0))
	# 투사체
	var ep: int = 0
	var mp: int = 0
	var pm: Node = Game.projectiles
	if pm != null:
		var pf: PackedInt32Array = pm.get("flags")
		var qx: PackedFloat32Array = pm.get("px")
		var qy: PackedFloat32Array = pm.get("py")
		for i in pf.size():
			if (pf[i] & PR_ALIVE) == 0 or not rect.has_point(Vector2(qx[i], qy[i])):
				continue
			if (pf[i] & PR_ENEMY) != 0:
				ep += 1
			else:
				mp += 1
	d["eproj"] = ep
	d["pproj"] = mp
	# 재설계 M2-F 공격 덮음: 화면(640×360) 중 내 공격 그림(탄 원·잔상 띠·오라·장판·베기 호·공전체·빛줄기)이 덮는 비율.
	# atk_cover = 모양마다 화면으로 잘라 더한 넓이 합(상한 1) · atk_union = 겹침 뺀 합집합(8px 칸).
	# 재는 것 = 발자국(모양 넓이), 알파가 아니다. M3 반복 2부터 '보이는 것만': 붓 획은 몸통 α ≥ brush.vis_min_a(0.05)인 토막,
	# 한 번 친 모양(베기·파동·빛줄기)의 여운은 한지 잔상 α ≥ vis_min_a 동안만(TierFx.counts). 오라·장판·공전체 같은 늘 있는 모양은 그대로.
	d["wm_draw_ms"] = snappedf(float(_g(Game.weapons, "stat_draw_us", 0)) / 1000.0, 0.001)
	var cov: Vector2 = atk_coverage(Rect2(a, b - a).abs())
	d["atk_cover"] = snappedf(cov.x, 0.001)
	d["atk_union"] = snappedf(cov.y, 0.001)
	d["atk_by"] = _cov_by
	# 이펙트
	var vfx: Node = Game.vfx
	d["vfx"] = int(_g(vfx, "active_count", 0))
	var atmo: Node = _g(vfx, "atmosphere", null)
	d["atmo_crowd"] = int(_g(atmo, "crowd_n", 0))
	d["particles"] = _count_particles(get_tree().root)
	d["crowd_dim"] = snappedf(float(Juice.get("crowd_dim")) if Juice.get("crowd_dim") != null else -1.0, 0.01)
	d["number_crowd"] = bool(Juice.get("number_crowd")) if Juice.get("number_crowd") != null else false
	var dn: Node = null
	var dnv: Variant = Juice.get(&"damage_numbers")
	if dnv is Node and is_instance_valid(dnv):
		dn = dnv as Node
	d["dmgnum"] = int(_g(dn, "_alive_n", 0))
	d["dmglabel"] = int(_g(dn, "_lalive_n", 0))
	var run: Node = _find("res://run/run.gd")
	d["yeongga"] = int(_g(run, "yeongga_count", 0))
	d["lv"] = int(Game.get("level")) if Game.get("level") != null else -1
	# 화면 글·띠(위치 기준 — 글 주인이 이번 프레임에 그린 사각형)
	var texts: PackedStringArray = PackedStringArray()
	var center: int = 0
	var safe: int = 0
	var safe_box: Rect2 = Rect2(ps.x - 72.0, ps.y - 72.0, 144.0, 88.0)
	var ctr_box: Rect2 = Rect2(vs.x * 0.25, vs.y * 0.2, vs.x * 0.5, vs.y * 0.55)
	var cards: int = 0
	var goal_on: bool = false
	var owners: Array = [["res://ui/hud.gd", "hud"], ["res://haewon/haewon_system.gd", "hs"], ["res://ui/guide.gd", "guide"],
		["res://waves/wave_presenter.gd", "waves"], ["res://deities/trial_hud.gd", "trial"], ["res://ui/story_lane.gd", "story"]]
	var fr: int = Engine.get_process_frames()
	for o: Array in owners:
		var nd: Node = _find(String(o[0]))
		var vr: Variant = _g(nd, "vis_rects", {})
		if not (vr is Dictionary):
			continue
		for k: Variant in (vr as Dictionary).keys():
			var e: Variant = (vr as Dictionary)[k]
			if not (e is Array) or (e as Array).size() < 2 or fr - int((e as Array)[1]) > 2:
				continue
			var r: Rect2 = (e as Array)[0]
			var key: String = String(k)
			var cls: String = key.get_slice(":", 0)
			var nm: String = key.get_slice(":", 1)
			if nm == "goal":
				cls = "top"
				goal_on = true
			elif nm == "next":
				cls = "cluster"   # '다음 · …' 줄 = 시계·진행 바 묶음의 일부(위 글 하나 규칙의 글이 아님, 재설계 M4 P1 → 통합)
			if cls == "pos":
				var c2: Vector2 = r.get_center()
				if ctr_box.has_point(c2):
					cls = "center"
				elif c2.x < vs.x * 0.25 or c2.x > vs.x * 0.75:
					cls = "edge"
				elif c2.y < vs.y * 0.2:
					cls = "top"
				else:
					cls = "bottom"
			var label: String = "%s:%s" % [cls, nm]
			if nm == "brush":
				label += " '%s'" % String(_g(nd, "_bn_text", "")).left(16)
			elif nm == "hint":
				label += " '%s'" % String(_g(nd, "_hint_text", "")).left(24)
			elif nm == "lane":
				if cls == "top":
					label += " '%s'" % String(_g(nd, "_lane_text", "")).left(24)
				else:
					var et: Variant = _g(nd, "_edge_text", PackedStringArray())
					label += " '%s'" % (" ".join(et as PackedStringArray).left(24) if et is PackedStringArray else "")
			elif nm == "trial_big":
				label += " '%s'" % String(_g(nd, "_s_big", "")).left(12)
			elif nm == "trial":
				label += " '%s'" % String(_g(nd, "_s_title", "")).left(16)
			if nm.begins_with("trial_card"):
				cards += 1
				continue
			texts.append(label)
			if cls == "center":
				center += 1
			if cls != "world" and r.intersects(safe_box):
				safe += 1
				texts.append("SAFE!%s" % nm)
	if cards > 0:
		texts.append("center:trial_cards")
		center += 1
	var hud: Node = _find("res://ui/hud.gd")
	if hud != null:
		var sv: Variant = _g(hud, "_streak_vis", PackedFloat32Array())
		# 정리 모드 칩(hud.vis_rects 'edge:streak')이 이미 세어졌으면 두 번 세지 않는다(재설계 M1-D 요청)
		if sv is PackedFloat32Array and ((sv as PackedFloat32Array).size() > 1) and ((sv as PackedFloat32Array)[0] > 0.0 or (sv as PackedFloat32Array)[1] > 0.0) and not texts.has("edge:streak"):
			texts.append("side:streak")
	var gd: Node = _find("res://ui/guide.gd")
	if gd != null:
		var tt: Variant = _g(gd, "_tag_t", PackedFloat32Array())
		var tx: Variant = _g(gd, "_tag_text", PackedStringArray())
		if tt is PackedFloat32Array and tx is PackedStringArray:
			for i in (tt as PackedFloat32Array).size():
				if (tt as PackedFloat32Array)[i] > 0.0 and i < (tx as PackedStringArray).size() and (tx as PackedStringArray)[i] != "":
					texts.append("world:tag '%s'" % (tx as PackedStringArray)[i].left(12))
	var lu: Node = _find("res://ui/levelup.gd")
	if lu is CanvasItem and (lu as CanvasItem).is_visible_in_tree():
		texts.append("center:levelup")
		center += 1
	d["safe_n"] = safe
	d["goal_on"] = goal_on
	# 손 무기·무적 점멸·연속 처치(design/19 §8.1 ④)
	var plr: Node = Game.player
	var held: Node = _g(plr, "held", null)
	var dw: Variant = _g(held, "_draw_w", [])
	d["held_n"] = (dw as Array).size() if dw is Array else 0
	var spr: Variant = _g(plr, "sprite", null)
	d["pl_hidden"] = spr is CanvasItem and not (spr as CanvasItem).visible
	d["streak"] = int(Juice.get(&"kill_streak")) if Juice.get(&"kill_streak") != null else -1
	d["fx_crowd"] = bool(Juice.get(&"fx_crowd")) if Juice.get(&"fx_crowd") != null else false
	d["center_owner"] = String(Juice.call(&"center_current")) if Juice.has_method(&"center_current") else ""
	d["draw_calls"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	# 앞 장 이후 프레임들(캡처 프레임 제외)의 평균·최대 프레임 시간과 스크립트 _process 평균 — PNG 저장 정지가 섞이지 않은 fps
	if _pf_n > 0:
		d["frame_ms_avg"] = snappedf(float(_pf_us) / float(_pf_n) / 1000.0, 0.01)
		d["frame_ms_max"] = snappedf(float(_pf_max) / 1000.0, 0.01)
		d["fps_clean"] = snappedf(1000000.0 * float(_pf_n) / float(maxi(1, _pf_us)), 0.1)
		d["proc_ms_avg"] = snappedf(_pf_proc / float(_pf_n) * 1000.0, 0.01)
		var srt: PackedInt32Array = _pf_list.duplicate()
		srt.sort()
		d["frame_ms_p95"] = snappedf(_pct(srt, 0.95), 0.01)
		d["frames"] = _pf_n
	_pf_list.clear()
	_pf_n = 0
	_pf_us = 0
	_pf_max = 0
	_pf_proc = 0.0
	d["dmglabel_world"] = int(_g(dn, "_lalive_n", 0))
	# 재설계 M2 반복 2: 처치 똑딱 가락 최근 음(C6 기준 반음, '!' = D7→D6 강세)
	var rt: Object = Audio.get(&"router") as Object
	if rt != null and rt.has_method(&"kt_log_line"):
		d["kt"] = String(rt.call(&"kt_log_line", 12))
	_dragon_stats(d)
	d["texts"] = Array(texts)
	d["texts_n"] = texts.size()
	d["center_n"] = center
	return d


# ─── 사건 캡처(--vis-on, 재설계 M4 통합) ─────────────────────────────────

func _sig_of(ev: String) -> StringName:
	if ev == "dragon_phase":
		return &"dragon_phase_changed"
	return StringName(ev)


func _parse_events(spec: String) -> void:
	for part: String in spec.split(",", false):
		var c: int = part.find(":")
		if c <= 0:
			print("[vis] warn: bad --vis-on part '%s'" % part)
			continue
		var head: String = part.substr(0, c)
		var ev: String = head.get_slice("@", 0)
		var filt: String = head.get_slice("@", 1) if head.contains("@") else ""
		var sig: StringName = _sig_of(ev)
		if not Events.has_signal(sig):
			print("[vis] warn: no Events signal '%s'" % sig)
			continue
		var offs: PackedFloat32Array = PackedFloat32Array()
		for o: String in part.substr(c + 1).split("+", false):
			offs.append(maxf(0.0, float(o)))
		offs.sort()
		_ev_specs.append({"ev": ev, "sig": sig, "filt": filt, "offs": offs, "n": 0})
		_connect_sig(sig)
	if not _ev_specs.is_empty():
		print("[vis] events %s" % str(_ev_specs))


func _connect_sig(sig: StringName) -> void:
	if _ev_sigs.has(sig) or not Events.has_signal(sig):
		return
	var argc: int = -1
	for sd: Dictionary in Events.get_signal_list():
		if StringName(sd.get("name", "")) == sig:
			argc = (sd.get("args", []) as Array).size()
			break
	if argc < 0 or argc > 4:
		print("[vis] warn: signal '%s' args=%d not supported" % [sig, argc])
		return
	_ev_sigs[sig] = true
	Events.connect(sig, Callable(self, "_on_ev%d" % argc).bind(sig))


func _on_ev0(sig: StringName) -> void:
	_ev_fire(sig, null)


func _on_ev1(a: Variant, sig: StringName) -> void:
	_ev_fire(sig, a)


func _on_ev2(a: Variant, _b: Variant, sig: StringName) -> void:
	_ev_fire(sig, a)


func _on_ev3(a: Variant, _b: Variant, _c: Variant, sig: StringName) -> void:
	_ev_fire(sig, a)


func _on_ev4(a: Variant, _b: Variant, _c: Variant, _d: Variant, sig: StringName) -> void:
	_ev_fire(sig, a)


func _filt_ok(filt: String, a0: Variant) -> bool:
	return filt == "" or (a0 != null and str(a0) == filt)


## 사건 신호(시뮬 틱 안일 수 있음 — 상태만 적고 그리기·저장은 _process 에서).
func _ev_fire(sig: StringName, a0: Variant) -> void:
	var tg: float = Game.time_sec()
	var rt: float = _proc_t
	if _stress_on != "" and _sig_of(_stress_on.get_slice("@", 0)) == sig and _stress_n > 0 and _stress_ev_t < 0.0 \
			and _filt_ok(_stress_on.get_slice("@", 1) if _stress_on.contains("@") else "", a0):
		_stress_on = "-"           # 한 번만
		_stress_ev_t = tg + _stress_delay
		if _ev_win == "" and not _in_win:
			_win_reset()
		_stress_ph = 0
		_log_q.append("[vis] stress armed by %s(%s) at t=%s +%.2fs" % [sig, str(a0), K.fmt_time(tg), _stress_delay])
	for sp: Dictionary in _ev_specs:
		if StringName(sp.sig) != sig or not _filt_ok(String(sp.filt), a0):
			continue
		sp.n = int(sp.n) + 1
		var nn: String = str(a0) if (a0 is int) else str(int(sp.n))
		var tag: String = "%s_%s" % [String(sp.ev), nn]
		var used: int = int(_ev_used.get(tag, 0)) + 1
		_ev_used[tag] = used
		if used > 1:
			tag += "_%d" % used
		var offs: PackedFloat32Array = sp.offs
		for i in offs.size():
			_ev_q.append({"t": tg + offs[i], "rt": rt + offs[i], "tag": tag, "off": offs[i], "n": i})
		_ev_q.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.t) < float(y.t))
		if _ev_win == "":
			if not _in_win:
				_win_reset()
			_ev_win = tag
		_slow_now.call_deferred()   # 처리기 밖에서(시뮬 틱 안 처리기 시간에 잡히지 않게 — m4b_requests_D R-1). 이 프레임의 틱 루프는 이미 정해졌다
		_log_q.append("[vis] event %s arg=%s t=%s -> %s offs=%s" % [String(sp.ev), str(a0), K.fmt_time(tg), tag, str(offs)])


## _ev_fire 가 미룬 1배속 전환(처리기 밖).
func _slow_now() -> void:
	Game.set_sim_speed(1)


## 예약된 사건 장이 때가 되면 한 장(프레임당 한 장). 찍었으면 true.
func _ev_step() -> bool:
	if _ev_q.is_empty():
		return false
	var e: Dictionary = _ev_q[0]
	var due: bool
	if Game.run_active:
		due = Game.time_sec() >= float(e.t) - 0.0001
	else:
		due = _proc_t >= float(e.rt)
	if not due:
		return false
	_ev_q.pop_front()
	_busy = true
	_capture(String(e.tag), float(e.t), int(e.n), true)
	return true


## 예약 장이 다 찍혔다(마지막 장 저장이 끝난 다음 프레임): 사건 창 요약 + (정한 시각 창 밖이면) 배속 되돌림.
func _ev_close() -> void:
	if _ev_win != "":
		_win_report_tag(_ev_win)
		_ev_win = ""
	if not _in_win and Game.run_active:
		Game.set_sim_speed(_fast)


func _dragon() -> Node:
	var em: Node = Game.enemies
	if em == null or not is_instance_valid(em):
		return null
	return em.get_node_or_null(^"Bigs/Dragon")


## 창 안 프레임마다: 흑룡 시뮬(지난 틱 µs)·렌더(지난 프레임 ms)·연출(지난 프레임 µs). 용이 없으면 세지 않는다.
func _dragon_sample() -> void:
	var dr: Node = _dragon()
	if dr == null:
		return
	var rn: Node = get_tree().get_first_node_in_group(&"dragon_renderer")
	var cn: Node = _find("res://vfx/dragon_cinematics.gd")
	var sim: float = float(_g(dr, "stat_last_us", 0)) / 1000.0
	var ren: float = float(_g(rn, "stat_last_ms", 0.0))
	var cin: float = float(_g(cn, "stat_last_us", 0)) / 1000.0
	_w_dr_n += 1
	_w_dr_sim += sim
	_w_dr_sim_max = maxf(_w_dr_sim_max, sim)
	_w_dr_ren += ren
	_w_dr_ren_max = maxf(_w_dr_ren_max, ren)
	_w_dr_cine += cin
	_w_dr_cine_max = maxf(_w_dr_cine_max, cin)


func _dragon_stats(d: Dictionary) -> void:
	var dr: Node = _dragon()
	if dr == null:
		return
	d["dragon"] = "p%d/%d%%/%s+%s" % [int(dr.call(&"phase")), int(roundf(100.0 * float(dr.call(&"hp_ratio")))),
		String(dr.call(&"pattern", 0)), String(dr.call(&"pattern", 1))]
	d["dr_sim_us"] = int(_g(dr, "stat_last_us", 0))
	var rn: Node = get_tree().get_first_node_in_group(&"dragon_renderer")
	d["dr_render_ms"] = snappedf(float(_g(rn, "stat_last_ms", 0.0)), 0.001)
