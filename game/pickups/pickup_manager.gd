class_name PickupManager
extends Node2D
## 원혼 구슬(경험치) + 필드 픽업(공물·호신부·초혼발·명줄 실타래·엽전·넋·길흉 상자·넋함·가짜 엽전/공물·여우구슬). 소유: enemies.
## 개체는 노드가 아니다(SoA). 구슬은 MultiMesh 3장(소/중/대), 픽업은 자식 노드 1개의 _draw 일괄.
##
## 구슬: 퇴치 100% / 해원 60% 드롭(design/14 §3.6.4). 흡인 반경 = stat_chohon(u). 획득 → Game.add_xp.
##   상한 = combat_core.xp.orb_merge_count(300, 캐논 D-45): 넘으면 2u 안 구슬에 값 합산(크기 단계 상승), 근처에 없으면
##   무당에게서 먼 구슬 하나를 새 자리로 옮겨 합친다(값 보존 — 경험치는 사라지지 않는다).
## 픽업 드롭표: enemies.json drops(07 2.9) × 점괘/100. 상자 등급: combat_core.chest(02 18.1). 재화 양: meta_economy.income(09).
##
## 공개 API
##   spawn_orb(pos, value)                     구슬 1개(상한이면 병합)
##   pull_all(pos := 무당, r_px := -1)         반경 안(음수 = 전부) 구슬을 흡인 상태로(초혼발·방울 오라)
##   spawn_special(kind, pos, life_s := 0) -> int   픽업 1개(0 = 수명 없음). kind = pick_* / box_* / cur_* 또는 별칭
##                                             &"talisman_bomb"(= pick_byeoksa_bujeok 벽사 부적) · &"vacuum"(= pick_chohon_bal 초혼발).
##                                             M3(Package I) 시간 드롭은 이 함수로 놓는다(예: spawn_special(&"talisman_bomb", 무당 + (40, 0))).
##   blast_on · blast_c · blast_r · blast_r_prev · blast_rmax · blast_t   벽사 부적 충격파 상태(읽기 전용 — 연출 vfx/mass_fx.gd 가 따라 그린다)
##   find_special(kind, pos, r_px) -> int      가장 가까운 픽업 인덱스(-1). 아귀·역귀 떼·손님 NPC 가 공물을 찾는다
##   special_pos(i) -> Vector2 ; take_special(i) -> bool   적이 먹어 없앰(보상·신호 없음)
##   spawn_coins(pos, total, n, radius_px)     엽전 n 개를 흩뿌림(합계 total)
##   spawn_neok(pos, total, n)                 넋 n 개(곧바로 무당에게 날아온다)
##   spawn_box(kind, pos, bonus, sub := 0)     상자. bonus = 확정 부가 재화, sub 0 정예 / 1 원귀 / 2 중간보스 / 3 보스
##   clear_all() ; count(구슬 수) ; special_count ; 읽기 전용 px py alive ; CAPACITY
##   yeopjeon_run / neok_box_run / boxes_opened   이번 런 누계(HUD·정산 표시용. 메타 정산은 처치 수로 따로 셈한다)
## 신호: Events.pickup_collected(kind, value, pos) — 구슬 제외 모든 픽업. Events.box_opened(...) — 상자 개봉 결과.
##
## 2026-12-10 스테이지 1 재설계 M1-C(docs/redesign/04-art-direction.md §2·§3·§4) — 그리기만(시뮬·드롭·병합 무변경):
##   · 층: Pickups z3 = 모든 몹(z0..1) 위, 무당(z4) 아래 — 구슬이 무리 밑에 묻히지 않는다.
##   · 구슬 = 코드 그림(pickups/orb_glow.gdshader): 소 청록 #4fe3c1 + 흰 심 / 중 금 #ffd75a / 대 연금 #fff4c4 + 금 고리. 빨강 구슬 폐지.
##   · 상자·부적(호신부·초혼발·명줄) = 금 #e8b931 바닥 빛 + 작은 흰 빛기둥(숨쉬듯 ±3px).
##
## 2026-12-10 M2-E(타격·처치 손맛 + 대량 처치 픽업):
##   · 벽사 부적(pick_byeoksa_bujeok, talisman bomb): 줍는 순간 무당 자리에서 금 충격파가 combat_core pickups.pick_byeoksa_bujeok
##     radius_u 까지 expand_s 동안 퍼진다(시뮬 — 틱 17, 반경은 ease-out sine). 파면 안 일반·하위 잡귀는 거리 순서대로 퇴치
##     (force_toechi cause &"talisman"), 정예(원귀 포함)는 최대 한 × elite_dmg_ratio 붉은 피해 1번, 중간보스·보스·보스 부위는 무관. 난수 없음.
##   · 정예 처치 드롭: 벽사 부적 elite_drop(40%) · 초혼발 pick_chohon_bal.elite_drop(20%), 각 화면 상한. 점괘 배율.
##   · 처치 구슬 분수: 처치 자리 몸 가운데에서 xp.orb_pop_s 동안 포물선으로 튀어 나와 흩어진 자리에 떨어진다(그동안 흡인·획득 없음 — 시뮬).
##   · 초혼발 흡인 중 구슬마다 금 줄(렌더 전용, 160개 상한).
##   · 디버그(명령줄, 시뮬 시각 기준): --m2-talisman-at=초[,초] · --m2-vacuum-at=초[,초] 이면 그때 무당 곁에 놓는다(캡처 확인용).

const CAPACITY: int = 384            # 구슬 저장소(병합 상한 300 + 여유)
const SP_CAP: int = 96               # 필드 픽업 저장소
const GRID_SIZE: int = 1024
const GRID_MASK: int = 1023
const GRID_CELL: float = 64.0        # 병합 반경 2u
const PEND_CAP: int = 8
const FX_CAP: int = 32
const FX_TICKS: int = 9
const POP_TICKS: int = 12            # 드롭 튐(렌더 전용)

enum Pk { GONGMUL, HOSINBU, CHOHON, MYEONGJUL, BOX_GIL, BOX_NEOK, YEOPJEON, NEOK, GAJJA_YEOP, GAJJA_GONG, YEOU, BYEOKSA }
const KIND_IDS: Array[StringName] = [&"pick_gongmul", &"pick_hosinbu", &"pick_chohon_bal", &"pick_myeongjul_sil", &"box_gilhyung", &"box_neokham",
	&"cur_yeopjeon", &"cur_neok", &"pick_gajja_yeopjeon", &"pick_gajja_gongmul", &"pick_yeou_guseul", &"pick_byeoksa_bujeok"]
## spawn_special 별칭(M2-E 공개 API). Package I(M3) 시간 드롭이 쓴다.
const KIND_ALIAS: Dictionary = {&"talisman_bomb": &"pick_byeoksa_bujeok", &"talisman": &"pick_byeoksa_bujeok", &"vacuum": &"pick_chohon_bal"}
const BLAST_Q_CAP: int = 512

# --- 구슬 SoA(읽기 전용 공개: px py alive) ---
var px: PackedFloat32Array = PackedFloat32Array()
var py: PackedFloat32Array = PackedFloat32Array()
var val: PackedFloat32Array = PackedFloat32Array()
var spd: PackedFloat32Array = PackedFloat32Array()
var alive: PackedByteArray = PackedByteArray()
var count: int = 0
var _ppx: PackedFloat32Array = PackedFloat32Array()
var _ppy: PackedFloat32Array = PackedFloat32Array()
var _ox: PackedFloat32Array = PackedFloat32Array()       # 드롭 튐 시작점
var _oy: PackedFloat32Array = PackedFloat32Array()
var _mag: PackedByteArray = PackedByteArray()            # 1 = 흡인 중
var _born: PackedInt32Array = PackedInt32Array()
var _flash: PackedInt32Array = PackedInt32Array()        # 병합 번쩍 시작 틱
var _act: PackedInt32Array = PackedInt32Array()          # 밀집 활성 목록
var _act_pos: PackedInt32Array = PackedInt32Array()
var _free: PackedInt32Array = PackedInt32Array()
var _free_n: int = 0
var _gh: PackedInt32Array = PackedInt32Array()           # 병합용 격자 해시(정지 구슬만)
var _gn: PackedInt32Array = PackedInt32Array()
var _gb: PackedInt32Array = PackedInt32Array()           # 구슬이 든 버킷(-1 = 해시에 없음)
var _scan: int = 0

# --- 필드 픽업 SoA ---
var s_alive: PackedByteArray = PackedByteArray()
var s_kind: PackedByteArray = PackedByteArray()
var s_sub: PackedByteArray = PackedByteArray()
var s_st: PackedByteArray = PackedByteArray()            # 0 놓임 / 1 무당에게 날아감
var s_x: PackedFloat32Array = PackedFloat32Array()
var s_y: PackedFloat32Array = PackedFloat32Array()
var s_ppx: PackedFloat32Array = PackedFloat32Array()
var s_ppy: PackedFloat32Array = PackedFloat32Array()
var s_ox: PackedFloat32Array = PackedFloat32Array()
var s_oy: PackedFloat32Array = PackedFloat32Array()
var s_val: PackedFloat32Array = PackedFloat32Array()
var s_spd: PackedFloat32Array = PackedFloat32Array()
var s_life: PackedFloat32Array = PackedFloat32Array()
var s_born: PackedInt32Array = PackedInt32Array()
var s_auto: PackedInt32Array = PackedInt32Array()        # 이 틱부터 저절로 날아옴(-1 없음)
var special_count: int = 0
var _kind_n: PackedInt32Array = PackedInt32Array()

# --- 상자 개봉 뒤 지연 분출(엽전·넋) ---
var _pd_tick: PackedInt32Array = PackedInt32Array()
var _pd_kind: PackedByteArray = PackedByteArray()
var _pd_x: PackedFloat32Array = PackedFloat32Array()
var _pd_y: PackedFloat32Array = PackedFloat32Array()
var _pd_amt: PackedFloat32Array = PackedFloat32Array()
var _pd_n: PackedInt32Array = PackedInt32Array()
var _pd_count: int = 0

# --- 획득 반짝(렌더 전용 링 버퍼) ---
var _fx_x: PackedFloat32Array = PackedFloat32Array()
var _fx_y: PackedFloat32Array = PackedFloat32Array()
var _fx_t: PackedInt32Array = PackedInt32Array()
var _fx_c: PackedByteArray = PackedByteArray()
var _fx_head: int = 0

# --- 이번 런 누계 ---
var yeopjeon_run: int = 0
var neok_box_run: int = 0
var boxes_opened: int = 0
var _myeongjul_dropped: int = 0

# --- 파라미터(데이터) ---
var _max_spd: float = 12.0 * 32.0
var _accel: float = 0.25
var _merge_n: int = 300
var _merge_r: float = 64.0
var _tier_m: float = 5.0
var _tier_l: float = 20.0
var _haewon_orb_p: float = 0.6
var _pull_t: float = 0.0
var _pull_time: float = 1.5
var _heal_gongmul: float = 0.2
var _p_gong_c: float = 0.0025
var _p_gong_e: float = 0.15
var _n_gong_m: int = 2
var _p_hos_c: float = 0.001
var _p_hos_e: float = 0.04
var _p_hos_m: float = 0.3
var _p_hos_hwe: float = 0.01
var _hos_after: float = 180.0
var _p_cho_c: float = 0.0003
var _p_cho_e: float = 0.05
var _p_cho_m: float = 0.5
var _cho_max: int = 2
var _p_myeong_e: float = 0.005
var _p_myeong_m: float = 0.1
var _myeong_max: int = 1
var _box_coins: int = 7
var _fallback_coin: float = 20.0
# 재설계 M4 P1(07 점수표 M3 반복 2 이월): 스테이지 1 은 boss.pre_clear_sec(9:45)부터 결과 화면까지 땅에 새 상자를 놓지 않는다
# (용 등장·싸움 중 상자 화면이 끼어들지 않게). 정예·중간보스 상자의 확정 부가 재화(넋·엽전)는 그 자리에서 바로 준다.
# 흑룡 처치(cause &"dragon", 05 §7.6)는 구슬·상자를 아무것도 내지 않는다 — 처치 연출(N)이 그림으로만 분출한다.
var _no_box_after: float = -1.0
var stat_box_suppressed: int = 0
# M2-E 벽사 부적·구슬 분수(combat_core pickups.pick_byeoksa_bujeok · xp.orb_pop_*)
var _p_byeoksa_e: float = 0.4
var _byeoksa_max: int = 2
var _blast_dur: float = 0.5
var _blast_elite_ratio: float = 0.3
var _orb_pop_ticks: int = 15
var _orb_pop_h: Vector2 = Vector2(12, 20)
var _orb_scatter: Vector2 = Vector2(10, 7)

# --- M2-E 벽사 부적 충격파(시뮬 상태 — 공개는 읽기 전용) ---
var blast_on: bool = false
var blast_c: Vector2 = Vector2.ZERO
var blast_r: float = 0.0
var blast_r_prev: float = 0.0
var blast_rmax: float = 400.0
var blast_t: float = 0.0
var _bq: PackedInt32Array = PackedInt32Array()
var _blast_hit: PackedInt32Array = PackedInt32Array()      # 이번 파면에 이미 맞은 정예 핸들
var _blast_hit_n: int = 0
var stat_blasts: int = 0
var stat_blast_kills: int = 0
var stat_blast_elite: int = 0
var stat_drop_byeoksa: int = 0
var stat_drop_chohon: int = 0
var _dbg_tal: PackedFloat32Array = PackedFloat32Array()     # 디버그 놓기 시각(초)
var _dbg_vac: PackedFloat32Array = PackedFloat32Array()
var _dbg_tal_i: int = 0
var _dbg_vac_i: int = 0
var _xp_cache: Dictionary = {}       # species -> xp
var _tier_cache: Dictionary = {}     # species -> 정의 등급(원귀 판별)

# --- 그리기 ---
var _mm: Array[MultiMeshInstance2D] = []
var _mm_frames: PackedInt32Array = PackedInt32Array()
var _items: Node2D = null
var _icons: Array[Texture2D] = []
var _fx_coin: Dictionary = {}
var _fx_neok: Dictionary = {}
var _fx_box_g: Dictionary = {}
var _fx_box_n: Dictionary = {}
const _C_SHADOW: Color = Color(14.0 / 255.0, 11.0 / 255.0, 22.0 / 255.0, 0.45)
# 획득 반짝 색: 0 한지 / 1 금(중 구슬·엽전) / 2 백(넋) / 3 청록 / 4 연금(대 구슬·부적 — M1-C: 예전 jk-hi 빨강 #e4604f 폐지)
const _FX_COL: Array[Color] = [Color("#e9dcc0"), Color("#ffd75a"), Color("#f2ece0"), Color("#4fe3c1"), Color("#fff4c4")]
# M1-C 구슬 코드 그림(quad 한 변 px, 홀수 = 중심 픽셀) · 상자·부적 빛
const PICKUP_Z: int = 3
const ORB_QUAD: PackedInt32Array = [11, 13, 17]
const _C_GLOW: Color = Color(0.9098, 0.7255, 0.1922)        # 금 #e8b931(상자·부적 바닥 빛)
const _C_PILLAR: Color = Color(1.0, 0.9804, 0.9412)         # 흰 심 #fffaf0(빛기둥)
const _PILLAR_A: PackedFloat32Array = [0.62, 0.38, 0.16]     # 빛기둥 3단 알파(아래 → 위)

# 픽셀 아이콘 팔레트(ART_STYLE 3.1 마스터 색만)
const _PAL: Dictionary = {
	"k": "#1a1a1a", "a": "#6a4a12", "b": "#a97c1b", "c": "#e8b931", "d": "#f5d66b", "e": "#fff1b8",
	"r": "#8c1f22", "R": "#c8322d", "s": "#e4604f", "h": "#857154", "H": "#b29d76", "j": "#d2c19c", "J": "#e9dcc0",
	"t": "#1d5a58", "T": "#2f8c86", "u": "#55b8aa", "U": "#9fe0d4", "g": "#556046", "G": "#727f5f",
}
const _ICON_GONGMUL: PackedStringArray = [
	"................",
	"......kkkk......",
	".....kRsRRk.....",
	"....kkRRRrkk....",
	"...kJJkkkkJJk...",
	"..kJJJJjjJJJJk..",
	"..kjJJJJJJJJjk..",
	"...kkkkkkkkkk...",
	"..kbcdccccccbk..",
	"...kbbbbbbbbk...",
	"....kkabbakk....",
	".....kabbak.....",
	"....kabbbbak....",
	"....kkkkkkkk....",
	"................",
	"................"]
const _ICON_HOSINBU: PackedStringArray = [
	"................",
	"....kkkkkkkk....",
	"....kdddddck....",
	"....kdRRRRck....",
	"....kddRRdck....",
	"....kdRRRRck....",
	"....kdRddRck....",
	"....kddRRdck....",
	"....kdRRRRck....",
	"....kddRRdck....",
	"....kdRddRck....",
	"....kcddddbk....",
	"....kcccbbbk....",
	"....kkkkkkkk....",
	"................",
	"................"]
const _ICON_CHOHON: PackedStringArray = [
	"................",
	"..k.............",
	".kak.kkkkkkk....",
	".kbkkJJJJJJjk...",
	".kbkJJJuuJJJjk..",
	".kbkJJuUUuJJjk..",
	".kbkJJJuuJJjk...",
	".kbkkJJJJJjk....",
	".kbk.kkjJjk.....",
	".kbk...kjk......",
	".kbk....k.......",
	".kbk............",
	".kak............",
	".kak............",
	"..k.............",
	"................"]
const _ICON_MYEONGJUL: PackedStringArray = [
	"................",
	".....kkkkk......",
	"....kRsRsRk.....",
	"...kRsRRsRRk....",
	"..kRRsRsRRsRk...",
	"..ksRRsRRsRRk...",
	"..kRsRRsRsRRk...",
	"..kRRsRRsRRrk...",
	"..krRRsRsRrrk...",
	"...krRRsRrrk....",
	"....krrrrrk.kk..",
	".....kkkkkkRRk..",
	"..........ksRk..",
	"...........kk...",
	"................",
	"................"]
# M2-E 벽사 부적: 금 종이(c·e) + 붉은 부(符) 획 + 아래 붉은 술. 호신부(연금 종이 d + 붉은 무늬)와 색·술로 갈린다.
const _ICON_BYEOKSA: PackedStringArray = [
	"................",
	".....kkkkkk.....",
	"....kcccccck....",
	"....kcRRRRck....",
	"....kceeeeck....",
	"....kceRReck....",
	"....kcRRRRck....",
	"....kceRReck....",
	"....kcReeRck....",
	"....kceRReck....",
	"....kcRRRRck....",
	"....kceeeeck....",
	"....kbbbbbbk....",
	".....kkRRkk.....",
	"......kRrk......",
	".......kk......."]
const _ICON_YEOU: PackedStringArray = [
	"................",
	"................",
	".....kkkkkk.....",
	"....kcdddddk....",
	"...kcUUUUUudk...",
	"..kcUUeeUUuuck..",
	"..kdUeeUUuuTck..",
	"..kdUUUUuuTTck..",
	"..kduUUuuTTtck..",
	"..kduuuuTTttck..",
	"...kcuTTTttck...",
	"....kccttcck....",
	".....kkkkkk.....",
	"................",
	"................",
	"................"]


func _ready() -> void:
	z_index = PICKUP_Z                       # M1-C: 몹(z0..1) 위·무당(z4) 아래(04 §3 픽업 z3)
	for a: String in ["px", "py", "val", "spd", "_ppx", "_ppy", "_ox", "_oy"]:
		var arr: PackedFloat32Array = PackedFloat32Array()
		arr.resize(CAPACITY)
		set(a, arr)
	for a2: String in ["_born", "_flash", "_act", "_act_pos", "_free", "_gn", "_gb"]:
		var ia: PackedInt32Array = PackedInt32Array()
		ia.resize(CAPACITY)
		set(a2, ia)
	alive.resize(CAPACITY)
	_mag.resize(CAPACITY)
	_gh.resize(GRID_SIZE)
	for a3: String in ["s_x", "s_y", "s_ppx", "s_ppy", "s_ox", "s_oy", "s_val", "s_spd", "s_life"]:
		var sa: PackedFloat32Array = PackedFloat32Array()
		sa.resize(SP_CAP)
		set(a3, sa)
	for a4: String in ["s_alive", "s_kind", "s_sub", "s_st"]:
		var sb: PackedByteArray = PackedByteArray()
		sb.resize(SP_CAP)
		set(a4, sb)
	s_born.resize(SP_CAP)
	s_auto.resize(SP_CAP)
	_kind_n.resize(KIND_IDS.size())
	_pd_tick.resize(PEND_CAP)
	_pd_kind.resize(PEND_CAP)
	_pd_x.resize(PEND_CAP)
	_pd_y.resize(PEND_CAP)
	_pd_amt.resize(PEND_CAP)
	_pd_n.resize(PEND_CAP)
	_fx_x.resize(FX_CAP)
	_fx_y.resize(FX_CAP)
	_fx_t.resize(FX_CAP)
	_fx_c.resize(FX_CAP)
	_bq.resize(BLAST_Q_CAP)
	_blast_hit.resize(64)
	_dbg_tal = _dbg_times("m2-talisman-at")
	_dbg_vac = _dbg_times("m2-vacuum-at")
	_reset_state()
	_load_params()
	_build_draw()
	Events.enemy_killed.connect(_on_enemy_killed)


func _dbg_times(key: String) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var v: String = DebugTools.arg(key)
	if v == "":
		return out
	for part: String in v.split(",", false):
		out.append(float(part))
	out.sort()
	return out


func _reset_state() -> void:
	alive.fill(0)
	_mag.fill(0)
	_gh.fill(-1)
	_gb.fill(-1)
	_act_pos.fill(-1)
	count = 0
	_free_n = CAPACITY
	for i in CAPACITY:
		_free[i] = CAPACITY - 1 - i
	s_alive.fill(0)
	_kind_n.fill(0)
	special_count = 0
	_pd_count = 0
	_fx_t.fill(-100000)
	_pull_t = 0.0
	_scan = 0
	blast_on = false
	blast_r = 0.0
	blast_r_prev = 0.0
	blast_t = 0.0
	_blast_hit_n = 0
	_dbg_tal_i = 0
	_dbg_vac_i = 0
	_oq_x.clear()
	_oq_y.clear()
	_oq_v.clear()
	_oq_head = 0


var _xpc_t: PackedFloat32Array = PackedFloat32Array()   # 경험치 배율 곡선(waves_stage1.xp_curve) 시각
var _xpc_m: PackedFloat32Array = PackedFloat32Array()   # 같은 칸의 배율


## 경험치 배율(곡선 직선 보간, 첫 점 앞·끝 점 뒤는 끝값).
func _xp_mult(t: float) -> float:
	var n: int = _xpc_t.size()
	if t <= _xpc_t[0]:
		return _xpc_m[0]
	for i in range(1, n):
		if t < _xpc_t[i]:
			var k: float = (t - _xpc_t[i - 1]) / maxf(0.001, _xpc_t[i] - _xpc_t[i - 1])
			return lerpf(_xpc_m[i - 1], _xpc_m[i], k)
	return _xpc_m[n - 1]


func _load_params() -> void:
	_max_spd = Data.num("combat_core", "xp.magnet_max_speed_u", 12.0) * K.UNIT_PX
	_accel = maxf(0.01, Data.num("combat_core", "xp.magnet_accel_time", 0.25))
	_merge_n = clampi(int(Data.num("combat_core", "xp.orb_merge_count", 300)), 8, CAPACITY - 8)
	_merge_r = minf(GRID_CELL, Data.num("combat_core", "xp.orb_merge_radius_u", 2.0) * K.UNIT_PX)
	var tm: Variant = Data.get_value("combat_core", "xp.orb_tiers.medium", null)
	if tm is Array and tm.size() > 0:
		_tier_m = float(tm[0])
	var tl: Variant = Data.get_value("combat_core", "xp.orb_tiers.large", null)
	if tl is Array and tl.size() > 0:
		_tier_l = float(tl[0])
	_pull_time = Data.num("combat_core", "pickups.pick_chohon_bal.pull_time", 1.5)
	_heal_gongmul = Data.num("combat_core", "pickups.pick_gongmul.heal", 0.2)
	_p_gong_c = Data.num("enemies", "drops.pick_gongmul.common", 0.0025)
	_p_gong_e = Data.num("enemies", "drops.pick_gongmul.elite", 0.15)
	_n_gong_m = int(Data.num("enemies", "drops.pick_gongmul.mboss.guaranteed", 2))
	_p_hos_c = Data.num("enemies", "drops.pick_hosinbu.common", 0.001)
	_p_hos_e = Data.num("enemies", "drops.pick_hosinbu.elite", 0.04)
	_p_hos_m = Data.num("enemies", "drops.pick_hosinbu.mboss", 0.3)
	_p_hos_hwe = Data.num("enemies", "drops.pick_hosinbu.override.enm_hwehwe_gwisin", 0.01)
	_p_cho_c = Data.num("enemies", "drops.pick_chohon_bal.common", 0.0003)
	_p_cho_e = Data.num("combat_core", "pickups.pick_chohon_bal.elite_drop", Data.num("enemies", "drops.pick_chohon_bal.elite", 0.05))   # M2-E 20%
	_p_cho_m = Data.num("enemies", "drops.pick_chohon_bal.mboss", 0.5)
	_cho_max = int(Data.num("enemies", "drops.pick_chohon_bal.max_on_screen", 2))
	_p_myeong_e = Data.num("enemies", "drops.pick_myeongjul_sil.elite", 0.005)
	_p_myeong_m = Data.num("enemies", "drops.pick_myeongjul_sil.mboss", 0.1)
	_myeong_max = int(Data.num("combat_core", "pickups.pick_myeongjul_sil.max_per_run", 1))
	_box_coins = int(Data.num("combat_core", "chest.box_gilhyung.coins", 7))
	_fallback_coin = Data.num("meta_economy", "income.yeopjeon_sources.box_fallback_per_slot", 20.0)
	_no_box_after = -1.0 if Game.tutorial_mode else Data.num("waves_stage1", "boss.pre_clear_sec", -1.0)
	_oq_per_tick = maxi(1, int(Data.num("waves_stage1", "boss.pre_clear_rule.orb_spawn_per_tick", 40)))
	_p_byeoksa_e = Data.num("combat_core", "pickups.pick_byeoksa_bujeok.elite_drop", 0.4)
	_byeoksa_max = int(Data.num("combat_core", "pickups.pick_byeoksa_bujeok.max_on_screen", 2))
	_blast_dur = maxf(0.05, Data.num("combat_core", "pickups.pick_byeoksa_bujeok.expand_s", 0.5))
	_blast_elite_ratio = Data.num("combat_core", "pickups.pick_byeoksa_bujeok.elite_dmg_ratio", 0.3)
	blast_rmax = Data.num("combat_core", "pickups.pick_byeoksa_bujeok.radius_u", 12.5) * K.UNIT_PX
	_orb_pop_ticks = maxi(1, int(roundf(Data.num("combat_core", "xp.orb_pop_s", 0.25) * K.TICK_HZ)))
	var ph: Variant = Data.get_value("combat_core", "xp.orb_pop_h_px", null)
	if ph is Array and (ph as Array).size() >= 2:
		_orb_pop_h = Vector2(float(ph[0]), float(ph[1]))
	var sc: Variant = Data.get_value("combat_core", "xp.orb_scatter_px", null)
	if sc is Array and (sc as Array).size() >= 2:
		_orb_scatter = Vector2(float(sc[0]), float(sc[1]))
	# 시각별 경험치 배율(waves_stage1.xp_curve [[게임초, 배율], …], 사이는 직선 보간, 끝 밖은 끝값). 없거나 연습 굿판이면 1.
	# 03 §4 레벨 목표(6:00 16 · 9:00 22 · 10:00 24)를 초반 3분을 굶기지 않고 맞추려고(M3 I 요청).
	_xpc_t.clear()
	_xpc_m.clear()
	var xc: Variant = Data.get_value("waves_stage1", "xp_curve", null)
	if xc is Array and not Game.tutorial_mode:
		for e: Variant in xc:
			if e is Array and (e as Array).size() >= 2:
				_xpc_t.append(float(e[0]))
				_xpc_m.append(float(e[1]))


func _build_draw() -> void:
	# M1-C: 구슬 3단계 = 코드 그림 셰이더(텍스처 없음, 단계마다 MultiMesh 1장 = draw call 1). 예전 시트(vfx_orb_*, 대 = 빨강)는 쓰지 않는다.
	var shader: Shader = load("res://pickups/orb_glow.gdshader") as Shader
	var names: PackedStringArray = ["small", "mid", "large"]
	for t in 3:
		var q: int = ORB_QUAD[t]
		var h: int = q / 2
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("quad_px", float(q))
		mat.set_shader_parameter("tier", t)
		var mmi: MultiMeshInstance2D = MultiMeshInstance2D.new()
		mmi.name = "MM_orb_" + names[t]
		mmi.material = mat
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_custom_data = true
		mm.mesh = _quad(Vector2(-h, -h), Vector2(q, q))
		mm.instance_count = CAPACITY
		mm.visible_instance_count = 0
		mmi.multimesh = mm
		add_child(mmi)
		_mm.append(mmi)
		_mm_frames.append(1)
	_fx_coin = VfxLib.get_fx(&"vfx_yeopjeon_spin")
	_fx_neok = VfxLib.get_fx(&"vfx_neok_pickup")
	_fx_box_g = VfxLib.get_fx(&"vfx_box_gilhyung_open")
	_fx_box_n = VfxLib.get_fx(&"vfx_box_neokham_open")
	_icons.resize(KIND_IDS.size())
	_icons[Pk.GONGMUL] = _icon("gongmul", _ICON_GONGMUL)
	_icons[Pk.GAJJA_GONG] = _icons[Pk.GONGMUL]
	_icons[Pk.HOSINBU] = _icon("hosinbu", _ICON_HOSINBU)
	_icons[Pk.CHOHON] = _icon("chohon", _ICON_CHOHON)
	_icons[Pk.MYEONGJUL] = _icon("myeongjul", _ICON_MYEONGJUL)
	_icons[Pk.YEOU] = _icon("yeou", _ICON_YEOU)
	_icons[Pk.BYEOKSA] = _icon("byeoksa", _ICON_BYEOKSA)
	_items = Node2D.new()
	_items.name = "Items"
	_items.draw.connect(_draw_items)
	add_child(_items)


func _quad(origin: Vector2, size: Vector2) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([origin, origin + Vector2(size.x, 0), origin + size, origin + Vector2(0, size.y)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _icon(key: String, rows: PackedStringArray) -> Texture2D:
	var ck: String = "pickicon:" + key
	if AssetCache.tex.has(ck):
		return AssetCache.tex[ck]
	var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in mini(16, rows.size()):
		var line: String = rows[y]
		for x in mini(16, line.length()):
			var ch: String = line[x]
			if _PAL.has(ch):
				img.set_pixel(x, y, Color(String(_PAL[ch])))
	var t: Texture2D = ImageTexture.create_from_image(img)
	AssetCache.tex[ck] = t
	return t


func clear_all() -> void:
	_reset_state()


# ─── 드롭(Events.enemy_killed) ─────────────────────────────────────────

func _on_enemy_killed(_h: int, sp: StringName, pos: Vector2, k: StringName, _cause: StringName, tier: StringName) -> void:
	if _cause == &"dragon":
		return                                      # 흑룡 마침 처치(05 §7.6): 구슬·상자 없음(처치 연출이 그림으로만)
	var haewon: bool = k == K.KIND_HAEWON
	if not _xp_cache.has(sp):
		var def: Dictionary = Data.enemy(String(sp))
		var xv: Variant = def.get("xp", 1)
		_xp_cache[sp] = float(xv) if (xv is float or xv is int) else 1.0
		_tier_cache[sp] = String(def.get("tier", "common"))
	var xp: float = _xp_cache[sp]
	var def_tier: String = _tier_cache[sp]
	var wongwi: bool = tier == K.TIER_ELITE and (def_tier == "common" or def_tier == "minion")
	if wongwi:
		xp *= 5.0
	if xp > 0.0 and (not haewon or Rng.chance(&"drop", _haewon_orb_p)):
		spawn_orb(pos, xp)
	var luck: float = clampf(Game.stat(&"stat_jeomgwae", 100.0) / 100.0, 0.0, 3.0)
	if tier == K.TIER_COMMON or tier == K.TIER_MINION:
		if xp <= 0.0:
			return                                  # 허상 등: 드롭 없음
		# 일반 잡귀: 굴림 1회(공물 → 호신부 → 초혼발). 퇴치·해원 같은 표(07 2.9)
		var r: float = Rng.randf_s(&"drop")
		var t: float = _p_gong_c * luck
		if r < t:
			spawn_special(&"pick_gongmul", pos)
			return
		if Game.stage_sec() >= _hos_after:
			t += (_p_hos_hwe if sp == &"enm_hwehwe_gwisin" else _p_hos_c) * luck
			if r < t:
				spawn_special(&"pick_hosinbu", pos)
				return
		t += _p_cho_c * luck
		if r < t and _kind_n[Pk.CHOHON] < _cho_max:
			spawn_special(&"pick_chohon_bal", pos)
		return
	if tier == K.TIER_ELITE or tier == K.TIER_MBOSS:
		var mb: bool = tier == K.TIER_MBOSS
		var ring: int = 0
		if mb:
			for g in _n_gong_m:
				spawn_special(&"pick_gongmul", _ring_pos(pos, ring))
				ring += 1
		elif Rng.chance(&"drop", _p_gong_e * luck):
			spawn_special(&"pick_gongmul", _ring_pos(pos, ring))
			ring += 1
		if Rng.chance(&"drop", (_p_hos_m if mb else _p_hos_e) * luck):
			spawn_special(&"pick_hosinbu", _ring_pos(pos, ring))
			ring += 1
		if _kind_n[Pk.CHOHON] < _cho_max and Rng.chance(&"drop", (_p_cho_m if mb else _p_cho_e) * luck):
			stat_drop_chohon += 1
			spawn_special(&"pick_chohon_bal", _ring_pos(pos, ring))
			ring += 1
		if _myeongjul_dropped < _myeong_max and Rng.chance(&"drop", (_p_myeong_m if mb else _p_myeong_e) * luck):
			_myeongjul_dropped += 1
			spawn_special(&"pick_myeongjul_sil", _ring_pos(pos, ring))
			ring += 1
		# M2-E 벽사 부적: 정예만(중간보스는 기존 표). 굴림은 맨 끝에 — 앞 굴림 순서 그대로
		if not mb and _kind_n[Pk.BYEOKSA] < _byeoksa_max and Rng.chance(&"drop", minf(1.0, _p_byeoksa_e * luck)):
			stat_drop_byeoksa += 1
			spawn_special(&"pick_byeoksa_bujeok", _ring_pos(pos, ring))
		var sub: int = 2 if mb else (1 if wongwi else 0)
		if haewon:
			var key: String = "mboss_haewon_neokham" if mb else ("box_neokham_wongwi" if wongwi else "box_neokham_elite")
			spawn_box(&"box_neokham", pos + Vector2(0, 6), Data.num("meta_economy", "income.neok_sources." + key, 60.0), sub)
		else:
			var key2: String = "box_gilhyung_mboss" if mb else ("box_gilhyung_wongwi" if wongwi else "box_gilhyung_elite")
			spawn_box(&"box_gilhyung", pos + Vector2(0, 6), Data.num("meta_economy", "income.yeopjeon_sources." + key2, 330.0), sub)
		return
	if tier == K.TIER_BOSS:
		# 보스: 상자 2(07 8.0.2). 양은 09 합계를 개수로 나눈다
		for b in 2:
			var bp: Vector2 = pos + Vector2(-22.0 + 44.0 * float(b), 10.0)
			if haewon:
				spawn_box(&"box_neokham", bp, Data.num("meta_economy", "income.neok_sources.boss_han_neokham_total", 1500.0) * 0.5, 3)
			else:
				spawn_box(&"box_gilhyung", bp, Data.num("meta_economy", "income.yeopjeon_sources.box_gilhyung_boss_sal_total", 1800.0) * 0.5, 3)


func _ring_pos(c: Vector2, k: int) -> Vector2:
	var a: float = -PI * 0.5 + TAU * float(k) / 5.0 + 0.6
	return c + Vector2(cos(a), sin(a)) * 20.0


# ─── 구슬 ──────────────────────────────────────────────────────────────

func _bucket(cx: int, cy: int) -> int:
	return ((cx * 73856093) ^ (cy * 19349663)) & GRID_MASK


func _grid_add(i: int) -> void:
	var b: int = _bucket(int(floorf(px[i] / GRID_CELL)), int(floorf(py[i] / GRID_CELL)))
	_gn[i] = _gh[b]
	_gh[b] = i
	_gb[i] = b


func _grid_remove(i: int) -> void:
	var b: int = _gb[i]
	if b < 0:
		return
	_gb[i] = -1
	var j: int = _gh[b]
	if j == i:
		_gh[b] = _gn[i]
		return
	while j != -1:
		var nx: int = _gn[j]
		if nx == i:
			_gn[j] = _gn[i]
			return
		j = nx


## 병합 대상: 반경 안에서 가장 가까운 정지 구슬(-1 없음).
func _grid_nearest(x: float, y: float, r: float) -> int:
	var best: int = -1
	var bd: float = r * r
	var cx0: int = int(floorf((x - r) / GRID_CELL))
	var cx1: int = int(floorf((x + r) / GRID_CELL))
	var cy0: int = int(floorf((y - r) / GRID_CELL))
	var cy1: int = int(floorf((y + r) / GRID_CELL))
	for cy in range(cy0, cy1 + 1):
		for cx in range(cx0, cx1 + 1):
			var j: int = _gh[_bucket(cx, cy)]
			while j != -1:
				var dx: float = px[j] - x
				var dy: float = py[j] - y
				var d2: float = dx * dx + dy * dy
				if d2 <= bd:
					bd = d2
					best = j
				j = _gn[j]
	return best


## 살아 있는 구슬 중 pos 에 가장 가까운 칸(반지름 제한 없음, 같은 거리면 앞 칸). 없으면 −1. 흑룡 비늘 구슬이 풀이 꽉 찼을 때만(드묾).
func _nearest_any(pos: Vector2) -> int:
	var best: int = -1
	var bd: float = INF
	for q in count:
		var j: int = _act[q]
		var dx: float = px[j] - pos.x
		var dy: float = py[j] - pos.y
		var d2: float = dx * dx + dy * dy
		if d2 < bd:
			bd = d2
			best = j
	return best


func spawn_orb(pos: Vector2, value: float) -> void:
	if value <= 0.0:
		return
	if not _xpc_t.is_empty():
		value *= _xp_mult(Game.stage_sec())
	_spawn_orb_raw(pos, value)


## spawn_orb 의 본체(경험치 곡선 배율은 부른 쪽이 이미 곱함).
func _spawn_orb_raw(pos: Vector2, value: float) -> void:
	# M2-E 분수: 흩어짐 ±orb_scatter_px(Rng pickup 호출 수·순서 그대로 — 범위만 넓힘)
	var x: float = pos.x + Rng.range_s(&"pickup", -_orb_scatter.x, _orb_scatter.x)
	var y: float = pos.y + Rng.range_s(&"pickup", -_orb_scatter.y, _orb_scatter.y)
	var gt: int = Game.game_tick
	if count >= _merge_n or _free_n <= 0:
		# 상한: 2u 안 구슬에 합산(크기 단계 상승) → 없으면 먼 구슬 하나를 이 자리로 옮겨 합친다
		var j: int = _grid_nearest(x, y, _merge_r)
		if j >= 0:
			val[j] += value
			_flash[j] = gt
			return
		var v: int = _far_victim()
		if v < 0:
			val[_act[0]] += value
			return
		_grid_remove(v)
		val[v] += value
		_ox[v] = pos.x
		_oy[v] = pos.y
		px[v] = x
		py[v] = y
		_ppx[v] = x
		_ppy[v] = y
		_born[v] = gt
		_flash[v] = gt
		_grid_add(v)
		return
	_free_n -= 1
	var i: int = _free[_free_n]
	_act[count] = i
	_act_pos[i] = count
	count += 1
	px[i] = x
	py[i] = y
	_ppx[i] = x
	_ppy[i] = y
	_ox[i] = pos.x
	_oy[i] = pos.y
	val[i] = value
	spd[i] = 0.0
	_mag[i] = 0
	_born[i] = gt
	_flash[i] = -100000
	alive[i] = 1
	_grid_add(i)
	if _pull_t > 0.0:
		_magnetize(i)


## 흑룡 페이즈 전환 비늘 구슬(재설계 M4 반복 2 B): 정한 자리(pos)에 난수·경험치 곡선 배율 없이 놓는다. origin = 튀어 나오는 자리(머리).
## 상한(merge)에 걸리면 spawn_orb 처럼 가까운 구슬에 합친다. 반환 = 구슬 칸(합쳤으면 그 칸, 없으면 -1).
func spawn_orb_exact(pos: Vector2, origin: Vector2, value: float) -> int:
	if value <= 0.0:
		return -1
	var gt: int = Game.game_tick
	if count >= _merge_n or _free_n <= 0:
		var j: int = _grid_nearest(pos.x, pos.y, _merge_r)
		# M4 반복 2 리뷰 수정: 가까운 구슬이 없을 때 _act[0](맵 어디든)에 합치면 전환 보상이 끌림 밖에 남았다.
		# 빈 칸이 있으면 합치기 상한(merge)을 넘겨서라도 이 자리에 새로 놓고(한 전환 24개뿐), 풀이 꽉 찼을 때만 가장 가까운 구슬에 합친다.
		if j < 0 and _free_n <= 0 and count > 0:
			j = _nearest_any(pos)
		if j >= 0:
			val[j] += value
			_flash[j] = gt
			return j
		if _free_n <= 0:
			return -1
	_free_n -= 1
	var i: int = _free[_free_n]
	_act[count] = i
	_act_pos[i] = count
	count += 1
	px[i] = pos.x
	py[i] = pos.y
	_ppx[i] = pos.x
	_ppy[i] = pos.y
	_ox[i] = origin.x
	_oy[i] = origin.y
	val[i] = value
	spd[i] = 0.0
	_mag[i] = 0
	_born[i] = gt
	_flash[i] = -100000
	alive[i] = 1
	_grid_add(i)
	if _pull_t > 0.0:
		_magnetize(i)
	return i


## 9:45 화면 정리(spawn_director._pre_clear) 구슬: 한 틱에 수백 개를 만들던 것(P2 요청 6)을 줄에 넣고 sim_step 이 틱마다
## orb_queue_per_tick 개씩 넣은 순서대로 spawn_orb 한다(Rng &"pickup" 호출 순서 = 넣은 순서 → 결정론). 값은 넣을 때의 배율을 곱해 둔다.
var _oq_x: PackedFloat32Array = PackedFloat32Array()
var _oq_y: PackedFloat32Array = PackedFloat32Array()
var _oq_v: PackedFloat32Array = PackedFloat32Array()
var _oq_head: int = 0
var _oq_per_tick: int = 40


func queue_orb(pos: Vector2, value: float) -> void:
	if value <= 0.0:
		return
	if not _xpc_t.is_empty():
		value *= _xp_mult(Game.stage_sec())
	_oq_x.append(pos.x)
	_oq_y.append(pos.y)
	_oq_v.append(value)


## 줄에 남은 구슬 수.
func queued_orbs() -> int:
	return _oq_x.size() - _oq_head


func _drain_orb_queue() -> void:
	var n: int = mini(_oq_per_tick, _oq_x.size() - _oq_head)
	for k in n:
		var q: int = _oq_head + k
		_spawn_orb_raw(Vector2(_oq_x[q], _oq_y[q]), _oq_v[q])
	_oq_head += n
	if _oq_head >= _oq_x.size():
		_oq_x.clear()
		_oq_y.clear()
		_oq_v.clear()
		_oq_head = 0


## 무당에게서 가장 먼 정지 구슬(회전 창 24개만 본다 — O(1) 상각).
func _far_victim() -> int:
	if count <= 0:
		return -1
	var pp: Vector2 = Game.player.global_position if Game.player != null else Vector2.ZERO
	var best: int = -1
	var bd: float = -1.0
	for n in mini(24, count):
		_scan = (_scan + 1) % count
		var i: int = _act[_scan]
		if _mag[i] != 0:
			continue
		var dx: float = px[i] - pp.x
		var dy: float = py[i] - pp.y
		var d2: float = dx * dx + dy * dy
		if d2 > bd:
			bd = d2
			best = i
	return best


func _magnetize(i: int) -> void:
	if _mag[i] != 0:
		return
	_mag[i] = 1
	spd[i] = -_max_spd * 0.3          # 살짝 물러났다가 빨려 온다(흡인 읽힘)
	_grid_remove(i)


func _free_orb(i: int) -> void:
	_grid_remove(i)
	alive[i] = 0
	_mag[i] = 0
	var p: int = _act_pos[i]
	var last: int = _act[count - 1]
	_act[p] = last
	_act_pos[last] = p
	_act_pos[i] = -1
	count -= 1
	_free[_free_n] = i
	_free_n += 1


## 반경 안(음수 = 전부) 구슬을 흡인 상태로. 기본 중심 = 무당.
func pull_all(pos: Vector2 = Vector2.INF, r_px: float = -1.0) -> void:
	var c: Vector2 = pos
	if c == Vector2.INF:
		c = Game.player.global_position if Game.player != null else Vector2.ZERO
	var r2: float = r_px * r_px
	for k in count:
		var i: int = _act[k]
		if _mag[i] != 0:
			continue
		if r_px >= 0.0:
			var dx: float = px[i] - c.x
			var dy: float = py[i] - c.y
			if dx * dx + dy * dy > r2:
				continue
		_magnetize(i)


# ─── 필드 픽업 ─────────────────────────────────────────────────────────

func _kind_index(kind: StringName) -> int:
	return KIND_IDS.find(KIND_ALIAS.get(kind, kind))


func spawn_special(kind: StringName, pos: Vector2, life_s: float = 0.0) -> int:
	var k: int = _kind_index(kind)
	if k < 0:
		return -1
	return _sp_add(k, pos, pos, 0.0, life_s, 0, -1)


func _sp_add(k: int, pos: Vector2, origin: Vector2, value: float, life_s: float, sub: int, auto_tick: int) -> int:
	pos = Game.clamp_to_map(pos, 0.5 * K.UNIT_PX)          # 맵 벽 밖에 떨어진 상자·특수 줍기 → 벽 안(줍지 못하는 일 없게)
	for i in SP_CAP:
		if s_alive[i] == 0:
			s_alive[i] = 1
			s_kind[i] = k
			s_sub[i] = sub
			s_st[i] = 0
			s_x[i] = pos.x
			s_y[i] = pos.y
			s_ppx[i] = pos.x
			s_ppy[i] = pos.y
			s_ox[i] = origin.x
			s_oy[i] = origin.y
			s_val[i] = value
			s_spd[i] = 0.0
			s_life[i] = life_s
			s_born[i] = Game.game_tick
			s_auto[i] = auto_tick
			special_count += 1
			_kind_n[k] += 1
			return i
	return -1


func _sp_free(i: int) -> void:
	if s_alive[i] == 0:
		return
	s_alive[i] = 0
	special_count -= 1
	_kind_n[s_kind[i]] -= 1


## 가장 가까운 놓인 픽업(날아가는 중 제외). 없으면 -1. 그 종류가 하나도 없으면 즉시 반환(아귀가 매 결정마다 부른다).
func find_special(kind: StringName, pos: Vector2, r_px: float) -> int:
	var k: int = _kind_index(kind)
	if k < 0 or _kind_n[k] <= 0:
		return -1
	var best: int = -1
	var bd: float = r_px * r_px
	for i in SP_CAP:
		if s_alive[i] == 0 or s_kind[i] != k or s_st[i] != 0:
			continue
		var dx: float = s_x[i] - pos.x
		var dy: float = s_y[i] - pos.y
		var d2: float = dx * dx + dy * dy
		if d2 <= bd:
			bd = d2
			best = i
	return best


func special_pos(i: int) -> Vector2:
	if i < 0 or i >= SP_CAP:
		return Vector2.ZERO
	return Vector2(s_x[i], s_y[i])


## 적이 먹어 없앤다(보상·신호 없음). 이미 없으면 false.
func take_special(i: int) -> bool:
	if i < 0 or i >= SP_CAP or s_alive[i] == 0:
		return false
	_add_fx(s_x[i], s_y[i] - 6.0, 0)
	_sp_free(i)
	return true


func spawn_coins(pos: Vector2, total: float, n: int, radius_px: float, auto_delay_s: float = -1.0) -> void:
	var cnt: int = maxi(1, n)
	var each: float = floorf(total / float(cnt))
	var auto_tick: int = Game.game_tick + int(auto_delay_s * K.TICK_HZ) if auto_delay_s >= 0.0 else -1
	for k in cnt:
		var a: float = TAU * float(k) / float(cnt) + Rng.range_s(&"pickup", -0.25, 0.25)
		var r: float = radius_px * sqrt(Rng.range_s(&"pickup", 0.15, 1.0))
		var v: float = each if k < cnt - 1 else total - each * float(cnt - 1)
		if _sp_add(Pk.YEOPJEON, pos + Vector2(cos(a), sin(a) * 0.7) * r, pos, v, 0.0, 0, auto_tick) < 0:
			_gain_yeopjeon(v, pos)                 # 저장소가 차면 바로 지급


func spawn_neok(pos: Vector2, total: float, n: int) -> void:
	var cnt: int = maxi(1, n)
	var each: float = floorf(total / float(cnt))
	for k in cnt:
		var a: float = TAU * float(k) / float(cnt) + Rng.range_s(&"pickup", -0.3, 0.3)
		var v: float = each if k < cnt - 1 else total - each * float(cnt - 1)
		if _sp_add(Pk.NEOK, pos + Vector2(cos(a), sin(a) * 0.7) * 18.0, pos, v, 0.0, 0, Game.game_tick + 18 + k * 3) < 0:
			_gain_neok(v, pos)


func spawn_box(kind: StringName, pos: Vector2, bonus: float, sub: int = 0) -> int:
	var k: int = _kind_index(kind)
	if k != Pk.BOX_GIL and k != Pk.BOX_NEOK:
		return -1
	# 재설계 M4 P1: 9:45(boss.pre_clear_sec) 뒤 ~ 결과 화면 — 정예·원귀·중간보스 상자(sub 0..2: 처치 드롭 · 상자 귀신 · 무기 판결 등)는
	# 땅에 놓지 않고 확정 부가 재화만 그 자리에서 준다(상자 화면 없음). 보스 상자(sub 3)는 그대로. 부르는 쪽 굴림(Rng)은 이미 끝난 뒤라 순서 그대로.
	if sub < 3 and _no_box_after >= 0.0 and Game.run_active and Game.stage_sec() >= _no_box_after:
		if bonus > 0.0:
			if k == Pk.BOX_NEOK:
				_gain_neok(bonus, pos)
			else:
				_gain_yeopjeon(bonus, pos)
		stat_box_suppressed += 1
		if Game.autotest:
			print("[pickup] %s box suppressed (after pre_clear) kind=%s sub=%d bonus=%.0f" % [K.fmt_time(Game.stage_sec()), kind, sub, bonus])
		return -1
	return _sp_add(k, pos, pos, bonus, 0.0, sub, -1)


func _gain_yeopjeon(v: float, pos: Vector2) -> void:
	yeopjeon_run += int(v)
	Events.pickup_collected.emit(&"cur_yeopjeon", v, pos)


func _gain_neok(v: float, pos: Vector2) -> void:
	neok_box_run += int(v)
	Game.cur_neok += int(v)
	Events.pickup_collected.emit(&"cur_neok", v, pos)


# ─── 틱 17 ─────────────────────────────────────────────────────────────

func sim_step(dt: float) -> void:
	if Game.player == null:
		return
	var pp: Vector2 = Game.player.global_position
	var mag: float = Game.stat(&"stat_chohon", 2.0) * K.UNIT_PX
	var mag2: float = mag * mag
	var acc: float = _max_spd * dt / _accel
	var vmax: float = _max_spd
	if _pull_t > 0.0:
		_pull_t -= dt
		mag2 = 1.0e12                              # 초혼발: 1.5초 동안 맵 전체 흡인
		vmax = _max_spd * 2.0
	if _dbg_tal_i < _dbg_tal.size() or _dbg_vac_i < _dbg_vac.size():
		_dbg_place(pp)
	if _oq_head < _oq_x.size():
		_drain_orb_queue()                         # 9:45 정리 구슬(줄) — 틱마다 orb_queue_per_tick 개
	var gt: int = Game.game_tick
	var k: int = 0
	while k < count:
		var i: int = _act[k]
		var dx: float = pp.x - px[i]
		var dy: float = pp.y - py[i]
		var d2: float = dx * dx + dy * dy
		if _mag[i] == 0:
			if d2 > mag2 or gt - _born[i] < _orb_pop_ticks:
				k += 1
				continue                               # M2-E: 분수로 튀어 나오는 동안(orb_pop_s)은 흡인·획득 없음
			_magnetize(i)
		_ppx[i] = px[i]
		_ppy[i] = py[i]
		if d2 < 100.0:
			var v: float = val[i]
			if v >= _tier_m:
				_add_fx(pp.x, pp.y - 14.0, 1 if v < _tier_l else 4)
			_free_orb(i)
			Game.add_xp(v)
			continue                               # 같은 k 에 다른 구슬이 들어왔다
		var s: float = minf(vmax, spd[i] + acc)
		spd[i] = s
		var d: float = sqrt(d2)
		var step: float = minf(s * dt, d)
		px[i] += dx / d * step
		py[i] += dy / d * step
		k += 1
	if special_count > 0:
		_sim_specials(dt, pp, mag2, acc, vmax)
	if _pd_count > 0:
		_sim_pending()
	if blast_on:
		_sim_blast(dt)


## 벽사 부적 충격파 시작(시뮬). c = 무당 자리.
func _start_blast(c: Vector2) -> void:
	blast_on = true
	blast_c = c
	blast_t = 0.0
	blast_r = 0.0
	blast_r_prev = 0.0
	_blast_hit_n = 0
	stat_blasts += 1


## 충격파 한 틱(틱 17): 반경 = rmax × sin(u·π/2). 반경 안 일반·하위 잡귀 퇴치(거리 순서 = 파면이 닿는 차례), 정예 붉은 피해 1번.
##   query_circle 은 죽는 중(F_DYING)·통과(F_PASS)를 빼므로 퇴치된 몸은 다음 틱에 다시 잡히지 않는다. 난수 없음(결정론).
func _sim_blast(dt: float) -> void:
	blast_t += dt
	var u: float = clampf(blast_t / _blast_dur, 0.0, 1.0)
	blast_r_prev = blast_r
	blast_r = blast_rmax * sin(u * PI * 0.5)
	var em: EnemyManager = Game.enemies as EnemyManager
	if em != null:
		var n: int = em.query_circle(blast_c, blast_r, _bq, BLAST_Q_CAP)
		for q in n:
			var j: int = _bq[q]
			var f: int = em.flags[j]
			if (f & (EnemyManager.F_NONHOSTILE | EnemyManager.F_PASS | EnemyManager.F_DYING)) != 0:
				continue
			var tr: StringName = em.tier_of(j)
			if tr == K.TIER_COMMON or tr == K.TIER_MINION:
				if (f & EnemyManager.F_ELITE_PLUS) == 0 and em.big[j] == null:
					em.force_toechi(j, &"talisman")
					stat_blast_kills += 1
			elif tr == K.TIER_ELITE:
				var hd: int = em.handle_of(j)
				var seen: bool = false
				for b in _blast_hit_n:
					if _blast_hit[b] == hd:
						seen = true
						break
				if seen or _blast_hit_n >= _blast_hit.size():
					continue
				_blast_hit[_blast_hit_n] = hd
				_blast_hit_n += 1
				var dv: Vector2 = em.pos_of(j) - blast_c
				em.queue_hit(j, em.han_max[j] * _blast_elite_ratio, K.DmgColor.RED, false, dv.normalized() if dv.length_squared() > 1.0 else Vector2.RIGHT, 0.0, -1)
				stat_blast_elite += 1
	if u >= 1.0:
		blast_on = false


## 디버그 놓기(--m2-talisman-at / --m2-vacuum-at): 시뮬 시각이 되면 무당 발밑에 튀어 오름을 끝낸 채로 놓는다 → 다음 틱에 줍는다(캡처 확인용).
func _dbg_place(pp: Vector2) -> void:
	var t: float = Game.stage_sec()
	var i: int = -1
	if _dbg_tal_i < _dbg_tal.size() and t >= _dbg_tal[_dbg_tal_i]:
		_dbg_tal_i += 1
		i = spawn_special(&"talisman_bomb", pp + Vector2(4, 0))
		if i >= 0:
			s_born[i] = Game.game_tick - POP_TICKS
	if _dbg_vac_i < _dbg_vac.size() and t >= _dbg_vac[_dbg_vac_i]:
		_dbg_vac_i += 1
		i = spawn_special(&"vacuum", pp + Vector2(-4, 0))
		if i >= 0:
			s_born[i] = Game.game_tick - POP_TICKS


## 검증 로그 한 줄(HitFeedback 의 [juice] 줄에 붙는다).
func stats_line() -> String:
	return "pickup blasts=%d blast_kills=%d blast_elite=%d drop_byeoksa=%d drop_chohon=%d orbs=%d" % [
		stat_blasts, stat_blast_kills, stat_blast_elite, stat_drop_byeoksa, stat_drop_chohon, count]


func _sim_specials(dt: float, pp: Vector2, mag2: float, acc: float, vmax: float) -> void:
	var gt: int = Game.game_tick
	var held: bool = Game.has_stage_hold(&"trial")    # 신령의 시험 동안 무대 밖 부적이 사라지지 않게(나갈 수 없으니)
	for i in SP_CAP:
		if s_alive[i] == 0:
			continue
		s_ppx[i] = s_x[i]
		s_ppy[i] = s_y[i]
		if s_life[i] > 0.0 and not held:
			s_life[i] -= dt
			if s_life[i] <= 0.0:
				_sp_free(i)
				continue
		var k: int = s_kind[i]
		var dx: float = pp.x - s_x[i]
		var dy: float = pp.y - s_y[i]
		var d2: float = dx * dx + dy * dy
		if s_st[i] == 1:
			if d2 < 100.0:
				_collect(i, pp)
				continue
			var s: float = minf(vmax, s_spd[i] + acc)
			s_spd[i] = s
			var d: float = sqrt(d2)
			var step: float = minf(s * dt, d)
			s_x[i] += dx / d * step
			s_y[i] += dy / d * step
			continue
		if gt - s_born[i] < POP_TICKS:
			continue                               # 튀어 오르는 중에는 줍지 못한다
		if k == Pk.YEOPJEON or k == Pk.NEOK:
			if d2 <= mag2 or (s_auto[i] >= 0 and gt >= s_auto[i]):
				s_st[i] = 1
				s_spd[i] = -_max_spd * 0.3
			continue
		var pr: float = 22.0 if (k == Pk.BOX_GIL or k == Pk.BOX_NEOK) else 16.0
		if d2 <= pr * pr:
			_collect(i, pp)


func _collect(i: int, pp: Vector2) -> void:
	var k: int = s_kind[i]
	var pos: Vector2 = Vector2(s_x[i], s_y[i])
	var v: float = s_val[i]
	var sub: int = s_sub[i]
	_sp_free(i)
	var pl: Node2D = Game.player
	var hit: Variant = pl.get("hit") if pl != null else null
	match k:
		Pk.YEOPJEON:
			_add_fx(pp.x, pp.y - 14.0, 1)
			_gain_yeopjeon(v, pos)
			return
		Pk.NEOK:
			_add_fx(pp.x, pp.y - 14.0, 2)
			_gain_neok(v, pos)
			return
		Pk.BOX_GIL, Pk.BOX_NEOK:
			_open_box(k, pos, v, sub)
			return
		Pk.GONGMUL:
			if hit is Object and (hit as Object).has_method("heal"):
				(hit as Object).call("heal", Game.hp_max * _heal_gongmul)
			_add_fx(pos.x, pos.y - 6.0, 1)
		Pk.HOSINBU:
			# 호신부: 피격 1회 방어막(최대 2겹). 방어막 단계는 combat(player_hit) 소유 — add_hosinbu 가 있으면 그것을 쓴다.
			if hit is Object and (hit as Object).has_method("add_hosinbu"):
				(hit as Object).call("add_hosinbu", 1)
			elif hit is Object:
				# TODO(combat): PlayerHit.add_hosinbu(n) 구현 전 임시 — 짧은 무적으로 대신한다
				(hit as Object).set("iframe_left", maxf(float((hit as Object).get("iframe_left")), 2.0))
			_add_fx(pos.x, pos.y - 6.0, 4)
		Pk.CHOHON:
			_pull_t = _pull_time
			pull_all()
			_add_fx(pos.x, pos.y - 6.0, 3)
		Pk.BYEOKSA:
			_start_blast(pp)                       # M2-E: 무당 자리에서 금 충격파(이번 틱 17 에 첫 걸음)
			_add_fx(pos.x, pos.y - 6.0, 4)
		Pk.MYEONGJUL:
			# TODO(core): 명줄(부활 횟수) 상태가 Game 에 생기면 +1 로 교체. 지금은 정기를 가득 채운다.
			if hit is Object and (hit as Object).has_method("add_myeongjul"):
				(hit as Object).call("add_myeongjul", 1)
			elif hit is Object and (hit as Object).has_method("heal"):
				(hit as Object).call("heal", Game.hp_max)
			_add_fx(pos.x, pos.y - 6.0, 4)
		Pk.YEOU:
			_add_fx(pos.x, pos.y - 6.0, 3)
		_:
			_add_fx(pos.x, pos.y - 6.0, 0)         # 가짜 엽전·가짜 공물: 결과(영가 홀림)는 신호 구독자(haewon)
	Events.pickup_collected.emit(KIND_IDS[k], v, pos)


## 상자 개봉(02 18.1): 등급 판정 → 내용 적용(WeaponManager.open_box) → 개봉 연출 + 0.5초 뒤 확정 부가 재화 분출.
## 결과는 연출 전에 확정한다(chest.result_rolled_before_fx). 정지 화면·점복 연출은 ui 가 Events.box_opened 로 덧붙인다.
func _open_box(k: int, pos: Vector2, bonus: float, sub: int) -> void:
	var gil: bool = k == Pk.BOX_GIL
	var key: String = "chest.box_gilhyung." if gil else "chest.box_neokham."
	var j: float = clampf(Game.stat(&"stat_jeomgwae", 100.0) / 100.0, 0.5, 3.0)
	var p_dae: float = minf(Data.num("combat_core", key + "cap.jg_daegil", 0.25), Data.num("combat_core", key + "base.jg_daegil", 0.03) * j)
	var p_jung: float = minf(Data.num("combat_core", key + "cap.jg_junggil", 0.4), Data.num("combat_core", key + "base.jg_junggil", 0.12) * j)
	var r: float = Rng.randf_s(&"chest")
	var grade: int = 2 if r < p_dae else (1 if r < p_dae + p_jung else 0)
	if sub >= 2:
		grade = maxi(grade, 1)                     # 중간보스·보스 상자: 최소 중길
	if sub == 1 and gil:
		grade = mini(2, grade + 1)                 # 원귀 퇴치 상자: 등급 +1 확정(캐논 3.2.6)
	var items: int = int(Data.num("combat_core", "chest.rewards." + ["jg_sogil", "jg_junggil", "jg_daegil"][grade], float(1 + grade * 2)))
	var results: Array = []
	var wm: Variant = Game.weapons
	if wm is Object and (wm as Object).has_method("open_box"):
		# 진화·결합 허용(waves_stage1.box_rules): 중간보스 등급(sub ≥ evolve_min_sub) 상자이거나 evolve_any_after_sec 뒤.
		# 키가 없으면 0 → 언제나 허용(옛 동작). 03 §2 '첫 진화 ~5:45 = 강철이 상자'.
		var allow_special: bool = sub >= int(Data.num("waves_stage1", "box_rules.evolve_min_sub", 0.0)) \
			or Game.stage_sec() >= Data.num("waves_stage1", "box_rules.evolve_any_after_sec", 0.0)
		# 진화 보장(waves_stage1.growth_guard, M5 반복 2 D): 아직 진화가 until_evos 보다 적으면 상자 등급 번호(sub)마다 정한 수까지 빠진 조각을 채워 진화시킨다.
		var fin: int = 0
		var fs: Variant = Data.get_value("waves_stage1", "growth_guard.finish_steps_by_sub", [])
		if allow_special and fs is Array and not (fs as Array).is_empty() and (wm as Object).has_method("evolution_count") \
			and int((wm as Object).call("evolution_count")) < int(Data.num("waves_stage1", "growth_guard.until_evos", 0.0)):
			fin = int((fs as Array)[clampi(sub, 0, (fs as Array).size() - 1)])
			if Game.stage_sec() >= Data.num("waves_stage1", "growth_guard.late_sec", 1.0e9):
				fin = maxi(fin, int(Data.num("waves_stage1", "growth_guard.late_steps", 0.0)))   # 10:00 앞 마지막 상자들: 조각 카드를 계속 안 골랐어도 두 번째 진화까지
		var rv: Variant = (wm as Object).call("open_box", KIND_IDS[k], items, allow_special, fin)
		if rv is Array:
			results = rv
	var extra: float = 0.0
	for it: Variant in results:
		if it is Dictionary and String((it as Dictionary).get("kind", "")) == "yeopjeon":
			extra += _fallback_coin
	boxes_opened += 1
	var vp: Variant = Game.vfx
	if vp is Object and (vp as Object).has_method("play"):
		(vp as Object).call("play", &"vfx_box_gilhyung_open" if gil else &"vfx_box_neokham_open", pos)
	Juice.screen_shake(0.1 + 0.06 * float(grade))
	if _pd_count < PEND_CAP:
		var q: int = _pd_count
		_pd_tick[q] = Game.game_tick + 30
		_pd_kind[q] = Pk.YEOPJEON if gil else Pk.NEOK
		_pd_x[q] = pos.x
		_pd_y[q] = pos.y - 10.0
		_pd_amt[q] = bonus + (extra if gil else 0.0)
		_pd_n[q] = _box_coins if gil else 5
		_pd_count += 1
		if not gil and extra > 0.0:
			_gain_yeopjeon(extra, pos)
	else:
		if gil:
			_gain_yeopjeon(bonus + extra, pos)
		else:
			_gain_neok(bonus, pos)
	Events.pickup_collected.emit(KIND_IDS[k], float(grade), pos)
	Events.box_opened.emit(KIND_IDS[k], grade, results, bonus, pos)


func _sim_pending() -> void:
	var gt: int = Game.game_tick
	var q: int = 0
	while q < _pd_count:
		if gt < _pd_tick[q]:
			q += 1
			continue
		var p: Vector2 = Vector2(_pd_x[q], _pd_y[q])
		if _pd_kind[q] == Pk.YEOPJEON:
			spawn_coins(p, _pd_amt[q], _pd_n[q], 30.0, 0.45)
		else:
			spawn_neok(p, _pd_amt[q], _pd_n[q])
		_pd_count -= 1
		_pd_tick[q] = _pd_tick[_pd_count]
		_pd_kind[q] = _pd_kind[_pd_count]
		_pd_x[q] = _pd_x[_pd_count]
		_pd_y[q] = _pd_y[_pd_count]
		_pd_amt[q] = _pd_amt[_pd_count]
		_pd_n[q] = _pd_n[_pd_count]


func _add_fx(x: float, y: float, c: int) -> void:
	_fx_last = Game.game_tick
	_fx_x[_fx_head] = x
	_fx_y[_fx_head] = y
	_fx_t[_fx_head] = Game.game_tick
	_fx_c[_fx_head] = c
	_fx_head = (_fx_head + 1) % FX_CAP


# ─── 그리기(렌더 프레임) ───────────────────────────────────────────────

const ORB_STRIDE: int = 12
const ORB_CULL_PX: float = 24.0
var _orb_stage: PackedFloat32Array = PackedFloat32Array()
var _orb_sent: Vector3i = Vector3i(-1, -1, -1)
var stat_orb_culled: int = 0


var stat_render_us: int = 0               # 마지막 구슬 그리기 준비(_process) 시간(us, 계측 전용)
# 재설계 M3 P(성능, 그림 불변): 특수 픽업·초혼발 꼬리·획득 반짝이 하나도 없으면 _items 를 다시 그리지 않는다(마지막 1번은 지우기).
var _fx_last: int = -100000
var _items_drew: bool = false


func _process(_delta: float) -> void:
	var t_us0: int = Time.get_ticks_usec()
	var at: float = Game.anim_time()
	var tick: int = Game.anim_tick_cur
	# 히트스톱·일시정지 프레임(시뮬이 안 돈 프레임)은 보간하지 않는다
	var alpha: float = Game.render_alpha if Game.anim_tick_cur != Game.anim_tick_prev else 1.0
	var n0: int = 0
	var n1: int = 0
	var n2: int = 0
	var mm0: MultiMesh = _mm[0].multimesh
	var mm1: MultiMesh = _mm[1].multimesh
	var mm2: MultiMesh = _mm[2].multimesh
	var fbase: float = at * 0.55                  # 위상 속도(초당 0.55바퀴 — 반짝임 약 1.8초마다 1번)
	# 재설계 M2 반복 2 성능(렌더 전용): 구슬 1개 = RenderingServer 호출 2번 → 단계별 준비 버퍼(_orb_stage) 한 번(multimesh_set_buffer).
	# 화면(+ORB_CULL_PX) 밖 구슬은 쓰지 않는다. 버퍼 칸 = 2D 변환 8 + 커스텀 4 float.
	var seg: int = CAPACITY * ORB_STRIDE
	if _orb_stage.size() != seg * 3:
		_orb_stage.resize(seg * 3)
		_orb_stage.fill(0.0)
		for z in CAPACITY * 3:
			_orb_stage[z * ORB_STRIDE] = 1.0
			_orb_stage[z * ORB_STRIDE + 5] = 1.0
		# set_buffer 는 AABB 를 다시 계산하지 않는다(GL 호환) → 고정 큰 AABB(안 그러면 원점에서 멀어진 구슬 층이 통째로 컬링)
		for t in 3:
			_mm[t].multimesh.custom_aabb = AABB(Vector3(-1.0e6, -1.0e6, -1.0), Vector3(2.0e6, 2.0e6, 2.0))
	var cinv: Transform2D = get_viewport().get_canvas_transform().affine_inverse()
	var cw0: Vector2 = cinv * Vector2.ZERO
	var cw1: Vector2 = cinv * get_viewport().get_visible_rect().size
	var cx0: float = minf(cw0.x, cw1.x) - ORB_CULL_PX
	var cx1: float = maxf(cw0.x, cw1.x) + ORB_CULL_PX
	var cy0: float = minf(cw0.y, cw1.y) - ORB_CULL_PX
	var cy1: float = maxf(cw0.y, cw1.y) + ORB_CULL_PX
	for k in count:
		var i: int = _act[k]
		var x: float = px[i]
		var y: float = py[i]
		if _mag[i] != 0:
			x = lerpf(_ppx[i], x, alpha)
			y = lerpf(_ppy[i], y, alpha)
		else:
			var age: int = tick - _born[i]
			if age < _orb_pop_ticks:
				# M2-E 분수: 처치 자리 몸 가운데(−10px)에서 튀어 올라 포물선(높이 orb_pop_h_px, 번호 해시)으로 흩어진 자리에 떨어진다
				var t: float = clampf((float(age) + alpha) / float(_orb_pop_ticks), 0.0, 1.0)
				var hh: float = lerpf(_orb_pop_h.x, _orb_pop_h.y, float((i * 7 + _born[i]) % 5) * 0.25)
				x = lerpf(_ox[i], x, t)
				y = lerpf(_oy[i] - 10.0, y, t) - hh * 4.0 * t * (1.0 - t)
			elif ((tick / 24 + i) & 1) == 0:
				y -= 1.0                               # 숨쉬기 1px
		var v: float = val[i]
		var fl: float = 1.0 if tick - _flash[i] < 3 else 0.0
		var ox: float = floorf(x + 0.5)
		var oy: float = floorf(y + 0.5)
		if ox < cx0 or ox > cx1 or oy < cy0 or oy > cy1:
			stat_orb_culled += 1
			continue
		# x = 반짝임·고리 점 위상 0..1(연출 시계 + 인스턴스 번호 — 게임 난수 아님)
		var ph: float = fposmod(fbase + float(i) * 0.37, 1.0)
		var o: int
		if v < _tier_m:
			o = n0 * ORB_STRIDE
			n0 += 1
		elif v < _tier_l:
			o = seg + n1 * ORB_STRIDE
			n1 += 1
		else:
			o = seg * 2 + n2 * ORB_STRIDE
			n2 += 1
		_orb_stage[o + 3] = ox                   # [0]·[5] = 1(단위 변환), [1]·[2]·[4]·[6]·[9]·[11] = 0 은 처음 채운 그대로
		_orb_stage[o + 7] = oy
		_orb_stage[o + 8] = ph
		_orb_stage[o + 10] = fl
	if n0 > 0:
		RenderingServer.multimesh_set_buffer(mm0.get_rid(), _orb_stage.slice(0, seg))
	if n1 > 0:
		RenderingServer.multimesh_set_buffer(mm1.get_rid(), _orb_stage.slice(seg, seg * 2))
	if n2 > 0:
		RenderingServer.multimesh_set_buffer(mm2.get_rid(), _orb_stage.slice(seg * 2, seg * 3))
	if n0 != _orb_sent.x:
		mm0.visible_instance_count = n0
	if n1 != _orb_sent.y:
		mm1.visible_instance_count = n1
	if n2 != _orb_sent.z:
		mm2.visible_instance_count = n2
	_orb_sent = Vector3i(n0, n1, n2)
	var ib: bool = special_count > 0 or (_pull_t > 0.0 and count > 0) or tick - _fx_last < FX_TICKS
	if ib or _items_drew:
		_items.queue_redraw()
	_items_drew = ib
	stat_render_us = Time.get_ticks_usec() - t_us0


func _draw_items() -> void:
	var tick: int = Game.anim_tick_cur
	var alpha: float = Game.render_alpha if Game.anim_tick_cur != Game.anim_tick_prev else 1.0
	var at: float = Game.anim_time()
	if special_count > 0:
		for i in SP_CAP:
			if s_alive[i] == 0:
				continue
			var k: int = s_kind[i]
			var age: int = tick - s_born[i]
			if s_life[i] > 0.0 and s_life[i] < 2.0 and ((tick / 4) & 1) == 0:
				continue                               # 사라지기 2초 전: 점멸(반투명 없음)
			var x: float = lerpf(s_ppx[i], s_x[i], alpha)
			var y: float = lerpf(s_ppy[i], s_y[i], alpha)
			var lift: float = 0.0
			if s_st[i] == 0:
				if age < POP_TICKS:
					var t: float = clampf(float(age) / float(POP_TICKS), 0.0, 1.0)
					var e: float = 1.0 - (1.0 - t) * (1.0 - t)
					x = lerpf(s_ox[i], x, e)
					y = lerpf(s_oy[i], y, e)
					lift = sin(t * PI) * 10.0
				elif ((tick / 20 + i) & 1) == 0:
					lift = 1.0
			var gx: float = floorf(x + 0.5)
			var gy: float = floorf(y + 0.5)
			# M1-C: 상자·부적 = 금 바닥 빛 + 흰 빛기둥(놓여 있을 때만, 아이템 뒤에 먼저 그린다)
			if s_st[i] == 0 and (k == Pk.BOX_GIL or k == Pk.BOX_NEOK or k == Pk.HOSINBU or k == Pk.CHOHON or k == Pk.MYEONGJUL or k == Pk.BYEOKSA):
				if k == Pk.BYEOKSA:
					# 벽사 부적: 바닥 금 빛이 숨쉬듯 넓어졌다 좁아진다(멀리서도 '큰 것'으로 읽히게)
					var pw: float = 12.0 + roundf(3.0 * sin(at * 4.0 + float(i)))
					_items.draw_rect(Rect2(gx - pw, gy - 1.0, pw * 2.0, 3.0), Color(_C_GLOW, 0.22))
				_draw_pillar(gx, gy, i, at, k == Pk.BOX_GIL or k == Pk.BOX_NEOK or k == Pk.BYEOKSA)
			match k:
				Pk.BOX_GIL, Pk.BOX_NEOK:
					var fx: Dictionary = _fx_box_g if k == Pk.BOX_GIL else _fx_box_n
					var regs: Array = fx["regions"]
					if regs.size() > 0:
						var piv: Vector2 = fx["pivot"]
						_items.draw_texture_rect_region(fx["texture"], Rect2(Vector2(gx, gy - floorf(lift)) - piv, fx["size"]), regs[0])
					# 손짓: 상자 위 황/백 반짝 1px(주우러 오라는 표시)
					var ph: int = (tick / 6 + i) % 4
					var sc: Color = _FX_COL[1] if k == Pk.BOX_GIL else _FX_COL[2]
					_items.draw_rect(Rect2(gx - 9.0 + float(ph) * 6.0, gy - 24.0 - float(ph & 1) * 2.0, 1.0, 1.0), sc)
					_items.draw_rect(Rect2(gx + 8.0 - float(ph) * 5.0, gy - 20.0 - float((ph + 1) & 1) * 3.0, 1.0, 1.0), sc)
				Pk.YEOPJEON, Pk.GAJJA_YEOP, Pk.NEOK:
					var fx2: Dictionary = _fx_neok if k == Pk.NEOK else _fx_coin
					var regs2: Array = fx2["regions"]
					if regs2.size() > 0:
						# 가짜 엽전: 회전이 진짜의 절반 속도(07 7.2 읽기 단서 ②)
						var rate: float = float(fx2["fps"]) * (0.5 if k == Pk.GAJJA_YEOP else 1.0)
						var f: int = int(at * rate + float(i) * 0.7) % regs2.size()
						if s_st[i] == 0 and k != Pk.NEOK:
							_items.draw_rect(Rect2(gx - 3.0, gy + 3.0, 6.0, 2.0), _C_SHADOW)
						_items.draw_texture_rect_region(fx2["texture"], Rect2(Vector2(gx, gy - floorf(lift)) - (fx2["pivot"] as Vector2), fx2["size"]), regs2[f])
				_:
					var tex: Texture2D = _icons[k]
					if tex != null:
						_items.draw_rect(Rect2(gx - 5.0, gy - 1.0, 10.0, 2.0), _C_SHADOW)
						if k == Pk.GAJJA_GONG:
							# 가짜 공물: 그림자 끝 여우 꼬리(07 7.3 읽기 단서)
							_items.draw_rect(Rect2(gx + 5.0, gy - 2.0, 2.0, 1.0), _C_SHADOW)
							_items.draw_rect(Rect2(gx + 7.0, gy - 3.0, 1.0, 1.0), _C_SHADOW)
						_items.draw_texture(tex, Vector2(gx - 8.0, gy - 14.0 - floorf(lift)))
	# M2-E 초혼발 금 줄: 흡인 중 구슬마다 지나온 쪽으로 금 꼬리(렌더 전용, 160개 상한)
	if _pull_t > 0.0 and count > 0:
		var drawn: int = 0
		var fade: float = clampf(_pull_t / 0.3, 0.0, 1.0)
		for k2 in count:
			var oi: int = _act[k2]
			if _mag[oi] == 0:
				continue
			var vx: float = px[oi] - _ppx[oi]
			var vy: float = py[oi] - _ppy[oi]
			var l2: float = vx * vx + vy * vy
			if l2 < 1.0:
				continue
			var l: float = sqrt(l2)
			var ox: float = floorf(lerpf(_ppx[oi], px[oi], alpha) + 0.5)
			var oy: float = floorf(lerpf(_ppy[oi], py[oi], alpha) + 0.5)
			var tail: float = minf(28.0, l * 3.0)
			var ux: float = vx / l
			var uy: float = vy / l
			var gc: Color = _FX_COL[1] if (oi & 1) == 0 else _C_GLOW
			_items.draw_line(Vector2(ox - ux * 3.0, oy - uy * 3.0), Vector2(roundf(ox - ux * tail), roundf(oy - uy * tail)), Color(gc, 0.85 * fade), 1.0, false)
			drawn += 1
			if drawn >= 160:
				break
	# 획득 반짝: 4방향 1px 이 9틱 동안 퍼진다(색 단계만)
	for q in FX_CAP:
		var e2: int = tick - _fx_t[q]
		if e2 < 0 or e2 >= FX_TICKS:
			continue
		var c: Color = _FX_COL[_fx_c[q]]
		var o: Vector2 = Vector2(floorf(_fx_x[q] + 0.5), floorf(_fx_y[q] + 0.5))
		var r2: float = float(2 + e2 / 2)
		var sz: Vector2 = Vector2(2, 2) if e2 < 4 else Vector2(1, 1)
		_items.draw_rect(Rect2(o + Vector2(-r2, -r2), sz), c)
		_items.draw_rect(Rect2(o + Vector2(r2, -r2), sz), c)
		_items.draw_rect(Rect2(o + Vector2(-r2, r2), sz), c)
		_items.draw_rect(Rect2(o + Vector2(r2, r2), sz), c)
		if e2 < 3:
			_items.draw_rect(Rect2(o + Vector2(-1, -1), Vector2(3, 3)), c)


## M1-C 상자·부적 빛(04 §2 "금 #e8b931 + 흰 빛기둥"): 바닥 금 빛 타원(2겹 반투명) + 가운데 1px 흰 기둥(옆 1px 은 절반),
## 위로 갈수록 3단으로 옅어진다. 높이는 숨쉬듯 ±3px(연출 시계). 상자는 기둥이 조금 더 길다.
func _draw_pillar(gx: float, gy: float, i: int, at: float, big: bool) -> void:
	_items.draw_rect(Rect2(gx - 8.0, gy - 1.0, 16.0, 3.0), Color(_C_GLOW, 0.26))
	_items.draw_rect(Rect2(gx - 5.0, gy - 2.0, 10.0, 5.0), Color(_C_GLOW, 0.24))
	var hgt: float = (30.0 if big else 22.0) + roundf(3.0 * sin(at * 2.2 + float(i) * 1.3))
	var base: float = gy - 2.0
	var seg: float = floorf(hgt / 3.0)
	for j in 3:
		var a: float = _PILLAR_A[j]
		var y0: float = base - seg * float(j + 1)
		_items.draw_rect(Rect2(gx, y0, 1.0, seg), Color(_C_PILLAR, a))
		_items.draw_rect(Rect2(gx - 1.0, y0, 1.0, seg), Color(_C_PILLAR, a * 0.45))
		_items.draw_rect(Rect2(gx + 1.0, y0, 1.0, seg), Color(_C_PILLAR, a * 0.45))
