extends Node2D
## 적 공격 예고(텔레그래프) · 장판 · 파동 · 보스 오브젝트(고 매듭·살 덩어리·대접 게이지) — 시뮬 + 그리기. 소유: enemies.
##
## 규칙(07 E5·E7, 13 2.6.3): 적 공격 표시는 청 #2a5caa / 흑 #1a1a1a 만. 백 #f2ece0 은 고 매듭(캐논)·해원 전용.
##   예고 최소 시간: 일반 0.5 / 정예 0.7 / 중간보스·보스 0.8초(호출자가 보장, add_tg 가 하한을 다시 건다).
##   반투명 없음: 선·점선·해칭(단색 픽셀)만. 좌표는 정수 픽셀(K.rnd).
## 시뮬: EnemyManager.sim_think_move 끝에서 sim_step(dt) 1회(틱 7·8). 결정론: 시뮬 난수는 Rng 스트림만.
## 예고가 끝나는 틱에 효과(act)를 실행한다: 판정(HIT) · 방사탄(BULLETS) · 장판(ZONE) · 파동(WAVE).
## 소유자가 죽거나(세대 불일치) 일반 잡귀가 풀릴 기색에 들면 cancel_owner() 로 취소(07 4.2 "텔레그래프 0.2초 페이드").
## 위험 층(design/18 §1.3): 채움·해칭은 이 노드(z −1, 바닥)에 그대로 두고, 예고 테두리(원·부채·돌진 선·표식 원)와
##   파동 고리만 자식 Edge(z8 절대, 적 몸·내 VFX·무당 테 위)에서 한 번 더 그린다. 터지기 0.3초 전부터는 2px 청 ↔ 먹 점멸.
##
## ★ 재설계 M1-B(docs/redesign/04 §2·§3, 2026-12-10) — 위 청 규칙과 두 층 그리기는 **대체됨**(LEGACY_WORLD_TG = false 로 꺼 둠):
##   예고·위험 장판·파동은 전부 위협 층(ThreatLayer: CanvasLayer K.THREAT_LAYER = 7, follow_viewport)에서 자홍 K.THREAT_* 로만 그린다.
##   후처리(5) 뒤라 시간대 색보정·어둠이 위협을 어둡게 하지 못하고, 내 공격 VFX(월드)가 위협을 덮지 못한다.
##   예고: 영역 전체 THREAT_MID 낮은 α(점점 진하게) + 채움 쓸기(중심/시작점 → 가장자리, p = 1 에서 테두리에 닿음 = 판정 순간)
##     + 쓸기 앞줄 THREAT_HI 1px + 테두리 THREAT 1px(마지막 0.3초 2px, 마지막 0.12초 THREAT_HI) + 바깥 THREAT_DARK 1px.
##     판정 순간부터 0.12초 섬광(THREAT_HI 채움 + THREAT_CORE 테, 렌더 전용 기록 fl_*). 취소는 0.2초 α 페이드.
##   장판(물귀신 웅덩이·흉살·역병 등, 무당에게 해로운 것): THREAT_MID 채움 + THREAT 테 + THREAT_DARK 바깥(피해 장판은 해칭 추가).
##   아군 장판(맑은 물·단비)·살 덩어리·고 매듭은 위협이 아니므로 이 노드(월드 z −1)에 예전 그대로 그린다.
##   그리기는 묶음(채움 삼각형 1번 + 선 1번 = draw call 2개), 화면 밖은 건너뛴다.

const TG_CAP: int = 160
const Z_CAP: int = 96
const OBJ_CAP: int = 24

enum Shape { CIRCLE, CONE, LINE, RAYS, MARK, RING, BAND }   # BAND: M4 흑룡 똬리(고리 띠 a = 반지름, b = 띠 폭, 틈 tg_g0/tg_gw)
enum Act { NONE, HIT, BULLETS, ZONE, HIT_ZONE, WAVE, CALLBACK, CONE_SUSTAIN, RING_BULLETS }   # M4: 지속 부채꼴 · 틈 고리 탄(덧붙임)
enum ZKind { MUL, MUL_BLACK, MUL_CLEAR, HYUNGSAL, YEOKBYEONG, PLAGUE, GAMUM, DANBI, WAVE }
enum OKind { KNOT, LUMP, GAUGE }

const C_CH: Color = Color(42.0 / 255.0, 92.0 / 255.0, 170.0 / 255.0)       # ch #2a5caa
const C_CH_DK: Color = Color(27.0 / 255.0, 58.0 / 255.0, 112.0 / 255.0)    # ch #1b3a70
const C_CH_HI: Color = Color(95.0 / 255.0, 147.0 / 255.0, 222.0 / 255.0)   # ch #5f93de
const C_HK: Color = Color(26.0 / 255.0, 26.0 / 255.0, 26.0 / 255.0)        # hk #1a1a1a
const C_MK: Color = Color(14.0 / 255.0, 11.0 / 255.0, 22.0 / 255.0)        # mk #0e0b16
const C_MK3: Color = Color(47.0 / 255.0, 40.0 / 255.0, 64.0 / 255.0)       # mk #2f2840
const C_CR: Color = Color(47.0 / 255.0, 140.0 / 255.0, 134.0 / 255.0)      # cr #2f8c86 (맑은 물: 아군)
const C_CR_HI: Color = Color(85.0 / 255.0, 184.0 / 255.0, 170.0 / 255.0)   # cr #55b8aa
const C_BAEK: Color = Color(242.0 / 255.0, 236.0 / 255.0, 224.0 / 255.0)   # bk #f2ece0 (고 매듭 전용)
const C_BAEK_DK: Color = Color(214.0 / 255.0, 207.0 / 255.0, 193.0 / 255.0) # bk #d6cfc1
const C_HJ: Color = Color(233.0 / 255.0, 220.0 / 255.0, 192.0 / 255.0)     # hj #e9dcc0
const C_HJ_DK: Color = Color(133.0 / 255.0, 113.0 / 255.0, 84.0 / 255.0)   # hj #857154
const C_JK: Color = Color(200.0 / 255.0, 50.0 / 255.0, 45.0 / 255.0)       # jk #c8322d
const C_JK_DK: Color = Color(140.0 / 255.0, 31.0 / 255.0, 34.0 / 255.0)    # jk #8c1f22
const C_HW: Color = Color(232.0 / 255.0, 185.0 / 255.0, 49.0 / 255.0)      # hw #e8b931
const C_ET: Color = Color(124.0 / 255.0, 103.0 / 255.0, 75.0 / 255.0)      # et #7c674b (가뭄 장판)
const C_HJ2: Color = Color(210.0 / 255.0, 193.0 / 255.0, 156.0 / 255.0)    # hj #d2c19c (손님 대접 게이지 바탕)
const C_HJ_HI: Color = Color(246.0 / 255.0, 238.0 / 255.0, 220.0 / 255.0)  # hj ui_only_highlight #f6eedc (말풍선)
const C_HW_DK: Color = Color(169.0 / 255.0, 124.0 / 255.0, 27.0 / 255.0)   # hw #a97c1b (놋 방울 점)
const C_HW_HI: Color = Color(245.0 / 255.0, 214.0 / 255.0, 107.0 / 255.0)  # hw #f5d66b

var em: Node = null              # EnemyManager (순환 참조를 피해 타입 미지정)

# --- 텔레그래프 SoA ---
var tg_alive: PackedByteArray = PackedByteArray()
var tg_shape: PackedByteArray = PackedByteArray()
var tg_act: PackedByteArray = PackedByteArray()
var tg_x: PackedFloat32Array = PackedFloat32Array()
var tg_y: PackedFloat32Array = PackedFloat32Array()
var tg_dx: PackedFloat32Array = PackedFloat32Array()
var tg_dy: PackedFloat32Array = PackedFloat32Array()
var tg_a: PackedFloat32Array = PackedFloat32Array()      # 반지름 / 길이
var tg_b: PackedFloat32Array = PackedFloat32Array()      # 폭 / 반각(rad)
var tg_t: PackedFloat32Array = PackedFloat32Array()
var tg_dur: PackedFloat32Array = PackedFloat32Array()
var tg_dmg: PackedFloat32Array = PackedFloat32Array()
var tg_p0: PackedFloat32Array = PackedFloat32Array()
var tg_p1: PackedFloat32Array = PackedFloat32Array()
var tg_p2: PackedFloat32Array = PackedFloat32Array()
var tg_p3: PackedFloat32Array = PackedFloat32Array()
var tg_kind: PackedInt32Array = PackedInt32Array()
var tg_owner: PackedInt32Array = PackedInt32Array()      # 소유 적 핸들(-1 없음)
var tg_follow: PackedByteArray = PackedByteArray()      # 1 = 소유자 위치를 따라감(근접 휘두르기)
var tg_cancel_t: PackedFloat32Array = PackedFloat32Array()  # >0 = 취소 페이드 중(남은 초)
var tg_cb: PackedInt32Array = PackedInt32Array()          # CALLBACK 키(EnemyBigs.on_tg)
var tg_ally: PackedByteArray = PackedByteArray()        # 1 = 이로운 표지(들어갈 곳 등) — 렌더 전용, 자홍 대신 금 점선(set_ally)
var tg_count: int = 0
var _tg_n: int = 0               # 사용 중 상한 인덱스(+1)
# M4 흑룡(덧붙임, docs/redesign/05 §7.3): 피해 출처 이름(빈 값 = 예전 &"enemy_attack") · 틈(중심 각·반각 rad) · 고리 탄 반지름 px
var tg_src: Array[StringName] = []
var tg_g0: PackedFloat32Array = PackedFloat32Array()
var tg_gw: PackedFloat32Array = PackedFloat32Array()
var tg_br: PackedFloat32Array = PackedFloat32Array()
# M4 지속 부채꼴(Act.CONE_SUSTAIN 판정 뒤 dur 동안 ticks 번 피해) SoA
const SU_CAP: int = 8
var su_alive: PackedByteArray = PackedByteArray()
var su_x: PackedFloat32Array = PackedFloat32Array()
var su_y: PackedFloat32Array = PackedFloat32Array()
var su_dx: PackedFloat32Array = PackedFloat32Array()
var su_dy: PackedFloat32Array = PackedFloat32Array()
var su_a: PackedFloat32Array = PackedFloat32Array()       # 반지름 px
var su_b: PackedFloat32Array = PackedFloat32Array()       # 반각 rad
var su_t: PackedFloat32Array = PackedFloat32Array()       # 지난 초
var su_dur: PackedFloat32Array = PackedFloat32Array()
var su_dmg: PackedFloat32Array = PackedFloat32Array()     # 틱 피해
var su_ticks: PackedInt32Array = PackedInt32Array()
var su_done: PackedInt32Array = PackedInt32Array()        # 지난 틱 수
var su_owner: PackedInt32Array = PackedInt32Array()
var su_src: Array[StringName] = []
var su_count: int = 0

# --- 장판·파동 SoA ---
var z_alive: PackedByteArray = PackedByteArray()
var z_kind: PackedByteArray = PackedByteArray()
var z_x: PackedFloat32Array = PackedFloat32Array()
var z_y: PackedFloat32Array = PackedFloat32Array()
var z_r: PackedFloat32Array = PackedFloat32Array()
var z_r1: PackedFloat32Array = PackedFloat32Array()     # 파동 목표 반지름
var z_w: PackedFloat32Array = PackedFloat32Array()      # 파동 두께
var z_t: PackedFloat32Array = PackedFloat32Array()      # 남은 초
var z_dur: PackedFloat32Array = PackedFloat32Array()
var z_dps: PackedFloat32Array = PackedFloat32Array()
var z_slow: PackedFloat32Array = PackedFloat32Array()
var z_gap: PackedFloat32Array = PackedFloat32Array()    # 파동 틈 시작 각
var z_gaps: PackedByteArray = PackedByteArray()
var z_hit: PackedByteArray = PackedByteArray()
var z_owner: PackedInt32Array = PackedInt32Array()
var z_born: PackedInt32Array = PackedInt32Array()
var z_count: int = 0
var _z_n: int = 0
var _zone_tick_acc: float = 0.0
var _slow_applied: bool = false

# --- 보스 오브젝트(고 매듭·살 덩어리·대접 게이지) ---
var o_alive: PackedByteArray = PackedByteArray()
var o_kind: PackedByteArray = PackedByteArray()
var o_x: PackedFloat32Array = PackedFloat32Array()
var o_y: PackedFloat32Array = PackedFloat32Array()
var o_r: PackedFloat32Array = PackedFloat32Array()
var o_v: PackedFloat32Array = PackedFloat32Array()      # 매듭: 0 묶임 / 1 반쯤 풀림, 덩어리: 진행 0..1, 게이지: 0..100
var o_lx: PackedFloat32Array = PackedFloat32Array()     # 연결선 끝(보스 위치)
var o_ly: PackedFloat32Array = PackedFloat32Array()
var o_born: PackedInt32Array = PackedInt32Array()
var o_label: PackedInt32Array = PackedInt32Array()      # 매듭 번호 등

var _src_ids: Array[StringName] = []                     # 피해 출처 이름(tg_kind/z 와 별개, 적 종 이름 색인)
var _player_r: float = 9.6
var _caps: Dictionary = {}
var _zone_cap_total: int = 90
var _t_now: float = 0.0
var _pend_bul: PackedFloat32Array = PackedFloat32Array()
# 한형 고풀이 표지(EnemyBigs 가 매 틱 채움): 보스 발 위치, 열림 창 남은 비율(−1 = 묶임/없음)
var gop_x: float = 0.0
var gop_y: float = 0.0
var gop_f: float = -1.0
var _font: Font = null
var _knot_label_k: int = -1        # 이 번호 이하 매듭은 처음 6초 '매듭' 이름표(첫 2개)
var _bubble_t0: int = -1           # 손님 '공물을 바쳐 대접' 말풍선 시작(연출 틱), 런당 1회
var _bubble_cut: float = -1.0      # 이 판 시각(초) 뒤엔 말풍선을 새로 띄우지 않음(boss.pre_clear_sec, 처음 그릴 때 읽음)
var _bubble_done: bool = false
var _edge: Node2D = null           # 예고 테두리 위험 층(z8) — LEGACY_WORLD_TG 일 때만 만든다
const EDGE_Z: int = 8
const EDGE_LATE_S: float = 0.3     # 터지기 직전 강조 구간(초)

# ─── 위협 층(재설계 M1-B) ───────────────────────────────────────────────
const TL = preload("res://vfx/threat_layer.gd")
## true = 예전 청 예고(바닥 z −1 채움 + Edge z8 테두리)를 그린다. 위협 층과 겹쳐 두 번 그리지 않게 끈다(되돌리기용 스위치).
const LEGACY_WORLD_TG: bool = false
const TH_CORE: Color = K.THREAT_CORE
const TH_HI: Color = K.THREAT_HI
const TH: Color = K.THREAT
const TH_MID: Color = K.THREAT_MID
const TH_DARK: Color = K.THREAT_DARK
const TH_LATE_S: float = 0.3       # 마지막 0.3초: 테두리 2px
const TH_FINAL_S: float = 0.12     # 마지막 0.12초: 테두리 THREAT_HI · 채움 THREAT_HI
const FLASH_CAP: int = 48
const FLASH_TICKS: int = 7         # 판정 순간 섬광 0.12초(7틱)
var _threat: Node2D = null         # 위협 층 그리기 노드(CanvasLayer K.THREAT_LAYER 의 자식)
var _tb: TL = null                 # 묶음 버퍼
# 판정 섬광 기록(렌더 전용 — _fire 가 적기만 하고 시뮬은 읽지 않는다)
var fl_tick: PackedInt32Array = PackedInt32Array()
var fl_shape: PackedByteArray = PackedByteArray()
var fl_x: PackedFloat32Array = PackedFloat32Array()
var fl_y: PackedFloat32Array = PackedFloat32Array()
var fl_dx: PackedFloat32Array = PackedFloat32Array()
var fl_dy: PackedFloat32Array = PackedFloat32Array()
var fl_a: PackedFloat32Array = PackedFloat32Array()
var fl_b: PackedFloat32Array = PackedFloat32Array()
var _fl_head: int = 0
var _fl_last: int = -100000         # 마지막 섬광 기록 틱(섬광이 남아 있는 동안만 위협 층을 다시 그린다)
var _view: Rect2 = Rect2()          # 이번 프레임 화면(월드 좌표) — 화면 밖 위협은 건너뛴다
# 재설계 M3 P(성능, 그림 불변): 그릴 것이 없으면 다시 그리지 않고(마지막 1번은 지우기), 그림은 틱 상태만 읽으므로
# 연출 틱이 바뀐 프레임에만 다시 그린다(고주사율 화면·히트스톱 프레임). 무당 몸 구멍 유니폼은 매 프레임 맞춘다.
var _w_drew: bool = false
var _w_tick: int = -1
var _th_drew: bool = false
var _th_tick: int = -1


func _ready() -> void:
	z_index = -1
	for a: String in ["tg_x", "tg_y", "tg_dx", "tg_dy", "tg_a", "tg_b", "tg_t", "tg_dur", "tg_dmg", "tg_p0", "tg_p1", "tg_p2", "tg_p3", "tg_cancel_t"]:
		var f: PackedFloat32Array = PackedFloat32Array()
		f.resize(TG_CAP)
		set(a, f)
	for a2: String in ["tg_kind", "tg_owner", "tg_cb"]:
		var n: PackedInt32Array = PackedInt32Array()
		n.resize(TG_CAP)
		set(a2, n)
	tg_alive.resize(TG_CAP)
	tg_shape.resize(TG_CAP)
	tg_act.resize(TG_CAP)
	tg_follow.resize(TG_CAP)
	tg_ally.resize(TG_CAP)
	# M4 흑룡(덧붙임)
	tg_src.resize(TG_CAP)
	tg_src.fill(&"")
	tg_g0.resize(TG_CAP)
	tg_gw.resize(TG_CAP)
	tg_br.resize(TG_CAP)
	for a6: String in ["su_x", "su_y", "su_dx", "su_dy", "su_a", "su_b", "su_t", "su_dur", "su_dmg"]:
		var sf: PackedFloat32Array = PackedFloat32Array()
		sf.resize(SU_CAP)
		set(a6, sf)
	su_alive.resize(SU_CAP)
	su_ticks.resize(SU_CAP)
	su_done.resize(SU_CAP)
	su_owner.resize(SU_CAP)
	su_src.resize(SU_CAP)
	su_src.fill(&"")
	for a3: String in ["z_x", "z_y", "z_r", "z_r1", "z_w", "z_t", "z_dur", "z_dps", "z_slow", "z_gap"]:
		var g: PackedFloat32Array = PackedFloat32Array()
		g.resize(Z_CAP)
		set(a3, g)
	z_alive.resize(Z_CAP)
	z_kind.resize(Z_CAP)
	z_gaps.resize(Z_CAP)
	z_hit.resize(Z_CAP)
	z_owner.resize(Z_CAP)
	z_born.resize(Z_CAP)
	for a4: String in ["o_x", "o_y", "o_r", "o_v", "o_lx", "o_ly"]:
		var h: PackedFloat32Array = PackedFloat32Array()
		h.resize(OBJ_CAP)
		set(a4, h)
	o_alive.resize(OBJ_CAP)
	o_kind.resize(OBJ_CAP)
	o_born.resize(OBJ_CAP)
	o_label.resize(OBJ_CAP)
	_player_r = Data.num("enemies", "global_rules.player_hitbox_u", 0.3) * K.UNIT_PX
	_zone_cap_total = int(Data.num("enemies", "zones.total_enemy_zone_cap", 90))
	if LEGACY_WORLD_TG:
		_edge = Node2D.new()
		_edge.name = "Edge"
		_edge.z_as_relative = false
		_edge.z_index = EDGE_Z
		add_child(_edge)
		_edge.draw.connect(_draw_edges)
	# 위협 층(재설계 M1-B): 후처리 뒤 CanvasLayer(follow_viewport)에 예고·위험 장판·파동·판정 섬광
	for a5: String in ["fl_x", "fl_y", "fl_dx", "fl_dy", "fl_a", "fl_b"]:
		var fa: PackedFloat32Array = PackedFloat32Array()
		fa.resize(FLASH_CAP)
		set(a5, fa)
	fl_tick.resize(FLASH_CAP)
	fl_tick.fill(-100000)
	fl_shape.resize(FLASH_CAP)
	_tb = TL.new()
	_threat = TL.make_layer(self, K.THREAT_LAYER, "Telegraphs", true)   # M1 반복 2: 무당 몸 자리는 비운다(위계 무당 > 위협)
	_threat.draw.connect(_draw_threats)
	if Events.has_signal(&"omen"):
		Events.omen.connect(_on_omen_fr)      # 용의 불씨 낙하(렌더 전용, M3 반복 2 패키지 O)


func clear_all() -> void:
	gop_f = -1.0
	tg_alive.fill(0)
	z_alive.fill(0)
	o_alive.fill(0)
	tg_count = 0
	z_count = 0
	_tg_n = 0
	_z_n = 0
	fl_tick.fill(-100000)
	_fr.clear()
	_restore_slow()
	su_alive.fill(0)       # M4 지속 부채꼴
	su_count = 0


# ─── 텔레그래프 ─────────────────────────────────────────────────────────

## 예고 추가. 반환: 슬롯(-1 = 가득). owner = 적 핸들(-1 없음). 효과 매개변수는 set_act_* 로 이어서 지정.
func add_tg(shape: int, pos: Vector2, dir: Vector2, a: float, b: float, dur: float, dmg: float, owner: int, act: int = Act.HIT, follow: bool = false) -> int:
	var i: int = -1
	for k in TG_CAP:
		if tg_alive[k] == 0:
			i = k
			break
	if i < 0:
		return -1
	tg_alive[i] = 1
	tg_shape[i] = shape
	tg_act[i] = act
	tg_x[i] = pos.x
	tg_y[i] = pos.y
	var dl: float = dir.length()
	tg_dx[i] = dir.x / dl if dl > 0.0001 else 1.0
	tg_dy[i] = dir.y / dl if dl > 0.0001 else 0.0
	tg_a[i] = a
	tg_b[i] = b
	tg_t[i] = 0.0
	tg_dur[i] = maxf(dur, 0.05)
	tg_dmg[i] = dmg
	tg_p0[i] = 0.0
	tg_p1[i] = 0.0
	tg_p2[i] = 0.0
	tg_p3[i] = 0.0
	tg_kind[i] = 0
	tg_owner[i] = owner
	tg_follow[i] = 1 if follow else 0
	tg_cancel_t[i] = 0.0
	tg_cb[i] = -1
	tg_ally[i] = 0
	tg_src[i] = &""         # M4(덧붙임): 출처·틈 초기화
	tg_g0[i] = 0.0
	tg_gw[i] = 0.0
	tg_br[i] = 0.0
	tg_count += 1
	_tg_n = maxi(_tg_n, i + 1)
	return i


## 이로운 표지로 표시(렌더 전용 — 시뮬·판정 무관). 위협 층은 자홍 대신 금 점선으로 그린다(04 §2: 자홍 = 100% 피할 것).
func set_ally(i: int, on: bool = true) -> void:
	if i >= 0 and i < TG_CAP:
		tg_ally[i] = 1 if on else 0


## 방사탄: n 발, 속도 px/s, 시작 각(rad), 수명 s. 탄 피해 = add_tg 의 dmg.
func set_act_bullets(i: int, n: int, speed_px: float, ang0: float, life_s: float) -> void:
	if i < 0:
		return
	tg_p0[i] = float(n)
	tg_p1[i] = speed_px
	tg_p2[i] = ang0
	tg_p3[i] = life_s


## 장판: kind(ZKind), 반지름 px, 지속 s, 초당 피해. HIT_ZONE 이면 판정 뒤 장판.
func set_act_zone(i: int, zkind: int, r_px: float, dur_s: float, dps: float) -> void:
	if i < 0:
		return
	tg_kind[i] = zkind
	tg_p0[i] = r_px
	tg_p1[i] = dur_s
	tg_p2[i] = dps


## 파동(고리형 확산): 목표 반지름 px, 걸리는 초, 두께 px, 틈 수(30° 틈). 피해 = add_tg 의 dmg.
func set_act_wave(i: int, r1_px: float, time_s: float, thick_px: float, gaps: int) -> void:
	if i < 0:
		return
	tg_p0[i] = r1_px
	tg_p1[i] = time_s
	tg_p2[i] = thick_px
	tg_p3[i] = float(gaps)


func set_callback(i: int, key: int) -> void:
	if i >= 0:
		tg_cb[i] = key


# ─── M4 흑룡(덧붙임만 — docs/redesign/05 §7.3. 기존 함수의 서명·동작은 그대로) ─────────────────

## 피해 출처 이름(무당 take_hit source · Events.player_damaged). 빈 값이면 예전 &"enemy_attack". 지속 부채꼴도 이 이름을 쓴다.
func set_src(i: int, src: StringName) -> void:
	if i >= 0 and i < TG_CAP:
		tg_src[i] = src


## 틈(렌더·판정): 중심 각 g0(rad), 반각 gw(rad). BAND 는 틈을 비워 그리고, RAYS 는 틈 안 줄을 그리지 않는다(렌더 전용).
func set_gap(i: int, g0: float, gw: float) -> void:
	if i >= 0 and i < TG_CAP:
		tg_g0[i] = g0
		tg_gw[i] = gw


## 지속 부채꼴(Act.CONE_SUSTAIN): 예고(CONE)가 끝나면 그 부채꼴이 dur_s 동안 남아 ticks 번(같은 간격) 피해 tick_dmg.
## 첫 틱은 판정 순간이 아니라 dur_s/ticks 뒤(예고 끝 = 불길 시작). 소유자가 죽으면 끝난다.
func set_act_sustain(i: int, dur_s: float, ticks: int, tick_dmg: float) -> void:
	if i < 0:
		return
	tg_p0[i] = dur_s
	tg_p1[i] = float(maxi(1, ticks))
	tg_p2[i] = tick_dmg


## 틈 있는 고리 탄(Act.RING_BULLETS): n 발(틈 안 방향은 쏘지 않음), 속도 px/s, 시작 각 ang0, 수명 s, 틈 중심 g0·반각 gw(rad), 탄 반지름 px.
## 탄 피해 = add_tg 의 dmg. 예고는 RAYS 모양(틈 안 줄은 그리지 않음).
func set_act_ring(i: int, n: int, speed_px: float, ang0: float, life_s: float, g0: float, gw: float, r_px: float) -> void:
	if i < 0:
		return
	tg_p0[i] = float(n)
	tg_p1[i] = speed_px
	tg_p2[i] = ang0
	tg_p3[i] = life_s
	tg_g0[i] = g0
	tg_gw[i] = gw
	tg_br[i] = r_px


## 틈 있는 고리 탄을 바로 쏜다(예고 없이 — 이어지는 고리용). 반환 = 쏜 수.
func spawn_ring_bullets(c: Vector2, n: int, spd: float, ang0: float, life: float, g0: float, gw: float, r_px: float, dmg: float) -> int:
	var pool: Variant = Game.projectiles
	if not (pool is Object) or n <= 0:
		return 0
	var po: Object = pool as Object
	var m: int = 0
	for k in n:
		var a: float = ang0 + TAU * float(k) / float(n)
		if gw > 0.0 and absf(wrapf(a - g0, -PI, PI)) <= gw:
			continue
		var u: Vector2 = Vector2(cos(a), sin(a))
		po.call("spawn_enemy", c + u * 8.0, u * spd, life, r_px, dmg, &"prj_pox")
		m += 1
	return m


## 이 소유자의 장판·파동·지속 부채꼴을 바로 지운다(cancel_owner 는 예고만 지운다). 반환 = 지운 수.
func clear_owner_zones(handle: int) -> int:
	if handle < 0:
		return 0
	var n: int = 0
	for k in _z_n:
		if z_alive[k] == 1 and z_owner[k] == handle:
			_free_zone(k)
			n += 1
	for s in SU_CAP:
		if su_alive[s] == 1 and su_owner[s] == handle:
			su_alive[s] = 0
			su_count -= 1
			n += 1
	return n


## 진행 중 공격의 '활성 영역' 예고(dur < 0.2 = 고른 영역으로 그림)를 붙잡아 둔다: 크기를 바꾸고 판정 시계를 0 으로(터지지 않음).
## 흑룡 똬리(좁아지는 고리 띠)가 매 틱 부른다. 끝낼 때는 cancel(i). a·b 뜻은 add_tg 와 같다.
func hold_tg(i: int, pos: Vector2, a: float, b: float) -> void:
	if i >= 0 and i < TG_CAP and tg_alive[i] == 1 and tg_cancel_t[i] <= 0.0:
		tg_x[i] = pos.x
		tg_y[i] = pos.y
		tg_a[i] = a
		tg_b[i] = b
		tg_t[i] = 0.0


## 흑룡 처치 순간(05 §7.6 "처치 연출 중 피해원 없음"): 모든 위협 예고를 0.2초 페이드로 지우고(이로운 표지는 둔다)
## 장판·파동·지속 부채꼴을 바로 없앤다. 반환 = 지운 수.
func cancel_all_threats() -> int:
	var n: int = 0
	for k in _tg_n:
		if tg_alive[k] == 1 and tg_ally[k] == 0 and tg_cancel_t[k] <= 0.0:
			tg_cancel_t[k] = 0.2
			n += 1
	for k in _z_n:
		if z_alive[k] == 1:
			_free_zone(k)
			n += 1
	if su_count > 0:
		su_alive.fill(0)
		su_count = 0
	return n


## 공개 조회(봇·흑룡): 점 p(무당 히트박스 반지름 포함)가 예고 i 의 판정 도형 안인가. BAND 는 틈을 뺀 띠.
func point_in_tg(i: int, p: Vector2) -> bool:
	if i < 0 or i >= TG_CAP or tg_alive[i] == 0:
		return false
	return _player_inside(i, p)


## 공개 조회(흑룡 불비 자리 고르기, 재설계 M4 반복 2 심사 2 — 덧붙임): 반지름 r 원(가운데 p)이 출처가 skip_src 가 아닌 살아 있는
## 적 예고(이로운 표지·거두는 중 제외)나 지속 부채꼴과 겹치는가. 도형 판정은 _player_inside 와 같은 식에 무당 반지름 대신 r.
## P3 에서 불비 원 8–10개가 똬리 띠·돌진 길 위에 겹쳐 안전한 곳이 한눈에 안 읽혔다(m4i2_1121). 시뮬 상태만 읽는다(결정론).
func overlaps_threat(p: Vector2, r: float, skip_src: StringName) -> bool:
	var keep: float = _player_r
	_player_r = r
	var hit: bool = false
	for k in _tg_n:
		if tg_alive[k] == 1 and tg_ally[k] == 0 and tg_cancel_t[k] <= 0.0 and tg_src[k] != skip_src and _player_inside(k, p):
			hit = true
			break
	if not hit and su_count > 0:
		for s in SU_CAP:
			if su_alive[s] == 1 and _in_cone(Vector2(su_x[s], su_y[s]), Vector2(su_dx[s], su_dy[s]), su_a[s], su_b[s], p):
				hit = true
				break
	_player_r = keep
	return hit


## 공개 조회(흑룡 압박 잣대, 재설계 M5 반복 2 D — 덧붙임, 읽기만): 점 p 에서 가장 가까운 살아 있는 적 위협(예고 · 지속 부채꼴 · 해로운
## 장판·파동)까지의 거리 px. 도형 안이면 0, 없으면 INF. 이로운 표지와 거두는 중인 예고는 뺀다. 할당 없음 · 시뮬 상태만 읽는다(결정론).
func threat_dist(p: Vector2) -> float:
	var best: float = INF
	for i in _tg_n:
		if tg_alive[i] == 1 and tg_ally[i] == 0 and tg_cancel_t[i] <= 0.0:
			best = minf(best, tg_dist(i, p))
			if best <= 0.0:
				return 0.0
	if su_count > 0:
		for s in SU_CAP:
			if su_alive[s] == 1:
				best = minf(best, _cone_dist(Vector2(su_x[s], su_y[s]), Vector2(su_dx[s], su_dy[s]), su_a[s], su_b[s], p))
	for k in _z_n:
		if z_alive[k] == 0 or not _is_threat_zone(z_kind[k]):
			continue
		var d: float = p.distance_to(Vector2(z_x[k], z_y[k]))
		best = minf(best, absf(d - z_r[k]) if z_kind[k] == ZKind.WAVE else maxf(0.0, d - z_r[k]))
	return best


## 예고 i 의 도형 가장자리까지 거리 px(안이면 0). 판정 도형과 같은 식에 무당 반지름을 뺀 것.
func tg_dist(i: int, p: Vector2) -> float:
	var c: Vector2 = Vector2(tg_x[i], tg_y[i])
	var rel: Vector2 = p - c
	match tg_shape[i]:
		Shape.CONE:
			return _cone_dist(c, Vector2(tg_dx[i], tg_dy[i]), tg_a[i], tg_b[i], p)
		Shape.LINE:
			var along: float = rel.x * tg_dx[i] + rel.y * tg_dy[i]
			var side: float = absf(-rel.x * tg_dy[i] + rel.y * tg_dx[i]) - tg_b[i] * 0.5
			var over: float = maxf(maxf(-along, along - tg_a[i]), 0.0)
			return sqrt(over * over + maxf(side, 0.0) * maxf(side, 0.0))
		Shape.BAND:
			return maxf(0.0, absf(rel.length() - tg_a[i]) - tg_b[i] * 0.5)
		Shape.RAYS:
			return maxf(0.0, rel.length() - 34.0)      # 방사 예고가 다 자란 그림 길이(_th_tg RAYS)
	return maxf(0.0, rel.length() - tg_a[i])


func _cone_dist(c: Vector2, d: Vector2, ra: float, half: float, p: Vector2) -> float:
	var rel: Vector2 = p - c
	var l: float = rel.length()
	var off: float = absf(d.angle_to(rel)) - half if l > 0.5 else -1.0
	if off <= 0.0:
		return maxf(0.0, l - ra)
	if off >= PI * 0.5:
		return l
	# 가까운 쪽 옆변(길이 ra)까지
	var al: float = l * cos(off)
	if al <= ra:
		return l * sin(off)
	return sqrt(ra * ra + l * l - 2.0 * ra * l * cos(off))


## --autotest 기록 전용(시뮬 무관): 예고가 터지는 순간마다 부른다(i, 무당 자리). 비어 있으면 아무 일 없음.
var stat_fire_cb: Callable = Callable()


## 공개 조회: 지금 남은 지속 부채꼴 i(0..SU_CAP-1)가 점 p 를 덮는가(봇 회피용).
func point_in_sustain(s: int, p: Vector2) -> bool:
	if s < 0 or s >= SU_CAP or su_alive[s] == 0:
		return false
	return _in_cone(Vector2(su_x[s], su_y[s]), Vector2(su_dx[s], su_dy[s]), su_a[s], su_b[s], p)


func _in_cone(c: Vector2, d: Vector2, ra: float, half: float, p: Vector2) -> bool:
	var dx: float = p.x - c.x
	var dy: float = p.y - c.y
	var dd: float = sqrt(dx * dx + dy * dy)
	if dd > ra + _player_r:
		return false
	if dd < _player_r * 2.0:
		return true
	return (dx * d.x + dy * d.y) / dd >= cos(half)


func _sustain_add(i: int) -> void:
	for s in SU_CAP:
		if su_alive[s] == 0:
			su_alive[s] = 1
			su_x[s] = tg_x[i]
			su_y[s] = tg_y[i]
			su_dx[s] = tg_dx[i]
			su_dy[s] = tg_dy[i]
			su_a[s] = tg_a[i]
			su_b[s] = tg_b[i]
			su_t[s] = 0.0
			su_dur[s] = maxf(tg_p0[i], 0.05)
			su_ticks[s] = maxi(1, int(tg_p1[i]))
			su_dmg[s] = tg_p2[i]
			su_done[s] = 0
			su_owner[s] = tg_owner[i]
			su_src[s] = tg_src[i] if tg_src[i] != &"" else &"enemy_attack"
			su_count += 1
			return


func _sustain_step(dt: float, pp: Vector2) -> void:
	if su_count <= 0:
		return
	for s in SU_CAP:
		if su_alive[s] == 0:
			continue
		var ow: int = su_owner[s]
		if ow >= 0 and em != null:
			var sl: int = em.slot_of(ow)
			if sl < 0 or not em.is_alive(sl):
				su_alive[s] = 0
				su_count -= 1
				continue
		su_t[s] += dt
		var step: float = su_dur[s] / float(su_ticks[s])
		while su_done[s] < su_ticks[s] and su_t[s] >= step * float(su_done[s] + 1) - 0.0001:
			su_done[s] += 1
			if Game.player != null and su_dmg[s] > 0.0 and _in_cone(Vector2(su_x[s], su_y[s]), Vector2(su_dx[s], su_dy[s]), su_a[s], su_b[s], pp):
				Game.player.call("take_hit", su_dmg[s], su_src[s])
		if su_t[s] >= su_dur[s]:
			su_alive[s] = 0
			su_count -= 1


## 위협 층: 지속 부채꼴(불길) — 영역 THREAT_MID + 안쪽 THREAT_HI 일렁임 + 테두리. 연출 틱으로 일렁인다(렌더 전용).
func _th_sustain(b: TL, s: int, tick: int) -> void:
	var c: Vector2 = Vector2(su_x[s], su_y[s])
	var a0: float = atan2(su_dy[s], su_dx[s])
	var half: float = su_b[s]
	var ra: float = su_a[s]
	var left: float = clampf(1.0 - su_t[s] / su_dur[s], 0.0, 1.0)
	var fl: float = 0.5 + 0.5 * sin(float(tick) * 0.9)
	b.fill_sector(c, ra, a0 - half, a0 + half, Color(TH_MID, 0.30 + 0.08 * fl))
	b.fill_sector(c, ra * (0.55 + 0.25 * fl), a0 - half * 0.7, a0 + half * 0.7, Color(TH_HI, 0.30))
	b.arc(c, ra + 1.0, a0 - half, a0 + half, TH_DARK)
	b.arc(c, ra, a0 - half, a0 + half, TH if left > 0.15 else TH_HI)
	b.line(c, c + Vector2(cos(a0 - half), sin(a0 - half)) * ra, TH)
	b.line(c, c + Vector2(cos(a0 + half), sin(a0 + half)) * ra, TH)


## 위협 층: 고리 띠(BAND, 똬리 예고) — 틈(tg_g0 ± tg_gw)을 비운다.
func _th_band(b: TL, i: int, c: Vector2, p: float, c_base: Color, c_sw: Color, c_edge: Color, c_out: Color) -> void:
	var r: float = tg_a[i]
	var hw: float = maxf(tg_b[i] * 0.5, 2.0)
	var a0: float = tg_g0[i] + tg_gw[i]
	var a1: float = tg_g0[i] + TAU - tg_gw[i]
	b.fill_band(c, r - hw, r + hw, a0, a1, c_base)
	b.fill_band(c, r - hw * p, r + hw * p, a0, a1, c_sw)
	b.arc(c, r + hw + 1.0, a0, a1, c_out)
	b.arc(c, r - hw - 1.0, a0, a1, c_out)
	b.arc(c, r + hw, a0, a1, c_edge)
	b.arc(c, r - hw, a0, a1, c_edge)
	# 틈 양 끝 가로선(프레임마다 새 배열을 만들지 않게 두 번 펼쳐 씀 — M4 반복 2 리뷰)
	var u0: Vector2 = Vector2(cos(a0), sin(a0))
	var u1: Vector2 = Vector2(cos(a1), sin(a1))
	b.line(c + u0 * (r - hw), c + u0 * (r + hw), c_edge)
	b.line(c + u1 * (r - hw), c + u1 * (r + hw), c_edge)


func tg_progress(i: int) -> float:
	if i < 0 or i >= TG_CAP or tg_alive[i] == 0:
		return 1.0
	return clampf(tg_t[i] / tg_dur[i], 0.0, 1.0)


func tg_active(i: int) -> bool:
	return i >= 0 and i < TG_CAP and tg_alive[i] == 1 and tg_cancel_t[i] <= 0.0


## 소유 적의 예고를 모두 취소(0.2초 페이드, 효과 없음).
func cancel_owner(handle: int) -> void:
	if handle < 0:
		return
	for k in _tg_n:
		if tg_alive[k] == 1 and tg_owner[k] == handle and tg_cancel_t[k] <= 0.0:
			tg_cancel_t[k] = 0.2


func cancel(i: int) -> void:
	if i >= 0 and i < TG_CAP and tg_alive[i] == 1:
		tg_cancel_t[i] = 0.2


## 재설계 M4 반복 2 B(덧붙임, 흑룡 몰아 맞기 상한): 주인(handle)·출처(src)가 같고 판정까지 남은 시간이 after 초보다 긴 예고만
## 0.2초 페이드로 거둔다(after 안에 터질 것은 무적 시간이라 해가 없고, 한 파가 반은 터지고 반은 사라지는 그림을 막는다). 반환 = 거둔 수.
func cancel_src(handle: int, src: StringName, after: float) -> int:
	var n: int = 0
	if handle < 0 or src == &"":
		return 0
	for k in _tg_n:
		if tg_alive[k] == 1 and tg_owner[k] == handle and tg_cancel_t[k] <= 0.0 and tg_src[k] == src and tg_dur[k] - tg_t[k] > after:
			tg_cancel_t[k] = 0.2
			n += 1
	return n


## 같은 슬롯을 다시 겨냥(도깨비 뚝딱 3연타).
func move_tg(i: int, pos: Vector2, dir: Vector2 = Vector2.ZERO) -> void:
	if i < 0 or i >= TG_CAP or tg_alive[i] == 0:
		return
	tg_x[i] = pos.x
	tg_y[i] = pos.y
	if dir.length_squared() > 0.0001:
		var d: Vector2 = dir.normalized()
		tg_dx[i] = d.x
		tg_dy[i] = d.y


# ─── 장판 ──────────────────────────────────────────────────────────────

func add_zone(zkind: int, pos: Vector2, r_px: float, dur_s: float, dps: float, owner: int = -1, slow: float = 0.0) -> int:
	if z_count >= _zone_cap_total:
		_evict_oldest_zone()
	var i: int = -1
	for k in Z_CAP:
		if z_alive[k] == 0:
			i = k
			break
	if i < 0:
		return -1
	z_alive[i] = 1
	z_kind[i] = zkind
	z_x[i] = pos.x
	z_y[i] = pos.y
	z_r[i] = r_px
	z_r1[i] = r_px
	z_w[i] = 0.0
	z_t[i] = dur_s
	z_dur[i] = dur_s
	z_dps[i] = dps
	z_slow[i] = slow
	z_gap[i] = 0.0
	z_gaps[i] = 0
	z_hit[i] = 0
	z_owner[i] = owner
	z_born[i] = Game.game_tick
	z_count += 1
	_z_n = maxi(_z_n, i + 1)
	return i


func zones_of(owner: int, zkind: int = -1) -> int:
	var n: int = 0
	for k in _z_n:
		if z_alive[k] == 1 and z_owner[k] == owner and (zkind < 0 or z_kind[k] == zkind):
			n += 1
	return n


func zone_count_kind(zkind: int) -> int:
	var n: int = 0
	for k in _z_n:
		if z_alive[k] == 1 and z_kind[k] == zkind:
			n += 1
	return n


## 소유자 장판을 다른 종류로(물귀신 퇴치 → 검은 물, 해원 → 맑은 물) 또는 제거(to_kind < 0).
func convert_owner_zones(owner: int, to_kind: int, r_px: float = -1.0, add_s: float = 0.0, slow: float = 0.0, dps: float = 0.0) -> void:
	for k in _z_n:
		if z_alive[k] == 1 and z_owner[k] == owner:
			if to_kind < 0:
				_free_zone(k)
				continue
			z_kind[k] = to_kind
			if r_px > 0.0:
				z_r[k] = r_px
				z_r1[k] = r_px
			z_t[k] += add_s
			z_dur[k] = maxf(z_dur[k], z_t[k])
			z_slow[k] = slow
			z_dps[k] = dps
			z_owner[k] = -1


func _free_zone(k: int) -> void:
	if z_alive[k] == 1:
		z_alive[k] = 0
		z_count -= 1


func _evict_oldest_zone() -> void:
	var best: int = -1
	var bt: int = 1 << 30
	for k in _z_n:
		if z_alive[k] == 1 and z_kind[k] != ZKind.WAVE and z_born[k] < bt:
			bt = z_born[k]
			best = k
	if best >= 0:
		_free_zone(best)


# ─── 보스 오브젝트 ─────────────────────────────────────────────────────

func add_obj(okind: int, pos: Vector2, r_px: float, label: int = 0) -> int:
	for k in OBJ_CAP:
		if o_alive[k] == 0:
			o_alive[k] = 1
			o_kind[k] = okind
			o_x[k] = pos.x
			o_y[k] = pos.y
			o_r[k] = r_px
			o_v[k] = 0.0
			o_lx[k] = pos.x
			o_ly[k] = pos.y
			o_born[k] = Game.game_tick
			o_label[k] = label
			return k
	return -1


func free_obj(k: int) -> void:
	if k >= 0 and k < OBJ_CAP:
		o_alive[k] = 0


# ─── 틱(시뮬) ──────────────────────────────────────────────────────────

func sim_step(dt: float) -> void:
	_t_now = Game.time_sec()
	var pl: Node2D = Game.player
	var pp: Vector2 = pl.global_position if pl != null else Vector2(1.0e9, 1.0e9)
	# 텔레그래프
	var hi: int = 0
	for i in _tg_n:
		if tg_alive[i] == 0:
			continue
		hi = i + 1
		if tg_cancel_t[i] > 0.0:
			tg_cancel_t[i] -= dt
			if tg_cancel_t[i] <= 0.0:
				_free_tg(i)
			continue
		var ow: int = tg_owner[i]
		if ow >= 0 and em != null:
			var s: int = em.slot_of(ow)
			if s < 0 or not em.is_alive(s):
				tg_cancel_t[i] = 0.2
				continue
			if tg_follow[i] == 1:
				tg_x[i] = em.px[s]
				tg_y[i] = em.py[s]
		tg_t[i] += dt
		if tg_t[i] >= tg_dur[i]:
			_fire(i, pp)
			_free_tg(i)
	_tg_n = hi
	_sustain_step(dt, pp)    # M4 지속 부채꼴(덧붙임)
	# 장판·파동
	_zone_tick_acc += dt
	var dmg_tick: bool = false
	if _zone_tick_acc >= 0.5:
		_zone_tick_acc -= 0.5
		dmg_tick = true
	var slow: float = 0.0
	var regen: float = 0.0
	var hit_dmg: float = 0.0
	var hit_src: StringName = &""
	var zhi: int = 0
	for k in _z_n:
		if z_alive[k] == 0:
			continue
		zhi = k + 1
		z_t[k] -= dt
		if z_t[k] <= 0.0:
			_free_zone(k)
			continue
		var dx: float = pp.x - z_x[k]
		var dy: float = pp.y - z_y[k]
		var d2: float = dx * dx + dy * dy
		if z_kind[k] == ZKind.WAVE:
			var prog: float = 1.0 - z_t[k] / maxf(z_dur[k], 0.01)
			z_r[k] = lerpf(z_w[k], z_r1[k], prog)
			if z_hit[k] == 0:
				var d: float = sqrt(d2)
				var half: float = 6.0
				if absf(d - z_r[k]) <= half + _player_r * 0.5 and not _in_gap(k, atan2(dy, dx)):
					z_hit[k] = 1
					hit_dmg = maxf(hit_dmg, z_dps[k])
					hit_src = &"enemy_wave"
			continue
		var rr: float = z_r[k] + _player_r * 0.5
		if d2 > rr * rr:
			continue
		match z_kind[k]:
			ZKind.MUL_CLEAR, ZKind.DANBI:
				regen = maxf(regen, z_dps[k])
			_:
				slow = maxf(slow, z_slow[k])
				if dmg_tick and z_dps[k] > 0.0:
					hit_dmg = maxf(hit_dmg, z_dps[k] * 0.5)
					hit_src = &"enemy_zone"
	_z_n = zhi
	if pl != null:
		if hit_dmg > 0.0 and pl.has_method("take_hit"):
			pl.call("take_hit", hit_dmg, hit_src)
		if regen > 0.0 and dmg_tick:
			var ph: Variant = pl.get("hit")
			if ph is Object and (ph as Object).has_method("heal") and Game.hp < Game.hp_max:
				(ph as Object).call("heal", regen * 0.5)
		_apply_slow(pl, slow)


func _in_gap(k: int, ang: float) -> bool:
	var n: int = z_gaps[k]
	if n <= 0:
		return false
	var step: float = TAU / float(n)
	var half_gap: float = deg_to_rad(15.0)
	var rel: float = fposmod(ang - z_gap[k], step)
	return rel < half_gap or rel > step - half_gap


func _apply_slow(pl: Node2D, slow: float) -> void:
	if slow > 0.0:
		pl.set("speed_mult_ext", clampf(1.0 - slow, 0.4, 1.0))   # E4: 감속 상한 −60%
		_slow_applied = true
	elif _slow_applied:
		_restore_slow()


func _restore_slow() -> void:
	if _slow_applied and Game.player != null:
		Game.player.set("speed_mult_ext", 1.0)
	_slow_applied = false


func _free_tg(i: int) -> void:
	if tg_alive[i] == 1:
		tg_alive[i] = 0
		tg_count -= 1


## 예고 끝: 효과 실행.
func _fire(i: int, pp: Vector2) -> void:
	var act: int = tg_act[i]
	var c: Vector2 = Vector2(tg_x[i], tg_y[i])
	_flash_push(i)
	if stat_fire_cb.is_valid():
		stat_fire_cb.call(i, pp)          # 기록 전용(M5 반복 2 D, 흑룡 압박 잣대)
	if act == Act.HIT or act == Act.HIT_ZONE:
		if tg_dmg[i] > 0.0 and _player_inside(i, pp) and Game.player != null:
			Game.player.call("take_hit", tg_dmg[i], &"enemy_attack" if tg_src[i] == &"" else tg_src[i])   # M4: 출처 이름(set_src)
	if act == Act.BULLETS:
		_spawn_bullets(c, int(tg_p0[i]), tg_p1[i], tg_p2[i], tg_p3[i], tg_dmg[i])
	if act == Act.CONE_SUSTAIN:   # M4 흑룡 불 숨결(덧붙임)
		_sustain_add(i)
	if act == Act.RING_BULLETS:   # M4 흑룡 여의주 탄막(덧붙임)
		spawn_ring_bullets(c, int(tg_p0[i]), tg_p1[i], tg_p2[i], tg_p3[i], tg_g0[i], tg_gw[i], tg_br[i], tg_dmg[i])
	if act == Act.ZONE or act == Act.HIT_ZONE:
		var zk: int = tg_kind[i]
		var slow: float = 0.0
		if zk == ZKind.MUL:
			slow = Data.num("enemies", "zones.obj_mul_ungdeongi.player_slow_pct", 25.0) / 100.0
		add_zone(zk, c, tg_p0[i], tg_p1[i], tg_p2[i], tg_owner[i], slow)
	if act == Act.WAVE:
		var z: int = add_zone(ZKind.WAVE, c, tg_a[i], tg_p1[i], tg_dmg[i], tg_owner[i])
		if z >= 0:
			z_w[z] = tg_a[i]
			z_r1[z] = tg_p0[i]
			z_gaps[z] = int(tg_p3[i])
			z_gap[z] = Rng.range_s(&"ai", 0.0, TAU)
	if tg_cb[i] >= 0 and em != null:
		var bigs: Variant = em.get("bigs")
		if bigs is Object:
			(bigs as Object).call("on_tg", tg_cb[i], i, c)
	if em != null:
		em.call("on_telegraph_fired", tg_owner[i], tg_shape[i], c)


func _spawn_bullets(c: Vector2, n: int, spd: float, ang0: float, life: float, dmg: float) -> void:
	var pool: Variant = Game.projectiles
	if not (pool is Object) or n <= 0:
		return
	var po: Object = pool as Object
	var r: float = Data.num("enemies", "projectiles.prj_wonhon_tan.radius_u", 0.18) * K.UNIT_PX
	for k in n:
		var a: float = ang0 + TAU * float(k) / float(n)
		var v: Vector2 = Vector2(cos(a), sin(a)) * spd
		po.call("spawn_enemy", c + v.normalized() * 6.0, v, life, r, dmg, &"prj_pox")


## 판정: 플레이어 원(히트박스)과 도형.
func _player_inside(i: int, pp: Vector2) -> bool:
	var cx: float = tg_x[i]
	var cy: float = tg_y[i]
	var dx: float = pp.x - cx
	var dy: float = pp.y - cy
	match tg_shape[i]:
		Shape.CIRCLE, Shape.RING:
			var rr: float = tg_a[i] + _player_r
			return dx * dx + dy * dy <= rr * rr
		Shape.CONE:
			var d: float = sqrt(dx * dx + dy * dy)
			if d > tg_a[i] + _player_r:
				return false
			if d < _player_r * 2.0:
				return true
			var cosv: float = (dx * tg_dx[i] + dy * tg_dy[i]) / d
			return cosv >= cos(tg_b[i])
		Shape.LINE:
			var along: float = dx * tg_dx[i] + dy * tg_dy[i]
			var side: float = absf(-dx * tg_dy[i] + dy * tg_dx[i])
			return along >= -_player_r and along <= tg_a[i] + _player_r and side <= tg_b[i] * 0.5 + _player_r
		Shape.BAND:   # M4(덧붙임): 고리 띠, 틈 제외
			var dd: float = sqrt(dx * dx + dy * dy)
			if absf(dd - tg_a[i]) > tg_b[i] * 0.5 + _player_r:
				return false
			return tg_gw[i] <= 0.0 or absf(wrapf(atan2(dy, dx) - tg_g0[i], -PI, PI)) > tg_gw[i]
	return false


## 근접 판정을 다른 지점(돌진 끝 등)에서 즉시: 원.
func hit_circle_now(c: Vector2, r: float, dmg: float, src: StringName = &"enemy_attack") -> bool:
	var pl: Node2D = Game.player
	if pl == null:
		return false
	var d: Vector2 = pl.global_position - c
	var rr: float = r + _player_r
	if d.length_squared() <= rr * rr:
		pl.call("take_hit", dmg, src)
		return true
	return false


# ─── 그리기 ────────────────────────────────────────────────────────────

func _process(_delta: float) -> void:
	if not _fr.is_empty():
		_fr_step()
	var tick: int = Game.anim_tick_cur
	var wb: bool = z_count > 0 or o_alive.has(1) or (LEGACY_WORLD_TG and tg_count > 0)
	if (wb and tick != _w_tick) or (not wb and _w_drew):
		queue_redraw()
		_w_tick = tick
		_w_drew = wb
	if _edge != null:
		_edge.queue_redraw()
	if _threat != null:
		var tb: bool = tg_count > 0 or z_count > 0 or su_count > 0 or absi(tick - _fl_last) <= FLASH_TICKS   # M4: + 지속 부채꼴
		if (tb and tick != _th_tick) or (not tb and _th_drew):
			_threat.queue_redraw()
			_th_tick = tick
			_th_drew = tb
		elif tb and _tb != null:
			_tb.sync_hole(_threat)


## 월드 바닥 층(z −1): 위협이 아닌 것만 — 아군 장판(맑은 물·단비) · 살 덩어리 · 고 매듭.
## 예고·위험 장판·파동은 위협 층(_draw_threats)에서. LEGACY_WORLD_TG 면 예전처럼 여기서도 그린다.
func _draw() -> void:
	var tick: int = Game.anim_tick_cur
	_calc_view()                # 재설계 M4 반복 2 B(성능, 렌더 전용): 화면 밖 장판·덩어리·매듭은 건너뛴다(위협 층과 같은 화면 사각형)
	# 장판(바닥) 먼저 — 점선·해칭 1px 선은 모아서 한 번에(다른 도형 앞에서 끊어 그리기 순서 그대로)
	_wl_on = true
	for k in _z_n:
		if z_alive[k] == 0:
			continue
		if not LEGACY_WORLD_TG and _is_threat_zone(z_kind[k]):
			continue
		if not _on_view(Vector2(z_x[k], z_y[k]), z_r[k] + 12.0):
			continue
		_draw_zone(k, tick)
	_wl_flush()
	_wl_on = false
	for k2 in OBJ_CAP:
		if o_alive[k2] == 1 and o_kind[k2] == OKind.LUMP and _on_view(Vector2(o_x[k2], o_y[k2]), o_r[k2] + 32.0):
			_draw_lump(k2, tick)
	for i in _tg_n:
		if tg_alive[i] == 0 or not LEGACY_WORLD_TG:
			continue
		_draw_tg(i, tick)
	for k3 in OBJ_CAP:
		if o_alive[k3] == 1 and o_kind[k3] != OKind.LUMP:
			if o_kind[k3] == OKind.KNOT:
				_draw_knot(k3, tick)
			# 대접 게이지(GAUGE)는 오버레이(적 위, z 4)에서 그린다 — draw_overlay


func _p(v: Vector2) -> Vector2:
	return Vector2(floorf(v.x + 0.5) + 0.5, floorf(v.y + 0.5) + 0.5)


# 재설계 M3 P(성능, 그림 불변): 바닥 층 장판의 점선·해칭 1px 선(맑은 물 테 한 바퀴 = draw_line ~100번)을 모아
# draw_multiline_colors 한 번으로. 같은 끝점·같은 얇은 선이라 픽셀이 같고, 채움·호를 그리기 전에 비워 순서도 같다.
var _wl_on: bool = false
var _wl_pts: PackedVector2Array = PackedVector2Array()
var _wl_cols: PackedColorArray = PackedColorArray()


func _wl_line(a: Vector2, b: Vector2, col: Color) -> void:
	if _wl_on:
		_wl_pts.append(a)
		_wl_pts.append(b)
		_wl_cols.append(col)
	else:
		draw_line(a, b, col, -1.0)


func _wl_flush() -> void:
	if _wl_pts.size() >= 2:
		draw_multiline_colors(_wl_pts, _wl_cols, -1.0)
	_wl_pts.clear()
	_wl_cols.clear()


## 점선 원(정수 픽셀 근사): dash/gap px.
## 재설계 M3 P(성능): 9:00 무렵 단비 장판이 10~20개 깔리면 점선 테 두 바퀴 × 장판 수(선분 1000개+)를 GDScript 삼각함수·반올림으로
## 매 틱 다시 셌다(world _draw 1~1.7ms). 이제 단위 점선 표(분할 수·점선 비율마다 한 번)를 Transform2D 로 회전·확대·이동하고
## (네이티브 배열 연산), 1.5·2^23 을 더하는 float32 저장으로 정수 반올림 → 빼고 +0.5(픽셀 중심). 끝점 = 예전 _p(c + (cos, sin)·r)
## 과 같은 정수 픽셀(float32 계산 순서 차이로 .5 경계에 1e-5px 안으로 붙은 끝점만 드물게 1px 갈릴 수 있다 — 눈으로 구별 불가).
const _RND_OFF: float = 12582912.0          # 1.5·2^23: [2^23, 2^24) 의 float32 간격 = 1 → 더하며 정수로 반올림(±4194304px 안)
var _t_rnd_on: Transform2D = Transform2D(0.0, Vector2(_RND_OFF, _RND_OFF))
var _t_rnd_off: Transform2D = Transform2D(0.0, Vector2(-_RND_OFF, -_RND_OFF))
var _t_half: Transform2D = Transform2D(0.0, Vector2(0.5, 0.5))
var _dash_units: Dictionary = {}            # Vector3(n, dash, gap) → 단위원 점선 끝점 쌍(2n개)


func _dash_unit(n: int, dash: float, gap: float) -> PackedVector2Array:
	var key: Vector3 = Vector3(float(n), dash, gap)
	var u: Variant = _dash_units.get(key)
	if u != null:
		return u
	var arr: PackedVector2Array = PackedVector2Array()
	arr.resize(n * 2)
	var step: float = TAU / float(n)
	var da: float = step * dash / (dash + gap)
	for k in n:
		var a0: float = step * float(k)
		arr[k * 2] = Vector2(cos(a0), sin(a0))
		arr[k * 2 + 1] = Vector2(cos(a0 + da), sin(a0 + da))
	_dash_units[key] = arr
	return arr


func _dash_circle(c: Vector2, r: float, col: Color, dash: float = 4.0, gap: float = 3.0, phase: float = 0.0) -> void:
	if r < 2.0:
		return
	var circ: float = TAU * r
	var n: int = maxi(6, int(circ / (dash + gap)))
	var pts: PackedVector2Array = _t_half * (_t_rnd_off * (_t_rnd_on * (Transform2D(phase, Vector2(r, r), 0.0, c) * _dash_unit(n, dash, gap))))
	if _wl_on:
		_wl_pts.append_array(pts)
		var cs: PackedColorArray = PackedColorArray()
		cs.resize(n)
		cs.fill(col)
		_wl_cols.append_array(cs)
	else:
		draw_multiline(pts, col, -1.0)


func _circle(c: Vector2, r: float, col: Color) -> void:
	if r < 1.0:
		return
	_wl_flush()
	draw_arc(_p(c), r, 0.0, TAU, maxi(12, int(r * 0.8)), col, -1.0, false)


## 해칭(대각선, 단색): 원 안 현(chord). spacing px.
func _hatch_circle(c: Vector2, r: float, col: Color, spacing: float, phase: float = 0.0) -> void:
	var s: float = -r * 1.42 + fposmod(phase, spacing)
	while s < r * 1.42:
		# 직선 x + y = s 와 원 교점(중심 기준): t = s/√2 기준 반 현 길이
		var dd: float = s / 1.41421
		if absf(dd) < r:
			var h: float = sqrt(r * r - dd * dd)
			var base: Vector2 = c + Vector2(s * 0.5, s * 0.5)
			var dir: Vector2 = Vector2(0.70711, -0.70711) * h
			_wl_line(_p(base - dir), _p(base + dir), col)
		s += spacing


func _draw_tg(i: int, tick: int) -> void:
	var c: Vector2 = Vector2(tg_x[i], tg_y[i])
	var p: float = clampf(tg_t[i] / tg_dur[i], 0.0, 1.0)
	var cancel: bool = tg_cancel_t[i] > 0.0
	if cancel and (tick & 2) == 0:
		return                                  # 취소 페이드 = 2틱 간격 점멸(반투명 없음)
	var col: Color = C_CH_DK if cancel else C_CH
	var hot: bool = p > 0.72 and not cancel
	var blink: bool = hot and ((tick / 3) & 1) == 0
	var d: Vector2 = Vector2(tg_dx[i], tg_dy[i])
	match tg_shape[i]:
		Shape.CIRCLE, Shape.RING:
			var r: float = tg_a[i]
			_circle(c, r + 1.0, C_HK)
			_dash_circle(c, r, col, 4.0, 3.0, float(tick) * 0.01)
			# 수축 고리: r+14 → r (4단계 정수 단계로 끊는다 — 13 "4프레임 수축")
			var stage: float = floorf(p * 4.0) / 4.0
			var rr: float = r + 14.0 * (1.0 - stage)
			if not cancel:
				_circle(c, rr, C_CH_HI if hot else C_CH)
			if blink:
				_hatch_circle(c, r - 2.0, C_CH_DK, 5.0, float(tick))
		Shape.CONE:
			var half: float = tg_b[i]
			var ra: float = tg_a[i]
			var a0: float = atan2(d.y, d.x)
			var e1: Vector2 = c + Vector2(cos(a0 - half), sin(a0 - half)) * ra
			var e2: Vector2 = c + Vector2(cos(a0 + half), sin(a0 + half)) * ra
			draw_line(_p(c), _p(e1), C_HK, -1.0)
			draw_line(_p(c), _p(e2), C_HK, -1.0)
			draw_line(_p(c + Vector2(0, -1)), _p(e1 + Vector2(0, -1)), col, -1.0)
			draw_line(_p(c + Vector2(0, -1)), _p(e2 + Vector2(0, -1)), col, -1.0)
			draw_arc(_p(c), ra, a0 - half, a0 + half, maxi(8, int(ra * half * 0.5)), col, -1.0, false)
			var stage2: float = floorf(p * 4.0) / 4.0
			draw_arc(_p(c), maxf(4.0, ra * stage2), a0 - half, a0 + half, maxi(6, int(ra * half * 0.4)), C_CH_HI if hot else C_CH_DK, -1.0, false)
			if blink:
				var rr2: float = ra * 0.5
				draw_arc(_p(c), rr2, a0 - half, a0 + half, 8, C_CH_DK, -1.0, false)
		Shape.LINE:
			var ln: float = tg_a[i]
			var w: float = tg_b[i] * 0.5
			var side: Vector2 = Vector2(-d.y, d.x) * w
			var p0: Vector2 = c + side
			var p1: Vector2 = c + side + d * ln
			var p2: Vector2 = c - side + d * ln
			var p3: Vector2 = c - side
			draw_dashed_line(_p(p0), _p(p1), col, -1.0, 4.0, false)
			draw_dashed_line(_p(p3), _p(p2), col, -1.0, 4.0, false)
			draw_line(_p(p1), _p(p2), col, -1.0)
			var stage3: float = floorf(p * 4.0) / 4.0
			draw_line(_p(c), _p(c + d * ln * stage3), C_CH_HI if hot else C_CH, -1.0)
			draw_line(_p(c + Vector2(0, 1)), _p(c + d * ln * stage3 + Vector2(0, 1)), C_HK, -1.0)
			if blink:
				draw_line(_p(p0 + d * 2.0), _p(p3 + d * 2.0), C_CH_DK, -1.0)
		Shape.RAYS:
			# 탄 예고: 발사 방향마다 짧은 점선(길이 p 비례) + 끝 점(흑 코어 · 청 림)
			var n: int = int(tg_p0[i])
			var a00: float = tg_p2[i]
			var len0: float = 10.0 + 22.0 * (floorf(p * 4.0) / 4.0)
			for k in n:
				var aa: float = a00 + TAU * float(k) / float(maxi(n, 1))
				var u: Vector2 = Vector2(cos(aa), sin(aa))
				var s0: Vector2 = c + u * 8.0
				draw_dashed_line(_p(s0), _p(s0 + u * len0), col, -1.0, 2.0, false)
				var tip: Vector2 = _p(s0 + u * len0)
				draw_rect(Rect2(tip - Vector2(1.5, 1.5), Vector2(3, 3)), C_CH if not blink else C_CH_HI)
				draw_rect(Rect2(tip - Vector2(0.5, 0.5), Vector2(1, 1)), C_HK)
		Shape.MARK:
			var r2: float = tg_a[i]
			var stage4: float = floorf(p * 4.0) / 4.0
			_dash_circle(c, r2, col, 2.0, 2.0)
			draw_line(_p(c + Vector2(-3, -3)), _p(c + Vector2(3, 3)), C_HK, -1.0)
			draw_line(_p(c + Vector2(-3, 3)), _p(c + Vector2(3, -3)), C_HK, -1.0)
			_circle(c, r2 * (1.0 - stage4) + 2.0, C_CH_DK)


## 위험 층(Edge z8) draw 신호: 예고 테두리 + 파동 고리. 채움은 그리지 않는다(바닥 z −1 에 이미 있음).
## 선분을 색별로 모아 색마다 draw_multiline 한 번 → 예고가 많아도 묶음(draw call)이 색 수(≤4)만큼만 는다.
var _eseg: Dictionary = {}          # Color -> PackedVector2Array(선분 쌍)


func _draw_edges() -> void:
	var tick: int = Game.anim_tick_cur
	for key: Variant in _eseg:
		(_eseg[key] as PackedVector2Array).clear()
	for i in _tg_n:
		if tg_alive[i] == 0 or tg_cancel_t[i] > 0.0:
			continue
		_edge_tg(i, tick)
	for k in _z_n:
		if z_alive[k] == 0 or z_kind[k] != ZKind.WAVE:
			continue
		if z_hit[k] != 0 and (tick & 1) != 0:
			continue
		var c: Vector2 = Vector2(z_x[k], z_y[k])
		var r: float = z_r[k]
		var n: int = z_gaps[k]
		if n <= 0:
			_e_arc(c, r + 1.0, 0.0, TAU, maxi(16, int(r)), C_HK)
			_e_arc(c, r, 0.0, TAU, maxi(16, int(r)), C_CH)
		else:
			var step: float = TAU / float(n)
			var hg: float = deg_to_rad(15.0)
			for g in n:
				var a0: float = z_gap[k] + step * float(g) + hg
				var a1: float = z_gap[k] + step * float(g + 1) - hg
				_e_arc(c, r + 1.0, a0, a1, 12, C_HK)
				_e_arc(c, r, a0, a1, 12, C_CH)
	# 받침(먹·흑) 먼저, 청 나중
	for col: Color in [C_HK, C_MK, C_CH, C_CH_HI]:
		var arr: Variant = _eseg.get(col)
		if arr != null and (arr as PackedVector2Array).size() >= 2:
			_edge.draw_multiline(arr, col, -1.0)


func _e_line(a: Vector2, b: Vector2, col: Color) -> void:
	var arr: Variant = _eseg.get(col)
	if arr == null:
		arr = PackedVector2Array()
		_eseg[col] = arr
	(arr as PackedVector2Array).append(_p(a))
	(arr as PackedVector2Array).append(_p(b))


func _e_arc(c: Vector2, r: float, a0: float, a1: float, n: int, col: Color) -> void:
	if r < 1.0:
		return
	var cc: Vector2 = Vector2(floorf(c.x + 0.5), floorf(c.y + 0.5))
	var prev: Vector2 = cc + Vector2(cos(a0), sin(a0)) * r
	for k in range(1, n + 1):
		var a: float = lerpf(a0, a1, float(k) / float(n))
		var q: Vector2 = cc + Vector2(cos(a), sin(a)) * r
		_e_line(prev, q, col)
		prev = q


func _e_dash_line(a: Vector2, b: Vector2, col: Color, dash: float) -> void:
	var v: Vector2 = b - a
	var ln: float = v.length()
	if ln < 0.5:
		return
	var u: Vector2 = v / ln
	var t: float = 0.0
	while t < ln:
		_e_line(a + u * t, a + u * minf(t + dash, ln), col)
		t += dash * 2.0


## 예고 하나의 테두리(z8). 평소 = 먹 받침 + 청 1px. 마지막 0.3초 = 2px, 3틱마다 청 #2a5caa ↔ 먹.
func _edge_tg(i: int, tick: int) -> void:
	var c: Vector2 = Vector2(tg_x[i], tg_y[i])
	var p: float = clampf(tg_t[i] / tg_dur[i], 0.0, 1.0)
	var late: bool = tg_dur[i] - tg_t[i] <= EDGE_LATE_S
	var col: Color = C_CH
	var back: Color = C_HK
	if late:
		var on: bool = ((tick / 3) & 1) == 0
		col = C_CH if on else C_MK
		back = C_MK if on else C_CH
	var d: Vector2 = Vector2(tg_dx[i], tg_dy[i])
	match tg_shape[i]:
		Shape.CIRCLE, Shape.RING:
			var r: float = tg_a[i]
			var seg: int = maxi(12, int(r * 0.8))
			_e_arc(c, r + 1.0, 0.0, TAU, seg, back)
			if late:
				_e_arc(c, r, 0.0, TAU, seg, col)
				_e_arc(c, r - 1.0, 0.0, TAU, seg, col)
			else:
				_edge_dash_circle(c, r, col, 4.0, 3.0, float(tick) * 0.01)
				var stage: float = floorf(p * 4.0) / 4.0
				var rr: float = r + 14.0 * (1.0 - stage)
				_e_arc(c, rr, 0.0, TAU, maxi(12, int(rr * 0.8)), C_CH_HI if p > 0.72 else C_CH)
		Shape.CONE:
			var half: float = tg_b[i]
			var ra: float = tg_a[i]
			var a0: float = atan2(d.y, d.x)
			var e1: Vector2 = c + Vector2(cos(a0 - half), sin(a0 - half)) * ra
			var e2: Vector2 = c + Vector2(cos(a0 + half), sin(a0 + half)) * ra
			var seg2: int = maxi(8, int(ra * half * 0.5))
			_e_line(c, e1, back)
			_e_line(c, e2, back)
			_e_arc(c, ra + 1.0, a0 - half, a0 + half, seg2, back)
			_e_line(c + Vector2(0, -1), e1 + Vector2(0, -1), col)
			_e_line(c + Vector2(0, -1), e2 + Vector2(0, -1), col)
			_e_arc(c, ra, a0 - half, a0 + half, seg2, col)
			if late:
				_e_arc(c, ra - 1.0, a0 - half, a0 + half, seg2, col)
				_e_line(c + Vector2(0, -2), e1 + Vector2(0, -2), col)
				_e_line(c + Vector2(0, -2), e2 + Vector2(0, -2), col)
		Shape.LINE:
			var ln: float = tg_a[i]
			var w: float = tg_b[i] * 0.5
			var nrm: Vector2 = Vector2(-d.y, d.x)
			var side: Vector2 = nrm * w
			var p0: Vector2 = c + side
			var p1: Vector2 = c + side + d * ln
			var p2: Vector2 = c - side + d * ln
			var p3: Vector2 = c - side
			_e_dash_line(p0 + nrm, p1 + nrm, back, 4.0)
			_e_dash_line(p3 - nrm, p2 - nrm, back, 4.0)
			# 돌진 선: 옆선은 늘 점선(긴 실선 여러 개가 화면을 가르지 않게), 끝선만 실선. 마지막 0.3초는 2px 점선 + 점멸.
			_e_dash_line(p0, p1, col, 4.0)
			_e_dash_line(p3, p2, col, 4.0)
			_e_line(p1, p2, col)
			if late:
				_e_dash_line(p0 - nrm, p1 - nrm, col, 4.0)
				_e_dash_line(p3 + nrm, p2 + nrm, col, 4.0)
				_e_line(p1 - d, p2 - d, col)
		Shape.MARK:
			var r2: float = tg_a[i]
			var seg3: int = maxi(12, int(r2 * 0.8))
			if late:
				_e_arc(c, r2 + 1.0, 0.0, TAU, seg3, back)
				_e_arc(c, r2, 0.0, TAU, seg3, col)
				_e_arc(c, r2 - 1.0, 0.0, TAU, seg3, col)
			else:
				_edge_dash_circle(c, r2, col, 2.0, 2.0, 0.0)


func _edge_dash_circle(c: Vector2, r: float, col: Color, dash: float, gap: float, phase: float) -> void:
	if r < 2.0:
		return
	var n: int = maxi(6, int(TAU * r / (dash + gap)))
	var step: float = TAU / float(n)
	var da: float = step * dash / (dash + gap)
	for k in n:
		var a0: float = phase + step * float(k)
		_e_line(c + Vector2(cos(a0), sin(a0)) * r, c + Vector2(cos(a0 + da), sin(a0 + da)) * r, col)


func _draw_zone(k: int, tick: int) -> void:
	var c: Vector2 = Vector2(z_x[k], z_y[k])
	var r: float = z_r[k]
	var age: int = tick - z_born[k]
	var ending: bool = z_t[k] < 1.0 and ((tick / 4) & 1) == 0
	match z_kind[k]:
		ZKind.WAVE:
			if z_hit[k] == 0 or (tick & 1) == 0:
				var n: int = z_gaps[k]
				if n <= 0:
					_circle(c, r, C_CH)
					_circle(c, r - 1.0, C_HK)
				else:
					var step: float = TAU / float(n)
					var hg: float = deg_to_rad(15.0)
					for g in n:
						var a0: float = z_gap[k] + step * float(g) + hg
						var a1: float = z_gap[k] + step * float(g + 1) - hg
						_wl_flush()
						draw_arc(_p(c), r, a0, a1, 12, C_CH, -1.0, false)
						draw_arc(_p(c), maxf(1.0, r - 1.0), a0, a1, 12, C_HK, -1.0, false)
		ZKind.MUL_CLEAR, ZKind.DANBI:
			# 이로운 땅(맑은 물·단비 = 생기 회복, M1 반복 2): 청록은 넋 구슬 전용, 해칭은 피해 장판 무늬 → 한지 옅은 바닥 + 한지 점선 테
			#   + 안쪽 금 점선 한 바퀴(천천히 돎). 구슬·위협 어느 쪽으로도 읽히지 않게 낮은 α. 끝 1초는 4틱 점멸(테 α 낮춤).
			_wl_flush()
			draw_circle(_p(c), maxf(r - 1.0, 1.0), Color(C_HJ, 0.07))
			_dash_circle(c, r, Color(C_HJ, 0.30 if ending else 0.55), 3.0, 3.0, float(age) * 0.004)
			_dash_circle(c, r * 0.62, Color(C_HW_HI, 0.30), 2.0, 4.0, -float(age) * 0.006)
		ZKind.GAMUM:
			_dash_circle(c, r, C_ET, 3.0, 2.0)
			_hatch_circle(c, r - 2.0, C_ET, 6.0, 0.0)
		_:
			var dark: bool = z_kind[k] == ZKind.MUL_BLACK
			var fill: Color = C_MK3 if dark else C_CH_DK
			var edge: Color = C_HK if dark else C_CH
			if age < 8:
				r *= float(age + 1) / 9.0            # 퍼짐(8틱)
			_hatch_circle(c, r - 2.0, fill, 5.0 if z_dps[k] > 0.0 else 7.0, 0.0)
			if not ending:
				_dash_circle(c, r, edge, 4.0, 2.0, float(age) * 0.004)
				_circle(c, r + 1.0, C_HK)


func _draw_knot(k: int, tick: int) -> void:
	var c: Vector2 = Vector2(o_x[k], o_y[k])
	var l: Vector2 = Vector2(o_lx[k], o_ly[k])
	# 무명천 선(보스 ↔ 매듭): 한지 점선(흰색은 매듭 자체에만)
	draw_dashed_line(_p(l), _p(c), C_HJ_DK, -1.0, 3.0, false)
	var r: float = o_r[k]
	var pulse: int = 1 if ((tick / 20) & 1) == 0 else 0
	_circle(c, r + float(pulse), C_BAEK_DK)
	_dash_circle(c, r - 3.0, C_BAEK, 3.0, 2.0, float(tick) * 0.02)
	# 매듭 글리프(무명 고 매듭 13×11): 좌우 고리 + 가운데 묶음 + 늘어진 두 끈. 먹 외곽 1px. 반쯤 풀린 덧매듭은 한지색 끈.
	var g: Vector2 = _p(c) - Vector2(0.5, 0.5) + Vector2(0, -2)
	var tail: Color = C_BAEK_DK if o_v[k] < 0.5 else C_HJ_DK
	draw_rect(Rect2(g + Vector2(-7, -4), Vector2(6, 7)), C_HK)
	draw_rect(Rect2(g + Vector2(2, -4), Vector2(6, 7)), C_HK)
	draw_rect(Rect2(g + Vector2(-2, -2), Vector2(5, 5)), C_HK)
	draw_rect(Rect2(g + Vector2(-4, 2), Vector2(4, 6)), C_HK)
	draw_rect(Rect2(g + Vector2(1, 2), Vector2(4, 6)), C_HK)
	# 고리(속이 빈 4×5)
	draw_rect(Rect2(g + Vector2(-6, -3), Vector2(4, 1)), C_BAEK)
	draw_rect(Rect2(g + Vector2(-6, 1), Vector2(4, 1)), C_BAEK)
	draw_rect(Rect2(g + Vector2(-6, -2), Vector2(1, 3)), C_BAEK)
	draw_rect(Rect2(g + Vector2(3, -3), Vector2(4, 1)), C_BAEK)
	draw_rect(Rect2(g + Vector2(3, 1), Vector2(4, 1)), C_BAEK)
	draw_rect(Rect2(g + Vector2(6, -2), Vector2(1, 3)), C_BAEK)
	# 가운데 묶음
	draw_rect(Rect2(g + Vector2(-1, -1), Vector2(3, 3)), C_BAEK)
	draw_rect(Rect2(g + Vector2(0, 0), Vector2(1, 1)), C_BAEK_DK)
	# 늘어진 끈
	draw_rect(Rect2(g + Vector2(-2, 2), Vector2(1, 2)), tail)
	draw_rect(Rect2(g + Vector2(-3, 4), Vector2(1, 3)), tail)
	draw_rect(Rect2(g + Vector2(2, 2), Vector2(1, 2)), tail)
	draw_rect(Rect2(g + Vector2(3, 4), Vector2(1, 3)), tail)


func _draw_lump(k: int, tick: int) -> void:
	var c: Vector2 = Vector2(o_x[k], o_y[k])
	var r: float = o_r[k]
	var wob: float = float((tick / 8) % 3) - 1.0
	draw_circle(_p(c + Vector2(0, 2)), r + 1.0, C_HK, true, -1.0, false)
	draw_circle(_p(c), r, C_MK, true, -1.0, false)
	draw_circle(_p(c + Vector2(-r * 0.35, -r * 0.2 + wob)), r * 0.55, C_MK3, true, -1.0, false)
	draw_circle(_p(c + Vector2(r * 0.3, r * 0.15 - wob)), r * 0.45, C_MK3, true, -1.0, false)
	# 살 눈(적 2px)
	draw_rect(Rect2(_p(c + Vector2(-4, -2)) - Vector2(0.5, 0.5), Vector2(2, 1)), C_JK)
	draw_rect(Rect2(_p(c + Vector2(2, -2)) - Vector2(0.5, 0.5), Vector2(2, 1)), C_JK)
	if o_v[k] > 0.0:
		# 거둠 진행: 바깥 한지 고리 호(위협 아님 — 예전 청 밝음 #5f93de 는 적 탄·예고 색이라 한지로, 재설계 M1-B)
		draw_arc(_p(c), r + 5.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(o_v[k], 0.0, 1.0), 24, C_HJ, -1.0, false)
		_circle(c, r + 6.0, C_HK)


## 손님 대접 게이지(07 6.5.2 / 01 §913: 화신 규격 계열, HP바 아님): 한지 바탕·흙 테·왼쪽 공물 그릇·황 채움·50/100 놋 방울 점.
## 게이지 0 이고 무당이 6u 안이면 런당 1회 '공물을 바쳐 대접' 한지 말풍선 4초.
func _draw_gauge(ci: Node2D, k: int, tick: int) -> void:
	var c: Vector2 = _p(Vector2(o_x[k], o_y[k])) - Vector2(0.5, 0.5)
	var w: float = 36.0
	var org: Vector2 = c + Vector2(-w * 0.5 + 5.0, 0)
	# 공물 그릇(8×6): 놋그릇 + 위로 쌓인 떡·과일 점
	var b: Vector2 = org + Vector2(-11, -2)
	ci.draw_rect(Rect2(b + Vector2(0, 2), Vector2(8, 4)), C_HJ_DK)
	ci.draw_rect(Rect2(b + Vector2(1, 2), Vector2(6, 2)), C_HW_DK)
	ci.draw_rect(Rect2(b + Vector2(2, 5), Vector2(4, 1)), C_HJ_DK)
	ci.draw_rect(Rect2(b + Vector2(2, 0), Vector2(2, 2)), C_JK)
	ci.draw_rect(Rect2(b + Vector2(4, 0), Vector2(2, 2)), C_HJ)
	ci.draw_rect(Rect2(b + Vector2(3, -1), Vector2(2, 1)), C_HW)
	# 막대: 흙 테 1px + 한지 바탕 + 황 채움
	ci.draw_rect(Rect2(org - Vector2(1, 1), Vector2(w + 2, 5)), C_HJ_DK)
	ci.draw_rect(Rect2(org, Vector2(w, 3)), C_HJ2)
	var v: float = clampf(o_v[k] / 100.0, 0.0, 1.0)
	var fillw: float = floorf(w * v)
	if fillw > 0.0:
		ci.draw_rect(Rect2(org, Vector2(fillw, 3)), C_HW)
		ci.draw_rect(Rect2(org, Vector2(fillw, 1)), C_HW_HI)
	# 놋 방울 점(50·100): 채워지면 밝게
	for th: float in [0.5, 1.0]:
		var dp: Vector2 = org + Vector2(floorf(w * th) - 1.0, -2)
		var lit: bool = v >= th
		ci.draw_rect(Rect2(dp, Vector2(3, 3)), C_HJ_DK)
		ci.draw_rect(Rect2(dp + Vector2(1, 1), Vector2(1, 1)), C_HW_HI if lit else C_HW_DK)
	# 말풍선(런당 1회)
	var pl: Node2D = Game.player
	# (재설계 M4 통합, m4_requests_P1.txt 2번 안전망) 9:45(boss.pre_clear_sec) 뒤에는 새 말풍선을 띄우지 않는다 — 보스·결과 화면까지 위쪽 정리
	if _bubble_cut < 0.0:
		_bubble_cut = Data.num("waves_stage1", "boss.pre_clear_sec", 1.0e9)
	if not _bubble_done and _bubble_t0 < 0 and o_v[k] <= 0.0 and pl != null and Game.stage_sec() < _bubble_cut \
			and pl.global_position.distance_to(Vector2(o_x[k], o_y[k])) <= 6.0 * K.UNIT_PX:
		_bubble_t0 = tick
	if _bubble_t0 >= 0 and not _bubble_done:
		var e: int = tick - _bubble_t0
		if e >= 240 or o_v[k] > 0.0:
			_bubble_done = true
		else:
			_draw_bubble(ci, c + Vector2(0, -10), "공물을 바쳐 대접해 주세요")


func _draw_bubble(ci: Node2D, bottom: Vector2, text: String) -> void:
	var f: Font = _get_font()
	var fs: int = 10
	var tw: float = ceilf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x)
	var bw: float = tw + 8.0
	var org: Vector2 = Vector2(floorf(bottom.x - bw * 0.5), bottom.y - 14.0)
	ci.draw_rect(Rect2(org - Vector2(1, 1), Vector2(bw + 2, 14)), C_HJ_DK)
	ci.draw_rect(Rect2(org, Vector2(bw, 12)), C_HJ_HI)
	ci.draw_rect(Rect2(Vector2(floorf(bottom.x) - 1.0, bottom.y - 2.0), Vector2(3, 1)), C_HJ_HI)
	ci.draw_rect(Rect2(Vector2(floorf(bottom.x), bottom.y - 1.0), Vector2(1, 1)), C_HJ_DK)
	f.draw_string(ci.get_canvas_item(), org + Vector2(4, 10), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, C_MK)


func _get_font() -> Font:
	if _font == null:
		_font = UiKit.font(UiKit.F_SMALL)
		if _font == null:
			_font = ThemeDB.fallback_font
	return _font


## 한형 매듭 길잡이(오버레이 z 4): 흰 셰브론(위아래 흔들림)·첫 매듭 '매듭' 이름표·화면 밖이면 가장자리 흰 마름모 + 화살.
func _draw_knot_guides(ci: Node2D, tick: int) -> void:
	var cam: Camera2D = Game.camera
	var have_cam: bool = cam != null and is_instance_valid(cam)
	var cc: Vector2 = Vector2.ZERO
	var half: Vector2 = Vector2(320, 180) / maxf(Data.num("combat_core", "camera.zoom", 1.0), 0.1)
	if have_cam:
		cc = cam.get_screen_center_position()
		half = get_viewport_rect().size * 0.5 / cam.zoom
	for k in OBJ_CAP:
		if o_alive[k] == 0 or o_kind[k] != OKind.KNOT:
			continue
		if _knot_label_k < 0:
			_knot_label_k = o_label[k] + 1
		var kp: Vector2 = Vector2(o_x[k], o_y[k])
		var rel: Vector2 = kp - cc
		var inside: bool = not have_cam or (absf(rel.x) < half.x - 10.0 and absf(rel.y) < half.y - 10.0)
		if inside:
			var bob: float = float((tick / 10) % 2)
			var g: Vector2 = _p(kp) - Vector2(0.5, 0.5) + Vector2(0, -o_r[k] - 9.0 - bob)
			# 셰브론 ▼ (먹 외곽 + 백)
			ci.draw_rect(Rect2(g + Vector2(-4, -1), Vector2(9, 2)), C_HK)
			ci.draw_rect(Rect2(g + Vector2(-3, 1), Vector2(7, 2)), C_HK)
			ci.draw_rect(Rect2(g + Vector2(-1, 3), Vector2(3, 2)), C_HK)
			ci.draw_rect(Rect2(g + Vector2(-3, 0), Vector2(7, 1)), C_BAEK)
			ci.draw_rect(Rect2(g + Vector2(-2, 2), Vector2(5, 1)), C_BAEK)
			ci.draw_rect(Rect2(g + Vector2(0, 4), Vector2(1, 1)), C_BAEK)
			if o_label[k] <= _knot_label_k and Game.game_tick - o_born[k] < 360:
				var f: Font = _get_font()
				var lp: Vector2 = g + Vector2(-10, -4)
				f.draw_string_outline(ci.get_canvas_item(), lp, "매듭", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, 3, C_MK)
				f.draw_string(ci.get_canvas_item(), lp, "매듭", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, C_BAEK)
		else:
			# 화면 가장자리 표지(백 마름모 + 바깥쪽 꼭짓점)
			var m: Vector2 = Vector2(clampf(rel.x, -half.x + 12.0, half.x - 12.0), clampf(rel.y, -half.y + 12.0, half.y - 12.0)) + cc
			m = _p(m) - Vector2(0.5, 0.5)
			var pulse: int = 1 if ((tick / 15) & 1) == 0 else 0
			var r: int = 4 + pulse
			for yy in range(-r, r + 1):
				var wv: int = r - absi(yy)
				ci.draw_rect(Rect2(m + Vector2(-wv - 1, yy), Vector2(wv * 2 + 3, 1)), C_HK)
			for yy2 in range(-r + 1, r):
				var wv2: int = r - 1 - absi(yy2)
				ci.draw_rect(Rect2(m + Vector2(-wv2, yy2), Vector2(wv2 * 2 + 1, 1)), C_BAEK)
			var dirv: Vector2 = rel.normalized()
			var tip: Vector2 = _p(m + dirv * float(r + 4)) - Vector2(0.5, 0.5)
			ci.draw_rect(Rect2(tip - Vector2(1, 1), Vector2(3, 3)), C_HK)
			ci.draw_rect(Rect2(tip, Vector2(1, 1)), C_BAEK)


## 한형 열림 창 남은 시간: 보스 발밑 백 호(1px, 줄어듦) + 먹 바탕 원.
func _draw_gopuri_open(ci: Node2D) -> void:
	if gop_f < 0.0:
		return
	var c: Vector2 = _p(Vector2(gop_x, gop_y + 2.0))
	var r: float = 30.0
	ci.draw_arc(c, r + 1.0, 0.0, TAU, 48, C_HK, 1.0, false)
	ci.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * gop_f, 48, C_BAEK, 1.0, false)


## 정예 머리 위 체력바(35% 눈금 백) — 07 6.0 / 11 UI. EnemyManager.render 가 화면 안 정예만 넘긴다.
## M1 반복 2(04 §5 "정예 = 가장 큰 덩어리 + 머리 위 체력바"): 폭 = 몸 폭(32~64px, 짝수), 1px 먹 #120e18 테, 머리 위 6px.
var _bars: PackedFloat32Array = PackedFloat32Array()    # [x, y, ratio, pullil, 몸 폭 px] × n (EnemyManager.BAR_STRIDE)
var _bar_n: int = 0
const BAR_STRIDE: int = 5
const BAR_W_MIN: float = 32.0
const BAR_W_MAX: float = 64.0
const C_INK: Color = Color(18.0 / 255.0, 14.0 / 255.0, 24.0 / 255.0)       # 행위자 외곽선 #120e18 (04 §4)


func set_bars(buf: PackedFloat32Array, n: int) -> void:
	_bars = buf
	_bar_n = n


## 오버레이 노드(z 4, 적 위)의 draw 신호에서 호출: 정예 체력바 · 조임 3단계 흰 매듭 아이콘.
func draw_overlay(ci: Node2D) -> void:
	var tick: int = Game.anim_tick_cur
	_draw_gopuri_open(ci)
	for k in OBJ_CAP:
		if o_alive[k] == 1 and o_kind[k] == OKind.GAUGE:
			_draw_gauge(ci, k, tick)
	_draw_knot_guides(ci, tick)
	# 무당 몸 상자(발 기준 x±14, y−40~+4)와 겹치는 체력바는 α0.5 — 오버레이(z8)가 무당 금 테(z7)를 덮지 않게(design/18 ①)
	var pl: Node2D = Game.player
	var body: Rect2 = Rect2(pl.global_position + Vector2(-14, -40), Vector2(28, 44)) if pl != null else Rect2()
	for b in _bar_n:
		var bo: int = b * BAR_STRIDE
		var x: float = floorf(_bars[bo] + 0.5)
		var y: float = floorf(_bars[bo + 1] + 0.5)
		var ratio: float = _bars[bo + 2]
		if ratio < 0.0:
			# 조임 3단계(매듭 잠금 6회+): 머리 위 흰 매듭 1개(07 2.7 "풀 준비가 된 귀신")
			var g: Vector2 = Vector2(x, y)
			ci.draw_rect(Rect2(g + Vector2(-3, -2), Vector2(7, 5)), C_HK)
			ci.draw_rect(Rect2(g + Vector2(-2, -1), Vector2(2, 2)), C_BAEK)
			ci.draw_rect(Rect2(g + Vector2(1, -1), Vector2(2, 2)), C_BAEK)
			ci.draw_rect(Rect2(g + Vector2(0, 0), Vector2(1, 3)), C_BAEK_DK)
			continue
		var pull: bool = _bars[bo + 3] > 0.5
		var w: float = clampf(floorf(_bars[bo + 4] * 0.5) * 2.0, BAR_W_MIN, BAR_W_MAX)
		var bh: float = 4.0 if w >= 48.0 else 3.0                 # 큰 정예(몸 폭 48px+)는 막대도 한 줄 두껍게
		var org: Vector2 = Vector2(x - w * 0.5, y - (bh - 3.0))   # 아래 끝은 그대로(머리 위 6px), 두꺼워지면 위로
		var ba: float = 0.5 if (pl != null and body.intersects(Rect2(org - Vector2(1, 1), Vector2(w + 2, bh + 2)))) else 1.0
		ci.draw_rect(Rect2(org - Vector2(1, 1), Vector2(w + 2, bh + 2)), Color(C_INK, ba))          # 1px 먹 테
		ci.draw_rect(Rect2(org, Vector2(w, bh)), Color(C_MK3, C_MK3.a * ba))
		var fw: float = floorf(w * clampf(ratio, 0.0, 1.0))
		if fw > 0.0:
			var fc: Color = C_BAEK_DK if pull else C_JK
			ci.draw_rect(Rect2(org, Vector2(fw, bh)), Color(fc, fc.a * ba))
			ci.draw_rect(Rect2(org, Vector2(fw, 1)), Color(K.COL_JEOK_HI if not pull else C_BAEK, 0.9 * ba))   # 윗줄 밝음 1px(채움 결)
		ci.draw_rect(Rect2(org + Vector2(floorf(w * 0.35), -1), Vector2(1, bh + 2)), Color(C_BAEK, C_BAEK.a * ba))


# ─── 위협 층 그리기(재설계 M1-B, docs/redesign/04 §2·§3·§4) ─────────────────
# 렌더 전용: 시뮬 SoA 를 읽기만 한다(난수·상태 변경 없음). 색은 K.THREAT_* 다섯 개만.

## 무당에게 해로운 장판인가(= 자홍). 맑은 물·단비(회복)는 아군이라 위협 층에 그리지 않는다.
## 가뭄(GAMUM)은 설계상 '생기 멈춤·영가 수명 ×2'라 피해야 하는 땅 → 어두운 자홍(약한 위협).
static func _is_threat_zone(zk: int) -> bool:
	return zk != ZKind.MUL_CLEAR and zk != ZKind.DANBI


## 판정 섬광 기록(_fire 에서, 렌더 전용 링 버퍼). 고리(RING)는 파동 장판이 이어받으므로 생략.
func _flash_push(i: int) -> void:
	if fl_tick.is_empty() or tg_shape[i] == Shape.RING or tg_ally[i] != 0:
		return
	if tg_dur[i] < 0.2 and tg_dmg[i] <= 0.0:
		return                                  # 활성 영역 갱신(피해 없는 짧은 예고)은 섬광 없음 — 깜빡임 방지
	var k: int = _fl_head
	_fl_head = (_fl_head + 1) % FLASH_CAP
	fl_tick[k] = Game.game_tick
	_fl_last = Game.game_tick
	fl_shape[k] = tg_shape[i]
	fl_x[k] = tg_x[i]
	fl_y[k] = tg_y[i]
	fl_dx[k] = tg_dx[i]
	fl_dy[k] = tg_dy[i]
	fl_a[k] = tg_a[i]
	fl_b[k] = tg_b[i]


func _calc_view() -> void:
	var cam: Camera2D = Game.camera
	if cam == null or not is_instance_valid(cam):
		_view = Rect2(Vector2(-1.0e7, -1.0e7), Vector2(2.0e7, 2.0e7))
		return
	var half: Vector2 = get_viewport_rect().size * 0.5 / cam.zoom
	_view = Rect2(cam.get_screen_center_position() - half, half * 2.0)


func _on_view(c: Vector2, ext: float) -> bool:
	return _view.grow(ext).has_point(c)


## 위협 층 draw 신호. 장판 → 예고 → 판정 섬광 순으로 채움을 모으고(삼각형 1번), 테두리·해칭·앞줄 선은 그 위에 1번.
func _draw_threats() -> void:
	var b: TL = _tb
	if b == null:
		return
	b.begin()
	b.sync_hole(_threat)
	_calc_view()
	var tick: int = Game.anim_tick_cur
	var pn: Node2D = Game.player
	_far_on = pn != null and is_instance_valid(pn)
	_far_p = pn.global_position if _far_on else Vector2.ZERO
	_far_boss = DragonBoss.active() != null
	for k in _z_n:
		if z_alive[k] == 0 or not _is_threat_zone(z_kind[k]):
			continue
		if not _on_view(Vector2(z_x[k], z_y[k]), z_r[k] + 12.0):
			continue
		_th_zone(b, k, tick)
	if su_count > 0:   # M4 지속 부채꼴(덧붙임)
		for s in SU_CAP:
			if su_alive[s] == 1 and _on_view(Vector2(su_x[s], su_y[s]), su_a[s] + 12.0):
				_th_sustain(b, s, tick)
	for i in _tg_n:
		if tg_alive[i] == 0:
			continue
		if not _on_view(Vector2(tg_x[i], tg_y[i]), 48.0 + tg_a[i]):
			continue
		_th_tg(b, i)
	for f in FLASH_CAP:
		var age: int = tick - fl_tick[f]
		if age < 0 or age >= FLASH_TICKS:
			continue
		if not _on_view(Vector2(fl_x[f], fl_y[f]), 48.0 + fl_a[f]):
			continue
		_th_flash(b, f, float(age) / float(FLASH_TICKS))
	if not _fr.is_empty():
		_th_fire_rain(b)
	b.flush(_threat)


# 먼 위협은 한 단계 낮춘다(M5 반복 2 리뷰 수정, 심사 2 — 8:30~9:00 화면이 자홍 원·띠로 가득해 무당 둘레의 진짜 위험이 안 튀었다).
# 무당에서 위협 가장자리까지 FAR_NEAR px 안이면 그대로, FAR_FULL px 밖이면 채움 옅게·테두리는 어두운 자홍 1줄. 색은 여전히 자홍, 판정 무관.
# 흑룡 싸움의 큰 기술은 늘 그대로(용의 예고는 멀어도 크다) — 불비만 예외.
const FAR_NEAR: float = 72.0
const FAR_FULL: float = 136.0
var _far_on: bool = false
var _far_p: Vector2 = Vector2.ZERO
var _far_boss: bool = false


## 0 = 가까움(그대로) … 1 = 멂. edge = 무당에서 위협 가장자리까지 px.
static func _far_of(edge: float) -> float:
	return clampf((edge - FAR_NEAR) / (FAR_FULL - FAR_NEAR), 0.0, 1.0)


func _far_tg(i: int, c: Vector2) -> float:
	if not _far_on or (_far_boss and tg_src[i] != &"dr_fire_rain"):
		return 0.0
	match tg_shape[i]:
		Shape.CIRCLE, Shape.RING, Shape.MARK, Shape.CONE:
			return _far_of(c.distance_to(_far_p) - tg_a[i])
		Shape.LINE:
			var d: Vector2 = Vector2(tg_dx[i], tg_dy[i])
			var q: Vector2 = c + d * clampf((_far_p - c).dot(d), 0.0, tg_a[i])
			return _far_of(q.distance_to(_far_p) - tg_b[i] * 0.5)
	return 0.0


## 예고 하나. p = 진행 0..1(1 = 판정 틱). 채움 쓸기가 테두리에 닿는 순간이 곧 피해 순간 → 박자를 눈으로 읽는다.
func _th_tg(b: TL, i: int) -> void:
	var c: Vector2 = Vector2(tg_x[i], tg_y[i])
	var dur: float = tg_dur[i]
	var p: float = clampf(tg_t[i] / maxf(dur, 0.001), 0.0, 1.0)     # dur 0 방어(NaN 도형 방지)
	if tg_ally[i] != 0:
		# 이로운 표지(도깨비 씨름 '여기로' 등): 금 점선 원 + 먹 테 + 한지 점 — 자홍 금지
		var ra: float = maxf(tg_a[i], 4.0)
		var fa: float = clampf(tg_cancel_t[i] / 0.2, 0.0, 1.0) if tg_cancel_t[i] > 0.0 else 1.0
		b.fill_circle(c, ra, Color(K.COL_HWANG, 0.14 * fa))
		b.circle(c, ra + 1.0, Color(C_HJ_DK, 0.8 * fa))
		b.dash_circle(c, ra, Color(K.COL_HWANG, fa))
		b.fill_rect(Rect2(TL.pc(c) - Vector2(1.5, 1.5), Vector2(2.0, 2.0)), Color(C_HJ, fa))
		return
	var rem: float = dur - tg_t[i]
	var cancel: bool = tg_cancel_t[i] > 0.0
	var fade: float = clampf(tg_cancel_t[i] / 0.2, 0.0, 1.0) if cancel else 1.0
	# 0.2초 미만 예고 = 진행 중인 공격의 '활성 영역' 갱신(거구귀 흡입 부채꼴 8틱마다 등): 쓸기·마지막 강조 없이 고른 영역으로
	var pulse: bool = dur < 0.2
	var late: bool = not cancel and not pulse and rem <= TH_LATE_S
	var fin: bool = not cancel and not pulse and rem <= TH_FINAL_S
	var sweep: bool = not cancel and not pulse
	if pulse:
		p = 0.6
	var c_base: Color = Color(TH_MID, (0.08 + 0.12 * p) * fade)               # 영역 전체: 낮은 α, 점점 진하게
	var c_sw: Color = Color(TH_HI, 0.34) if fin else Color(TH_MID, 0.22 + 0.16 * p)   # 쓸기 채움
	if tg_src[i] == &"dr_fire_rain":
		# 흑룡 불비(재설계 M4 반복 2 B, 렌더 전용): 원 8개 × 앞뒤 파가 잠깐 겹친다 → 채움 α 를 낮춰 겹친 곳이 자홍 덩어리로
		# 차오르지 않게(테두리·쓸기 앞줄은 그대로 진하게 — 원 하나하나의 윤곽으로 읽힌다).
		c_base = Color(TH_MID, (0.05 + 0.07 * p) * fade)
		c_sw = Color(TH_HI, 0.24) if fin else Color(TH_MID, 0.14 + 0.10 * p)
	var c_front: Color = Color(TH_HI, 0.95)                                    # 쓸기 앞줄
	var c_edge: Color = Color(TH_MID, fade) if cancel else (TH_HI if fin else TH)
	var c_out: Color = Color(TH_DARK, fade)
	var far: float = 0.0
	if cancel:
		# 주인이 죽어 거둔 예고: 채움 없이 옅은 테두리만 빠르게(슬로모션에서도 살아 있는 위협으로 안 읽히게 — 심사 3)
		c_base.a = 0.0
		c_edge.a = 0.5 * fade * fade
		c_out.a = 0.3 * fade * fade
	else:
		far = _far_tg(i, c)
		if far > 0.0:
			c_base.a *= 1.0 - 0.6 * far
			c_sw.a *= 1.0 - 0.6 * far
			c_front.a *= 1.0 - 0.5 * far
			if far >= 0.5:
				c_edge = Color(TH_MID, 0.8)
				c_out.a = 0.6
				late = false
	var d: Vector2 = Vector2(tg_dx[i], tg_dy[i])
	match tg_shape[i]:
		Shape.CIRCLE, Shape.RING, Shape.MARK:
			var r: float = tg_a[i]
			var steady: bool = not cancel and not fin and r >= 1.0
			if steady:
				_tgc_fill(b, i, c, r, c_base)               # 성능(그림 불변): 같은 칸·자리·반경이면 채움 삼각형을 만들어 둔 것으로
			else:
				b.fill_circle(c, r, c_base)
			if sweep:
				var rs: float = r * p
				_fan_circle(b, c, rs, c_sw)
				if rs >= 2.0 and not fin:
					b.circle(c, rs, c_front)
			if steady and far >= 0.5:
				b.merge(_tgc_far[i])                        # 먼 예고: 어두운 자홍 한 줄(만들어 둔 선)
			elif steady:
				b.merge(_tgc_edge[i])                       # 먹 자홍 r+1 · 자홍 r (+ 늦은 때 r-1) — 칸마다 한 번 만들어 둔 선
				if late:
					b.merge(_tgc_late[i])
			else:
				b.circle(c, r + 1.0, c_out)
				b.circle(c, r, c_edge)
				if late:
					b.circle(c, r - 1.0, c_edge)
			if tg_shape[i] == Shape.MARK:
				# 표식 X(7×7): 먹 자홍 그림자(아래 1px) + 자홍(마지막 0.12초 코어)
				var xc: Color = Color(TH_CORE, fade) if fin else c_edge
				b.line(c + Vector2(-3, -2), c + Vector2(3, 4), c_out)
				b.line(c + Vector2(-3, 4), c + Vector2(3, -2), c_out)
				b.line(c + Vector2(-3, -3), c + Vector2(3, 3), xc)
				b.line(c + Vector2(-3, 3), c + Vector2(3, -3), xc)
		Shape.CONE:
			var half: float = tg_b[i]
			var ra: float = tg_a[i]
			var a0: float = atan2(d.y, d.x)
			var al: float = a0 - half
			var ar: float = a0 + half
			b.fill_sector(c, ra, al, ar, c_base)
			if sweep:
				var rs2: float = ra * p
				b.fill_sector(c, rs2, al, ar, c_sw)
				if rs2 >= 3.0 and not fin:
					b.arc(c, rs2, al, ar, c_front)
			var u1: Vector2 = Vector2(cos(al), sin(al))
			var u2: Vector2 = Vector2(cos(ar), sin(ar))
			var n1: Vector2 = Vector2(u1.y, -u1.x)        # 바깥쪽(각이 줄어드는 쪽)
			var n2: Vector2 = Vector2(-u2.y, u2.x)        # 바깥쪽(각이 늘어나는 쪽)
			b.arc(c, ra + 1.0, al, ar, c_out)
			b.line(c + n1, c + u1 * (ra + 1.0) + n1, c_out)
			b.line(c + n2, c + u2 * (ra + 1.0) + n2, c_out)
			b.line(c, c + u1 * ra, c_edge)
			b.line(c, c + u2 * ra, c_edge)
			b.arc(c, ra, al, ar, c_edge)
			if late:
				b.arc(c, ra - 1.0, al, ar, c_edge)
				b.line(c - n1, c + u1 * ra - n1, c_edge)
				b.line(c - n2, c + u2 * ra - n2, c_edge)
		Shape.LINE:
			var ln: float = tg_a[i]
			var w: float = tg_b[i] * 0.5
			var nrm: Vector2 = Vector2(-d.y, d.x)
			var e: Vector2 = c + d * ln
			if tg_b[i] <= 6.0:
				# 조준선(원거리 귀신, 폭 ≤6px): 먹 자홍 받침 2줄 사이 자홍 1px + 진행(밝음) + 끝 가로막대
				b.line(c + nrm, e + nrm, c_out)
				b.line(c - nrm, e - nrm, c_out)
				b.line(c, e, c_edge)
				if sweep and p > 0.02:
					b.line(c, c + d * ln * p, Color(TH_CORE, 1.0) if fin else c_front)
				b.line(e + nrm * 3.0 + d, e - nrm * 3.0 + d, c_out)
				b.line(e + nrm * 3.0, e - nrm * 3.0, c_edge)
			else:
				# 돌진 띠(몽달·호식·강철이 통과 등): 띠 채움 + 시작점 → 끝 쓸기 + 테두리 + 진행 방향 셰브론
				var p0: Vector2 = c + nrm * w
				var p1: Vector2 = e + nrm * w
				var p2: Vector2 = e - nrm * w
				var p3: Vector2 = c - nrm * w
				b.fill_quad(p0, p1, p2, p3, c_base)
				var lp: float = ln * p
				if sweep:
					b.fill_quad(p0, p0 + d * lp, p3 + d * lp, p3, c_sw)
					if lp >= 2.0 and not fin:
						b.line(p0 + d * lp, p3 + d * lp, c_front)
				b.line(p0 + nrm - d, p1 + nrm + d, c_out)
				b.line(p3 - nrm - d, p2 - nrm + d, c_out)
				b.line(p1 + d + nrm, p2 + d - nrm, c_out)
				b.line(p0 - d + nrm, p3 - d - nrm, c_out)
				b.line(p0, p1, c_edge)
				b.line(p3, p2, c_edge)
				b.line(p1, p2, c_edge)
				b.line(p0, p3, c_edge)
				if late:
					b.line(p0 - nrm, p1 - nrm, c_edge)
					b.line(p3 + nrm, p2 + nrm, c_edge)
					b.line(p1 - d, p2 - d, c_edge)
				if w >= 6.0:
					var cw: float = minf(w * 0.6, 8.0)
					for m in 3:
						var along: float = ln * (0.35 + 0.22 * float(m))
						var q: Vector2 = c + d * along
						var cc: Color = c_front if (sweep and lp >= along) else Color(TH, 0.7 * fade)
						b.line(q - d * cw + nrm * cw, q, cc)
						b.line(q - d * cw - nrm * cw, q, cc)
		Shape.RAYS:
			# 방사탄 예고: 발사점에 모이는 원 + 방향마다 자라는 선 + 끝에 탄 미리보기(먹 자홍 5×5 · 자홍 3×3 · 코어 1)
			var n: int = maxi(int(tg_p0[i]), 1)
			var a00: float = tg_p2[i]
			var len0: float = 8.0 + 26.0 * p
			var rc: float = 3.0 + 4.0 * p
			b.fill_circle(c, rc + 1.0, c_out)
			b.fill_circle(c, rc, Color(TH_HI if fin else TH, 0.9 * fade))
			b.fill_circle(c, rc * 0.5, Color(TH_CORE, fade))
			for k in n:
				var aa: float = a00 + TAU * float(k) / float(n)
				if tg_gw[i] > 0.0 and absf(wrapf(aa - tg_g0[i], -PI, PI)) <= tg_gw[i]:
					continue                     # M4: 틈 방향(탄이 나가지 않음)은 줄을 그리지 않는다
				var u: Vector2 = Vector2(cos(aa), sin(aa))
				var s0: Vector2 = c + u * (rc + 3.0)
				var s1: Vector2 = s0 + u * len0
				b.line(s0 + Vector2(0, 1), s1 - u * 2.0 + Vector2(0, 1), c_out)
				b.line(s0, s1 - u * 2.0, c_edge)
				var tp: Vector2 = Vector2(floorf(s1.x + 0.5), floorf(s1.y + 0.5))
				b.fill_rect(Rect2(tp - Vector2(2, 2), Vector2(5, 5)), c_out)
				b.fill_rect(Rect2(tp - Vector2(1, 1), Vector2(3, 3)), c_edge)
				b.fill_rect(Rect2(tp, Vector2(1, 1)), Color(TH_CORE, fade))
		Shape.BAND:   # M4 흑룡 똬리 예고(덧붙임)
			_th_band(b, i, c, p if sweep else 0.0, c_base, c_sw, c_edge, c_out)


# 재설계 M4 반복 2 B(성능, 그림 불변 — P2 요청 2): 원 예고(불비 24개 · 낙뢰 · 내리꽂기 등)는 자리·반경이 판정 끝까지 같다.
# 채움 삼각형(단위원 표 × 반경 + 중심 = TL.fill_circle 과 같은 꼭짓점)과 평소 테두리 선(먹 자홍 r+1 · 자홍 r, 늦은 때 r-1)을
# 예고 칸마다 한 번 만들어 두고 append_array 로 붙인다(채움 색은 틱마다 α 가 달라 색 배열만 fill). 칸을 다시 쓰거나 자리·반경·모양이
# 바뀌면(move_tg·hold_tg) 서명으로 알아채 다시 만든다. 쓸기 채움(반경이 매 틱 다름)은 단위 부채 표 × Transform2D(네이티브).
var _tgc_sig: Array[Vector4] = []           # 칸 → (x, y, r, 모양)
var _tgc_tri: Array[PackedVector2Array] = []
var _tgc_edge: Array[ThreatLayer] = []
var _tgc_late: Array[ThreatLayer] = []
var _tgc_far: Array[ThreatLayer] = []
var _tgc_cols: PackedColorArray = PackedColorArray()
var _fans: Dictionary = {}                  # 분할 수 → 단위원 부채 삼각형(3n 꼭짓점)


func _tgc_fill(b: TL, i: int, c: Vector2, r: float, col: Color) -> void:
	if _tgc_sig.size() != TG_CAP:
		_tgc_sig.resize(TG_CAP)
		_tgc_sig.fill(Vector4(INF, INF, INF, -1.0))
		_tgc_tri.resize(TG_CAP)
		_tgc_edge.resize(TG_CAP)
		_tgc_late.resize(TG_CAP)
		_tgc_far.resize(TG_CAP)
	var sig: Vector4 = Vector4(c.x, c.y, r, float(tg_shape[i]))
	if _tgc_sig[i] != sig or _tgc_edge[i] == null:
		_tgc_sig[i] = sig
		var t: TL = TL.new()
		t.fill_circle(c, r, Color(1, 1, 1, 1))
		_tgc_tri[i] = t.tri_pts
		var e: TL = _tgc_edge[i] if _tgc_edge[i] != null else TL.new()
		e.begin()
		e.circle(c, r + 1.0, Color(TH_DARK, 1.0))
		e.circle(c, r, TH)
		_tgc_edge[i] = e
		var l: TL = _tgc_late[i] if _tgc_late[i] != null else TL.new()
		l.begin()
		l.circle(c, r - 1.0, TH)
		_tgc_late[i] = l
		var fr: TL = _tgc_far[i] if _tgc_far[i] != null else TL.new()
		fr.begin()
		fr.circle(c, r + 1.0, Color(TH_DARK, 0.6))
		fr.circle(c, r, Color(TH_MID, 0.8))
		_tgc_far[i] = fr
	if col.a <= 0.003:
		return
	var pts: PackedVector2Array = _tgc_tri[i]
	if _tgc_cols.size() != pts.size():
		_tgc_cols.resize(pts.size())
	_tgc_cols.fill(col)
	b.tri_pts.append_array(pts)
	b.tri_cols.append_array(_tgc_cols)


## TL.fill_circle 과 같은 꼭짓점(c + u·r, 분할 = TL.seg_for(r))을 단위 부채 표 × Transform2D 로(GDScript 반복 없음).
func _fan_circle(b: TL, c: Vector2, r: float, col: Color) -> void:
	if r < 0.75 or col.a <= 0.003:
		return
	var n: int = TL.seg_for(r)
	var fv: Variant = _fans.get(n)
	if fv == null:
		var u: PackedVector2Array = TL._unit(n)
		var f: PackedVector2Array = PackedVector2Array()
		f.resize(3 * n)
		for k in range(1, n + 1):
			f[3 * (k - 1)] = Vector2.ZERO
			f[3 * (k - 1) + 1] = u[k - 1]
			f[3 * (k - 1) + 2] = u[k]
		_fans[n] = f
		fv = f
	var pts: PackedVector2Array = Transform2D(Vector2(r, 0.0), Vector2(0.0, r), c) * (fv as PackedVector2Array)
	if _tgc_cols.size() != pts.size():
		_tgc_cols.resize(pts.size())
	_tgc_cols.fill(col)
	b.tri_pts.append_array(pts)
	b.tri_cols.append_array(_tgc_cols)


## 판정 섬광(판정 틱부터 0.12초): THREAT_HI 채움 + THREAT_CORE 테, 점점 사라짐.
func _th_flash(b: TL, f: int, k01: float) -> void:
	var a: float = 1.0 - k01
	var c: Vector2 = Vector2(fl_x[f], fl_y[f])
	var d: Vector2 = Vector2(fl_dx[f], fl_dy[f])
	# 무당이 밖에 있는 섬광은 채움을 낮춘다(M5 반복 2 리뷰 수정, 심사 2): 8:31 에 불덩이 예닐곱이 한꺼번에 떨어지면 화면이 연분홍 원으로 덮였다.
	# 섬광은 판정이 끝난 뒤의 그림이라 피하는 데 쓰이지 않는다 — 맞은 자리(무당 쪽)만 또렷하면 된다.
	var nk: float = 1.0
	if _far_on and not _far_boss:
		var q: Vector2 = c
		var rad: float = fl_a[f]
		if fl_shape[f] == Shape.LINE:
			q = c + d * clampf((_far_p - c).dot(d), 0.0, fl_a[f])
			rad = fl_b[f] * 0.5
		nk = lerpf(1.0, 0.4, clampf((q.distance_to(_far_p) - rad - 8.0) / 32.0, 0.0, 1.0))
	var cf: Color = Color(TH_HI, 0.5 * a * nk)
	var ce: Color = Color(TH_CORE, a * (0.4 + 0.6 * nk))
	var co: Color = Color(TH_DARK, a)
	match fl_shape[f]:
		Shape.CIRCLE, Shape.MARK:
			var r: float = fl_a[f]
			b.fill_circle(c, r, cf)
			b.circle(c, r + 1.0, co)
			b.circle(c, r, ce)
			b.circle(c, r - 1.0, ce)
		Shape.CONE:
			var half: float = fl_b[f]
			var ra: float = fl_a[f]
			var a0: float = atan2(d.y, d.x)
			b.fill_sector(c, ra, a0 - half, a0 + half, cf)
			b.arc(c, ra + 1.0, a0 - half, a0 + half, co)
			b.arc(c, ra, a0 - half, a0 + half, ce)
			b.arc(c, ra - 1.0, a0 - half, a0 + half, ce)
			b.line(c, c + Vector2(cos(a0 - half), sin(a0 - half)) * ra, ce)
			b.line(c, c + Vector2(cos(a0 + half), sin(a0 + half)) * ra, ce)
		Shape.LINE:
			var ln: float = fl_a[f]
			var w: float = maxf(fl_b[f] * 0.5, 1.0)
			var nrm: Vector2 = Vector2(-d.y, d.x)
			var e: Vector2 = c + d * ln
			if fl_b[f] <= 6.0:
				b.line(c + nrm, e + nrm, Color(TH_HI, a))
				b.line(c - nrm, e - nrm, Color(TH_HI, a))
				b.line(c, e, ce)
			else:
				b.fill_quad(c + nrm * w, e + nrm * w, e - nrm * w, c - nrm * w, cf)
				b.line(c + nrm * w, e + nrm * w, ce)
				b.line(c - nrm * w, e - nrm * w, ce)
				b.line(e + nrm * w, e - nrm * w, ce)
				b.line(c + nrm * w, c - nrm * w, ce)
		Shape.RAYS:
			var rr: float = 6.0 + 8.0 * k01
			b.fill_circle(c, rr, cf)
			b.circle(c, rr + 1.0, co)
			b.circle(c, rr, ce)


## 위험 장판·파동. 퍼짐 8틱, 마지막 1초는 테두리 점멸 + 채움 α 감소.
func _th_zone(b: TL, k: int, tick: int) -> void:
	var c: Vector2 = Vector2(z_x[k], z_y[k])
	var r: float = z_r[k]
	var age: int = tick - z_born[k]
	var ending: bool = z_t[k] < 1.0
	var blink: bool = ending and ((tick / 4) & 1) == 1
	var fa: float = clampf(z_t[k], 0.35, 1.0) if ending else 1.0
	var zk: int = z_kind[k]
	if zk == ZKind.WAVE:
		# 파동 고리: 판정 두께(±6px)를 THREAT_MID 띠로, 가운데 THREAT_HI · 양옆 THREAT · 바깥 THREAT_DARK. 맞힌 뒤에는 점멸.
		if z_hit[k] != 0 and (tick & 1) != 0:
			return
		var n: int = z_gaps[k]
		if n <= 0:
			_th_wave_arc(b, c, r, 0.0, TAU)
		else:
			var step: float = TAU / float(n)
			var hg: float = deg_to_rad(15.0)
			for g in n:
				_th_wave_arc(b, c, r, z_gap[k] + step * float(g) + hg, z_gap[k] + step * float(g + 1) - hg)
		return
	if age < 8:
		r *= float(age + 1) / 9.0            # 퍼짐(8틱)
	elif not ending:
		_th_zone_cached(b, k, c, r, zk, age)
		return
	# 채움은 낮은 α(장판 아래 무리·무당이 비쳐 보이게), 대신 테두리를 2px 로 또렷하게(장판은 오래 남아 윤곽이 먼저 읽혀야 한다).
	var fill: Color = Color(TH_MID, 0.22 * fa)
	var edge: Color = TH
	if zk == ZKind.MUL_BLACK:
		fill = Color(TH_DARK, 0.45 * fa)     # 검은 물(퇴치 뒤): 더 어둡게
		edge = TH_MID
	elif zk == ZKind.GAMUM:
		fill = Color(TH_DARK, 0.32 * fa)     # 가뭄(약한 위협): 어두운 바닥 + 점선 테
		edge = TH_MID
	b.fill_circle(c, r, fill)
	if z_dps[k] > 0.0:
		b.hatch_circle(c, r - 3.0, Color(TH, 0.34 * fa), 6.0, float(age) * 0.05)   # 피해 장판 = 해칭
	b.circle(c, r + 1.0, Color(TH_DARK, 0.9 * fa))
	var ea: float = (0.45 if blink else 1.0) * fa
	if zk == ZKind.GAMUM:
		b.dash_circle(c, r, Color(edge, ea), 3.0, 3.0)
	else:
		b.circle(c, r, Color(edge, ea))
		b.circle(c, r - 1.0, Color(edge, ea))


# 재설계 M3 P(성능, 그림 불변): 다 퍼졌고(8틱+) 끝나 가지 않는 장판은 모양·색이 틱마다 같다 → 채움·테두리를 장판 칸마다
# 작은 ThreatLayer 두 개(채움 / 테두리)에 한 번 만들어 두고 merge(append_array)만 한다. 해칭은 흐르지만(위상 = 나이·0.05) 20틱마다
# 같은 모양이라 위상 칸마다 한 번 만들어 둔다. 채움 → 해칭 → 테두리 순서로 이어 붙여 그리기 순서는 예전과 같다.
# 칸 재사용·종류 전환·반경 변경은 서명(태어난 틱·반경·자리·종류·피해 여부)으로 알아채 다시 만든다. 퍼지는 8틱·끝 1초는 예전처럼 매 틱 새로.
var _zc_fill: Array = []                    # 칸 → TL(채움) 또는 null
var _zc_edge: Array = []                    # 칸 → TL(테두리)
var _zc_far: Array = []                     # 칸 → TL(먼 장판: 어두운 자홍 테 한 줄)
var _zc_born: PackedInt64Array = PackedInt64Array()
var _zc_sig: Array[Vector4] = []            # (r, x, y, 종류·2 + 피해 여부)
var _zc_hatch: Array = []                   # 칸 → Array(HATCH_PERIOD) of TL(해칭 위상별) — 서명이 바뀌면 비운다
const HATCH_PERIOD: int = 20                # 해칭 위상 나이·0.05 의 소수부 주기(틱)


func _th_zone_cached(b: TL, k: int, c: Vector2, r: float, zk: int, age: int) -> void:
	if _zc_fill.size() != Z_CAP:
		_zc_fill.resize(Z_CAP)
		_zc_edge.resize(Z_CAP)
		_zc_far.resize(Z_CAP)
		_zc_born.resize(Z_CAP)
		_zc_born.fill(-1)
		_zc_sig.resize(Z_CAP)
	var dmg: bool = z_dps[k] > 0.0
	var sig: Vector4 = Vector4(r, c.x, c.y, float(zk * 2 + (1 if dmg else 0)))
	var zf: TL = _zc_fill[k]
	var ze: TL = _zc_edge[k]
	if zf == null:
		zf = TL.new()
		ze = TL.new()
		_zc_fill[k] = zf
		_zc_edge[k] = ze
		_zc_far[k] = TL.new()
		_zc_born[k] = -1
	if _zc_born[k] != z_born[k] or _zc_sig[k] != sig:
		_zc_born[k] = z_born[k]
		_zc_sig[k] = sig
		if k < _zc_hatch.size():
			_zc_hatch[k] = []
		var fill: Color = Color(TH_MID, 0.22)
		var edge: Color = TH
		if zk == ZKind.MUL_BLACK:
			fill = Color(TH_DARK, 0.45)
			edge = TH_MID
		elif zk == ZKind.GAMUM:
			fill = Color(TH_DARK, 0.32)
			edge = TH_MID
		zf.begin()
		zf.fill_circle(c, r, fill)
		ze.begin()
		ze.circle(c, r + 1.0, Color(TH_DARK, 0.9))
		if zk == ZKind.GAMUM:
			ze.dash_circle(c, r, Color(edge, 1.0), 3.0, 3.0)
		else:
			ze.circle(c, r, Color(edge, 1.0))
			ze.circle(c, r - 1.0, Color(edge, 1.0))
		var zr: TL = _zc_far[k]
		zr.begin()
		zr.circle(c, r + 1.0, Color(TH_DARK, 0.6))
		zr.circle(c, r, Color(TH_MID, 0.8))
	b.merge(zf)
	if _far_on and _far_of(c.distance_to(_far_p) - r) >= 0.5:
		b.merge(_zc_far[k])                     # 먼 장판: 해칭 없이 테 한 줄
		return
	if dmg:
		# 피해 장판 = 해칭(흐름): 위상 = 나이·0.05 의 소수부 → 20틱 주기로 같은 모양. 주기 안 칸마다 한 번 만들어 둔다.
		if _zc_hatch.size() != Z_CAP:
			_zc_hatch.resize(Z_CAP)
		var hv: Variant = _zc_hatch[k]
		var hs: Array = hv if hv is Array else []
		if hs.size() != HATCH_PERIOD:
			hs = []
			hs.resize(HATCH_PERIOD)
			_zc_hatch[k] = hs
		var hi: int = posmod(age, HATCH_PERIOD)
		var zh: TL = hs[hi]
		if zh == null:
			zh = TL.new()
			hs[hi] = zh
			zh.hatch_circle(c, r - 3.0, Color(TH, 0.34), 6.0, float(age) * 0.05)
		b.merge(zh)
	b.merge(ze)


func _th_wave_arc(b: TL, c: Vector2, r: float, a0: float, a1: float) -> void:
	b.fill_band(c, r - 5.0, r + 5.0, a0, a1, Color(TH_MID, 0.32))
	b.arc(c, r + 2.0, a0, a1, TH_DARK)
	b.arc(c, r + 1.0, a0, a1, TH)
	b.arc(c, r, a0, a1, TH_HI)
	b.arc(c, r - 1.0, a0, a1, TH)
	b.arc(c, r - 2.0, a0, a1, TH_DARK)


# ─── 용의 불씨 낙하(재설계 M3 반복 2, 패키지 O — 렌더 전용, 시뮬 무관) ────────────────────
## Events.omen &"fire_rain" {points, radius_px, telegraph_sec}: 판정은 그대로 예고 원(add_tg CIRCLE·HIT, 위 _th_tg 의 자홍 쓸기 1.0초)이 한다.
## 여기서는 예고 마지막 FR_FALL_S 동안 하늘(오른쪽 위 FR_FROM)에서 불씨가 가속하며 떨어져 판정 순간 원 가운데에 닿게 그린다.
## 용의 불은 위협이라 자홍(04 §2 '용 갈기·눈·불'): 먹 자홍 테 + 자홍 + 코어, 꼬리 줄. 닿으면 무해한 주황 숯 자국·불티
## (vfx/atmosphere.gd scorch_mark — 장식 불은 주황). 시각은 Game.time_sec()(시뮬 시계: 멈춤·배속을 따른다).
const FR_FALL_S: float = 0.45
const FR_FROM: Vector2 = Vector2(36.0, -170.0)
var _fr: Array[Dictionary] = []


func _on_omen_fr(kind: StringName, p: Dictionary) -> void:
	if kind != &"fire_rain":
		return
	var pts: Variant = p.get("points", null)
	if not (pts is PackedVector2Array) or (pts as PackedVector2Array).is_empty():
		return
	_fr.append({"pts": pts, "t0": Game.time_sec(), "tele": maxf(0.5, float(p.get("telegraph_sec", 1.0))),
		"r": float(p.get("radius_px", 40.0)), "hit": false})


## 낙하 순간 숯 자국, 끝난 낙하 정리(렌더 프레임마다).
func _fr_step() -> void:
	var now: float = Game.time_sec()
	for k in range(_fr.size() - 1, -1, -1):
		var f: Dictionary = _fr[k]
		var e: float = now - float(f["t0"])
		var tele: float = float(f["tele"])
		if not bool(f["hit"]) and e >= tele:
			f["hit"] = true
			var vp: VfxPlayer = Game.vfx as VfxPlayer
			if vp != null and vp.atmosphere != null:
				for c: Vector2 in (f["pts"] as PackedVector2Array):
					vp.atmosphere.scorch_mark(c, float(f["r"]) * 0.5)
		if e > tele + 0.5 or e < -1.0:
			_fr.remove_at(k)


func _th_fire_rain(b: TL) -> void:
	var now: float = Game.time_sec()
	var u: Vector2 = FR_FROM.normalized()
	for f: Dictionary in _fr:
		var e: float = now - float(f["t0"])
		var tele: float = float(f["tele"])
		var q: float = (e - (tele - FR_FALL_S)) / FR_FALL_S
		if q < 0.0 or q >= 1.0:
			continue
		var qq: float = q * q                                    # 가속하며 떨어진다
		for c: Vector2 in (f["pts"] as PackedVector2Array):
			if not _on_view(c, 200.0):
				continue
			var s: Vector2 = c + FR_FROM
			var pos: Vector2 = s.lerp(c, qq)
			var tl: float = minf(40.0, (pos - s).length())
			if tl > 6.0:
				b.line(pos + u * 5.0 + Vector2(1, 1), pos + u * tl + Vector2(1, 1), Color(TH_DARK, 0.9))
				b.line(pos + u * 5.0, pos + u * tl, Color(TH_MID, 0.95))
				b.line(pos + u * 5.0, pos + u * tl * 0.5, TH)
			var r: float = 3.5 + 1.5 * q                              # 가까워질수록 조금 커진다
			b.fill_circle(pos, r + 1.0, TH_DARK)
			b.fill_circle(pos, r, TH)
			b.fill_circle(pos, r * 0.5, TH_CORE)
