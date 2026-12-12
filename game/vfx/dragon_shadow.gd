extends Node
## 용 그림자 전조(03 §2 6:30·9:00). 연출 전용 — 시뮬 상태를 읽지도 바꾸지도 않고, 시뮬 Rng 를 쓰지 않는다.
## 받음: Events.omen(&"shadow_pass", {start, dir, speed_u, width_u, length_u, dur, shadow_*}) — 보냄 waves/spawn_director.gd(_shadow_begin).
## 재설계 M3 반복 2(패키지 O): 반복 1 은 바닥 층(z −1, α 0.33)에 그려 몹·내 공격 밑에 묻혀 캡처 어디에도 안 보였다.
##   이제 후처리 층(CanvasLayer 5, occult_post 셰이더 7번)에서 그 아래 전부(땅·몹·픽업·내 붓 획)를 먹-청으로 눌러 덮는다.
##   위협 자홍(7·9)·무당 테(8)·HUD(10+)는 그 위, 무당 몸 픽셀은 셰이더가 비운다(screen_fx._sync_shadow_hole).
## 모양: 캡슐 합집합 실루엣(최대 64, 지금 63) — 머리(두개골·주둥이·벌린 턱·눈두덩)·사슴뿔 둘(가지 둘씩)·수염 둘·목 갈기 3쌍·S자 몸 20마디·다리 4(팔꿈치·발톱 3)·꼬리 술.
##   몸이 뒤로 갈수록 크게 물결치고(머리는 살짝), 다리가 번갈아 젓는다.
## 길(화면 기준): 머리 끝이 화면 가장자리 enter_px 밖에서 시작 → 시작 0.1초 안에 화면에 들어오고, 꼬리 끝이 dur 초에 반대편 가장자리를
##   빠져나간다(속도 = (2·화면 반폭 + 몸 길이 + 여유) / dur). 진행 방향은 시뮬과 같은 dir, 진행 축은 전조 시각의 카메라 중심에 고정(월드),
##   옆 축은 카메라를 follow_k 만큼 따라간다(무당이 옆으로 달아나도 그림자가 화면을 지나간다 — 용이 무당을 노린다).
##   시뮬 흩어짐 띠(머리 ± 폭)는 늘 이 몸 아래에 있다(시뮬 머리는 화면 밖 더 뒤에서 더 느리게 출발).
## 머리가 화면에 들어오는 순간 화면 전체 dim(−10%)을 dim_sec(0.4초) 동안. 지나가는 동안 바람(atmosphere.shadow_wind)이 재·잎을 쓸어 간다.
## 수치: 전조 params 의 shadow_* 키(없으면 아래 코드 기본값). 로그 [omen_vis] shadow …(시작) / shadow end …(덮음 최소·평균·최대, 보인 프레임).
## 소유: 패키지 O(M3 반복 2). M4 용 그리기(dragon_renderer)가 생기면 같은 캡슐 실루엣을 등장 연출에 다시 써도 된다.
## 재설계 M4 P1(07 점수표 M3 반복 2 이월):
##   · 길: 옆 축은 카메라가 아니라 무당 자리를 shadow_follow_k 만큼 따라간다(+ shadow_side_u). 1.0 이면 척추가 늘 무당 위를 지난다.
##   · 빠르기: 머리(머리 끝에서 shadow_slow_at_k × 굵기 뒤)가 무당 곁을 지날 때 shadow_slow_k 배로 느려지고(폭 shadow_slow_u),
##     나머지(가는 꼬리)는 빨리 빠진다 — 머리·뿔·앞발이 화면 가운데에 머물고, 덮음 2% 아래 프레임(꼬리만 남은 끝)이 준다.
##     꼬리는 여전히 dur 초에 빠진다(길이 표를 열 때 한 번 만든다).
##   · 모양(실루엣 2판): 머리가 목보다 넓게 부푼다(두개골·눈두덩) · 사슴뿔 줄기 + 가지 둘 · 굵은 수염 · 가는 목 → 굵은 어깨 ·
##     갈기는 목 뒤로 물림 · 긴 다리와 벌린 발톱 셋 · S자 물결 수 shadow_wave_n. 붐비는 9:00 에도 '용'으로 읽히게.

## 재설계 M5 반복 2(S): 콜드 오픈 바로 뒤 판(런 메타 after_prologue)에서 시작 직후 떠나는 그림자가 한 번 지나간다
##   (waves_stage1.story.aftermath.shadow). Events.omen 을 내지 않는다 — 그림만, 귀신·소리·자막은 반응하지 않는다.

const SH_CAP: int = 64
const BODY_SEG: int = 20
# 몸 반폭 비율(목 → 어깨 → 꼬리): x = 몸 시작(목)에서 꼬리까지 0..1
const PROF_X: Array[float] = [0.0, 0.06, 0.16, 0.28, 0.5, 0.75, 0.9, 1.0]
const PROF_F: Array[float] = [0.30, 0.34, 0.86, 1.0, 0.92, 0.55, 0.28, 0.08]   # M4 P1: 목을 가늘게(머리가 부풀어 보이게), 꼬리 조금 굵게

# 코드 기본값(데이터 omens[].params 의 shadow_* 가 있으면 그것)
const D_THICK_K: float = 0.44         # 몸 굵기 = width_u × UNIT_PX × k
const D_LEN_K: float = 7.5            # 몸 길이 = 굵기 × k
const D_CORE_DARK: float = 0.52       # 코어 명도 낮춤(0.35..0.55)
const D_SOFT_PX: float = 4.0
const D_DESAT: float = 0.40
const D_DIM: float = 0.10
const D_DIM_SEC: float = 0.4
const D_ENTER_PX: float = 24.0
const D_FOLLOW_K: float = 0.85
const D_AMP_K: float = 0.5
const D_WIND: float = 1.0
const D_SLOW_K: float = 1.0           # 머리가 무당 곁을 지날 때 빠르기 배율(1 = 고르게, 예전)
const D_SLOW_U: float = 4.0           # 느려지는 폭(u, 가우스 σ)
const D_SLOW_AT_K: float = 0.8        # 느려지는 기준점: 머리 끝에서 굵기 × k 뒤(두개골·앞발 사이)
const D_WAVE_N: float = 1.25          # 몸 길이에 든 S자 물결 수
const D_SIDE_U: float = 0.0           # 척추가 무당 옆으로 비켜 지나는 거리(u, 옆 축 +)
const PROG_N: int = 96                # 진행 길이 표 칸 수

var _on: bool = false
var _pend_log: String = ""      # _on_omen 기록 줄(--autotest) — _process 에서 찍음
var _t0: float = 0.0
var _dur: float = 2.5
var _t_end: float = 2.5               # 꼬리가 화면을 다 빠져나가는 경과 초(= dur, 카메라가 진행 축으로 움직이면 조금 어긋난다)
var _dir: Vector2 = Vector2.RIGHT
var _nrm: Vector2 = Vector2.DOWN
var _c0: Vector2 = Vector2.ZERO       # 전조 시각 카메라 중심(월드)
var _s0: float = 0.0                  # 머리 끝 시작 위치(진행 축, _c0 기준 px)
var _v: float = 400.0                 # px/게임초
var _T: float = 80.0                  # 몸 가장 굵은 곳 지름(px)
var _len: float = 600.0               # 머리 끝 ~ 꼬리 끝(px)
var _amp: float = 40.0
var _wave_hz: float = 0.8
var _gait_hz: float = 1.6
var _tint: Color = Color(0.45, 0.52, 0.70)
var _soft: float = D_SOFT_PX
var _desat: float = D_DESAT
var _dim: float = D_DIM
var _dim_sec: float = D_DIM_SEC
var _e_in: float = 0.05               # 머리 끝이 화면 가장자리를 넘는 경과 초
var _follow_k: float = D_FOLLOW_K
var _wind: float = D_WIND
var _wave_n: float = D_WAVE_N
var _side: float = 0.0                # px
var _s1: float = 0.0                  # 머리 끝 끝 위치(꼬리가 반대편 가장자리를 넘는 곳)
var _pv: float = 1.0                  # 표 단위 빠르기(px/초 · g=1 일 때)
var _ptab: PackedFloat32Array = PackedFloat32Array()   # 진행 길이 표: k → 누적 '느린 길이'(∫ ds / g), s = s0 + (s1 - s0)·k/PROG_N
var _pk: int = 0                      # 표 찾기 자리(시간은 늘 앞으로)
var _v_now: float = 400.0             # 지금 빠르기(px/초)
var _sfx: Node = null                 # screen_fx(그룹 &"screen_fx")

var _seg := PackedVector4Array()
var _rad := PackedVector2Array()
var _n: int = 0
var _anchor: Vector2 = Vector2.ZERO
var _s_head: float = 0.0
var _e: float = 0.0

# 계측(로그 전용)
var _m_min: float = 1.0
var _m_max: float = 0.0
var _m_sum: float = 0.0
var _m_cnt: int = 0
var _m_seen: int = 0
var _m_frames: int = 0
var _m_dmin: float = INF              # 몸 척추(머리~꼬리 가운데 선)와 무당 사이 가장 가까운 거리(px, 월드)
var _m_bins: PackedFloat32Array = PackedFloat32Array()   # 경과 10칸별 덮음 합(로그 전용)
var _m_binn: PackedInt32Array = PackedInt32Array()
var stat_cover: float = 0.0           # 이번 프레임 화면 덮음 어림(0..1)


var _pro_at: float = -1.0             # 콜드 오픈 뒤 떠나는 그림자의 판 시각(−1 = 없음/끝남)
var _pro_p: Dictionary = {}


func _ready() -> void:
	_seg.resize(SH_CAP)
	_rad.resize(SH_CAP)
	if Events.has_signal(&"omen"):
		Events.omen.connect(_on_omen)
	Events.run_started.connect(_on_run_started)


func _on_run_started(_c: StringName) -> void:
	_pro_at = -1.0
	if Game.tutorial_mode or Game.run_root == null or not bool(Game.run_root.get_meta(&"after_prologue", false)):
		return
	var v: Variant = Data.get_value("waves_stage1", "story.aftermath.shadow", {})
	if not v is Dictionary or (v as Dictionary).is_empty() or Game.time_sec() > 0.5:
		return
	_pro_p = (v as Dictionary).duplicate()
	_pro_p["dir"] = Vector2.from_angle(deg_to_rad(_pf(_pro_p, "dir_deg", 196.0)))
	_pro_at = Data.num("waves_stage1", "story.aftermath.shadow_at_sec", 1.0)


static func _pf(p: Dictionary, k: String, d: float) -> float:
	var v: Variant = p.get(k, d)
	return float(v) if (v is float or v is int) else d


func _on_omen(kind: StringName, p: Dictionary) -> void:
	if kind != &"shadow_pass":
		return
	var dir: Variant = p.get("dir", Vector2.RIGHT)
	if not (dir is Vector2) or (dir as Vector2).length_squared() < 0.0001:
		return
	_dir = (dir as Vector2).normalized()
	_nrm = Vector2(-_dir.y, _dir.x)
	_dur = maxf(0.5, float(p.get("dur", 2.5)))
	var w: float = _pf(p, "width_u", 6.0) * K.UNIT_PX
	_T = w * _pf(p, "shadow_thick_k", D_THICK_K)
	_len = _T * _pf(p, "shadow_len_k", D_LEN_K)
	_amp = _T * _pf(p, "shadow_amp_k", D_AMP_K)
	var dark: float = clampf(_pf(p, "shadow_core_dark", D_CORE_DARK), 0.2, 0.7)
	# 명도 가중(0.299, 0.587, 0.114) 으로 낮춤 = dark, 청은 덜 눌러 차가운 먹-청
	_tint = Color(1.0 - dark * 1.15, 1.0 - dark * 1.0, 1.0 - dark * 0.62)
	_soft = maxf(1.0, _pf(p, "shadow_soft_px", D_SOFT_PX))
	_desat = clampf(_pf(p, "shadow_desat", D_DESAT), 0.0, 1.0)
	_dim = clampf(_pf(p, "shadow_dim", D_DIM), 0.0, 0.15)
	_dim_sec = maxf(0.1, _pf(p, "shadow_dim_sec", D_DIM_SEC))
	_follow_k = clampf(_pf(p, "shadow_follow_k", D_FOLLOW_K), 0.0, 1.0)
	_wind = maxf(0.0, _pf(p, "shadow_wind", D_WIND))
	_wave_n = clampf(_pf(p, "shadow_wave_n", D_WAVE_N), 0.5, 2.5)
	_side = _pf(p, "shadow_side_u", D_SIDE_U) * K.UNIT_PX
	var enter: float = maxf(0.0, _pf(p, "shadow_enter_px", D_ENTER_PX))
	var vs: Vector2 = _view_size()
	var ext: float = absf(_dir.x) * vs.x * 0.5 + absf(_dir.y) * vs.y * 0.5
	_s0 = -(ext + enter)
	_s1 = ext + _len + enter
	_v = (_s1 - _s0) / _dur
	_t_end = _dur
	# 진행 길이 표(M4 P1): ds/dt = pv · g(s), g = 1 − A·exp(−((s − s_c)/σ)²). 꼬리가 dur 초에 빠지게 pv 를 맞춘다.
	var slow_k: float = clampf(_pf(p, "shadow_slow_k", D_SLOW_K), 0.2, 1.0)
	var sig: float = maxf(8.0, _pf(p, "shadow_slow_u", D_SLOW_U) * K.UNIT_PX)
	var s_c: float = _T * _pf(p, "shadow_slow_at_k", D_SLOW_AT_K)
	_ptab.resize(PROG_N + 1)
	_ptab[0] = 0.0
	var ds: float = (_s1 - _s0) / float(PROG_N)
	var acc: float = 0.0
	for k in PROG_N:
		var sm: float = _s0 + ds * (float(k) + 0.5)
		var z: float = (sm - s_c) / sig
		acc += ds / (1.0 - (1.0 - slow_k) * exp(-z * z))
		_ptab[k + 1] = acc
	_pv = acc / _dur
	_pk = 0
	_v_now = _pv
	_e_in = _prog_time(-ext)
	_wave_hz = 0.8 * clampf(_v / 450.0, 0.6, 1.3)
	_gait_hz = 1.8 * clampf(_v / 450.0, 0.6, 1.3)
	_c0 = _cam_center()
	_t0 = Game.time_sec()
	_on = true
	_m_min = 1.0
	_m_max = 0.0
	_m_sum = 0.0
	_m_cnt = 0
	_m_seen = 0
	_m_frames = 0
	_m_dmin = INF
	_m_bins.resize(10)
	_m_bins.fill(0.0)
	_m_binn.resize(10)
	_m_binn.fill(0)
	var vp0: VfxPlayer = Game.vfx as VfxPlayer
	if vp0 != null and vp0.atmosphere != null:
		vp0.atmosphere.stat_wind_max = 0
	_sfx = get_tree().get_first_node_in_group(&"screen_fx")
	if Game.autotest:   # 처리기(시뮬 틱) 안 print 는 0.8ms 남짓 → 줄에 두고 _process 에서 찍는다(m4b_requests_D R-2)
		_pend_log = ("[omen_vis] shadow t=%s post T=%.0fpx L=%.0fpx v=%.0fpx/s head_in=%.2fs full_in=%.2fs tail_out=%.2fs core=%.2f soft=%.0f dim=%.2f/%.1fs slow=%.2f@%.0fpx follow=%.2f waves=%.2f" % [
			K.fmt_time(_t0), _T, _len, _v, _e_in, _e_in + _T * 0.8 / _v, _t_end, dark, _soft, _dim, _dim_sec, slow_k, s_c, _follow_k, _wave_n])


## 머리 끝이 s 에 닿는 경과 초(진행 길이 표).
func _prog_time(sv: float) -> float:
	var ds: float = (_s1 - _s0) / float(PROG_N)
	var x: float = clampf((sv - _s0) / ds, 0.0, float(PROG_N))
	var k: int = mini(int(x), PROG_N - 1)
	return lerpf(_ptab[k], _ptab[k + 1], x - float(k)) / maxf(_pv, 0.001)


## 경과 e 초의 머리 끝 자리(진행 축, _c0 기준 px). 지금 빠르기는 _v_now 에.
func _prog_s(e: float) -> float:
	var tau: float = maxf(0.0, e) * _pv
	if _pk > 0 and _ptab[_pk] > tau:
		_pk = 0
	while _pk < PROG_N - 1 and _ptab[_pk + 1] < tau:
		_pk += 1
	var ds: float = (_s1 - _s0) / float(PROG_N)
	var seg: float = maxf(_ptab[_pk + 1] - _ptab[_pk], 0.0001)
	var f: float = (tau - _ptab[_pk]) / seg
	_v_now = _pv * ds / seg
	return _s0 + ds * (float(_pk) + f)


func _view_size() -> Vector2:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var cam: Camera2D = Game.camera
	if cam != null and is_instance_valid(cam) and cam.zoom.x > 0.0:
		vs /= cam.zoom
	return vs


func _cam_center() -> Vector2:
	var cam: Camera2D = Game.camera
	if cam != null and is_instance_valid(cam):
		return cam.get_screen_center_position()
	return Game.player.global_position if Game.player != null else Vector2.ZERO


func _process(dt: float) -> void:
	if _pend_log != "":
		print(_pend_log)
		_pend_log = ""
	if _pro_at >= 0.0 and Game.run_active and Game.time_sec() >= _pro_at:
		_pro_at = -1.0
		_on_omen(&"shadow_pass", _pro_p)
	if not _on:
		return
	_e = Game.time_sec() - _t0
	if _e > _t_end + 0.3 or not Game.run_active:
		_finish()
		return
	var env: float = clampf(_e / 0.08, 0.0, 1.0) * clampf((_t_end + 0.3 - _e) / 0.3, 0.0, 1.0)
	# 진행 축은 월드에 고정, 옆 축은 무당 자리를 따라간다(M4 P1 — 예전엔 카메라 중심 0.85: 시드 2 창 캡처에서 구석을 스쳤다)
	var cc: Vector2 = Game.player.global_position if Game.player != null else _cam_center()
	_anchor = _c0 + _nrm * ((cc - _c0).dot(_nrm) * _follow_k + _side)
	_s_head = _prog_s(_e)
	_build()
	if Game.autotest and Game.player != null:
		_m_dmin = minf(_m_dmin, _spine_dist(Game.player.global_position))
	var xf: Transform2D = get_viewport().get_canvas_transform()
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var bb: Vector4 = _to_screen(xf, vs)
	_measure(vs, env)
	if _sfx != null and is_instance_valid(_sfx):
		_sfx.call(&"set_dragon_shadow", _n, _seg, _rad, bb, env, _tint, _soft, _desat)
		var de: float = _e - _e_in
		var dk: float = 0.0
		if de >= 0.0 and de < _dim_sec:
			dk = clampf(minf(de / 0.06, (_dim_sec - de) / 0.15), 0.0, 1.0)
		_sfx.call(&"set_shadow_dim", _dim * dk)
	# 바람: 머리 둘레에서 재·잎이 진행 방향으로 쓸려 간다(시각 전용)
	if _wind > 0.0 and env > 0.0:
		var vp: VfxPlayer = Game.vfx as VfxPlayer
		if vp != null and vp.atmosphere != null:
			vp.atmosphere.shadow_wind(_spine(_T * 0.3), _dir, _v_now, _T, Game.anim_dt if Game.run_active else dt, env * _wind)


func _finish() -> void:
	_on = false
	if _sfx != null and is_instance_valid(_sfx):
		_sfx.call(&"clear_dragon_shadow")
		_sfx.call(&"set_shadow_dim", 0.0)
	if Game.autotest:
		var avg: float = _m_sum / float(maxi(1, _m_cnt))
		var wmax: int = 0
		var vp: VfxPlayer = Game.vfx as VfxPlayer
		if vp != null and vp.atmosphere != null:
			wmax = vp.atmosphere.stat_wind_max
		print("[omen_vis] shadow end t=%s cover min=%.1f%% avg=%.1f%% max=%.1f%% seen=%d/%d frames wind_max=%d" % [
			K.fmt_time(Game.time_sec()), _m_min * 100.0 if _m_cnt > 0 else 0.0, avg * 100.0, _m_max * 100.0, _m_seen, _m_frames, wmax])
		var bl: PackedStringArray = PackedStringArray()
		for b in _m_bins.size():
			bl.append("%.1f" % (_m_bins[b] * 100.0 / float(maxi(1, _m_binn[b]))))
		print("[omen_vis] shadow path d_min=%.1fu seen_k=%.2f cover_by_tenth=[%s]%%" % [
			_m_dmin / K.UNIT_PX, float(_m_seen) / float(maxi(1, _m_frames)), ",".join(bl)])


# ─── 모양(월드 px) ─────────────────────────────────────────────────────

## 머리 끝에서 d px 뒤 척추 점(월드). 몸 뒤로 갈수록 크게 물결치고 머리는 살짝 흔들린다.
func _spine(d: float) -> Vector2:
	var u: float = d / _len
	var lat: float = _amp * (0.15 + 0.85 * smoothstep(0.04, 0.3, u)) * sin(TAU * (u * _wave_n - _e * _wave_hz))
	return _anchor + _dir * (_s_head - d) + _nrm * lat


static func _prof(x: float) -> float:
	for i in PROF_X.size() - 1:
		if x <= PROF_X[i + 1]:
			return lerpf(PROF_F[i], PROF_F[i + 1], (x - PROF_X[i]) / (PROF_X[i + 1] - PROF_X[i]))
	return PROF_F[PROF_F.size() - 1]


func _cap(a: Vector2, b: Vector2, ra: float, rb: float) -> void:
	if _n >= SH_CAP:
		return
	_seg[_n] = Vector4(a.x, a.y, b.x, b.y)
	_rad[_n] = Vector2(maxf(ra, 1.2), maxf(rb, 1.0))
	_n += 1


func _build() -> void:
	_n = 0
	var T: float = _T
	var lh: float = T * 0.95                                  # 머리 길이
	# 머리(실루엣 2판): 두개골이 목보다 넓게 부푼다 + 위 주둥이 + 벌린 아래턱(턱 사이로 바닥이 비친다) + 눈두덩 둘
	var tip: Vector2 = _spine(0.0)
	var hb: Vector2 = _spine(lh)
	var fh: Vector2 = (tip - hb).normalized()
	var nh: Vector2 = Vector2(-fh.y, fh.x)
	var jaw: float = 0.05 + 0.03 * sin(_e * 7.0)                # 숨 쉬듯 턱이 조금 벌어졌다 닫힘
	_cap(_spine(lh * 0.6), hb + fh * T * 0.02, T * 0.25, T * 0.30)
	_cap(_spine(lh * 0.55) + nh * T * 0.05, tip + nh * T * 0.06, T * 0.18, T * 0.08)
	_cap(_spine(lh * 0.6) - nh * T * 0.08, tip - nh * T * (0.15 + jaw * 1.6) - fh * T * 0.04, T * 0.12, T * 0.05)
	for sd0: float in [1.0, -1.0]:
		_cap(hb + fh * T * 0.32 + nh * sd0 * T * 0.2, hb + fh * T * 0.12 + nh * sd0 * T * 0.3, T * 0.08, T * 0.07)
	# 사슴뿔 둘(뒤·바깥으로 길게 휘는 줄기 + 가지 둘 — 몸 실루엣과 떨어져 보이게 벌린다)
	for sd: float in [1.0, -1.0]:
		var b0: Vector2 = hb + fh * T * 0.22 + nh * sd * T * 0.2
		var b1: Vector2 = b0 - fh * T * 0.8 + nh * sd * T * 0.62
		_cap(b0, b1, T * 0.07, T * 0.035)
		var t1: Vector2 = b0.lerp(b1, 0.35)
		_cap(t1, t1 + nh * sd * T * 0.3 + fh * T * 0.16, T * 0.05, T * 0.022)
		var t2: Vector2 = b0.lerp(b1, 0.68)
		_cap(t2, t2 + nh * sd * T * 0.24 + fh * T * 0.04, T * 0.04, T * 0.02)
	# 수염 둘(코 옆에서 뒤로 길게, 물결 — 흐림 4px 에도 남게 굵게)
	var wr: float = maxf(2.2, T * 0.032)
	for sd2: float in [1.0, -1.0]:
		var wob: float = T * 0.08 * sin(_e * 5.0 + sd2)
		var w0: Vector2 = tip - fh * T * 0.18 + nh * sd2 * T * 0.1
		var w1: Vector2 = w0 - fh * T * 0.35 + nh * sd2 * (T * 0.45 + wob)
		var w2: Vector2 = w1 - fh * T * 0.55 + nh * sd2 * (T * 0.10 - wob * 0.5)
		_cap(w0, w1, wr, wr * 0.8)
		_cap(w1, w2, wr * 0.8, wr * 0.55)
	# 몸 마디(가는 목 → 굵은 어깨 → 꼬리)
	var d0: float = lh * 0.85
	var span: float = _len - d0
	var prev: Vector2 = _spine(d0)
	var pr: float = T * 0.5 * _prof(0.0)
	for i in BODY_SEG:
		var x1: float = float(i + 1) / float(BODY_SEG)
		var p1: Vector2 = _spine(d0 + span * x1)
		var r1: float = T * 0.5 * _prof(x1)
		_cap(prev, p1, pr, r1)
		prev = p1
		pr = r1
	# 갈기(목 뒤 양쪽 3개씩, 뒤로 누운 가시 — 머리와 목 사이 잘록함을 덮지 않게 뒤로 물림)
	for k in 3:
		var xm: float = 0.1 + 0.07 * float(k)
		var dm: float = d0 + span * xm
		var pm: Vector2 = _spine(dm)
		var tb: Vector2 = (_spine(dm - 3.0) - _spine(dm + 3.0)).normalized()
		var nb: Vector2 = Vector2(-tb.y, tb.x)
		var rm: float = T * 0.5 * _prof(xm)
		var fl: float = T * 0.04 * sin(_e * 9.0 + float(k) * 1.3)
		for sd3: float in [1.0, -1.0]:
			var base: Vector2 = pm + nb * sd3 * rm * 0.7
			_cap(base, base + nb * sd3 * T * 0.2 - tb * (T * 0.26 + fl), T * 0.06, 1.2)
	# 다리 넷(어깨·엉덩이, 팔꿈치 + 벌린 발톱 셋 — 번갈아 젓는다)
	for leg in 4:
		var front: bool = leg < 2
		var sd4: float = 1.0 if (leg % 2) == 0 else -1.0
		var xl: float = 0.2 if front else 0.58
		var dl: float = d0 + span * xl
		var pl: Vector2 = _spine(dl)
		var tl: Vector2 = (_spine(dl - 3.0) - _spine(dl + 3.0)).normalized()
		var nl: Vector2 = Vector2(-tl.y, tl.x) * sd4
		var rl: float = T * 0.5 * _prof(xl)
		var ph: float = TAU * _e * _gait_hz + (0.0 if sd4 > 0.0 else PI) + (0.0 if front else PI * 0.5)
		var sw: float = sin(ph)
		var hip: Vector2 = pl + nl * rl * 0.55
		var elbow: Vector2 = hip + nl * T * 0.4 + tl * T * (0.06 + 0.1 * sw)
		var foot: Vector2 = hip + nl * T * 0.72 + tl * T * (0.2 * sw + (0.14 if front else -0.1))
		_cap(hip, elbow, T * 0.14, T * 0.11)
		_cap(elbow, foot, T * 0.11, T * 0.08)
		var od: Vector2 = (foot - elbow).normalized()
		for c in 3:
			var td: Vector2 = od.rotated((float(c) - 1.0) * 0.75 * sd4 + 0.2 * sd4)
			_cap(foot, foot + td * T * 0.28, T * 0.05, 1.3)
	# 꼬리 술(끝에서 두 갈래)
	var te: Vector2 = _spine(_len)
	var tt: Vector2 = (_spine(_len - 4.0) - te).normalized()
	var tn: Vector2 = Vector2(-tt.y, tt.x)
	_cap(te, te - tt * T * 0.45 + tn * T * 0.18, T * 0.08, 1.2)
	_cap(te, te - tt * T * 0.45 - tn * T * 0.18, T * 0.08, 1.2)


## 월드 캡슐 → 화면 px(제자리 변환). 반환: 화면 안으로 자른 경계 상자(x0, y0, x1, y1). 화면 밖이면 (0,0,-1,-1).
func _to_screen(xf: Transform2D, vs: Vector2) -> Vector4:
	var sc: float = xf.x.length()
	var mn: Vector2 = Vector2(INF, INF)
	var mx: Vector2 = Vector2(-INF, -INF)
	for i in _n:
		var s: Vector4 = _seg[i]
		var a: Vector2 = xf * Vector2(s.x, s.y)
		var b: Vector2 = xf * Vector2(s.z, s.w)
		var r: Vector2 = _rad[i] * sc
		_seg[i] = Vector4(a.x, a.y, b.x, b.y)
		_rad[i] = r
		var g: float = maxf(r.x, r.y) + _soft * 2.0
		mn = mn.min(a.min(b) - Vector2(g, g))
		mx = mx.max(a.max(b) + Vector2(g, g))
	mn = mn.max(Vector2.ZERO)
	mx = mx.min(vs)
	if mn.x > mx.x or mn.y > mx.y:
		return Vector4(0.0, 0.0, -1.0, -1.0)
	return Vector4(floorf(mn.x), floorf(mn.y), ceilf(mx.x), ceilf(mx.y))


## 척추(머리 끝 ~ 꼬리 끝 가운데 선)와 점 사이 가장 가까운 거리(월드 px, 로그 전용). 12점 꺾은선으로 어림.
func _spine_dist(p: Vector2) -> float:
	var best: float = INF
	var a: Vector2 = _spine(0.0)
	for k in range(1, 13):
		var b: Vector2 = _spine(_len * float(k) / 12.0)
		var ab: Vector2 = b - a
		var h: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		best = minf(best, (p - a - ab * h).length())
		a = b
	return best


## 화면 덮음 어림(로그 전용): 몸 마디 캡슐 면적 중 화면 안에 중점이 있는 것의 합 / 화면 넓이.
func _measure(vs: Vector2, env: float) -> void:
	var area: float = 0.0
	var scr: Rect2 = Rect2(Vector2.ZERO, vs)
	for i in _n:
		var s: Vector4 = _seg[i]
		var m: Vector2 = Vector2((s.x + s.z) * 0.5, (s.y + s.w) * 0.5)
		if not scr.has_point(m):
			continue
		var r: Vector2 = _rad[i]
		area += Vector2(s.z - s.x, s.w - s.y).length() * (r.x + r.y) + PI * r.x * r.x * 0.5
	stat_cover = clampf(area / maxf(1.0, vs.x * vs.y), 0.0, 1.0) * (1.0 if env > 0.5 else env)
	if not Game.autotest:
		return
	var bi: int = clampi(int(_e / maxf(_t_end, 0.01) * 10.0), 0, 9)
	_m_bins[bi] += stat_cover
	_m_binn[bi] += 1
	# 보여야 하는 구간: 머리가 다 들어온 뒤 ~ 꼬리가 나가기 0.3초 전
	if _e >= _e_in + 0.15 and _e <= _t_end - 0.3:
		_m_frames += 1
		if stat_cover >= 0.02:
			_m_seen += 1
		_m_min = minf(_m_min, stat_cover)
		_m_max = maxf(_m_max, stat_cover)
		_m_sum += stat_cover
		_m_cnt += 1
