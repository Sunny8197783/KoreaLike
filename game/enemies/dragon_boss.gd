class_name DragonBoss
extends Node
## 흑룡(스테이지 1 보스) 시뮬 — docs/redesign/05-dragon-boss.md §7(구현 계약). 소유: M4 L.
## 머리 = EM 슬롯 하나(boss_heukryong: 체력·처치·boss_spawned). 몸마디 18 = EM 슬롯(boss_heukryong__seg: 받은 피해는 머리 체력에서 뺀다).
## enemy_bigs 가 머리를 attach 할 때 Bigs 의 자식 "Dragon" 으로 만든다(경로 Game.enemies → "Bigs/Dragon"). 시뮬은 bigs.think(머리) →
## tick(dt, pp) 한 곳에서만 돈다(EM 틱 순서 안, 마디 think 는 아무것도 안 함).
## 결정론: 난수는 Rng 스트림 &"dragon" 만. 시간은 dt 누적과 game_tick, 처치 연출만 박 시계(Game.beat_tick).
## EnemyManager 타입을 참조하지 않는다(enemy_bigs → 이 파일 preload, 순환 참조 방지): 플래그 값은 아래 상수로 맞춘다.
## 읽기 API(M 렌더·N 연출, §7.4): 값만 돌려주고 새로 할당하지 않는다. Packed 배열은 내부 버퍼 — 고치지 말 것.
## 그리는 위치는 prev.lerp(cur, Game.render_alpha). 이번 물리 프레임에 시뮬이 안 돌았으면(히트스톱·일시정지) prev = cur 를 준다.

const Hz: GDScript = preload("res://enemies/enemy_hazards.gd")

const SEG_N: int = 18
const T: String = "boss_heukryong"     # data/boss_heukryong.json
const RS: StringName = &"dragon"       # Rng 스트림
const MV_HOLD: int = 1
const TR_CAP: int = 512                # 머리 경로 기록(breadcrumb) 고리 버퍼

# EnemyManager 플래그(같은 값)
const F_INVULN: int = 2048
const F_EXEMPT: int = 4096             # F_AUTO_TARGET_EXEMPT
const F_PASS: int = 32768
const F_NONHOSTILE: int = 65536
const F_HIDDEN: int = 262144
const F_NO_PULLIL: int = 2097152
const F_EXT_DRAW: int = 8388608        # 전용 렌더러(vfx/dragon_renderer.gd)가 그림 — EM 은 그리지 않는다
const PF_MASK: int = F_INVULN | F_PASS | F_EXEMPT | F_NONHOSTILE
const PF_SKY: int = F_PASS | F_EXEMPT | F_NONHOSTILE

const PH_ENTR: int = 0
const PH_DEAD: int = 9
const PH_GONE: int = 10

enum Mv { ENTR, ROAM, RIM, HOLD, DASH, RECOVER, COIL, DEAD }

const P_CHARGE: StringName = &"dr_charge"
const P_BREATH: StringName = &"dr_breath"
const P_TAIL: StringName = &"dr_tail_slam"
const P_ORB: StringName = &"dr_orb_barrage"
const P_LIGHT: StringName = &"dr_lightning"
const P_DIVE: StringName = &"dr_dive"
const P_CB: StringName = &"dr_charge_breath"
const P_FIRE: StringName = &"dr_fire_rain"
const P_COIL: StringName = &"dr_coil"

static var _inst: WeakRef = null


## 지금 살아 있는 흑룡(없으면 null). L 파일(spawn_director·player_bot)만 이 타입 이름을 쓴다 — M·N 은 "Bigs/Dragon" 노드를 찾는다.
static func active() -> DragonBoss:
	if _inst == null:
		return null
	var o: Object = _inst.get_ref()
	if o == null or not is_instance_valid(o):
		return null
	var d: DragonBoss = o as DragonBoss
	return d if d != null and d._phase != PH_GONE else null


var em: Node = null
var hz: Node = null
var head_i: int = -1
var head_h: int = -1
var seg_h: PackedInt32Array = PackedInt32Array()
var _seg_id: StringName = &"boss_heukryong__seg"
var _head_sid: StringName = &"boss_heukryong"
var _segs_spawned: bool = false

# 페이즈·시계
var _phase: int = PH_ENTR
var _ent_stage: int = 1
var _ent_t: float = 0.0          # 스폰부터(등장·압박 기준)
var _fight_t: float = 0.0        # 싸움 시작(10:05)부터
# 어머니가 붙든다(hp.late, M5 반복 2 리뷰 수정): 싸움이 길어지면 용이 받는 피해가 초마다 는다 — 13:30 마감에 지는 판을 막는다
var _late_at: float = INF        # 싸움 초 — 이때부터
var _late_ramp: float = 0.0      # 초마다 더하는 배율
var _late_max: float = 1.0
var _late_k: float = 1.0         # 지금 배율(시뮬, 결정론)
var _late_on: bool = false
var _phase_t: float = 0.0        # 이번 페이즈(전환 포함) 시작부터
var _ph_dur: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
var _trans: bool = false
var _trans_t: float = 0.0
var _trans_to: int = 0
var _cracked: bool = false
var _sky: bool = false           # 급강하 예고 중 하늘(조준·피격·접촉 제외)
var _rim_fly: bool = false       # 전환 1(P1 → P2): 테두리에 닿을 때까지 하늘(접촉·조준 제외, 리뷰 수정)

# 체력
var hp_max: float = 66000.0
var _ticks: PackedFloat32Array = PackedFloat32Array([0.65, 0.30])
var _dealt: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
var _hurt_tick: int = -100000

# 머리 운동
var _hp: Vector2 = Vector2.ZERO
var _hd: Vector2 = Vector2.RIGHT
var _mode: int = Mv.ENTR
var _height: float = 1.0
var _h_from: float = 0.0
var _h_to: float = 0.0
var _h_t: float = 0.0
var _h_dur: float = 0.0
var _mouth: float = 0.0
var _roam_side: float = 1.0
var _roam_flip_t: float = 6.0
var _rim_dir: float = 1.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_left: float = 0.0
var _dash_spd: float = 512.0
var _rec_t: float = 0.0
var _face: Vector2 = Vector2.RIGHT
var _recoil_v: float = 0.0       # 돌진 예고 중 뒤로 움찔(px/s)
var _ent_c: Vector2 = Vector2.ZERO
var _ent_ang: float = 0.0
var _ent_off: Vector2 = Vector2.INF     # 등장 소용돌이 가운데 − 무당(entrance.follow_u > 0 이면 이 사이를 지키며 따라간다)
var _ent_follow: float = 0.0             # 따라가는 빠르기 px/s(entrance.follow_u)
var _ent_end: Vector2 = Vector2.INF            # 포효 머리 자리(단계 3 — 렌더 틀이 미리 맞출 때만 읽는다, 시뮬은 안 씀)

# 경로 기록
var _tr: PackedVector2Array = PackedVector2Array()
var _tr_last: int = 0
var _tr_n: int = 0
var _step: float = 4.0
var _spacing: float = 28.8
var _poly: PackedVector2Array = PackedVector2Array()
var _fr_buf: PackedVector2Array = PackedVector2Array()     # 불비 한 파에 놓은 원 가운데(간격 검사)

# 부위(렌더 API)
var _head_cur: Vector2 = Vector2.ZERO
var _head_prev: Vector2 = Vector2.ZERO
var _seg_cur: PackedVector2Array = PackedVector2Array()
var _seg_prev: PackedVector2Array = PackedVector2Array()
var _seg_r: PackedFloat32Array = PackedFloat32Array()      # 그림 반지름 px(28 → 10)
var _seg_hit: PackedFloat32Array = PackedFloat32Array()    # 판정 반지름 px
var _seg_hit_now: PackedFloat32Array = PackedFloat32Array()
var _flash: PackedInt32Array = PackedInt32Array()
var _popped: PackedByteArray = PackedByteArray()
var _ovr: PackedVector2Array = PackedVector2Array()        # 덮어쓸 자리 [0] 머리, [1+k] 마디 k
var _ovr_w: float = 0.0
var _upd_pf: int = -1
var _flag_state: int = -1
var _rad_dirty: bool = false     # 마디 판정 반지름을 EM 에 다시 써야 함(똬리)
var _head_r: float = 41.6
var _contact_head: float = 10.0

# 굿청
var _ac: Vector2 = Vector2.ZERO
var _ar: float = 0.0
var _ar_from: float = 0.0
var _ar_to: float = 0.0
var _ar_t: float = -1.0

# 패턴 칸 2개
var _sl_id: Array[StringName] = [&"", &""]
var _sl_t: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _sl_st: PackedInt32Array = PackedInt32Array([0, 0])
var _sl_k: PackedInt32Array = PackedInt32Array([0, 0])
var _sl_tele_end: PackedFloat32Array = PackedFloat32Array([-1.0, -1.0])
var _sl_aim: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
var _sl_dir: PackedVector2Array = PackedVector2Array([Vector2.RIGHT, Vector2.RIGHT])
var _sl_c: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
var _sl_f: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _sl_tg: PackedInt32Array = PackedInt32Array([-1, -1])
var _next_at: float = 1.2
var _last_pat: StringName = &""
var _delayed: bool = false
var _pats: Array = [[], [], []]              # 페이즈별 [id, weight] 목록(데이터)
var _orb_t0: float = -100.0                  # 마지막 여의주 탄막 시작(싸움 초) — 봇 조회(orb_gap_for)
var _orb_g0: float = 0.0
var _orb_sign: float = 1.0
var _pd: Dictionary = {}                     # 패턴 id → 데이터 Dictionary
# 이어치기(재설계 M4 반복 2 B, pacing.combos): 앞 패턴의 예고가 끝나는(때리는) 순간 + delay 에 정해진 다음 패턴을 확률로 바로 건다.
# 동시 ≤ 2 · 예고 겹침 0.4초 미룸 · 머리 패턴 둘 동시 금지는 그대로 지킨다(못 걸면 버림).
var _combos: Dictionary = {}                 # id → [next_id, chance, delay]
var _combo_id: StringName = &""
var _combo_at: float = -1.0
var _combo_delayed: bool = false
var _combo_n: int = 0
var _fr_prev: PackedVector2Array = PackedVector2Array()   # 불비 앞 파(아직 보이는) 원 가운데 — 다음 파가 그 위에 겹치지 않게
var _fr_prev_n: int = 0
var _fr_wave_k: int = -1                     # 지금 불비 패턴에서 몇 번째 파인가(0 = 첫 파 → 앞 파 없음)
# 페이즈 전환 비늘 구슬(재설계 M4 반복 2 B, growth.*): 전환 시작에 머리 둘레로 약 1레벨어치를 쏟고, 전환이 끝나면 무당에게 끌어간다.
var _gr_c: Vector2 = Vector2.INF
var _gr_pull_pending: bool = false
var _gr_total: float = 0.0
var _gr_n_spawned: int = 0
var _death_rect: Rect2 = Rect2()             # 처치 순간 머리 + 몸마디(그림 반지름 포함) 범위 — D 카메라 틀(death_bounds)
# 한 번 맞으면 거둠(재설계 M4 반복 2 B, pacing.one_hit): 여러 원 패턴(꼬리·낙뢰·불비)이 무당을 한 번 때리면 그 패턴의 남은 원·파는 거둔다.
var _one_hit_ids: Array[StringName] = []
var _iframe: float = 0.4                     # 무당 맞은 뒤 무적(combat_core.player.iframe_hit) — 이 안에 터질 원은 해가 없어 그대로 둔다
var _one_hit_n: int = 0
var _one_hit_tick: int = -1                  # 마지막으로 거둔 game_tick(연출·소리 읽기 — 그 뒤로 예약한 그 패턴 소리는 건너뛰게)
var _one_hit_src: StringName = &""
# 재설계 M5 Q 정기 고무줄(pacing.rubber): 패턴을 걸 때 무당 정기 비율로 쉼·이어치기를 조절한다(시뮬 틱 안 Game.hp → 결정론).
var _rb_press_hp: float = 2.0                # 이 비율 이상이면 몰아침(데이터 없으면 끔)
var _rb_press_gap: float = 1.0               # 몰아칠 때 쉼 배율
var _rb_press_combo: float = 1.0             # 몰아칠 때 이어치기 확률 배율(1 상한)
var _rb_mercy_hp: float = -1.0               # 이 비율 아래면 숨 돌림(데이터 없으면 끔)
var _rb_mercy_gap: float = 1.0               # 숨 돌릴 때 쉼 배율
var _rb_mercy_conc: int = 2                  # 바닥일 때 동시 패턴 상한(rubber.mercy_max_concurrent) — 겹쳐 오지 않게
var _rb_hurt: float = 0.0                    # 요즘 맞은 피해(지수 감쇠 합) — 연달아 맞으면 잠깐 숨 돌림(rubber.hurt_*)
var _rb_hurt_dmg: float = INF                # 이 합 이상이면 쉼 × hurt_gap_k, 이어치기·존재감 건너뛰기 없음
var _rb_hurt_gap: float = 1.0
var _rb_hurt_tau: float = 8.0                # 잊는 빠르기 초(rubber.hurt_tau_sec)
var _rb_hurt_n: int = 0
var _rb_mercy_dmg: float = 1.0               # 바닥일 때 용 피해 배율(rubber.mercy_dmg_k) — 예고·접촉 모두. 패턴 수를 줄이지 않고도 되살아남을 막는다
var _rb_mercy_dmg0: float = 1.0              # 정기 0 에서의 배율(rubber.mercy_dmg_min_k) — mercy_hp 에서 mercy_dmg_k, 0 으로 갈수록 이 값
var _rb_dk: float = 1.0                     # 지금 배율(접촉에 쓴 값) — 0.03 넘게 달라질 때만 마디 접촉을 다시 쓴다
var _contact_base: float = -1.0             # 머리 접촉 피해(배율 전)
var _rb_mercy_combo: float = 1.0     # 바닥일 때 이어치기 확률 배율(rubber.mercy_combo_k, 옛 mercy_combos=false 는 0)
var _rb_press_n: int = 0                     # 통계(--autotest 기록 전용): 몰아침·숨 돌림으로 건 패턴 수
var _rb_mercy_n: int = 0
# 재설계 M5 Q 접촉 쉼(body.contact_grace_sec): 머리·마디 접촉에 한 번 맞으면 그동안 용 몸 전체가 비적대(접촉 피해 없음, 무구는 그대로 맞음).
var _ct_grace_sec: float = 0.0
var _ct_grace_t: float = 0.0
var _ct_grace_n: int = 0                     # 통계(--autotest 기록 전용)

# 데이터 수치(px·초)
var _spd_ph: PackedFloat32Array = PackedFloat32Array([83.2, 102.4, 115.2])
var _turn: float = deg_to_rad(150.0)
var _gap_ph: PackedFloat32Array = PackedFloat32Array([2.2, 1.8, 1.4])
var _ovl_delay: float = 0.4
var _tele_lo: float = 0.8
var _tele_hi: float = 1.2
var _pr_after: float = 150.0
var _pr_step: float = 15.0
var _pr_cut: float = 0.08
var _pr_max: float = 0.32
var _pr_p3: float = 0.0           # P3 최소 압박(pressure.p3_min_cut)
# ─── 존재감(재설계 M5 반복 2 D — 심사 "P1·P2 는 길고 안전한 딜 체크"). 모두 데이터, 기본값 = 옛 동작 ───
var _pr_min: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])    # 페이즈별 최소 압박(pressure.min_cut_by_phase)
var _pr_ramp: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])   # 페이즈가 길어질수록 초마다 더하는 압박(pressure.ramp_per_sec_by_phase)
var _quiet_max: PackedFloat32Array = PackedFloat32Array([INF, INF, INF]) # 위협이 near 밖인 채 이만큼 지나면 남은 쉼을 건너뛴다(pacing.presence.quiet_sec)
var _quiet_near: float = 96.0      # pacing.presence.near_u
var _quiet_t: float = 0.0
var _quiet_n: int = 0              # 쉼을 건너뛴 횟수(통계)
var _open_id: StringName = &""     # 페이즈 첫 수(pacing.openers) — 무작위 대신 이것부터
var _openers: Array = [&"", &"", &""]
var _open_at: PackedFloat32Array = PackedFloat32Array([1.2, 0.6, 0.6])   # 첫 수까지 초(P1 = 싸움 시작, P2·P3 = 전환 무적 끝부터)
var _lead: Dictionary = {}         # 패턴 id → 앞지르기 비율(aim_lead: 무당 속도 × 예고 초 × 비율 앞자리)
var _lead_max: float = 96.0        # 앞지르는 거리 상한 px(pacing.lead_max_u)
var _pv: Vector2 = Vector2.ZERO    # 무당 속도(px/s, 0.15초 평활) — 앞지르기 조준용
var _pv_prev: Vector2 = Vector2.INF
var _roam_r: PackedFloat32Array = PackedFloat32Array([112.0, 112.0, 112.0])   # 떠돌기 반지름 px(body.roam_r_u_by_phase)
var _rim_inset2: float = 19.2      # P2 테두리가 다 조여졌을 때 안쪽 거리(rim_circle.rim_inset_end_u)
var _rim_close: float = 0.0        # 조이는 초(rim_circle.close_sec, 0 = 안 조임)
var _pressure: float = 0.0
var _sum_min: PackedInt32Array = PackedInt32Array([20, 0, 22])
var _sum_max: int = 25
var _sum_max_ph: PackedInt32Array = PackedInt32Array([25, 25, 25])
var _trans_sec: float = 1.5
var _trans_push_r: float = 384.0
var _trans_push_d: float = 96.0
var _e_shadow: float = 1.0
var _e_desc: float = 1.2
var _e_roar: float = 0.8
var _e_push_r: float = 448.0
var _e_push_d: float = 96.0
var _a_r1: float = 288.0
var _a_r3: float = 224.0
var _a_shrink: float = 1.5
var _rim_inset: float = 19.2
var _rim_spd: float = 102.4
var _rim_fly_k: float = 2.0
var _rim_fly_max: float = 4.0
var _contact: float = 10.0
var _d: Dictionary = {}                      # death 블록

# 처치 연출
var _death_bt0: int = -1
var _death_pos: Vector2 = Vector2.ZERO
var _pop_j: int = 0                          # 다음에 터질 차례(0 → 마디 17)
var _burst: bool = false
var _slow2: bool = false
var _left: bool = false

# 기록(--autotest 출력용 — 시뮬에 영향 없음)
var _status_next: float = 15.0
var _pdmg: Dictionary = {}
var _hits: int = 0
var _dmg_taken: float = 0.0
var _ent_hits: int = 0           # 등장(phase 0) 중 무당이 맞은 수·피해(통계 — 통합 검사 "등장 피해 0")
var _ent_dmg: float = 0.0
var _ent_dr_dmg: float = 0.0     # 그중 용(머리·마디·dr_* 예고) 몫 — 등장 중에는 0 이어야 한다
var _conc_max: int = 0
var _tele_min: float = 99.0
var _tele_max: float = 0.0
var _tg_max: int = 0
var _pat_n: Dictionary = {}
var stat_last_us: int = 0        # 지난 틱 시뮬 비용(µs, 로그 print 뺌 — vis_probe 창 통계, 통합 M4)
var _perf_us: int = 0
var _perf_n: int = 0
var _perf_max: int = 0
var _perf_spikes: int = 0
var _log_us: int = 0             # 이번 틱 --autotest 로그 print(표준 출력 쓰기) 시간 — 시뮬 성능에서 뺀다(릴리스엔 print 없음)
var _emit_us: int = 0            # 이번 틱 dragon_pattern 신호 받는 쪽(연출·소리)이 쓴 시간 — 성능 기록에서 따로 보임
var _perf_all_us: int = 0
var _perf_all_n: int = 0
var _perf_all_max: int = 0
var _perf_next: int = 0
var _revives_at_start: int = 0
var _hp_min: float = 1.0e9       # 싸움(페이즈 1~3) 중 무당 최저 정기(통계)
var _fm: FightMeter = null       # 압박 잣대(--autotest 일 때만 만든다 — 아래 FightMeter)


# ─── 만들기(enemy_bigs.attach → setup) ──────────────────────────────────

func setup(em_node: Node, slot: int, handle: int) -> void:
	em = em_node
	hz = em.get("hazards") as Node
	head_i = slot
	head_h = handle
	_inst = weakref(self)
	_load_data()
	seg_h.resize(SEG_N)
	seg_h.fill(-1)
	_seg_cur.resize(SEG_N)
	_seg_prev.resize(SEG_N)
	_seg_r.resize(SEG_N)
	_seg_hit.resize(SEG_N)
	_seg_hit_now.resize(SEG_N)
	_flash.resize(SEG_N + 1)
	_flash.fill(-100000)
	_popped.resize(SEG_N)
	_popped.fill(0)
	_ovr.resize(SEG_N + 1)
	_tr.resize(TR_CAP)
	_poly.resize(64)
	_late_at = Data.num(T, "hp.late.after_sec", INF)
	_late_ramp = Data.num(T, "hp.late.ramp_per_sec", 0.0)
	_late_max = maxf(1.0, Data.num(T, "hp.late.max_k", 1.0))
	var d0: float = _arr_f("body.seg_diam_px", 0, 56.0)
	var d1: float = _arr_f("body.seg_diam_px", 1, 20.0)
	var hk: float = Data.num(T, "body.hit_k", 0.9)
	for k in SEG_N:
		var r: float = lerpf(d0, d1, float(k) / float(SEG_N - 1)) * 0.5
		_seg_r[k] = r
		_seg_hit[k] = r * hk
		_seg_hit_now[k] = r * hk
	# 체력 = base × (1 + k × 살기), cap
	var base: float = Data.num(T, "hp.base", 66000.0)
	if bool(Data.get_value(T, "hp.salgi_scaling", true)):
		base *= 1.0 + Data.num("enemies", "scaling.S_salgi.k", 0.002) * Game.salgi
	hp_max = minf(base, Data.num(T, "hp.cap", 90000.0))
	em.call("set_han", head_i, hp_max, hp_max)
	em.call("set_move", head_i, MV_HOLD, 0.0)
	_head_r = Data.num(T, "body.head_hit_radius_u", 1.3) * K.UNIT_PX
	em.call("set_stat", head_i, &"radius", _head_r)
	em.call("set_stat", head_i, &"contact", _contact)
	_contact_head = _contact
	# 굿청 가운데 = 10:00 무당 자리(spawn_director.arena_center). 없으면(미리보기 씬) 스폰 자리.
	var spawn_p: Vector2 = em.call("pos_of", head_i)
	_ac = spawn_p
	var rr: Node = Game.run_root
	if rr != null and is_instance_valid(rr):
		var sd: Variant = rr.get("spawn")
		if sd is Object and (sd as Object).get("arena_center") is Vector2:
			_ac = (sd as Object).get("arena_center")
	_ac = Game.clamp_to_map(_ac, _a_r1 + K.UNIT_PX)          # 굿청이 맵 벽을 넘지 않게
	# 등장: 스폰 자리 둘레를 돌며 내려온다(경로를 나선으로 미리 채워 몸이 감긴 모양)
	var pp: Vector2 = Game.player.global_position if Game.player != null else spawn_p + Vector2(0, 64)
	var er: float = _ent_r()
	_ent_c = spawn_p
	_ent_ang = (pp - spawn_p).angle() + PI * 0.5
	if Game.player != null:
		# 등장 자리 = 무당 화면 안 옆 아래(스폰 쪽). 스폰 자리(무당 앞 8u)는 화면 위 가장자리라 머리가 시계 뒤에,
		# 몸이 가운데 이름 띠 밑에 걸렸다(m4_it1 10:04·10:05). 포효 자리는 무당 옆 아래로 맞춘다(리뷰 수정).
		var side: float = 1.0 if spawn_p.x >= pp.x else -1.0
		_ent_c = pp + Vector2(side * _arr_f("entrance.frame_u", 0, 5.0), _arr_f("entrance.frame_u", 1, 1.2)) * K.UNIT_PX
		var end_a: float = deg_to_rad(Data.num(T, "entrance.roar_end_deg", 148.0))
		if side < 0.0:
			end_a = PI - end_a
		# 단계 1·2 동안 각속도 4.5u / 반지름(_entrance_tick)으로 돈 뒤 end_a 에 닿게 시작 각을 잡는다
		_ent_ang = end_a - (4.5 * K.UNIT_PX) / er * (_e_shadow + _e_desc)
		_ent_end = _ent_c + Vector2.from_angle(end_a) * er
		_ent_off = _ent_c - pp
		_ent_follow = Data.num(T, "entrance.follow_u", 0.0) * K.UNIT_PX
	_hp = _ent_c + Vector2.from_angle(_ent_ang) * er
	_hd = Vector2.from_angle(_ent_ang + PI * 0.5)
	var m: int = 48
	for j in m:
		var ph: float = _ent_ang - 2.3 * PI * float(j) / float(m - 1)
		var r2: float = er + 0.35 * K.UNIT_PX * float(j) / float(m - 1)
		_poly[j] = _ent_c + Vector2.from_angle(ph) * r2
	_rebuild_trail(m)
	_place_parts()
	_head_prev = _head_cur
	for k in SEG_N:
		_seg_prev[k] = _seg_cur[k]
	em.call("set_pos", head_i, _hp, true)
	em.call("set_flag", head_i, F_EXT_DRAW | F_NO_PULLIL, true)
	_apply_flags()
	_height = 1.0
	_perf_next = Game.game_tick - Game.game_tick % (120 * K.TICK_HZ) + 120 * K.TICK_HZ
	Events.player_damaged.connect(_on_player_damaged)
	if Game.autotest and hz != null:
		_fm = FightMeter.new()
		hz.set("stat_fire_cb", func(i: int, at: Vector2) -> void: _fm.on_fire(hz, i, at))
	if Game.run_root != null:
		_revives_at_start = int(Game.run_root.get("_st_revives")) if Game.run_root.get("_st_revives") != null else 0
	_log("spawn h=%d hp=%d segs=%d" % [head_h, int(hp_max), SEG_N])
	_enter_stage(1)


func _load_data() -> void:
	_head_sid = StringName(String(Data.get_value(T, "id", "boss_heukryong")))
	_seg_id = StringName(String(Data.get_value(T, "seg_id", "boss_heukryong__seg")))
	var u: float = K.UNIT_PX
	_step = Data.num(T, "body.breadcrumb_step_px", 4.0)
	_spacing = Data.num(T, "body.spacing_u", 0.9) * u
	for k in 3:
		_spd_ph[k] = _arr_f("body.speed_u_by_phase", k, [2.6, 3.2, 3.6][k]) * u
		_gap_ph[k] = _arr_f("pacing.gap_sec_by_phase", k, [2.2, 1.8, 1.4][k])
		_sum_min[k] = int(_arr_f("summons.min_alive_by_phase", k, [20.0, 0.0, 22.0][k]))
	_ticks[0] = _arr_f("phases.ticks", 0, 0.65)
	_ticks[1] = _arr_f("phases.ticks", 1, 0.30)
	_turn = deg_to_rad(Data.num(T, "body.turn_deg_per_sec", 150.0))
	_contact = Data.num(T, "body.contact_dmg", 10.0)
	_ct_grace_sec = Data.num(T, "body.contact_grace_sec", 0.0)
	_ovl_delay = Data.num(T, "pacing.overlap_delay_sec", 0.4)
	_tele_lo = Data.num(T, "pacing.tele_min_sec", 0.8)
	_tele_hi = Data.num(T, "pacing.tele_max_sec", 1.2)
	_pr_after = Data.num(T, "pressure.after_sec", 150.0)
	_pr_step = Data.num(T, "pressure.step_sec", 15.0)
	_pr_cut = Data.num(T, "pressure.cut_per_step", 0.08)
	_pr_max = Data.num(T, "pressure.max_cut", 0.32)
	_pr_p3 = minf(Data.num(T, "pressure.p3_min_cut", 0.0), _pr_max)
	for k0 in 3:
		_pr_min[k0] = _arr_f("pressure.min_cut_by_phase", k0, 0.0)
		_pr_ramp[k0] = _arr_f("pressure.ramp_per_sec_by_phase", k0, 0.0)
		_quiet_max[k0] = _arr_f("pacing.presence.quiet_sec", k0, INF)
		_open_at[k0] = _arr_f("pacing.openers.at_sec", k0, 1.2 if k0 == 0 else 0.6)
		_roam_r[k0] = _arr_f("body.roam_r_u_by_phase", k0, 3.5) * u
		var ov: Variant = Data.get_value(T, "pacing.openers.pattern", null)
		_openers[k0] = StringName(String((ov as Array)[k0])) if ov is Array and k0 < (ov as Array).size() else &""
	_quiet_near = Data.num(T, "pacing.presence.near_u", 3.0) * u
	_lead_max = Data.num(T, "pacing.lead_max_u", 3.0) * u
	_sum_max = int(Data.num(T, "summons.max_alive", 25.0))
	for k in 3:
		_sum_max_ph[k] = int(_arr_f("summons.max_alive_by_phase", k, float(_sum_max)))
	var cv: Variant = Data.get_value(T, "pacing.combos", {})
	if cv is Dictionary:
		for kk: Variant in (cv as Dictionary).keys():
			var e: Variant = (cv as Dictionary)[kk]
			if e is Dictionary and String(kk) != "_doc":
				var ed: Dictionary = e as Dictionary
				_combos[StringName(String(kk))] = [StringName(String(ed.get("next", ""))), float(ed.get("chance", 0.0)), float(ed.get("delay", 0.0))]
	var ohv: Variant = Data.get_value(T, "pacing.one_hit", [])
	_one_hit_ids.clear()
	if ohv is Array:
		for e2: Variant in ohv:
			_one_hit_ids.append(StringName(String(e2)))
	_iframe = Data.num("combat_core", "player.iframe_hit", 0.4)
	var rbv: Variant = Data.get_value(T, "pacing.rubber", null)
	if rbv is Dictionary:
		var rb: Dictionary = rbv as Dictionary
		_rb_press_hp = float(rb.get("press_hp", 2.0))
		_rb_press_gap = float(rb.get("press_gap_k", 1.0))
		_rb_press_combo = float(rb.get("press_combo_k", 1.0))
		_rb_hurt_dmg = float(rb.get("hurt_dmg", INF))
		_rb_mercy_conc = int(rb.get("mercy_max_concurrent", 2))
		_rb_hurt_gap = float(rb.get("hurt_gap_k", 1.0))
		_rb_hurt_tau = maxf(0.1, float(rb.get("hurt_tau_sec", 8.0)))
		_rb_mercy_hp = float(rb.get("mercy_hp", -1.0))
		_rb_mercy_gap = float(rb.get("mercy_gap_k", 1.0))
		_rb_mercy_dmg = clampf(float(rb.get("mercy_dmg_k", 1.0)), 0.1, 1.0)
		_rb_mercy_dmg0 = clampf(float(rb.get("mercy_dmg_min_k", _rb_mercy_dmg)), 0.1, _rb_mercy_dmg)
		_rb_mercy_combo = float(rb.get("mercy_combo_k", 1.0 if bool(rb.get("mercy_combos", true)) else 0.0))
	_trans_sec = Data.num(T, "phases.transition_invuln_sec", 1.5)
	_trans_push_r = Data.num(T, "phases.transition_push_r_u", 12.0) * u
	_trans_push_d = Data.num(T, "phases.transition_push_dist_u", 3.0) * u
	_e_shadow = Data.num(T, "entrance.shadow_sec", 1.0)
	_e_desc = Data.num(T, "entrance.descend_sec", 1.2)
	_e_roar = Data.num(T, "entrance.roar_sec", 0.8)
	_e_push_r = Data.num(T, "entrance.roar_push_r_u", 14.0) * u
	_e_push_d = Data.num(T, "entrance.roar_push_dist_u", 3.0) * u
	_a_r1 = Data.num(T, "arena.radius_u", 9.0) * u
	_a_r3 = Data.num(T, "arena.radius_p3_u", 7.0) * u
	_a_shrink = Data.num(T, "arena.shrink_sec", 1.5)
	var pv: Variant = Data.get_value(T, "patterns", {})
	if pv is Dictionary:
		_pd = pv as Dictionary
	_rim_inset = _pf(&"rim_circle", "rim_inset_u", 0.6) * u
	_rim_inset2 = _pf(&"rim_circle", "rim_inset_end_u", _rim_inset / u) * u
	_rim_close = _pf(&"rim_circle", "close_sec", 0.0)
	_rim_spd = _pf(&"rim_circle", "speed_u", 3.2) * u
	_rim_fly_k = _pf(&"rim_circle", "fly_speed_k", 2.0)
	_rim_fly_max = _pf(&"rim_circle", "fly_max_sec", 4.0)
	for id: Variant in _pd.keys():
		var pdv: Variant = _pd[id]
		if not (pdv is Dictionary) or bool((pdv as Dictionary).get("mode", false)):
			continue
		if (pdv as Dictionary).has("aim_lead"):
			_lead[StringName(String(id))] = float((pdv as Dictionary)["aim_lead"])
		var w: float = float((pdv as Dictionary).get("weight", 0.0))
		var phs: Variant = (pdv as Dictionary).get("phase", [])
		if w <= 0.0 or not (phs is Array):
			continue
		for ph: Variant in phs:
			var n: int = int(ph)
			if n >= 1 and n <= 3:
				(_pats[n - 1] as Array).append([StringName(String(id)), w])
	for k in 3:   # 데이터 사전 순서에 기대지 않게(결정론): id 순 정렬
		(_pats[k] as Array).sort_custom(func(a: Array, b: Array) -> bool: return String(a[0]) < String(b[0]))
	var dv: Variant = Data.get_value(T, "death", {})
	if dv is Dictionary:
		_d = dv as Dictionary


func _arr_f(path: String, k: int, def: float) -> float:
	var v: Variant = Data.get_value(T, path, null)
	if v is Array and k < (v as Array).size():
		return float((v as Array)[k])
	return def


func _pf(id: StringName, key: String, def: float) -> float:
	var pdv: Variant = _pd.get(String(id), null)
	if pdv is Dictionary:
		var v: Variant = (pdv as Dictionary).get(key, def)
		if v is float or v is int:
			return float(v)
	return def


func _dn(key: String, def: float) -> float:
	var v: Variant = _d.get(key, def)
	return float(v) if (v is float or v is int) else def


func _ent_r() -> float:
	return 2.6 * K.UNIT_PX


# ─── 틱(bigs.think → 머리 슬롯에서만) ─────────────────────────────────────

func tick(dt: float, pp: Vector2) -> void:
	if _phase == PH_GONE or _left:
		return
	var t0: int = Time.get_ticks_usec()
	_head_prev = _head_cur
	for k in SEG_N:
		_seg_prev[k] = _seg_cur[k]
	var spawned_now: bool = false
	if not _segs_spawned:
		_spawn_segments()
		spawned_now = true
		if Game.autotest:
			print("[dragon] perf spawn_segments=%.3fms" % (float(Time.get_ticks_usec() - t0) / 1000.0))
		t0 = Time.get_ticks_usec()
	_ent_t += dt
	var t1: int = t0
	_emit_us = 0
	_log_us = 0
	if _phase == PH_DEAD:
		_death_tick()
	else:
		if _phase == PH_ENTR:
			_entrance_tick(dt, pp)
		else:
			_fight_tick(dt, pp)
		t1 = Time.get_ticks_usec()
		_move_head(dt, pp)
		_height_tick(dt)
		_trail_push()
		_place_parts()
	_mouth_tick(dt)
	var t2: int = Time.get_ticks_usec()
	_write_em()
	_upd_pf = Engine.get_physics_frames()
	var us: int = Time.get_ticks_usec() - t0 - _log_us
	if spawned_now:
		us = 0
	stat_last_us = us
	_perf_us += us
	_perf_n += 1
	_perf_max = maxi(_perf_max, us)
	_perf_all_us += us
	_perf_all_n += 1
	_perf_all_max = maxi(_perf_all_max, us)
	if Game.autotest:
		if us >= 1500 and _perf_spikes < 8:
			_perf_spikes += 1
			_log("perf spike %.3fms (logic %.3f of which signal listeners %.3f, move %.3f, write %.3f; log print excluded) phase=%d mode=%d pat=%s/%s fight=%.2f" % [float(us) / 1000.0,
					float(t1 - t0 - _log_us) / 1000.0, float(_emit_us) / 1000.0, float(t2 - t1) / 1000.0, float(Time.get_ticks_usec() - t2) / 1000.0, _phase, _mode, _sl_id[0], _sl_id[1], _fight_t])
		if Game.game_tick >= _perf_next:
			_perf_next = Game.game_tick - Game.game_tick % (120 * K.TICK_HZ) + 120 * K.TICK_HZ
			_print_perf()
		if hz != null:
			_tg_max = maxi(_tg_max, int(hz.get("tg_count")))
		if _fm != null:
			_fm.step(self, pp)


func _spawn_segments() -> void:
	_segs_spawned = true
	for k in SEG_N:
		var h: int = int(em.call("spawn", _seg_id, _seg_cur[k], {"parent": head_h, "no_recycle": true, "intro_s": 0.1}))
		seg_h[k] = h
		var i: int = int(em.call("slot_of", h))
		if i < 0:
			continue
		em.call("set_han", i, 1.0e9, 1.0e9)
		em.call("set_stat", i, &"radius", _seg_hit[k])
		em.call("set_stat", i, &"contact", _contact)
		em.call("set_move", i, MV_HOLD, 0.0)
		em.call("set_flag", i, F_EXT_DRAW | F_NO_PULLIL, true)
	_flag_state = -1
	_apply_flags()


# ─── 등장(10:02 ~ 10:05) ───────────────────────────────────────────────

func _enter_stage(s: int) -> void:
	_ent_stage = s
	var p: Dictionary = {"pos": _hp, "center": _ent_c, "arena_center": _ac}
	match s:
		1:
			p["sec"] = _e_shadow
		2:
			p["sec"] = _e_desc
		3:
			p["sec"] = _e_roar
			p["name_ko"] = String(Data.get_value(T, "name_ko", "흑룡"))
			em.call("push_commons", _hp, _e_push_r, _e_push_d)
			_mode = Mv.HOLD
		4:
			p["arena_r"] = _a_r1
	Events.dragon_entrance.emit(s, p)
	_log("entrance stage=%d" % s)
	if s == 4:
		_log("entrance done hits=%d dmg=%.0f dragon_dmg=%.0f" % [_ent_hits, _ent_dmg, _ent_dr_dmg])
	_apply_flags()
	if s == 4:
		_begin_fight()


func _entrance_tick(dt: float, pp: Vector2) -> void:
	var t: float = _ent_t
	if _ent_stage == 1 and t >= _e_shadow:
		_enter_stage(2)
	if _ent_stage == 2 and t >= _e_shadow + _e_desc:
		_enter_stage(3)
	if _ent_stage == 3:
		_face = (pp - _hp).normalized() if pp.distance_squared_to(_hp) > 1.0 else _hd
		if t >= _e_shadow + _e_desc + _e_roar:
			_enter_stage(4)
		return
	# 단계 1·2: 스폰 자리 둘레를 돌며 내려온다
	# 그림자·소용돌이가 무당을 따라온다(M5 반복 2 D, entrance.follow_u): 2.2초 동안 무당이 걸으면 포효 머리가 무당 왼쪽 위 7u 로 벌어져
	# 카메라가 둘을 담느라 무당을 화면 아래 끝으로 밀었다(m5i1_main/dragon_entrance_1). 피해는 없다(등장은 비적대).
	if _ent_follow > 0.0 and _ent_off != Vector2.INF:
		var dc: Vector2 = (pp + _ent_off - _ent_c).limit_length(_ent_follow * dt)
		_ent_c += dc
		_ent_end += dc
	var w: float = (4.5 * K.UNIT_PX) / _ent_r()
	_ent_ang += w * dt
	_hp = _ent_c + Vector2.from_angle(_ent_ang) * _ent_r()
	_hd = Vector2.from_angle(_ent_ang + PI * 0.5)


func _begin_fight() -> void:
	_phase = 1
	_phase_t = 0.0
	_fight_t = 0.0
	_ar = _a_r1
	_mode = Mv.ROAM
	_next_at = _open_at[0]
	_open_id = _openers[0]
	_quiet_t = 0.0
	_status_next = 15.0
	_roam_flip_t = Rng.range_s(RS, 5.0, 9.0)
	_roam_side = 1.0 if Rng.chance(RS, 0.5) else -1.0
	_ct_grace_t = _ct_grace_sec          # 포효하는 머리 곁으로 걸어간 무당이 싸움 첫 틱에 접촉 피해를 받지 않게(M5 반복 2 D, pair 1번 10:05)
	_apply_flags()
	Events.dragon_phase_changed.emit(1, 1.0)
	_log("phase=1 hp=%d/%d (100%%)" % [int(_head_han()), int(hp_max)])


# ─── 싸움 ──────────────────────────────────────────────────────────────

func _fight_tick(dt: float, pp: Vector2) -> void:
	_fight_t += dt
	_phase_t += dt
	_rb_hurt *= maxf(0.0, 1.0 - dt / _rb_hurt_tau)
	if _fight_t >= _late_at:
		_late_k = minf(_late_max, 1.0 + _late_ramp * (_fight_t - _late_at))
		if not _late_on:
			_late_on = true
			Events.omen.emit(&"mother_hold", {})       # 어머니의 한마디(waves_stage1.story)가 까닭을 말한다 — 숨은 도움이 아니게
			_log("late: mother holds the dragon (damage taken x1 -> x%.1f)" % _late_max)
	if _rb_mercy_dmg < 1.0:
		var dk: float = _dmg_k()
		if absf(dk - _rb_dk) > 0.03 or (dk >= 1.0 and _rb_dk < 1.0):
			_rb_dk = dk
			_contact_soft()
	if _ct_grace_t > 0.0:
		_ct_grace_t -= dt
		if _ct_grace_t <= 0.0:
			_ct_grace_t = 0.0
			_apply_flags()
	# 압박(등장 + after_sec 부터 step 마다 cut, 최대 max)
	var since: float = _ent_t - _pr_after
	_pressure = 0.0 if since < 0.0 else minf(_pr_max, _pr_cut * (1.0 + floorf(since / _pr_step)))
	if _phase == 3:
		_pressure = maxf(_pressure, _pr_p3)          # 반복 2 B: P3(깨진 비늘)은 시간과 무관하게 이만큼은 몰아친다
	# M5 반복 2 D: 페이즈마다 바닥 압박 + 페이즈가 길어질수록 오르는 몫 — 긴 P1·P2 도 갈수록 뜨거워진다
	_pressure = minf(_pr_max, maxf(_pressure, _pr_min[_phase - 1] + _pr_ramp[_phase - 1] * _phase_t))
	# 무당 속도(앞지르기 조준): 한 틱에 12px 넘게 움직인 것(밀려남·순간 이동)은 버린다
	if _pv_prev != Vector2.INF:
		var mv: Vector2 = pp - _pv_prev
		if mv.length_squared() <= 144.0:
			_pv = _pv.lerp(mv / dt, minf(1.0, dt / 0.15))
	_pv_prev = pp
	if _ar_t >= 0.0:
		_ar_t += dt
		_ar = lerpf(_ar_from, _ar_to, clampf(_ar_t / maxf(_a_shrink, 0.01), 0.0, 1.0))
		if _ar_t >= _a_shrink:
			_ar_t = -1.0
	if _trans:
		_trans_t += dt
		if _trans_t >= _trans_sec:
			_trans = false
			_next_at = _fight_t + _open_at[_phase - 1]
			_open_id = _openers[_phase - 1]
			_quiet_t = 0.0
			_apply_flags()
			_pull_orbs()
	if _rim_fly and not _trans:
		# 전환 무적(1.5초)이 끝났고 테두리(rim_inset 안쪽 원)에 거의 닿았거나 fly_max_sec 이 지나면 내려앉는다 → 접촉·조준 다시 켬.
		# 전환 동안은 늘 하늘: 테두리 가까이 서 있던 무당이 가운데로 비켜설 틈(움직이는 벽이 내려앉기 전)
		var rim_r: float = _rim_r()
		if _phase != 2 or _hp.distance_to(_ac) >= rim_r - 0.6 * K.UNIT_PX or _phase_t >= _rim_fly_max:
			_rim_fly = false
			_apply_flags()
			if not _sky:
				_height_to(0.0, 0.4)
			_log("rim landed t_phase=%.2f" % _phase_t)
	_roam_flip_t -= dt
	if _roam_flip_t <= 0.0:
		_roam_flip_t = Rng.range_s(RS, 5.0, 9.0)
		_roam_side = -_roam_side
	for s in 2:
		if _sl_id[s] != &"":
			_slot_step(s, dt, pp)
	if not _trans:
		_presence(dt, pp)
		_schedule(pp)
	if Game.autotest and _fight_t >= _status_next:
		_status_next += 15.0
		_log("status phase=%d hp=%.0f%% pressure=%.2f adds=%d d=%.1fu" % [_phase, 100.0 * hp_ratio(), _pressure, adds_alive(),
			pp.distance_to(_hp) / K.UNIT_PX])


func _head_han() -> float:
	if head_i < 0:
		return 0.0
	var ha: PackedFloat32Array = em.get("han")
	return ha[head_i]


func _begin_transition(to: int) -> void:
	_ph_dur[_phase - 1] = _phase_t
	var prev_t: float = _phase_t
	_phase = to
	_phase_t = 0.0
	_trans = true
	_trans_t = 0.0
	_trans_to = to
	_clear_slots(true)
	em.call("push_commons", _hp, _trans_push_r, _trans_push_d)
	_shed_orbs()
	if to == 2:
		_mode = Mv.RIM
		_rim_dir = 1.0 if Rng.chance(RS, 0.5) else -1.0
		# 하늘로 솟구쳐 테두리로 간다(05 §2 전환 1): 닿을 때까지 접촉·조준 제외, 테두리 속도 × rim_fly_speed_k.
		# 리뷰 수정: 무당 바로 옆에서 전환되면 테두리로 날아가는 머리·몸이 무당을 몇 번이고 쓸었다(시드 2, 5초에 8번).
		_rim_fly = true
		_height_to(1.0, 0.4)           # 그림: 하늘 높이 띄워 크게(렌더 head_height) — 내려앉을 때 0
	else:
		_cracked = true
		_mode = Mv.ROAM
		_ar_from = _ar
		_ar_to = _a_r3
		_ar_t = 0.0
	_apply_flags()
	var r: float = hp_ratio()
	Events.dragon_phase_changed.emit(to, r)
	_log("phase=%d hp=%d/%d (%.0f%%) t_phase=%.1f" % [to, int(_head_han()), int(hp_max), 100.0 * r, prev_t])


## 페이즈 전환 비늘 구슬(재설계 M4 반복 2 B — 보스전 2분 동안 레벨이 멈춰 있던 것, 심사 G4): 머리 둘레 고리(growth.ring_u)에
## growth.orbs 개, 합 = 지금 레벨에 필요한 경험치 × growth.level_frac(경험치 곡선 배율 없이). 자리는 Rng &"dragon" 만.
## 구슬은 머리에서 튀어 나와(pop) 땅에 놓이고, 전환(무적 1.5초)이 끝날 때 _pull_orbs 가 무당에게 끌어간다. 카드는 run._jeomji_busy 가 미룬다.
func _shed_orbs() -> void:
	var pk: Variant = Game.pickups
	var n: int = int(Data.num(T, "growth.orbs", 0.0))
	if n <= 0 or not (pk is Object) or not (pk as Object).has_method("spawn_orb_exact"):
		return
	var total: float = Game.xp_required(Game.level) * Data.num(T, "growth.level_frac", 1.0)
	if total <= 0.0:
		return
	var u: float = K.UNIT_PX
	var r0: float = _arr_f("growth.ring_u", 0, 1.0) * u
	var r1: float = _arr_f("growth.ring_u", 1, 3.0) * u
	var c: Vector2 = _hp
	var a0: float = Rng.range_s(RS, 0.0, TAU)
	var v: float = total / float(n)
	for k in n:
		var a: float = a0 + TAU * float(k) / float(n) + Rng.range_s(RS, -0.2, 0.2)
		var p: Vector2 = c + Vector2.from_angle(a) * Rng.range_s(RS, r0, r1)
		(pk as Object).call("spawn_orb_exact", p, c, v)
	_gr_c = c
	_gr_pull_pending = true
	_gr_total += total
	_gr_n_spawned += n
	_log("orbs shed n=%d total=%.0f lv=%d" % [n, total, Game.level])


func _pull_orbs() -> void:
	if not _gr_pull_pending:
		return
	_gr_pull_pending = false
	var pk: Variant = Game.pickups
	if pk is Object and (pk as Object).has_method("pull_all"):
		var r: float = (_arr_f("growth.ring_u", 1, 3.0) + Data.num(T, "growth.pull_pad_u", 1.5)) * K.UNIT_PX
		(pk as Object).call("pull_all", _gr_c, r)
	_log("orbs pulled lv=%d" % Game.level)


func _clear_slots(cancel: bool) -> void:
	if cancel and hz != null:
		hz.call("cancel_owner", head_h)
		hz.call("clear_owner_zones", head_h)
	for s in 2:
		if _sl_id[s] != &"":
			_end_slot(s)
	_combo_id = &""
	_sky = false
	_contact_set(_contact)
	if _mode == Mv.HOLD or _mode == Mv.DASH or _mode == Mv.RECOVER or _mode == Mv.COIL:
		_mode = Mv.RIM if _phase == 2 else Mv.ROAM


# ─── 패턴 고르기 ────────────────────────────────────────────────────────

func _is_head_pat(id: StringName) -> bool:
	return id == P_CHARGE or id == P_BREATH or id == P_DIVE or id == P_CB or id == P_COIL


## 존재감(M5 반복 2 D): 예고·숨결·장판이 무당 near_u 밖인 채 quiet_sec 이 지나면 남은 쉼을 건너뛰고 다음 패턴을 지금 건다 —
## 안전한 빈틈의 상한. 정기가 바닥(rubber.mercy_hp 아래)이면 쉬게 둔다. 동시 2개·예고 겹침 0.4초 미룸은 _schedule 이 그대로 지킨다.
func _presence(dt: float, pp: Vector2) -> void:
	var lim: float = _quiet_max[_phase - 1]
	if hz == null or lim == INF:
		return
	if float(hz.call("threat_dist", pp)) <= _quiet_near or _mode == Mv.DASH:
		_quiet_t = 0.0
		return
	_quiet_t += dt
	if _quiet_t >= lim and _next_at > _fight_t and _combo_id == &"" and _hp_frac() >= _rb_mercy_hp and _rb_hurt < _rb_hurt_dmg:
		_next_at = _fight_t
		_quiet_t = 0.0
		_quiet_n += 1


## 앞지르기 조준점: 지금 달리는 방향으로 예고 시간만큼 뒤에 있을 자리(굿청 안, 상한 lead_max_u). 서 있으면 제자리.
func _lead_point(id: StringName, pp: Vector2, tele: float) -> Vector2:
	var k: float = float(_lead.get(id, 0.0))
	if k <= 0.0:
		return pp
	var p: Vector2 = pp + (_pv * (tele * k)).limit_length(_lead_max)
	var rel: Vector2 = p - _ac
	var lim: float = maxf(_ar - 0.8 * K.UNIT_PX, K.UNIT_PX)
	return _ac + rel.normalized() * lim if _ar > 0.0 and rel.length() > lim else p


func _schedule(pp: Vector2) -> void:
	if _combo_id != &"" and _fight_t >= _combo_at:
		_try_combo(pp)
	if _fight_t < _next_at:
		return
	var free_s: int = -1
	var head_busy: bool = false
	var n_act: int = 0
	var tele_busy: bool = false
	for s in 2:
		if _sl_id[s] == &"":
			if free_s < 0:
				free_s = s
		else:
			n_act += 1
			if _is_head_pat(_sl_id[s]):
				head_busy = true
			if pattern_tele_left(s) > 0.0:
				tele_busy = true
	if free_s < 0:
		return
	if n_act >= _rb_mercy_conc and _hp_frac() < _rb_mercy_hp:
		return                         # 정기 고무줄: 바닥이면 한 번에 하나씩만
	if _combo_id != &"":
		return                         # 이어치기가 곧 걸린다 — 빈 칸을 그쪽에 남긴다
	if tele_busy and not _delayed:
		_delayed = true                # 예고가 겹치면 뒤 것을 overlap_delay 미룬다(한 번)
		_next_at = _fight_t + _ovl_delay
		return
	var id: StringName = _open_id if _open_id != &"" else _pick(head_busy)
	if id == &"":
		_next_at = _fight_t + 0.25
		return
	if _open_id != &"":
		_open_id = &""
		_log("opener %s" % String(id))
	_delayed = false
	_last_pat = id
	var tele: float = _start(free_s, id, pp)
	_next_at = _fight_t + tele + _gap_ph[_phase - 1] * (1.0 - _pressure) * _rb_gap_k()
	_conc_max = maxi(_conc_max, n_act + 1)
	_arm_combo(id, tele)


## 무당 정기 비율(시뮬 값). 정기 고무줄(pacing.rubber)이 읽는다.
func _hp_frac() -> float:
	return Game.hp / maxf(Game.hp_max, 1.0)


## 정기 고무줄 쉼 배율(재설계 M5 Q): 정기가 넉넉하면(≥ press_hp) 쉼을 줄여 몰아치고, 바닥이면(< mercy_hp) 쉼을 늘려 숨을 돌리게 한다.
## 예고 길이(0.8–1.2초)·동시 2·예고 겹침 0.4초 미룸·one_hit 는 그대로 — 바뀌는 것은 패턴 사이 쉼과 이어치기 확률뿐.
## 잘 피하는 사람에게는 절정이 위험하게, 몰려 맞은 사람에게는 되살아날 만큼 몰아치지 않게(05 §4 쉬운 방향).
func _rb_gap_k() -> float:
	var hf: float = _hp_frac()
	if hf < _rb_mercy_hp:
		_rb_mercy_n += 1
		return _rb_mercy_gap
	if _rb_hurt >= _rb_hurt_dmg:
		_rb_hurt_n += 1
		return _rb_hurt_gap            # 방금 몰려 맞았다(정기가 넉넉해도) — 한숨 돌리고 다시
	if hf >= _rb_press_hp:
		_rb_press_n += 1
		return _rb_press_gap
	return 1.0


## 이어치기 예약: 이 패턴(id)의 예고가 끝나는 순간 + delay 에 다음 패턴을 chance 확률로(Rng &"dragon").
func _arm_combo(id: StringName, tele: float) -> void:
	var cb: Variant = _combos.get(id, null)
	if cb == null or _combo_id != &"":
		return
	var nx: StringName = (cb as Array)[0]
	var ch: float = float((cb as Array)[1])
	var hf: float = _hp_frac()
	if hf < _rb_mercy_hp:
		if _rb_mercy_combo <= 0.0:
			return                     # 정기 고무줄: 바닥이면 이어치기 없음(Rng 를 뽑지 않는다 — 같은 정기 흐름이면 같은 판)
		ch *= _rb_mercy_combo
	if _rb_hurt >= _rb_hurt_dmg:
		return
	if hf >= _rb_press_hp:
		ch = minf(1.0, ch * _rb_press_combo)
	if nx == &"" or not _phase_has(nx) or not Rng.chance(RS, ch):
		return
	_combo_id = nx
	_combo_at = _fight_t + tele + float((cb as Array)[2])
	_combo_delayed = false


func _phase_has(id: StringName) -> bool:
	for e: Array in _pats[clampi(_phase - 1, 0, 2)]:
		if e[0] == id:
			return true
	return false


## 예약된 이어치기를 건다. 빈 칸이 없거나 같은 패턴이 돌고 있거나 머리 패턴이 겹치면 버린다.
## 다른 예고가 아직 돌고 있으면 한 번만 overlap_delay 미룬다(예고 겹침 규칙 그대로).
func _try_combo(pp: Vector2) -> void:
	var id: StringName = _combo_id
	var free_s: int = -1
	var n_act: int = 0
	var bad: bool = false
	var tele_busy: bool = false
	for s in 2:
		if _sl_id[s] == &"":
			if free_s < 0:
				free_s = s
			continue
		n_act += 1
		if _sl_id[s] == id or (_is_head_pat(id) and _is_head_pat(_sl_id[s])):
			bad = true
		if pattern_tele_left(s) > 0.0:
			tele_busy = true
	if bad or free_s < 0 or _trans or (n_act >= _rb_mercy_conc and _hp_frac() < _rb_mercy_hp):
		_combo_id = &""
		return
	if tele_busy and not _combo_delayed:
		_combo_delayed = true
		_combo_at = _fight_t + _ovl_delay
		return
	_combo_id = &""
	_last_pat = id
	_combo_n += 1
	_start(free_s, id, pp)
	_conc_max = maxi(_conc_max, n_act + 1)
	_next_at = maxf(_next_at, _fight_t + _ovl_delay)   # 이어치기 예고와 다음 패턴 예고가 같은 틱에 겹쳐 시작하지 않게
	_log("combo %s" % String(id))                       # 이어치기에서 또 이어치기는 걸지 않는다(사슬 없음 — 한 번의 덧붙임만)


func _pick(head_busy: bool) -> StringName:
	var lst: Array = _pats[clampi(_phase - 1, 0, 2)]
	var sum: float = 0.0
	for e: Array in lst:
		if _pick_ok(e[0], head_busy):
			sum += float(e[1])
	if sum <= 0.0:
		return &""
	var r: float = Rng.randf_s(RS) * sum
	var pick: StringName = &""
	for e: Array in lst:
		if not _pick_ok(e[0], head_busy):
			continue
		pick = e[0]
		r -= float(e[1])
		if r < 0.0:
			break
	return pick


func _pick_ok(id: StringName, head_busy: bool) -> bool:
	if id == _last_pat or id == _sl_id[0] or id == _sl_id[1]:
		return false
	if head_busy and _is_head_pat(id):
		return false
	return true


func _tele_of(id: StringName) -> float:
	return clampf(_pf(id, "tele", 1.0), _tele_lo, _tele_hi)


## 예고 하나(hazards) + 길이 기록. src = 피해 출처 이름(패턴 id).
func _tg(shape: int, pos: Vector2, dir: Vector2, a: float, b: float, dur: float, dmg: float, act: int, src: StringName) -> int:
	if hz == null:
		return -1
	var i: int = int(hz.call("add_tg", shape, pos, dir, a, b, dur, dmg * _dmg_k(), head_h, act, false))
	if i >= 0:
		hz.call("set_src", i, src)
		if dur >= 0.2:
			_tele_min = minf(_tele_min, dur)
			_tele_max = maxf(_tele_max, dur)
	return i


func _start(s: int, id: StringName, pp: Vector2) -> float:
	_sl_id[s] = id
	_sl_t[s] = 0.0
	_sl_st[s] = 0
	_sl_k[s] = 0
	_sl_tg[s] = -1
	_sl_aim[s] = pp
	var tele: float = _tele_of(id)
	# 머리 패턴(돌진·숨결)은 달리는 앞자리를 조금 겨눈다(aim_lead 가 있을 때만)
	var dv: Vector2 = (_lead_point(id, pp, tele) if _lead.has(id) else pp) - _hp
	_sl_dir[s] = dv.normalized() if dv.length_squared() > 1.0 else _hd
	_sl_tele_end[s] = tele
	var u: float = K.UNIT_PX
	var params: Dictionary = {"slot": s}
	match id:
		P_CHARGE, P_CB:
			_charge_begin(s, id, tele, pp)
			params["dir"] = _sl_dir[s]
			params["length_u"] = _pf(P_CHARGE, "length_u", 18.0)
		P_BREATH:
			_breath_begin(s, id, tele, pp)
			params["dir"] = _sl_dir[s]
		P_TAIL, P_LIGHT, P_FIRE:
			params["count"] = int(_pf(id, "count", 3.0))
			_sl_k[s] = 0               # 첫 원은 아래 _slot_step 이 같은 틱에 놓는다
		P_ORB:
			_sl_c[s] = _ac
			_sl_f[s] = (pp - _ac).angle() if pp.distance_squared_to(_ac) > 4.0 else Rng.range_s(RS, 0.0, TAU)
			_sl_aim[s] = _ac
			_rim_rot_sign(s)
			_orb_t0 = _fight_t
			_orb_g0 = _sl_f[s]
			_orb_sign = float(_sl_st[s])
			params["center"] = _ac
		P_DIVE:
			var ang: float = Rng.range_s(RS, 0.0, TAU)
			# 앞지르기: 달리는 중이면 띠를 달리는 길 위에 길게 눕힌다(±aim_spread_deg) — 가던 대로 가면 맞고 옆으로 꺾어야 산다
			if _lead.has(P_DIVE) and _pv.length() > 40.0:
				var sp0: float = deg_to_rad(_pf(P_DIVE, "aim_spread_deg", 25.0))
				ang = _pv.angle() + sp0 * (ang / PI - 1.0)
			if _rim_fly:
				_rim_fly = false           # 전환 비행 중 첫 수 = 그대로 하늘에서 내리꽂는다
			var d2: Vector2 = Vector2.from_angle(ang)
			var half: float = _pf(P_DIVE, "length_u", 18.0) * u * 0.5
			_sl_dir[s] = d2
			_sl_c[s] = pp - d2 * half
			var w: float = _pf(P_DIVE, "width_u", 2.4) * u
			_sl_tg[s] = _tg(Hz.Shape.LINE, _sl_c[s], d2, half * 2.0, w, tele, _pf(P_DIVE, "dmg", 24.0), Hz.Act.HIT, P_DIVE)
			_sky = true
			_height_to(1.0, 0.4)
			_apply_flags()
			params["from"] = _sl_c[s]
			params["dir"] = d2
		P_COIL:
			_coil_begin(s, tele, pp)
			params["center"] = _sl_c[s]
			params["gap_ang"] = _sl_f[s]
	params["aim"] = _sl_aim[s]
	_emit_pattern(id, tele, params)
	_pat_n[id] = int(_pat_n.get(id, 0)) + 1
	_log("pattern %s tele=%.2f aim=(%.1f,%.1f)u d=%.1fu f=%.2f next=%.2f" % [String(id), tele, _sl_aim[s].x / u, _sl_aim[s].y / u, pp.distance_to(_hp) / u, _fight_t, _next_at])
	if id == P_TAIL or id == P_LIGHT or id == P_FIRE or id == P_ORB:
		_slot_step(s, 0.0, pp)        # 첫 예고를 같은 틱에
	return tele


func _rim_rot_sign(s: int) -> void:
	_sl_k[s] = 0
	_sl_st[s] = 1 if Rng.chance(RS, 0.5) else -1     # 고리 회전 방향(±)


func _end_slot(s: int) -> void:
	if _sl_id[s] == P_COIL:
		_coil_end(s)
	_sl_id[s] = &""
	_sl_tele_end[s] = -1.0
	_sl_tg[s] = -1


func _slot_step(s: int, dt: float, pp: Vector2) -> void:
	_sl_t[s] += dt
	var t: float = _sl_t[s]
	var id: StringName = _sl_id[s]
	var u: float = K.UNIT_PX
	match id:
		P_CHARGE, P_CB:
			_charge_step(s, id, t, pp)
		P_BREATH:
			if t >= _sl_tele_end[s] + _pf(P_BREATH, "dur", 1.2):
				_mode = Mv.ROAM if _phase != 2 else Mv.RIM
				_end_slot(s)
		P_TAIL, P_LIGHT:
			var cnt: int = int(_pf(id, "count", 3.0 if id == P_TAIL else 5.0))
			var iv: float = _pf(id, "interval", 0.35 if id == P_TAIL else 0.45)
			var tele: float = _tele_of(id)
			while _sl_k[s] < cnt and t >= iv * float(_sl_k[s]):
				# 짝수 번째는 무당 자리, 홀수 번째는 달리는 앞자리(aim_lead) — 한 방향으로 뛰기만 하면 길이 막힌다
				var ap: Vector2 = pp if _sl_k[s] % 2 == 0 else _lead_point(id, pp, tele)
				_tg(Hz.Shape.CIRCLE, ap, Vector2.RIGHT, _pf(id, "radius_u", 1.6) * u, 0.0, tele, _pf(id, "dmg", 20.0), Hz.Act.HIT, id)
				_sl_tele_end[s] = iv * float(_sl_k[s]) + tele
				_sl_aim[s] = ap
				_sl_k[s] += 1
			if _sl_k[s] >= cnt and t >= _sl_tele_end[s]:
				_end_slot(s)
		P_FIRE:
			var waves: int = int(_pf(P_FIRE, "waves", 3.0))
			var iv2: float = _pf(P_FIRE, "wave_interval", 0.8)
			var tele2: float = _tele_of(P_FIRE)
			while _sl_k[s] < waves and t >= iv2 * float(_sl_k[s]):
				_fire_wave(pp, tele2, _sl_k[s] == 0)
				_sl_tele_end[s] = iv2 * float(_sl_k[s]) + tele2
				_sl_aim[s] = pp
				_sl_k[s] += 1
			if _sl_k[s] >= waves and t >= _sl_tele_end[s]:
				_end_slot(s)
		P_ORB:
			var rings: int = int(_pf(P_ORB, "rings", 3.0))
			var iv3: float = _pf(P_ORB, "ring_interval", 0.5)
			var tele3: float = _tele_of(P_ORB)
			while _sl_k[s] < rings and t >= iv3 * float(_sl_k[s]):
				_orb_ring(s, _sl_k[s], tele3)
				_sl_tele_end[s] = iv3 * float(_sl_k[s]) + tele3
				_sl_k[s] += 1
			if _sl_k[s] >= rings and t >= _sl_tele_end[s] + 0.1:
				_end_slot(s)
		P_DIVE:
			_dive_step(s, t)
		P_COIL:
			_coil_step(s, t, pp)


# ─── 돌진·숨결 ─────────────────────────────────────────────────────────

func _charge_begin(s: int, id: StringName, tele: float, pp: Vector2) -> void:
	var u: float = K.UNIT_PX
	var ln: float = _pf(P_CHARGE, "length_u", 18.0) * u
	var w: float = _pf(P_CHARGE, "width_u", 2.4) * u
	_sl_aim[s] = pp
	_sl_c[s] = _hp
	_sl_tg[s] = _tg(Hz.Shape.LINE, _hp, _sl_dir[s], ln, w, tele, 0.0, Hz.Act.NONE, id)
	_mode = Mv.HOLD
	_face = _sl_dir[s]
	_recoil_v = _pf(P_CHARGE, "recoil_u", 0.4) * u / maxf(tele, 0.1)
	_sl_st[s] = 0


func _charge_step(s: int, id: StringName, t: float, pp: Vector2) -> void:
	var tele: float = _tele_of(id)
	match _sl_st[s]:
		0:
			if t >= tele:
				_sl_st[s] = 1
				_recoil_v = 0.0
				_mode = Mv.DASH
				_dash_dir = _sl_dir[s]
				_hd = _dash_dir
				_dash_spd = _pf(P_CHARGE, "dash_speed_u", 16.0) * K.UNIT_PX
				# 머리 가운데는 띠 끝에서 머리 반지름만큼 앞에 멈춘다 → 머리 접촉 원(18)의 앞끝 = 그린 띠 끝(리뷰 수정)
				_dash_left = maxf(0.0, (_pf(P_CHARGE, "length_u", 18.0) + _pf(P_CHARGE, "recoil_u", 0.4)) * K.UNIT_PX - _head_r)
				_contact_set(_pf(P_CHARGE, "contact_dmg", 18.0))
				_sl_tele_end[s] = -1.0
		1:
			if _dash_left <= 0.0:
				_contact_set(_contact)
				if id == P_CB:
					# 돌진 끝 → 숨결(같은 예고 길이)
					_sl_st[s] = 3
					_sl_t[s] = 0.0
					var dv: Vector2 = pp - _hp
					_sl_dir[s] = dv.normalized() if dv.length_squared() > 1.0 else _hd
					_breath_begin(s, id, tele, pp)
					_emit_pattern(id, tele, {"slot": s, "step": &"breath", "dir": _sl_dir[s], "aim": pp})
					_log("pattern %s step=breath tele=%.2f d=%.1fu" % [String(id), tele, pp.distance_to(_hp) / K.UNIT_PX])
				else:
					_sl_st[s] = 2
					_rec_t = 0.4
					_mode = Mv.RECOVER
		2:
			if _rec_t <= 0.0:
				_mode = Mv.ROAM if _phase != 2 else Mv.RIM
				_end_slot(s)
		3:
			if t >= tele + _pf(P_BREATH, "dur", 1.2):
				_mode = Mv.ROAM if _phase != 2 else Mv.RIM
				_end_slot(s)


func _breath_begin(s: int, id: StringName, tele: float, pp: Vector2) -> void:
	var u: float = K.UNIT_PX
	_sl_aim[s] = pp
	_sl_tele_end[s] = tele if id == P_BREATH else _sl_t[s] + tele
	var half: float = deg_to_rad(_pf(P_BREATH, "cone_deg", 60.0) * 0.5)
	var i: int = _tg(Hz.Shape.CONE, _hp, _sl_dir[s], _pf(P_BREATH, "range_u", 6.0) * u, half, tele, 0.0, Hz.Act.CONE_SUSTAIN, id)
	if i >= 0:
		hz.call("set_act_sustain", i, _pf(P_BREATH, "dur", 1.2), int(_pf(P_BREATH, "ticks", 6.0)), _pf(P_BREATH, "tick_dmg", 6.0) * _dmg_k())
	_sl_tg[s] = i
	_mode = Mv.HOLD
	_face = _sl_dir[s]
	_recoil_v = 0.0


# ─── 낙뢰·불비·여의주 ──────────────────────────────────────────────────

func _fire_wave(pp: Vector2, tele: float, first: bool) -> void:
	var u: float = K.UNIT_PX
	var cnt: int = int(_pf(P_FIRE, "count", 8.0))
	if _sl_id[0] != &"" and _sl_id[1] != &"":
		cnt = mini(cnt, int(_pf(P_FIRE, "count_busy", float(cnt))))     # 다른 패턴(똬리 띠·돌진 길)과 함께면 원을 줄인다 — 자홍이 굿청의 1/3 안팎을 넘지 않게
	var r: float = _pf(P_FIRE, "radius_u", 1.2) * u
	var dmg: float = _pf(P_FIRE, "dmg", 16.0)
	var rr: float = maxf(_ar - 0.8 * u, u)
	# 리뷰 수정: 원끼리 min_gap_u 를 두고(한 덩어리로 번지지 않게), 무당보다 hud_clear_u 넘게 위에는 두지 않는다
	# (위쪽 시계·보스 바·목표 줄 밑에 예고가 깔리지 않게). tries 번 뽑아 가장 나은 자리(Rng &"dragon" 만).
	# 반복 2 B: 앞 파의 아직 보이는 원 가운데와도 wave_gap_u 이상(파끼리 같은 자리에 포개져 자홍 덩어리가 되던 것).
	# 파마다 첫 원 = 무당 자리(쫓아오는 비, 05 §3)는 그대로 — 앞 파 간격 검사에서 뺀다.
	var gap: float = _pf(P_FIRE, "min_gap_u", 2.6) * u
	var wgap: float = _pf(P_FIRE, "wave_gap_u", 1.6) * u
	var top_y: float = pp.y - _pf(P_FIRE, "hud_clear_u", 2.8) * u
	var tries: int = maxi(1, int(_pf(P_FIRE, "tries", 8.0)))
	_fr_over = hz != null and hz.has_method("overlaps_threat") and DebugTools.arg("dr-fire-avoid") != "0"   # --dr-fire-avoid=0 = 옛 자리 고르기(비교용)
	if _fr_buf.size() < cnt:
		_fr_buf.resize(cnt)
	if _fr_prev.size() < cnt:
		_fr_prev.resize(cnt)
	# 앞 파(방금 놓은 것) → _fr_prev
	_fr_prev_n = 0
	if not first:
		for q in mini(_fr_wave_k, cnt):
			_fr_prev[q] = _fr_buf[q]
		_fr_prev_n = mini(_fr_wave_k, cnt)
	var n: int = 0
	_fr_buf[n] = pp
	n += 1
	_tg(Hz.Shape.CIRCLE, pp, Vector2.RIGHT, r, 0.0, tele, dmg, Hz.Act.HIT, P_FIRE)
	# 둘째 원 = 달리는 앞자리(aim_lead, M5 반복 2 D): 첫 원을 피해 가던 쪽으로 그냥 뛰면 그 앞에 떨어진다. 첫 원과 lead_gap_u 이상 떨어질 때만.
	var lp: Vector2 = _lead_point(P_FIRE, pp, tele)
	if cnt > 2 and lp.distance_to(pp) >= _pf(P_FIRE, "lead_gap_u", 2.0) * u and not (_fr_over and bool(hz.call("overlaps_threat", lp, r, P_FIRE))):
		_fr_buf[n] = lp
		n += 1
		_tg(Hz.Shape.CIRCLE, lp, Vector2.RIGHT, r, 0.0, tele, dmg, Hz.Act.HIT, P_FIRE)
	for k in cnt - n:
		var best: Vector2 = _ac
		var best_s: float = -INF
		for j in tries:
			var a: float = Rng.range_s(RS, 0.0, TAU)
			var dd: float = rr * sqrt(Rng.randf_s(RS))
			var c: Vector2 = _ac + Vector2.from_angle(a) * dd
			var md: float = INF
			for q in n:
				md = minf(md, c.distance_to(_fr_buf[q]))
			var mp: float = INF
			for q2 in _fr_prev_n:
				mp = minf(mp, c.distance_to(_fr_prev[q2]))
			# 점수 = 두 간격 중 덜 채운 쪽의 비율(1 = 둘 다 채움), 위쪽 HUD 밑이면 버림.
			# 리뷰 수정(M4 반복 2 심사 2): 다른 패턴의 살아 있는 예고(똬리 띠·돌진 길·숨결)와 겹치는 자리도 버림 — 안전한 곳이 읽히게
			var sc: float = minf(minf(md, gap) / gap, minf(mp, wgap) / wgap) - (1.0e6 if c.y < top_y else 0.0)
			if sc > best_s and _fr_over and bool(hz.call("overlaps_threat", c, r, P_FIRE)):
				sc -= 1.0e6
				_fr_tg_rej += 1
			if sc > best_s:
				best_s = sc
				best = c
			if sc >= 1.0:
				break
		if best_s < 0.999:
			_fr_skip += 1               # 두 간격을 다 채우는 자리가 없다(굿청이 좁고 무당이 아래쪽) → 이 원은 빼다(덩어리보다 하나 적은 쪽)
			continue
		_fr_buf[n] = best
		n += 1
		_tg(Hz.Shape.CIRCLE, best, Vector2.RIGHT, r, 0.0, tele, dmg, Hz.Act.HIT, P_FIRE)
	_fr_wave_k = n
	_fr_placed += n
	if Game.autotest:
		_fr_stat(n)


## 불비 간격 통계(--autotest 기록 전용): 이 파 안 가장 가까운 두 원, 앞 파와 가장 가까운 원(첫 원 = 무당 자리 제외) — 최솟값을 모은다.
var _fr_tg_rej: int = 0             # 다른 예고와 겹쳐 버린 불비 후보 수(--autotest 기록 전용)
var _fr_over: bool = false          # hazards 에 overlaps_threat 가 있다(다른 예고와 겹치는 불비 자리 버림)
var _fr_min_in: float = INF
var _fr_min_wave: float = INF
var _fr_skip: int = 0
var _fr_placed: int = 0


func _fr_stat(n: int) -> void:
	for a in n:
		for b in range(a + 1, n):
			_fr_min_in = minf(_fr_min_in, _fr_buf[a].distance_to(_fr_buf[b]))
		if a == 0:
			continue
		for q in _fr_prev_n:
			_fr_min_wave = minf(_fr_min_wave, _fr_buf[a].distance_to(_fr_prev[q]))


func _orb_ring(s: int, k: int, tele: float) -> void:
	var n: int = int(_pf(P_ORB, "bullets_per_ring", 22.0))
	var gw: float = deg_to_rad(_pf(P_ORB, "gap_deg", 50.0) * 0.5)
	var g0: float = _sl_f[s] + float(_sl_st[s]) * deg_to_rad(_pf(P_ORB, "ring_rotate_deg", 25.0)) * float(k)
	var ang0: float = g0 + PI + (TAU / float(n)) * 0.5
	var i: int = _tg(Hz.Shape.RAYS, _sl_c[s], Vector2.RIGHT, 0.0, 0.0, tele, _pf(P_ORB, "dmg", 8.0), Hz.Act.RING_BULLETS, P_ORB)
	if i >= 0:
		hz.call("set_act_ring", i, n, _pf(P_ORB, "bullet_speed_u", 4.5) * K.UNIT_PX, ang0, _pf(P_ORB, "bullet_life", 3.0), g0, gw,
			_pf(P_ORB, "bullet_r_px", 5.0))
	_sl_dir[s] = Vector2.from_angle(g0)


# ─── 급강하 ────────────────────────────────────────────────────────────

func _dive_step(s: int, t: float) -> void:
	var tele: float = _tele_of(P_DIVE)
	match _sl_st[s]:
		0:
			if t >= tele:
				# 내리꽂힘: 몸이 띠 위에 눕는다(머리 = 띠 끝), 하늘에서 내려와 다시 굿청 테두리로
				_sl_st[s] = 1
				var ln: float = _pf(P_DIVE, "length_u", 18.0) * K.UNIT_PX
				var d2: Vector2 = _sl_dir[s]
				# 머리는 띠 끝에서 머리 반지름만큼 안쪽에 내려앉는다 → 내려앉는 틱의 머리 접촉 원이 띠(폭 2.6u = 머리 지름) 안(리뷰 수정)
				var e: Vector2 = _sl_c[s] + d2 * maxf(0.0, ln - _head_r)
				_hp = e
				_hd = d2
				_poly[0] = e
				_poly[1] = e - d2 * (_spacing * float(SEG_N + 2))
				_rebuild_trail(2)
				_sky = false
				_height = 0.35
				_height_to(0.0, 0.25)
				_apply_flags()
				_mode = Mv.RECOVER
				_rec_t = 0.6
				_sl_tele_end[s] = -1.0
		1:
			if _rec_t <= 0.0:
				_mode = Mv.RIM
				_end_slot(s)


# ─── 똬리 ──────────────────────────────────────────────────────────────

func _coil_begin(s: int, tele: float, pp: Vector2) -> void:
	var u: float = K.UNIT_PX
	var c: Vector2 = pp
	var lim: float = maxf(0.0, _ar - 3.0 * u)
	if c.distance_to(_ac) > lim:
		c = _ac + (c - _ac).normalized() * lim
	_sl_c[s] = c
	var g0: float = (_ac - c).angle() + Rng.range_s(RS, -PI / 3.0, PI / 3.0) if c.distance_squared_to(_ac) > 16.0 else Rng.range_s(RS, 0.0, TAU)
	_sl_f[s] = g0
	_sl_aim[s] = c
	_sl_st[s] = 0
	var r0: float = _pf(P_COIL, "r_start_u", 6.5) * u
	var gw: float = deg_to_rad(_pf(P_COIL, "gap_deg", 50.0) * 0.5)
	var bw: float = _pf(P_COIL, "band_u", 1.2) * u
	_sl_tg[s] = _tg(Hz.Shape.BAND, c, Vector2.RIGHT, r0, bw, tele, 0.0, Hz.Act.NONE, P_COIL)
	if _sl_tg[s] >= 0:
		hz.call("set_gap", _sl_tg[s], g0, gw)
	# 틈 표지(이로운 표지 — 금색, set_ally): 여기로 나가세요
	var gi: int = int(hz.call("add_tg", Hz.Shape.CIRCLE, c + Vector2.from_angle(g0) * r0, Vector2.RIGHT, 0.9 * u, 0.0,
		_pf(P_COIL, "gap_flash", 1.2), 0.0, head_h, Hz.Act.NONE, false))
	if gi >= 0:
		hz.call("set_ally", gi)
	_coil_ring(c, r0, g0, gw)
	_mode = Mv.COIL
	_ovr_w = 0.0
	_sl_k[s] = -1                 # 짓누름 예고 슬롯(아직 없음)
	_apply_flags()


## 고리 위 부위 자리(_ovr): 머리 = 틈 한쪽 끝, 마디 0..17 이 고리를 돌아 꼬리 = 틈 다른 쪽 끝.
func _coil_ring(c: Vector2, r: float, g0: float, gw: float) -> void:
	var a0: float = g0 + gw
	var span: float = TAU - 2.0 * gw
	for k in SEG_N + 1:
		_ovr[k] = c + Vector2.from_angle(a0 + span * float(k) / float(SEG_N)) * r


func _coil_step(s: int, t: float, pp: Vector2) -> void:
	var u: float = K.UNIT_PX
	var tele: float = _tele_of(P_COIL)
	var c: Vector2 = _sl_c[s]
	var g0: float = _sl_f[s]
	var gw: float = deg_to_rad(_pf(P_COIL, "gap_deg", 50.0) * 0.5)
	var r0: float = _pf(P_COIL, "r_start_u", 6.5) * u
	var r1: float = _pf(P_COIL, "r_end_u", 2.0) * u
	var dur: float = _pf(P_COIL, "dur", 3.0)
	var bw: float = _pf(P_COIL, "band_u", 1.2) * u
	if t < tele:
		_ovr_w = smoothstep(0.0, 1.0, t / tele)
		_coil_ring(c, r0, g0, gw)
		_hp = _hp.lerp(_ovr[0], _ovr_w)
		return
	var st: float = t - tele
	if _sl_st[s] == 0:
		_sl_st[s] = 1
		_ovr_w = 1.0
		_apply_flags()            # 좁힘 시작: 몸 접촉 켬
		_sl_tele_end[s] = -1.0
		# 좁아지는 띠(활성 영역 — 짧은 예고를 붙잡아 둔다, 피해는 몸 접촉)
		var bi: int = int(hz.call("add_tg", Hz.Shape.BAND, c, Vector2.RIGHT, r0, bw, 0.15, 0.0, head_h, Hz.Act.NONE, false))
		if bi >= 0:
			hz.call("set_gap", bi, g0, gw)
			hz.call("set_src", bi, P_COIL)
		_sl_tg[s] = bi
	var k01: float = clampf(st / dur, 0.0, 1.0)
	var r: float = lerpf(r0, r1, k01)
	_coil_ring(c, r, g0, gw)
	_hp = _ovr[0]
	if _sl_tg[s] >= 0:
		hz.call("hold_tg", _sl_tg[s], c, r, bw)
	# 고리를 막는다: 마디 판정 반지름 = 마디 간격의 0.55(최대 1.4u) — 단 자홍 띠 반폭(bw/2)을 넘지 않는다(M4 반복 2 리뷰 수정:
	# 시작 반지름 6.5u 에서 1.07u 라 띠 밖 0.47u 에서도 예고 없이 맞았다. 앞 마디 그림 판정 0.79u 도 띠 반폭 0.6u 로 줄인다 —
	# 예고 = 맞는 곳. 반폭 0.6u + 무당 0.3u 면 마디 사이 빈틈은 r 6.0u 아래에서 닫히고 그 위에서도 0.15u 뿐이다).
	var sp: float = r * (TAU - 2.0 * gw) / float(SEG_N)
	for k in SEG_N:
		_seg_hit_now[k] = minf(bw * 0.5, maxf(_seg_hit[k], minf(1.4 * u, sp * 0.55)))
	_rad_dirty = true
	# 짓누름: 고리가 다 좁아지는 순간 안쪽 원(예고 crush_tele)
	var ct: float = clampf(_pf(P_COIL, "crush_tele", 1.0), _tele_lo, _tele_hi)
	var cd: float = _pf(P_COIL, "crush_dmg", 14.0)
	if _sl_k[s] < 0 and cd > 0.0 and st >= dur - ct:
		_sl_k[s] = _tg(Hz.Shape.CIRCLE, c, Vector2.RIGHT, r1, 0.0, ct, cd, Hz.Act.HIT, P_COIL)
		_sl_tele_end[s] = t + ct
	if st >= dur:
		_end_slot(s)


func _coil_end(s: int) -> void:
	if _sl_tg[s] >= 0 and hz != null:
		hz.call("cancel", _sl_tg[s])
	# 부위 자리에서 경로를 다시 만든다(머리 → 꼬리) — 몸이 그대로 풀려 나온다
	_poly[0] = _hp
	for k in SEG_N:
		_poly[1 + k] = _seg_cur[k]
	_poly[SEG_N + 1] = _seg_cur[SEG_N - 1] + (_seg_cur[SEG_N - 1] - _seg_cur[SEG_N - 2])
	_rebuild_trail(SEG_N + 2)
	var tv: Vector2 = _hp - _seg_cur[0]
	_hd = tv.normalized() if tv.length_squared() > 1.0 else _hd
	_ovr_w = 0.0
	for k in SEG_N:
		_seg_hit_now[k] = _seg_hit[k]
	_rad_dirty = true
	_mode = Mv.ROAM
	_apply_flags()


# ─── 머리 움직임 ───────────────────────────────────────────────────────

func _move_head(dt: float, pp: Vector2) -> void:
	match _mode:
		Mv.ROAM:
			_steer(_roam_target(pp), _spd_ph[clampi(_phase - 1, 0, 2)], dt)
		Mv.RIM:
			_steer(_rim_target(), _rim_spd * (_rim_fly_k if _rim_fly else 1.0), dt)
		Mv.HOLD:
			_turn_to(_face, dt)
			if _recoil_v > 0.0:
				_hp -= _face * _recoil_v * dt
		Mv.DASH:
			var st: float = minf(_dash_spd * dt, _dash_left)
			_hp += _dash_dir * st
			_dash_left -= st
		Mv.RECOVER:
			_rec_t -= dt
			var tgt: Vector2 = _rim_target() if _phase == 2 else _roam_target(pp)
			_steer(tgt, _spd_ph[clampi(_phase - 1, 0, 2)] * 0.45, dt)


func _turn_to(want: Vector2, dt: float) -> void:
	if want.length_squared() < 0.0001:
		return
	var a: float = _hd.angle_to(want)
	var mx: float = _turn * dt
	_hd = _hd.rotated(clampf(a, -mx, mx)).normalized()


func _steer(target: Vector2, spd: float, dt: float) -> void:
	var dv: Vector2 = target - _hp
	if dv.length_squared() > 4.0:
		_turn_to(dv, dt)
	_hp += _hd * spd * dt


## 떠돌기: 무당 둘레 roam_r_u_by_phase(옛 3.5u)를 돈다(돌 방향은 5~9초마다 바뀜). 굿청 안쪽(r − 1.5u)으로 자른다.
func _roam_target(pp: Vector2) -> Vector2:
	var rel: Vector2 = _hp - pp
	if rel.length_squared() < 1.0:
		rel = -_hd
	var tgt: Vector2 = pp + Vector2.from_angle(rel.angle() + _roam_side * 0.9) * _roam_r[clampi(_phase - 1, 0, 2)]
	var lim: float = maxf(_ar - 1.5 * K.UNIT_PX, K.UNIT_PX)
	if _ar > 0.0 and tgt.distance_to(_ac) > lim:
		tgt = _ac + (tgt - _ac).normalized() * lim
	return tgt


## P2 벽의 반지름 px: 굿청 테두리 − rim_inset_u 에서 시작해 close_sec 동안 rim_inset_end_u 까지 조여 온다(M5 반복 2 D).
## 옛 8.4u 원은 세로 화면(반 5.6u) 밖이라 P2 내내 용이 안 보였다 — 벽이 화면 안으로 들어와 설 자리를 줄인다.
func _rim_r() -> float:
	var k: float = clampf(_phase_t / _rim_close, 0.0, 1.0) if _rim_close > 0.0 else 0.0
	return maxf(_ar - lerpf(_rim_inset, _rim_inset2, k), K.UNIT_PX)


## 봇 조회: P2 벽 반지름 px(다른 페이즈는 굿청 반지름).
func rim_radius() -> float:
	return _rim_r() if _phase == 2 else _ar


## P2 테두리 돌기: 굿청 테두리 안쪽 inset 의 원 위, 머리 각보다 0.35rad 앞.
func _rim_target() -> Vector2:
	var rr: float = _rim_r()
	var a: float = (_hp - _ac).angle() if _hp.distance_squared_to(_ac) > 1.0 else 0.0
	return _ac + Vector2.from_angle(a + _rim_dir * 0.35) * rr


func _height_to(h: float, sec: float) -> void:
	_h_from = _height
	_h_to = h
	_h_t = 0.0
	_h_dur = maxf(sec, 0.01)


func _height_tick(dt: float) -> void:
	if _phase == PH_ENTR:
		if _ent_stage == 1:
			_height = 1.0
		elif _ent_stage == 2:
			var k: float = clampf((_ent_t - _e_shadow) / maxf(_e_desc, 0.01), 0.0, 1.0)
			_height = 1.0 - k * k * (3.0 - 2.0 * k)
		else:
			_height = 0.0
		return
	if _h_dur > 0.0:
		_h_t += dt
		var k2: float = clampf(_h_t / _h_dur, 0.0, 1.0)
		_height = lerpf(_h_from, _h_to, k2)
		if k2 >= 1.0:
			_h_dur = 0.0


func _mouth_tick(dt: float) -> void:
	var want: float = 0.0
	if _phase == PH_ENTR and _ent_stage == 3:
		want = 1.0
	elif _trans and _trans_t < 0.8:
		want = 1.0
	elif _phase == PH_DEAD:
		want = 0.6 if not _burst else 0.0
	else:
		for s in 2:
			var id: StringName = _sl_id[s]
			if id == P_BREATH or (id == P_CB and _sl_st[s] == 3):
				var te: float = _sl_tele_end[s]
				var tele: float = _tele_of(id)
				want = maxf(want, clampf(1.0 - (te - _sl_t[s]) / tele, 0.0, 1.0) if _sl_t[s] < te else 1.0)
	_mouth = move_toward(_mouth, want, dt * 5.0)


# ─── 경로 기록(breadcrumb) ─────────────────────────────────────────────

func _trail_push() -> void:
	var last: Vector2 = _tr[_tr_last]
	var dv: Vector2 = _hp - last
	var dl: float = dv.length()
	if dl < _step:
		return
	var uv: Vector2 = dv / dl
	var n: int = mini(int(dl / _step), 128)
	for j in n:
		last += uv * _step
		_tr_last = (_tr_last + 1) % TR_CAP
		_tr[_tr_last] = last
	_tr_n = mini(_tr_n + n, TR_CAP)


## 머리에서 경로를 따라 s px 뒤의 점.
func _trail_point(s: float) -> Vector2:
	var c0: Vector2 = _tr[_tr_last]
	var r0: float = _hp.distance_to(c0)
	if s <= r0:
		return _hp.lerp(c0, s / r0) if r0 > 0.001 else c0
	var j: float = (s - r0) / _step
	var idx: int = int(j)
	if idx + 1 >= _tr_n:
		return _tr[(_tr_last - (_tr_n - 1) + TR_CAP) % TR_CAP]
	var a: Vector2 = _tr[(_tr_last - idx + TR_CAP) % TR_CAP]
	var b: Vector2 = _tr[(_tr_last - idx - 1 + TR_CAP) % TR_CAP]
	return a.lerp(b, j - float(idx))


## 꺾은선 _poly[0..m-1](머리 → 꼬리)로 경로를 다시 만든다(4px 간격, 가장 새 점 = 머리). 몸 길이보다 짧으면 끝 방향으로 늘린다.
func _rebuild_trail(m: int) -> void:
	var need: int = int(ceilf(_spacing * float(SEG_N + 2) / _step)) + 4
	need = mini(need, TR_CAP - 1)
	# 가장 새 점부터(머리 쪽) 거꾸로 채운 뒤 고리 버퍼에 오래된 것부터 넣는다
	var seg: int = 0
	var seg_s: float = 0.0          # 현재 선분 시작까지의 길이
	var seg_len: float = _poly[0].distance_to(_poly[1]) if m > 1 else 0.0
	_tr_n = need
	_tr_last = need - 1
	for j in need:
		var s: float = float(j) * _step
		while seg < m - 2 and s > seg_s + seg_len:
			seg_s += seg_len
			seg += 1
			seg_len = _poly[seg].distance_to(_poly[seg + 1])
		var p: Vector2
		if m < 2:
			p = _poly[0] - _hd * s
		else:
			var a: Vector2 = _poly[seg]
			var b: Vector2 = _poly[seg + 1]
			var dl: float = maxf(seg_len, 0.001)
			p = a + (b - a) / dl * (s - seg_s)   # 마지막 선분 너머는 같은 방향으로 늘어남
		_tr[need - 1 - j] = p
	_hp = _poly[0]


func _place_parts() -> void:
	if _mode == Mv.COIL and _ovr_w > 0.0:
		for k in SEG_N:
			_seg_cur[k] = _trail_point(float(k + 1) * _spacing).lerp(_ovr[k + 1], _ovr_w)
	else:
		for k in SEG_N:
			_seg_cur[k] = _trail_point(float(k + 1) * _spacing)
	_head_cur = _hp


func _write_em() -> void:
	var ft: PackedInt32Array = em.get("flash_tick")
	if head_i >= 0:
		em.call("set_pos", head_i, _head_cur, false)
		_flash[0] = ft[head_i]
	for k in SEG_N:
		if _popped[k] == 1:
			continue
		var i: int = int(em.call("slot_of", seg_h[k]))
		if i < 0:
			continue
		em.call("set_pos", i, _seg_cur[k], false)
		_flash[1 + k] = ft[i]
		if _rad_dirty:
			em.call("set_stat", i, &"radius", _seg_hit_now[k])
	_rad_dirty = false


## 바닥 정기(rubber.mercy_hp 아래)에서 용 피해 배율 — 예고가 깔리는 순간의 정기로 정한다(틱 안에서만 읽으므로 결정론).
## mercy_hp 에서 mercy_dmg_k, 정기 0 에 가까울수록 mercy_dmg_min_k — 패턴은 그대로 쏟아지되 마지막 한 줌이 오래 버틴다.
func _dmg_k() -> float:
	var hf: float = _hp_frac()
	if _rb_mercy_dmg >= 1.0 or hf >= _rb_mercy_hp:
		return 1.0
	return lerpf(_rb_mercy_dmg0, _rb_mercy_dmg, clampf(hf / maxf(_rb_mercy_hp, 0.01), 0.0, 1.0))


## 배율이 바뀐 틱: 머리·마디 접촉 피해를 다시 쓴다.
func _contact_soft() -> void:
	_contact_set(_contact_base if _contact_base >= 0.0 else _contact)
	for k in SEG_N:
		if _popped[k] == 1:
			continue
		var i: int = int(em.call("slot_of", seg_h[k]))
		if i >= 0:
			em.call("set_stat", i, &"contact", _contact * _dmg_k())


func _contact_set(v: float) -> void:
	_contact_base = v
	v *= _dmg_k()
	if v == _contact_head or head_i < 0:
		return
	_contact_head = v
	em.call("set_stat", head_i, &"contact", v)


## 부위 플래그(무적·통과·조준 제외·비적대)를 상태에 맞춘다. 바뀔 때만 쓴다.
func _apply_flags() -> void:
	var f: int = 0
	if _phase == PH_ENTR:
		f = F_INVULN | (PF_SKY if _ent_stage <= 2 else F_NONHOSTILE)
	elif _phase == PH_DEAD or _phase == PH_GONE:
		f = PF_MASK
	else:
		if _trans:
			f |= F_INVULN | F_NONHOSTILE   # 전환(1.5초)은 보는 시간 — 무적인 몸이 무당을 치면 억울하다(pair 1번 11:31, M5 반복 2 D)
		if _sky or _rim_fly:
			f |= PF_SKY
		if _ct_grace_t > 0.0:
			f |= F_NONHOSTILE          # 접촉 쉼(M5 Q): 머리·몸이 무당 위에 머물러도 0.5초마다 거듭 때리지 않게
		if _mode == Mv.COIL and _ovr_w < 1.0:
			f |= F_NONHOSTILE          # 똬리로 모이는 동안(예고)은 몸이 무당을 지나쳐도 접촉 없음
	if f == _flag_state:
		return
	_flag_state = f
	if head_i >= 0:
		em.call("set_flag", head_i, PF_MASK, false)
		if f != 0:
			em.call("set_flag", head_i, f, true)
	for k in SEG_N:
		if _popped[k] == 1:
			continue
		var i: int = int(em.call("slot_of", seg_h[k]))
		if i < 0:
			continue
		em.call("set_flag", i, PF_MASK, false)
		if f != 0:
			em.call("set_flag", i, f, true)


# ─── 피해(enemy_bigs 가 넘김) ──────────────────────────────────────────

func _seg_index(i: int) -> int:
	var h: int = int(em.call("handle_of", i))
	for k in SEG_N:
		if seg_h[k] == h:
			return k
	return -1


## 머리·마디 공통: 페이즈 경계(0.65·0.30)에서 넘치는 피해는 버리고, 머리 체력은 1 아래로 내려가지 않는다(1 = HP 0).
func filter_damage(_i: int, dmg: float, _white: bool, _src: int) -> float:
	if _phase < 1 or _phase > 3 or _trans or _sky or _rim_fly:
		return 0.0
	dmg *= _late_k
	var cur: float = _head_han()
	var floor_v: float = 1.0
	if _phase == 1:
		floor_v = _ticks[0] * hp_max
	elif _phase == 2:
		floor_v = _ticks[1] * hp_max
	return clampf(dmg, 0.0, maxf(0.0, cur - floor_v))


func after_hit(i: int, dmg: float, _white: bool) -> void:
	if _phase < 1 or _phase > 3:
		return
	if i != head_i:
		em.call("set_han", i, 1.0e9)
		em.call("set_han", head_i, _head_han() - dmg)
	_dealt[_phase - 1] += dmg
	var gt: int = Game.game_tick
	if gt - _hurt_tick >= 15:          # dragon_hurt: 0.25초에 최대 1번
		_hurt_tick = gt
		var k: int = -1 if i == head_i else _seg_index(i)
		Events.dragon_hurt.emit(_head_cur if k < 0 else _seg_cur[k], dmg, k)
	var h: float = _head_han()
	if _trans:
		return
	if _phase == 1 and h <= _ticks[0] * hp_max + 0.5:
		_begin_transition(2)
	elif _phase == 2 and h <= _ticks[1] * hp_max + 0.5:
		_begin_transition(3)
	elif _phase == 3 and h <= 1.0 + 0.001:
		_begin_death()


func on_kill(_i: int, _kind: StringName) -> void:
	pass


# ─── 처치 연출(05 §7.6, 박 시계) ───────────────────────────────────────

func _begin_death() -> void:
	if _phase == PH_DEAD or _phase == PH_GONE:
		return
	if _phase >= 1 and _phase <= 3:
		_ph_dur[_phase - 1] = _phase_t
	_phase = PH_DEAD
	_trans = false
	_sky = false
	_rim_fly = false
	_death_bt0 = Game.beat_tick
	_death_pos = _hp
	# 처치 틀(D 카메라용, 읽기만): 머리 + 몸마디 그림 반지름까지. 처치 연출 동안 부위는 움직이지 않는다(머리 멈춤, 마디는 제자리에서 터짐).
	var hr: float = maxf(_head_r, 48.0)
	_death_rect = Rect2(_hp - Vector2(hr, hr), Vector2(hr, hr) * 2.0)
	for k in SEG_N:
		_death_rect = _death_rect.merge(Rect2(_seg_cur[k] - Vector2(_seg_r[k], _seg_r[k]), Vector2(_seg_r[k], _seg_r[k]) * 2.0))
	_mode = Mv.DEAD
	_ovr_w = 0.0
	for s in 2:
		_sl_id[s] = &""
		_sl_tele_end[s] = -1.0
	if head_i >= 0:
		em.call("set_han", head_i, 1.0)
	Events.dragon_phase_changed.emit(PH_DEAD, 0.0)
	Events.dragon_died.emit(_death_pos)
	# 피해원 모두 끄기: 예고·장판·지속 부채꼴(모든 주인) + 적 탄 + 잡귀 비적대
	if hz != null:
		if hz.has_method("cancel_all_threats"):
			hz.call("cancel_all_threats")
		else:
			hz.call("cancel_owner", head_h)
			hz.call("clear_owner_zones", head_h)
	var pj: Variant = Game.projectiles
	if pj is Object and (pj as Object).has_method("clear_enemy"):
		(pj as Object).call("clear_enemy")
	_mobs_each(false)
	_apply_flags()
	Juice.hitstop(int(_dn("hitstop_ms", 250.0)), 3)
	Game.request_slowmo(_dn("slowmo_scale", 0.3), 1.0, 3)
	var fight: float = _fight_t
	_log("died fight=%.1f p1=%.1f p2=%.1f p3=%.1f hits=%d dmg=%.0f" % [fight, _ph_dur[0], _ph_dur[1], _ph_dur[2], _hits, _dmg_taken])
	_print_summary()


## 살아 있는 잡귀(용 부위 제외): vanish = false 면 비적대로, true 면 조용히 없앤다(보상 없음).
func _mobs_each(vanish: bool) -> void:
	var act: PackedInt32Array = em.get("active")
	var n: int = int(em.get("active_count"))
	var parts: PackedInt32Array = PackedInt32Array()
	parts.resize(SEG_N + 1)
	parts[0] = head_i
	for k in SEG_N:
		parts[k + 1] = int(em.call("slot_of", seg_h[k]))
	for q in n:
		var j: int = act[q]
		if parts.has(j) or not bool(em.call("is_alive", j)):
			continue
		if vanish:
			em.call("vanish", j)
		else:
			em.call("set_flag", j, F_NONHOSTILE, true)


func _death_tick() -> void:
	var bt: float = death_t()
	if not _slow2 and bt >= 0.85:
		_slow2 = true
		Game.request_slowmo(_dn("slowmo_scale", 0.3), 1.0, 3)
	var p0: float = _dn("pop_start", 0.25)
	var p1: float = _dn("pop_end", 1.85)
	var iv: float = (p1 - p0) / float(SEG_N)
	while _pop_j < SEG_N and bt >= p0 + iv * float(_pop_j):
		var k: int = SEG_N - 1 - _pop_j
		_pop_j += 1
		_popped[k] = 1
		var i: int = int(em.call("slot_of", seg_h[k]))
		Events.dragon_death_step.emit(&"seg", k, _seg_cur[k])
		if i >= 0:
			em.call("vanish", i)
		_log("death step=seg %d bt=%.2f" % [k, bt])
	if not _burst and bt >= _dn("head_burst", 1.85):
		_burst = true
		Events.dragon_death_step.emit(&"head", -1, _head_cur)
		_mobs_each(true)
		if head_i >= 0:
			em.call("set_flag", head_i, F_HIDDEN, true)
		_log("death step=head bt=%.2f" % bt)


## spawn_director(L)가 처치 연출이 끝나면(또는 안전 시간) 부른다: 머리를 처치한다.
func finish_kill() -> void:
	if head_i >= 0 and bool(em.call("is_alive", head_i)):
		em.call("kill_now", head_i, K.KIND_TOECHI, &"dragon")


## 디버그(--waves-boss-resolve): 머리 HP 0 → 처치 연출 전체.
func debug_kill() -> void:
	if _phase == PH_DEAD or _phase == PH_GONE:
		return
	if _phase == PH_ENTR:
		_ph_dur[0] = 0.0
	_begin_death()


## 시간 초과 정산(spawn_director._begin_settlement(&"timeout")) 등: 부위·예고·장판을 지우고 dragon_left. 머리는 부른 쪽이 vanish.
func leave(reason: StringName) -> void:
	if _left or _phase == PH_GONE:
		return
	_left = true
	for k in SEG_N:
		if _popped[k] == 1:
			continue
		var i: int = int(em.call("slot_of", seg_h[k]))
		if i >= 0:
			em.call("vanish", i)
		_popped[k] = 1
	if hz != null:
		hz.call("cancel_owner", head_h)
		hz.call("clear_owner_zones", head_h)
	# 리뷰 지적(M4 반복 1): 여의주 탄막 탄이 시간 초과 정산까지 날아다녔다 → 적 탄도 함께 지운다(처치 0초와 같은 처리)
	var pj: Variant = Game.projectiles
	if pj is Object and (pj as Object).has_method("clear_enemy"):
		(pj as Object).call("clear_enemy")
	if _phase >= 1 and _phase <= 3:
		_ph_dur[_phase - 1] = _phase_t
	var ph_was: int = _phase
	var hp_was: float = hp_ratio()
	_phase = PH_GONE
	Events.dragon_left.emit(reason)
	_log("left reason=%s phase_was=%d hp=%.0f%% fight=%.1f p1=%.1f p2=%.1f p3=%.1f hits=%d dmg=%.0f" % [reason, ph_was, 100.0 * hp_was, _fight_t,
		_ph_dur[0], _ph_dur[1], _ph_dur[2], _hits, _dmg_taken])
	_print_summary()


## 머리 슬롯이 풀릴 때(enemy_bigs._cleanup): 정리하고 사라진다.
func on_head_detach() -> void:
	if not _left and _phase != PH_DEAD and _phase != PH_GONE:
		var why: StringName = &"debug"
		var rr: Node = Game.run_root
		if rr != null and is_instance_valid(rr):
			var sd: Variant = rr.get("spawn")
			if sd is Object and int((sd as Object).get("phase")) >= 5:     # SpawnDirector.Phase.SETTLE
				why = &"timeout"
		leave(why)
	for k in SEG_N:
		var i: int = int(em.call("slot_of", seg_h[k]))
		if i >= 0:
			em.call("vanish", i)
	_phase = PH_GONE
	head_i = -1
	if _inst != null and _inst.get_ref() == self:
		_inst = null
	if _fm != null and hz != null:
		hz.set("stat_fire_cb", Callable())
	if Events.player_damaged.is_connected(_on_player_damaged):
		Events.player_damaged.disconnect(_on_player_damaged)
	queue_free()


# ─── 기록(--autotest) ──────────────────────────────────────────────────

func _log(msg: String) -> void:
	if Game.autotest:
		var t: int = Time.get_ticks_usec()
		print("[dragon] %s %s" % [K.fmt_time(Game.time_sec()), msg])
		_log_us += Time.get_ticks_usec() - t


func _print_perf() -> void:
	if _perf_n <= 0:
		return
	print("[dragon] perf sim=%.3f/%.3f n=%d" % [float(_perf_us) / float(_perf_n) / 1000.0, float(_perf_max) / 1000.0, _perf_n])
	_perf_us = 0
	_perf_n = 0
	_perf_max = 0


func _print_summary() -> void:
	if not Game.autotest:
		return
	# 글자 순으로(StringName 정렬은 주소 순이라 같은 판도 줄 순서가 갈렸다 — 결정론 로그 비교, 통합 M4 반복 2)
	var by_str: Callable = func(x: Variant, y: Variant) -> bool: return String(x) < String(y)
	var keys: Array = _pdmg.keys()
	keys.sort_custom(by_str)
	var parts: PackedStringArray = PackedStringArray()
	for kk: Variant in keys:
		parts.append("%s:%.0f" % [String(kk), float(_pdmg[kk])])
	var pk: Array = _pat_n.keys()
	pk.sort_custom(by_str)
	var pn: PackedStringArray = PackedStringArray()
	for kk: Variant in pk:
		pn.append("%s:%d" % [String(kk), int(_pat_n[kk])])
	print("[dragon] dmg_by_src {%s}" % ", ".join(parts))
	print("[dragon] patterns {%s}" % ", ".join(pn))
	print("[dragon] concurrent_max=%d tele_min=%.2f tele_max=%.2f tg_max=%d dealt p1=%.0f p2=%.0f p3=%.0f hp_max=%.0f" % [_conc_max,
		_tele_min if _tele_min < 98.0 else 0.0, _tele_max, _tg_max, _dealt[0], _dealt[1], _dealt[2], hp_max])
	var rv: int = 0
	if Game.run_root != null and Game.run_root.get("_st_revives") != null:
		rv = int(Game.run_root.get("_st_revives")) - _revives_at_start
	print("[dragon] fight_stats hp_min=%s revives=%d combos=%d orbs_shed=%d/%.0f fire_gap_in=%s fire_gap_wave=%s fire_placed=%d skipped=%d one_hit=%d fire_tg_rej=%d rb_press=%d rb_mercy=%d ct_grace=%d" % [
		("%.0f" % _hp_min) if _hp_min < 1.0e8 else "-", rv, _combo_n, _gr_n_spawned, _gr_total,
		("%.2fu" % (_fr_min_in / K.UNIT_PX)) if _fr_min_in < INF else "-", ("%.2fu" % (_fr_min_wave / K.UNIT_PX)) if _fr_min_wave < INF else "-",
		_fr_placed, _fr_skip, _one_hit_n, _fr_tg_rej, _rb_press_n, _rb_mercy_n, _ct_grace_n])
	if _fm != null:
		_fm.print_lines()
		print("[dragon] fight_stats presence skips=%d hurt_rests=%d late_k=%.2f" % [_quiet_n, _rb_hurt_n, _late_k])
	if _perf_all_n > 0:
		print("[dragon] perf total sim=%.3f/%.3f n=%d" % [float(_perf_all_us) / float(_perf_all_n) / 1000.0, float(_perf_all_max) / 1000.0, _perf_all_n])


## 무당이 받은 피해를 패턴별로 센다(통계 전용, 시뮬 상태를 바꾸지 않는다).
func _on_player_damaged(amount: float, src: StringName, _hp_now: float, _hpm: float) -> void:
	if _phase == 0:
		_ent_hits += 1
		_ent_dmg += amount
		if src == _head_sid or src == _seg_id or String(src).begins_with("dr_"):
			_ent_dr_dmg += amount
		return
	if _phase < 1 or _phase > 3:
		return
	_hp_min = minf(_hp_min, _hp_now)
	_rb_hurt += amount
	if _ct_grace_sec > 0.0 and (src == _head_sid or src == _seg_id):
		# 접촉 쉼(재설계 M5 Q): 머리·마디 접촉 한 번 → contact_grace_sec 동안 용 몸 전체 비적대. 신호는 시뮬 틱 안(접촉 판정 →
		# take_hit)에서 오므로 결정론. m5q 봇 판에서 P3 머리·몸이 무당 위에 머물러 2.2초에 50(되살아남)을 넣던 것.
		_ct_grace_t = _ct_grace_sec
		_ct_grace_n += 1
		_apply_flags()
	var key: StringName = src
	if src == _head_sid:
		key = &"head"
		for s in 2:
			if (_sl_id[s] == P_CHARGE or _sl_id[s] == P_CB) and _sl_st[s] == 1:
				key = _sl_id[s]
			elif _sl_id[s] == P_DIVE and _sl_st[s] == 1:
				key = P_DIVE
	elif src == _seg_id:
		key = &"body"
		if _mode == Mv.COIL:
			key = P_COIL
		elif _phase == 2:
			key = &"rim_circle"
	elif src == &"enemy_projectile":
		key = P_ORB if (_sl_id[0] == P_ORB or _sl_id[1] == P_ORB or _phase == 2) else &"adds_proj"
	_pdmg[key] = float(_pdmg.get(key, 0.0)) + amount
	_hits += 1
	_dmg_taken += amount
	if _fm != null:
		_fm.on_hit(_phase, amount)
	if Game.autotest and Game.player != null:
		# 맞은 순간 한 줄(리뷰 수정 검사용): 원인 · 페이즈 · 머리 움직임 · 전환 중 · 머리와 거리
		_log("hit src=%s amt=%.0f phase=%d mode=%d trans=%s fight=%.1f d=%.1fu" % [String(key), amount, _phase, _mode, str(_trans), _fight_t,
			Game.player.global_position.distance_to(_hp) / K.UNIT_PX])
	if _one_hit_ids.has(src):
		_one_hit(src)


## 한 번 맞으면 거둠(재설계 M4 반복 2 B, pacing.one_hit): 여러 원 패턴(꼬리 3 · 낙뢰 5 · 불비 3파)이 무당을 한 번 때리면 그 패턴의 남은 원은
## 0.2초 페이드로 거두고(무적 시간 안에 터질 원은 해가 없어 그대로 — 한 파가 반은 터지고 반은 사라지는 그림을 막는다) 남은 원·파를 더 놓지 않는다.
## 덫에 걸린 한 순간이 2~4번 맞음(44~64)으로 번져 되살아나기까지 가던 것(봇 pair 되살아남 3/16판)을 막는다 — 05 §4 쉬운 방향.
## 신호(Events.player_damaged)는 시뮬 틱 안(hazards 판정 → take_hit)에서 바로 오므로 결정론이다.
func _one_hit(src: StringName) -> void:
	if hz == null or _phase < 1 or _phase > 3:
		return
	var n: int = int(hz.call("cancel_src", head_h, src, _iframe))
	var ended: bool = false
	for s in 2:
		if _sl_id[s] == src:
			_end_slot(s)
			ended = true
	_one_hit_n += 1
	_one_hit_tick = Game.game_tick
	_one_hit_src = src
	_log("one_hit %s cancelled=%d slot_end=%s" % [String(src), n, str(ended)])


# ─── 읽기 API(§7.4) ────────────────────────────────────────────────────

func phase() -> int:
	return _phase


func entrance_stage() -> int:
	return _ent_stage


func entrance_t() -> float:
	match _ent_stage:
		1:
			return clampf(_ent_t / maxf(_e_shadow, 0.01), 0.0, 1.0)
		2:
			return clampf((_ent_t - _e_shadow) / maxf(_e_desc, 0.01), 0.0, 1.0)
		3:
			return clampf((_ent_t - _e_shadow - _e_desc) / maxf(_e_roar, 0.01), 0.0, 1.0)
	return 1.0


func in_transition() -> bool:
	return _trans


func transition_t() -> float:
	return clampf(_trans_t / maxf(_trans_sec, 0.01), 0.0, 1.0) if _trans else 0.0


func transition_to() -> int:
	return _trans_to if _trans else 0


func _frozen() -> bool:
	return Engine.get_physics_frames() != _upd_pf and not Game.is_slowmo()


func head_pos() -> Vector2:
	return _head_cur


## 등장 포효 머리 자리(월드 px, 단계 3 에 머리가 서는 곳). 없으면 INF. 렌더 전용(dragon_cinematics 의 포효 틀이 단계 2 끝에 미리 맞춘다).
func roar_head_end() -> Vector2:
	return _ent_end


func head_prev() -> Vector2:
	return _head_cur if _frozen() else _head_prev


func head_dir() -> Vector2:
	return _hd


func head_height() -> float:
	return _height


func seg_pos() -> PackedVector2Array:
	return _seg_cur


func seg_prev() -> PackedVector2Array:
	return _seg_cur if _frozen() else _seg_prev


func seg_radius() -> PackedFloat32Array:
	return _seg_r


func flash_ticks() -> PackedInt32Array:
	return _flash


func seg_popped() -> PackedByteArray:
	return _popped


func is_sky() -> bool:
	return _phase == 2 or (_phase == 0 and _ent_stage <= 2) or _sky


func is_burning() -> bool:
	return _phase == 3 or (_phase == PH_DEAD and _cracked)


func is_cracked() -> bool:
	return _cracked


func mouth_open() -> float:
	return _mouth


func yeouiju_pos() -> Vector2:
	if _phase == PH_GONE or (_phase == PH_ENTR and _ent_stage <= 2) or (_phase == PH_DEAD and _burst):
		return Vector2.INF
	for s in 2:
		if _sl_id[s] == P_ORB:
			return _sl_c[s]
	return _hp + _hd * (1.1 * K.UNIT_PX)


func yeouiju_charge() -> float:
	return clampf(_pressure / maxf(_pr_max, 0.001), 0.0, 1.0)


func pattern(slot: int = 0) -> StringName:
	return _sl_id[slot] if slot >= 0 and slot < 2 else &""


func pattern_tele_left(slot: int = 0) -> float:
	if slot < 0 or slot > 1 or _sl_id[slot] == &"" or _sl_tele_end[slot] < 0.0:
		return 0.0
	return maxf(0.0, _sl_tele_end[slot] - _sl_t[slot])


func pattern_aim(slot: int = 0) -> Vector2:
	return _sl_aim[slot] if slot >= 0 and slot < 2 else Vector2.ZERO


func pattern_dir(slot: int = 0) -> Vector2:
	return _sl_dir[slot] if slot >= 0 and slot < 2 else Vector2.RIGHT


func arena_center() -> Vector2:
	return _ac


func arena_radius() -> float:
	return _ar if _phase >= 1 and _phase <= 3 else 0.0


func hp_ratio() -> float:
	if _phase == PH_DEAD or _phase == PH_GONE:
		return 0.0
	return clampf(_head_han() / maxf(hp_max, 1.0), 0.0, 1.0)


func phase_ticks() -> PackedFloat32Array:
	return _ticks


func pressure() -> float:
	return _pressure


func death_t() -> float:
	return float(Game.beat_tick - _death_bt0) / float(K.TICK_HZ) if _death_bt0 >= 0 else -1.0


func death_pos() -> Vector2:
	return _death_pos


## 처치 틀(재설계 M4 반복 2 B, D 카메라 전용 읽기): 처치 연출의 초점 = 머리 자리(처치 연출 전이면 지금 머리).
## 시뮬은 머리를 옮기지 않는다 — 머리가 화면 가장자리에서 죽어도 카메라(D)가 이 값으로 틀을 잡는다.
func death_focus() -> Vector2:
	return _death_pos if _death_bt0 >= 0 else _head_cur


## 마디 터짐 길(꼬리 17 → 0, 그다음 머리)을 모두 담는 월드 사각형(px, 그림 반지름 포함). 처치 연출 전이면 지금 몸 범위(할당 없음: 값 복사).
func death_bounds() -> Rect2:
	if _death_bt0 >= 0:
		return _death_rect
	var r: Rect2 = Rect2(_head_cur - Vector2(_head_r, _head_r), Vector2(_head_r, _head_r) * 2.0)
	for k in SEG_N:
		r = r.merge(Rect2(_seg_cur[k] - Vector2(_seg_r[k], _seg_r[k]), Vector2(_seg_r[k], _seg_r[k]) * 2.0))
	return r


## 지금 터지는(또는 다음에 터질) 마디 자리 — 처치 연출 0.25–1.85초 동안 카메라가 따라갈 점. 다 터졌으면 머리, 처치 전이면 머리.
func death_pop_pos() -> Vector2:
	if _death_bt0 < 0 or _pop_j >= SEG_N:
		return death_focus()
	return _seg_cur[SEG_N - 1 - _pop_j]


## 한 번 맞으면 거둠(pacing.one_hit) 읽기: 마지막으로 남은 원을 거둔 game_tick(없으면 -1)과 그 패턴 id. 연출·소리(N/D)가 예고 시작에
## 미리 예약한 그 패턴의 뒤 소리(꼬리 2·3번째 쿵, 낙뢰 다음 번개, 불비 다음 파)를 이 틱 뒤로는 건너뛸 수 있게(m4b_requests_B R-5).
func one_hit_tick() -> int:
	return _one_hit_tick


func one_hit_src() -> StringName:
	return _one_hit_src


func head_slot() -> int:
	return head_i


func head_handle() -> int:
	return head_h


# ─── spawn_director·봇 조회(L 전용) ────────────────────────────────────

## 지금 유지할 잡귀 최소 수(등장·전환·P2·처치 중 0).
func summon_target() -> int:
	if _phase < 1 or _phase > 3 or _trans:
		return 0
	return _sum_min[_phase - 1]


func summon_max() -> int:
	if _phase >= 1 and _phase <= 3:
		return _sum_max_ph[_phase - 1]
	return _sum_max


## 아직 EM 슬롯을 차지한 용 부위 수(머리 포함).
func parts_alive() -> int:
	var n: int = 1 if head_i >= 0 else 0
	for k in SEG_N:
		if _popped[k] == 0 and seg_h[k] >= 0:
			n += 1
	return n


func adds_alive() -> int:
	return maxi(0, int(em.get("active_count")) - parts_alive())


func is_dying() -> bool:
	return _phase == PH_DEAD


## 판정 반지름(px) — 봇 회피용. k = −1 머리.
func hit_radius(k: int) -> float:
	if k < 0:
		return _head_r
	return _seg_hit_now[k]


## 똬리 중이면 (가운데 x, y, 반지름 px) 와 틈 각(out_gap), 아니면 Vector3.INF.
func coil_state() -> Vector4:
	for s in 2:
		if _sl_id[s] == P_COIL:
			var u: float = K.UNIT_PX
			var tele: float = _tele_of(P_COIL)
			var st: float = maxf(0.0, _sl_t[s] - tele)
			var r: float = lerpf(_pf(P_COIL, "r_start_u", 6.5) * u, _pf(P_COIL, "r_end_u", 2.0) * u, clampf(st / maxf(_pf(P_COIL, "dur", 3.0), 0.01), 0.0, 1.0))
			return Vector4(_sl_c[s].x, _sl_c[s].y, r, _sl_f[s])
	return Vector4(INF, INF, 0.0, 0.0)


## 봇 전용: 여의주 탄막 고리 중 반지름 r(px, 굿청 가운데 기준)을 다음에 지나갈 고리의 틈 각(rad). 없으면 INF.
func orb_gap_for(r: float) -> float:
	var t: float = _fight_t - _orb_t0
	var rings: int = int(_pf(P_ORB, "rings", 3.0))
	var iv: float = _pf(P_ORB, "ring_interval", 0.5)
	var tele: float = _tele_of(P_ORB)
	var v: float = maxf(_pf(P_ORB, "bullet_speed_u", 4.5) * K.UNIT_PX, 1.0)
	if _phase != 2 or t < 0.0 or t > iv * float(rings) + tele + _pf(P_ORB, "bullet_life", 3.0):
		return INF
	var rot: float = deg_to_rad(_pf(P_ORB, "ring_rotate_deg", 25.0))
	for k in rings:
		var cross: float = iv * float(k) + tele + maxf(0.0, r - 8.0) / v
		if cross >= t - 0.25:
			return _orb_g0 + _orb_sign * rot * float(k)
	return INF


func _emit_pattern(id: StringName, tele: float, params: Dictionary) -> void:
	if _fm != null:
		_fm.on_start(_phase, _fight_t)
	var t: int = Time.get_ticks_usec()
	Events.dragon_pattern.emit(id, tele, params)
	_emit_us += Time.get_ticks_usec() - t


# ─── 압박 잣대(--autotest 기록 전용, 재설계 M5 반복 2 D) ─────────────────────────────

## 싸움이 얼마나 "위험하게" 흐르는지 페이즈별로 센다(심사 "P1·P2 는 길고 안전한 딜 체크" 를 숫자로). 시뮬 상태를 읽기만 하고 Rng 를 쓰지 않는다.
## 모든 값은 틱 수에서 나오므로 같은 시드면 배속과 무관하게 같다(결정론 비교 줄에 들어간다).
##   near  = 살아 있는 적 예고·숨결·장판·적 탄(또는 돌진 중인 머리 앞길)이 무당 NEAR_U 안인 틱의 몫(전환 1.5초 포함)
##   tight = 위협 가장자리가 무당 TIGHT_U 안(또는 위협 안)인 틱의 몫 — near 가 이미 높아(기준 73~88%) 실제로 발을 움직여야 하는 시간은 이 값으로 본다
##   body  = 용 몸(머리·마디) 판정 가장자리가 무당 BODY_U 안인 틱의 몫(하늘에 있을 때 제외)
##   quiet = near 가 아닌 가장 긴 연속 초(전환 동안은 세지 않고 끊는다), quiet_any = 화면 어디에도(ANY_U) 위협이 없는 가장 긴 연속 초
##   both  = 패턴 두 개가 같이 도는 틱의 몫(동시 상한 2 안에서 얼마나 겹쳐 몰아치나)
##   gap   = 패턴 시작(이어치기·돌진숨결의 숨결 포함) 사이 평균 초
##   graze = 적 탄이 TIGHT_U 안으로 들어왔다가 맞지 않고 지나간 횟수(여우불 고리 틈 빠져나가기)
##   dodge = 맞지 않고 무당 DODGE_U 안에서 터진(지나간) 위협 수, esc = 그중 예고 동안 그 안에 있었다가 나온 수
##   cover = 굿청 안 표본 점 가운데 자홍 예고·숨결·장판에 덮인 몫(평균/최대)
class FightMeter extends RefCounted:
	const NEAR_U: float = 3.0
	const TIGHT_U: float = 1.0
	const BODY_U: float = 1.5
	const DODGE_U: float = 1.0
	const ANY_U: float = 12.0
	const COV_EVERY: int = 6
	const COV_N: int = 120
	var ticks: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var near: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var tight: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var graze: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var both: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var body: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var quiet: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var quiet_any: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var starts: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var gap_sum: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
	var gap_n: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var dodge: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var esc: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var hits: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var dmg: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
	var cov_sum: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
	var cov_n: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var cov_max: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
	var _q: int = 0
	var _qa: int = 0
	var _last_start: float = -1.0
	var _graze_hits: int = -1
	var _ph: int = 0
	var _tg_in: PackedByteArray = PackedByteArray()      # 예고 칸: 그 예고 동안 무당이 한 번이라도 안에 있었나
	var _dash_d: float = INF                             # 이번 돌진에서 무당과 앞길의 가장 가까운 거리
	var _dash_in: bool = false
	var _dash_hits: int = -1
	var _pts: PackedVector2Array = PackedVector2Array()  # 굿청 표본 점(단위원 해바라기)

	func _init() -> void:
		_tg_in.resize(160)
		_pts.resize(COV_N)
		for k in COV_N:
			_pts[k] = Vector2.from_angle(float(k) * 2.399963) * sqrt((float(k) + 0.5) / float(COV_N))

	## 예고가 터지는 순간(hazards.stat_fire_cb). 피해·숨결 시작만 센다.
	func on_fire(hz: Node, i: int, pp: Vector2) -> void:
		if _ph < 1 or _ph > 3:
			return
		var act: int = int((hz.get("tg_act") as PackedByteArray)[i])
		if act != Hz.Act.HIT and act != Hz.Act.HIT_ZONE and act != Hz.Act.CONE_SUSTAIN:
			return
		if int((hz.get("tg_ally") as PackedByteArray)[i]) != 0:
			return
		var was_in: bool = _tg_in[i] == 1
		_tg_in[i] = 0
		if bool(hz.call("point_in_tg", i, pp)):
			return
		if float(hz.call("tg_dist", i, pp)) <= DODGE_U * K.UNIT_PX:
			dodge[_ph - 1] += 1
			if was_in:
				esc[_ph - 1] += 1

	func on_start(ph: int, t: float) -> void:
		if ph < 1 or ph > 3:
			return
		starts[ph - 1] += 1
		if _last_start >= 0.0:
			gap_sum[ph - 1] += t - _last_start
			gap_n[ph - 1] += 1
		_last_start = t

	func on_hit(ph: int, amount: float) -> void:
		if ph >= 1 and ph <= 3:
			hits[ph - 1] += 1
			dmg[ph - 1] += amount

	func step(d: DragonBoss, pp: Vector2) -> void:
		var ph: int = d._phase
		var hz: Node = d.hz
		if ph < 1 or ph > 3 or hz == null:
			return
		var u: float = K.UNIT_PX
		if ph != _ph:
			_ph = ph
			_q = 0
			_qa = 0
			_last_start = -1.0
		var q: int = ph - 1
		ticks[q] += 1
		if d._sl_id[0] != &"" and d._sl_id[1] != &"":
			both[q] += 1
		var td: float = float(hz.call("threat_dist", pp))
		# 예고 안에 있었나(빠져나온 수)
		var tn: int = mini(int(hz.get("_tg_n")), _tg_in.size())
		var al: PackedByteArray = hz.get("tg_alive")
		var tt: PackedFloat32Array = hz.get("tg_t")
		for i in tn:
			if al[i] == 0:
				_tg_in[i] = 0
				continue
			if tt[i] <= 0.0001:
				_tg_in[i] = 0
			if _tg_in[i] == 0 and bool(hz.call("point_in_tg", i, pp)):
				_tg_in[i] = 1
		# 돌진 중인 머리: 남은 길(띠)까지 거리
		if d._mode == Mv.DASH:
			var rel: Vector2 = pp - d._hp
			var along: float = clampf(rel.dot(d._dash_dir), -d._head_r, d._dash_left + d._head_r)
			var dd: float = maxf(0.0, (rel - d._dash_dir * along).length() - d._head_r)
			td = minf(td, dd)
			if _dash_hits < 0:
				_dash_hits = d._hits
				_dash_d = INF
			_dash_d = minf(_dash_d, maxf(0.0, rel.length() - d._head_r - 9.6))
		elif _dash_hits >= 0:
			if d._hits == _dash_hits and _dash_d <= DODGE_U * u:
				dodge[q] += 1
			_dash_hits = -1
		# 적 탄
		var bd: float = _bullet_dist(pp)
		td = minf(td, bd)
		if bd <= TIGHT_U * u:
			if _graze_hits < 0:
				_graze_hits = d._hits
		elif _graze_hits >= 0:
			if _graze_hits == d._hits:
				graze[q] += 1
			_graze_hits = -1
		if td <= TIGHT_U * u:
			tight[q] += 1
		if td <= NEAR_U * u:
			near[q] += 1
			_q = 0
		elif not d._trans:
			_q += 1
			quiet[q] = maxi(quiet[q], _q)
		else:
			_q = 0
		if td <= ANY_U * u or d._trans:
			_qa = 0
		else:
			_qa += 1
			quiet_any[q] = maxi(quiet_any[q], _qa)
		# 용 몸이 얼마나 가까운가
		if not d._sky and not d._rim_fly:
			var b: float = pp.distance_to(d._head_cur) - d._head_r
			for k in SEG_N:
				b = minf(b, pp.distance_to(d._seg_cur[k]) - d._seg_hit_now[k])
			if b <= BODY_U * u:
				body[q] += 1
		# 자홍이 굿청을 얼마나 덮나
		if ticks[q] % COV_EVERY == 0 and d._ar > 0.0:
			var c: int = 0
			if int(hz.get("tg_count")) > 0 or int(hz.get("su_count")) > 0:
				for p: Vector2 in _pts:
					if float(hz.call("threat_dist", d._ac + p * d._ar)) <= 0.0:
						c += 1
			var f: float = float(c) / float(COV_N)
			cov_sum[q] += f
			cov_n[q] += 1
			cov_max[q] = maxf(cov_max[q], f)

	## 가장 가까운 적 탄까지 px. ProjectilePool 타입을 참조하지 않는다(EnemyManager 순환 참조 방지 — 파일 머리말): F_ALIVE 1 · F_ENEMY 2.
	func _bullet_dist(pp: Vector2) -> float:
		var pv: Variant = Game.projectiles
		if not (pv is Object):
			return INF
		var pj: Object = pv as Object
		var fl: PackedInt32Array = pj.get("flags")
		var bx: PackedFloat32Array = pj.get("px")
		var by: PackedFloat32Array = pj.get("py")
		var best: float = INF
		for i in int(pj.get("_hi")):
			if (fl[i] & 3) == 3:
				best = minf(best, pp.distance_squared_to(Vector2(bx[i], by[i])))
		return sqrt(best) if best < INF else INF

	func print_lines() -> void:
		for q in 3:
			if ticks[q] <= 0:
				continue
			var n: float = float(ticks[q])
			print("[dragon] fight_stats danger p%d near=%.0f%% tight=%.0f%% both=%.0f%% body=%.0f%% quiet=%.2fs quiet_any=%.2fs starts=%d gap=%.2fs dodge=%d graze=%d esc=%d hits=%d dmg=%.0f cover=%.0f%%/%.0f%% sec=%.1f" % [q + 1,
				100.0 * float(near[q]) / n, 100.0 * float(tight[q]) / n, 100.0 * float(both[q]) / n, 100.0 * float(body[q]) / n, float(quiet[q]) / float(K.TICK_HZ), float(quiet_any[q]) / float(K.TICK_HZ),
				starts[q], gap_sum[q] / float(maxi(1, gap_n[q])), dodge[q], graze[q], esc[q], hits[q], dmg[q],
				100.0 * cov_sum[q] / float(maxi(1, cov_n[q])), 100.0 * cov_max[q], n / float(K.TICK_HZ)])
