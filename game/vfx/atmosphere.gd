class_name Atmosphere
extends Node2D
## 분위기 층(오컬트 후처리의 월드 쪽 입력). 소유: vfx. VfxPlayer 가 _ready 에서 자식으로 만든다(run.tscn 무변경).
##   1 굿판 조명 소품: 촛대(prop_chotdae_pair 4f)·석등(prop_seokdeung 4f)·연등 줄(prop_sinjangdae 두 기둥 + 금줄 + prop_yeondeung)
##     + 제상(prop_gutsang)과 향 연기. 성역(원점) 배치 + 바깥 셀 해시 배치(결정론, Rng 미사용 — 시뮬 무관).
##     '선바위 굿당' 장소감(리뷰 vfx#16): 당집(성역 북쪽, 창 등불 난색 광원)·선바위(waves_stage1.obj_seonbawi.position)·
##     마당 입구 장승 한 쌍 고정 + 바깥 셀에 솟대 8%·서낭 돌탑 6%·소나무 언덕 4%. 충돌 없음(시각 전용).
##     선바위 넋 보너스(neok_bonus_per_haewon)는 미구현 — 데이터 키는 읽지 않는다.
##     광원은 Juice.light_frame 으로 매 프레임 넣는다(screen_fx 가 화면 좌표로 바꿔 occult_post 에 보낸다).
##   2 한지 재·향 연기·불티 파티클(SoA, 노드 없음, _draw 1px 사각형). 알파 반투명 없음(소멸은 점멸·픽셀 탈락).
##   4 풀릴 기색 표지: 박마다 적 머티리얼 유니폼 pullil_pulse(바깥 테 백↔황), 밀집(crowd_dim>0.3 또는 화면 잡귀>40)일 때
##     풀릴 기색 머리 위 3×3 백 점(먹 테). 무당 32px 안은 건너뛰고, 가까운 순 12개까지(design/18 §1.3).
##   3 밀도 감광(design/13 §2.10.6 → design/18 §1.2): 화면 안 일반 잡귀(풀릴 기색·정예+ 제외) N 을 4Hz 로 세어
##     d = clamp((N − 24) / 96, 0, 1) × 설정 배율(Juice.crowd_dim_scale) 을 0.5초 선형 보간 → Juice.crowd_dim,
##     일반 잡귀 머티리얼 유니폼 crowd_dim.
## 재설계 M1(패키지 A, docs/redesign/04): 소품은 적보다 눈에 띄지 않는다 — Props 노드에 shaders/prop_dim.gdshader
##   (명도 ×0.7, 채도 ×0.6, 켜진 불꽃만 작은 주황 점 #ff8a3a). 굿판 가운데(전투 영역)는 비우고(촛대 8쌍 → 4쌍, 바깥으로),
##   바깥 들판 소품은 성기게(빈칸 36% → 62%). 소품 광원은 약하게(바닥이 가장 대비 낮은 층). 장식 불티는 주황(#ff8a3a 계열,
##   금 #f5d66b 는 무당 테 전용). 불타는 밤(TOD.ember)에는 화면 아래에서 주황 불티가 피어오른다(M.SPARK).
## 시계: 연출 시계(Game.anim_dt) — 히트스톱·일시정지에서 재·연기가 멈춘다(정지 화면). 런 밖에서는 실시간.
## 매 프레임 할당 없음: 모든 버퍼는 _ready 에서 크기를 잡는다.

const TOD = preload("res://vfx/time_of_day.gd")   # 시간대 색보정(static 공유)
const ArenaLook = preload("res://vfx/arena_look.gd")   # 신령의 무대(static 공유, 재설계 M6): 열려 있는 동안 평소 소품을 감춘다
const PROP_ROOT: String = "res://assets/props/"
const U: float = 32.0                       # 1u (K.UNIT_PX)
const CELL_U: float = 14.0                  # 바깥 소품 배치 셀(u)
const SANCTUM_R_U: float = 13.0             # 이 반경 안 셀은 해시 배치 안 함(성역 고정 배치)

# 소품 종류
enum P { CANDLE, SEOKDEUNG, ALTAR, POLE, SEONBAWI, DANGJIP, JANGSEUNG, SOTDAE, DOLTAP, PINE }
const PROP_CAP: int = 96
const C_BAEK: Color = Color(0.949, 0.925, 0.878)          # #f2ece0 (풀릴 기색 전용)
const C_MEOK: Color = Color(0.1333, 0.1098, 0.1804)       # #221c2e

# 색(마스터 팔레트)
const C_HANJI: Color = Color(0.9137, 0.8627, 0.7529)      # #e9dcc0
const C_HANJI_DK: Color = Color(0.698, 0.6157, 0.4627)    # #b29d76
const C_ASH: Color = Color(0.4353, 0.4667, 0.502)         # #6f7780
const C_ASH_DK: Color = Color(0.2902, 0.3098, 0.3412)     # #4a4f57
const C_EMBER: Color = Color(0.851, 0.420, 0.180)         # #d96b2e (장식 불 주황 어둠 — 예전 #e4604f 붉은 무구색과 분리)
const C_EMBER_HW: Color = Color(1.0, 0.761, 0.478)        # #ffc27a (장식 불 주황 밝음 — 예전 #f5d66b 는 무당 테 전용)
const C_SPARK: Color = Color(1.0, 0.541, 0.227)           # #ff8a3a (불타는 밤 불티)
const C_FLAME_DK: Color = Color(0.761, 0.337, 0.165)      # #c2562a (픽셀 불꽃 바깥)
const C_FLAME_CORE: Color = Color(1.0, 0.831, 0.604)      # #ffd49a (픽셀 불꽃 심)
const C_SOOT: Color = Color(0.110, 0.094, 0.125)          # #1c1820
const C_ROPE: Color = Color(0.3686, 0.2941, 0.2118)       # #5e4b36
const C_OUTLINE: Color = Color(0.102, 0.102, 0.102)       # #1a1a1a

# 파티클 종류
enum M { ASH, SMOKE, EMBER, PAPER, SPARK, NEEDLE, BUBBLE, STAR, PETAL, DUST }   # NEEDLE 부터 = 신령의 무대(M6)
const C_NEEDLE: Color = Color(0.463, 0.384, 0.247)        # #76623f 마른 솔잎
const C_BUBBLE: Color = Color(0.478, 0.624, 0.737)        # #7a9fbc 방울 테(구슬 청록과 떨어진 푸른 잿빛)
const C_BUBBLE_HI: Color = Color(0.722, 0.804, 0.851)     # #b8cdd9 방울 빛
const C_STAR: Color = Color(0.690, 0.722, 0.878)          # #b0b8e0 떠다니는 별빛
const PETAL_COLS: Array[Color] = [Color(0.655, 0.447, 0.463), Color(0.541, 0.525, 0.706), Color(0.706, 0.604, 0.475)]   # 꽃잎(자홍 색상 쪽·흰색 아님)
const MOTE_CAP: int = 320

var _props_node: Node2D
var _motes_node: Node2D

# 소품 SoA (성역 고정 + 이번 프레임 화면 근처 해시 소품을 같은 버퍼에 다시 채운다)
var _pk: PackedByteArray = PackedByteArray()
var _px: PackedFloat32Array = PackedFloat32Array()
var _py: PackedFloat32Array = PackedFloat32Array()
var _pph: PackedFloat32Array = PackedFloat32Array()       # 애니 위상(초)
var _pw: PackedFloat32Array = PackedFloat32Array()        # 연등 줄: 폭(px)
var _pn: int = 0
var _sanctum_n: int = 0

# 시트
var _candle: Dictionary = {}
var _seok: Dictionary = {}
var _lantern_tex: Texture2D
var _lantern_off_tex: Texture2D
var _pole_tex: Texture2D
var _altar_tex: Texture2D
var _seonbawi_tex: Texture2D
var _pine_tex: Texture2D
var _jangseung_tex: Texture2D
var _sotdae_tex: Texture2D
var _dangjip: Dictionary = {}
var _doltap: Dictionary = {}
var _pulse_on: bool = false
var _arena_dk: float = 1.0                              # 평소 소품 밝기(신령의 무대가 열리면 0.2)
var _hide_on: bool = false                              # 신령의 무대가 평소 소품을 감추는 중(프레임마다 한 번 정리 — 소품마다 함수를 부르지 않게)
var _hide_c: Vector2 = Vector2.ZERO
var _hide_r2: float = 0.0

# 파티클 SoA
var _mk: PackedByteArray = PackedByteArray()
var _mx: PackedFloat32Array = PackedFloat32Array()
var _my: PackedFloat32Array = PackedFloat32Array()
var _mvx: PackedFloat32Array = PackedFloat32Array()
var _mvy: PackedFloat32Array = PackedFloat32Array()
var _mage: PackedFloat32Array = PackedFloat32Array()
var _mlife: PackedFloat32Array = PackedFloat32Array()
var _mph: PackedFloat32Array = PackedFloat32Array()
var _mon: PackedByteArray = PackedByteArray()
var _mhead: int = 0
var mote_count: int = 0
var dust_col: Color = C_ASH                # DUST 색: 사라지는 귀신의 재(기본) · 걷히는 무대의 신령 빛(arena_look 이 잠깐 바꾼다)

var _t: float = 0.0
var _ash_acc: float = 0.0
var _smoke_acc: float = 0.0
var _spark_acc: float = 0.0
var _seed: int = 17

# 밀도 감광
var _dim_acc: float = 0.0
var _dim_target: float = 0.0
var _dim_sent: float = -1.0
var _dim_mat_n: int = -1                    # crowd_dim 을 보낸 머티리얼 수
const CROWD_DIM_SHADER_CAP: float = 0.5     # 셰이더 crowd_dim 상한(M1-C 상시 채도·명도 낮춤과 겹침 방지)
var crowd_n: int = 0
var _dim_n0: float = 24.0
var _dim_span: float = 96.0
const MARK_CAP: int = 12                    # 풀릴 기색 머리 점 상한(가까운 순)
const MARK_SKIP_R: float = 32.0             # 무당 이 반경 안은 머리 점 생략(무당 몸을 가리지 않게)
var _mk_d: PackedFloat32Array = PackedFloat32Array()
var _mk_i: PackedInt32Array = PackedInt32Array()

# 점등(design/08 §4.3: 00:00~00:03 먹색 화면, 장구 덩에 등불 점화). 성역 소품만 꺼진 채 시작한다.
const IGNITE_AT_S: float = 3.0
const IGNITE_STAGGER_S: float = 0.07
var _ignite_t: float = -1.0
var _gt: float = 0.0

# 계측
var stat_max_motes: int = 0
var stat_mote_draw_us: int = 0         # 검사용: 티끌 그리기(_draw_motes 의 티끌 부분) 누적 µs · 프레임 수 · 최대
var stat_mote_draw_n: int = 0
var stat_mote_step_us: int = 0         # 검사용: 티끌 옮기기 + 그리기 묶음 만들기 누적 µs · 프레임 수 · 최대
var stat_mote_step_n: int = 0
var stat_mote_step_max: int = 0
var stat_mote_drawn: int = 0           # 검사용: 이번 프레임 그린 티끌 수(화면 안)
var stat_mote_drawn_max: int = 0
var _mote_ci: Node2D = null              # 티끌 점 캔버스 항목(_step_motes 가 RenderingServer 로 채움)
var _mote_rid: RID = RID()
var stat_mote_draw_max: int = 0
var _mote_legacy: bool = false         # 검사용(--autotest --mote-legacy=1): 반복 1 그대로(화면 밖도 그림) — 같은 세션 전·후 비교
var stat_lights_max: int = 0


func _ready() -> void:
	_props_node = Node2D.new()
	_props_node.name = "Props"
	_props_node.z_as_relative = false
	_props_node.z_index = -6                    # 지면(−10) 위, 행위자(0~3) 아래
	var pm: ShaderMaterial = ShaderMaterial.new()
	pm.shader = load("res://shaders/prop_dim.gdshader") as Shader
	_props_node.material = pm                   # 소품 감광(명도 ×0.7·채도 ×0.6, 켜진 불꽃만 주황 점)
	add_child(_props_node)
	_props_node.draw.connect(_draw_props)
	_motes_node = Node2D.new()
	_motes_node.name = "Motes"
	_motes_node.z_as_relative = false
	_motes_node.z_index = 6                     # 행위자 위, 데미지 숫자(20) 아래
	add_child(_motes_node)
	_motes_node.draw.connect(_draw_motes)
	# 티끌 점 전용 캔버스 항목(자식 = 부모의 바람·불씨 자국 위에 그려진다 — 예전 그리기 순서와 같다). _draw 없이 RenderingServer 로
	# _step_motes 가 옮기는 같은 루프에서 사각형을 채운다 — 티끌이 움직이지 않는 프레임(멈춤·히트스톱)엔 다시 채우지 않는다.
	_mote_ci = Node2D.new()
	_mote_ci.name = "MoteDots"
	_motes_node.add_child(_mote_ci)
	_mote_rid = _mote_ci.get_canvas_item()
	_candle = _sheet("prop_chotdae_pair_sheet")
	_seok = _sheet("prop_seokdeung_sheet")
	_lantern_tex = SpriteLib.tex(PROP_ROOT + "prop_yeondeung.png")
	_lantern_off_tex = SpriteLib.tex(PROP_ROOT + "prop_yeondeung_off.png")
	_pole_tex = SpriteLib.tex(PROP_ROOT + "prop_sinjangdae.png")
	_altar_tex = SpriteLib.tex(PROP_ROOT + "prop_gutsang.png")
	_seonbawi_tex = SpriteLib.tex(PROP_ROOT + "lm_guksadang_seonbawi.png")
	_pine_tex = SpriteLib.tex(PROP_ROOT + "lm_guksadang_pine_hill.png")
	_jangseung_tex = SpriteLib.tex(PROP_ROOT + "prop_jangseung_pair.png")
	_sotdae_tex = SpriteLib.tex(PROP_ROOT + "prop_sotdae.png")
	_dangjip = _sheet("lm_guksadang_dangjip_sheet")
	_doltap = _sheet("prop_seonang_doltap_sheet")
	_pk.resize(PROP_CAP)
	_px.resize(PROP_CAP)
	_py.resize(PROP_CAP)
	_pph.resize(PROP_CAP)
	_pw.resize(PROP_CAP)
	_mk.resize(MOTE_CAP)
	_mote_legacy = Game.autotest and DebugTools.arg("mote-legacy") != ""
	_mx.resize(MOTE_CAP)
	_my.resize(MOTE_CAP)
	_mvx.resize(MOTE_CAP)
	_mvy.resize(MOTE_CAP)
	_mage.resize(MOTE_CAP)
	_mlife.resize(MOTE_CAP)
	_mph.resize(MOTE_CAP)
	_mon.resize(MOTE_CAP)
	_mon.fill(0)
	_dim_n0 = Data.num("art_palette", "crowd_dim.n0", 24.0)
	_dim_span = maxf(1.0, Data.num("art_palette", "crowd_dim.span", 96.0))
	_mk_d.resize(MARK_CAP)
	_mk_i.resize(MARK_CAP)
	_build_sanctum()
	_omen_ready()
	_after_ready()
	Events.run_started.connect(func(_c: StringName) -> void: _reset())
	Events.beat.connect(_on_beat)


## 풀릴 기색 바깥 테 맥동: 박마다 백 ↔ 황 밝음(적 머티리얼 전부, 박당 1회 — 매 프레임 아님).
## 밀집(_draw_pullil_marks 와 같은 조건)일 때는 테 맥동을 끄고(보낼 값 0) 머리 위 백 점의 bob 이 박을 탄다 —
## 수십 개 테가 박마다 번쩍이면 무당 금 테·해원 백을 덮는다(design/18 §1.1, 리뷰 hitfeel/regression).
var _pulse_sent: float = -1.0


func _on_beat(bi: int, _down: bool) -> void:
	var on: bool = (bi & 1) == 0
	_pulse_on = on
	var dense: bool = Juice.crowd_dim > 0.3 or crowd_n > 40
	var v: float = 1.0 if (on and not dense) else 0.0
	if v == _pulse_sent:
		return
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null:
		return
	_pulse_sent = v
	for m: ShaderMaterial in em.sp_mat:
		if m != null:
			m.set_shader_parameter("pullil_pulse", v)


func _sheet(name_: String) -> Dictionary:
	var jp: String = PROP_ROOT + name_ + ".json"
	var tex: Texture2D = SpriteLib.tex(PROP_ROOT + name_ + ".png")
	if tex == null or not FileAccess.file_exists(jp):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(jp))
	if not (d is Dictionary):
		return {}
	var fx: Dictionary = VfxLib.parse_aseprite(d, tex)
	if (fx["regions"] as Array).is_empty():
		return {}
	return fx


func _reset() -> void:
	_ignite_t = -1.0
	_mon.fill(0)
	mote_count = 0
	if _mote_rid.is_valid():
		RenderingServer.canvas_item_clear(_mote_rid)
	_dim_target = 0.0
	_dim_sent = -1.0
	Juice.crowd_dim = 0.0
	stat_max_motes = 0
	stat_lights_max = 0
	dust_col = C_ASH
	_omen_reset()
	_after_reset()


# ─── 성역 배치: 원점 둘레 굿판 ─────────────────────────────────────────

func _add_prop(kind: int, x: float, y: float, w: float = 0.0) -> void:
	if _pn >= PROP_CAP:
		return
	_pk[_pn] = kind
	_px[_pn] = roundf(x)
	_py[_pn] = roundf(y)
	_pph[_pn] = float(_hash2(int(x), int(y)) % 997) * 0.013
	_pw[_pn] = w
	_pn += 1


func _build_sanctum() -> void:
	_pn = 0
	_cells_last = Vector4i(0, 0, -1, -1)
	# (M1 A) 굿판 가운데는 싸우는 자리 — 소품을 마당 가장자리로 물렸다(예전: 제상 −5u, 연등 줄 −6u, 촛대 8쌍 7u×5u 타원).
	# 제상(북쪽) + 연등 줄(제상 뒤, 두 신장대 사이 금줄에 연등)
	_add_prop(P.ALTAR, 0.0, -7.5 * U)
	_add_prop(P.POLE, -3.5 * U, -9.0 * U, 7.0 * U)
	# 촛대 4쌍: 가로로 긴 타원(10u × 7u)의 대각 — 마당 네 귀퉁이의 작은 불빛
	for i in 4:
		var a: float = TAU * (float(i) + 0.5) / 4.0
		_add_prop(P.CANDLE, cos(a) * 10.0 * U, sin(a) * 7.0 * U)
	# 석등 2기: 마당 바깥 남쪽 모서리(북쪽은 당집·제상이 맡는다)
	for sx: float in [-1.0, 1.0]:
		_add_prop(P.SEOKDEUNG, sx * 12.5 * U, 8.5 * U)
	# 국사당 장소감: 당집(북), 선바위(waves_stage1.obj_seonbawi), 마당 입구 장승 한 쌍(남)
	_add_prop(P.DANGJIP, 0.0, -13.5 * U)
	var sb: Vector2 = Vector2(6.0, 12.0)
	var sv: Variant = Data.get_value("waves_stage1", "objects.obj_seonbawi.position", [6.0, 12.0])
	if sv is Array and (sv as Array).size() >= 2:
		sb = Vector2(float(sv[0]), float(sv[1]))
	_add_prop(P.SEONBAWI, sb.x * U, sb.y * U)
	_add_prop(P.JANGSEUNG, -2.5 * U, 10.5 * U)
	_add_prop(P.JANGSEUNG, 2.5 * U, 10.5 * U)
	_sanctum_n = _pn


func _hash2(x: int, y: int) -> int:
	var h: int = (x * 73856093) ^ (y * 19349663) ^ (_seed * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))


var _cells_last: Vector4i = Vector4i(0, 0, -1, -1)   # 마지막으로 채운 셀 범위(x0, y0, x1, y1). _build_sanctum 이 비운다


## 화면 근처 셀의 해시 소품을 _sanctum_n 뒤에 다시 채운다(카메라가 셀을 넘을 때만 바뀐다 — 그때만 다시 채운다).
func _fill_world_props(view: Rect2) -> void:
	var cs: float = CELL_U * U
	var x0: int = int(floorf((view.position.x - 64.0) / cs))
	var y0: int = int(floorf((view.position.y - 64.0) / cs))
	var x1: int = int(floorf((view.end.x + 64.0) / cs))
	var y1: int = int(floorf((view.end.y + 64.0) / cs))
	# 재설계 M3 P(성능, 그림 불변): 셀 범위가 같으면 채운 결과도 같다(해시·성역 고정) → 다시 채우지 않는다.
	var cells: Vector4i = Vector4i(x0, y0, x1, y1)
	if cells == _cells_last:
		return
	_cells_last = cells
	_pn = _sanctum_n
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var h: int = _hash2(cx, cy)
			var cxp: float = (float(cx) + 0.5) * cs
			var cyp: float = (float(cy) + 0.5) * cs
			if Vector2(cxp, cyp).length() < SANCTUM_R_U * U:
				continue
			var r: int = h % 100
			if r >= 38:
				continue                            # (M1 A) 셀 62% 는 빈 들판 — 소품은 드문 이정표(예전 36%)
			var ox: float = float((h >> 8) % 200 - 100) / 100.0 * cs * 0.32
			var oy: float = float((h >> 16) % 200 - 100) / 100.0 * cs * 0.32
			if r < 7:
				_add_prop(P.CANDLE, cxp + ox, cyp + oy)          # 촛대 7%(예전 30%) — 들판의 작은 불빛 몇 개
			elif r < 13:
				_add_prop(P.SEOKDEUNG, cxp + ox, cyp + oy)       # 석등 6%
			elif r < 15:
				_add_prop(P.POLE, cxp + ox - 2.5 * U, cyp + oy, 5.0 * U)
			elif r < 23:
				_add_prop(P.SOTDAE, cxp + ox, cyp + oy)          # 솟대 8%
			elif r < 31:
				_add_prop(P.DOLTAP, cxp + ox, cyp + oy)          # 서낭 돌탑 8%
			else:
				_add_prop(P.PINE, cxp + ox, cyp + oy)            # 소나무 언덕 7%


# ─── 갱신 ─────────────────────────────────────────────────────────────

func _view_rect() -> Rect2:
	var cam: Camera2D = Game.camera
	var vs: Vector2 = get_viewport_rect().size / (cam.zoom if cam != null else Vector2.ONE)
	var c: Vector2 = cam.get_screen_center_position() if cam != null else Vector2.ZERO
	return Rect2(c - vs * 0.5, vs)


func _process(delta: float) -> void:
	var dt: float = delta
	if Game.run_active:
		dt = Game.anim_dt
	_t += dt
	_gt = Game.stage_sec() if Game.run_active else 1.0e9
	if Game.run_active and _ignite_t < 0.0 and _gt >= IGNITE_AT_S:
		_ignite()
	var view: Rect2 = _view_rect()
	_fill_world_props(view)
	_emit_prop_lights(view)
	if dt > 0.0:
		_spawn_ambient(view, dt)
		var su0: int = Time.get_ticks_usec()
		_step_motes(dt)
		if mote_count > 0:
			var sdu: int = Time.get_ticks_usec() - su0
			stat_mote_step_us += sdu
			stat_mote_step_n += 1
			stat_mote_step_max = maxi(stat_mote_step_max, sdu)
	_omen_step(view, dt)
	if _af_on:
		_after_step(dt)
	_update_crowd_dim(delta)
	# 신령의 무대가 열려 있으면 둘레 밖에 남은 평소 소품은 어둠에 잠기고, 불탄 자국은 쉰다(무대 바닥 위에 얹히지 않게)
	_hide_on = ArenaLook.theme_id > 0
	if _hide_on:
		var hr: float = ArenaLook.front + 150.0 * ArenaLook.k   # 번진 무대 안과 둘레(둘레 소품과 겹치지 않게 조금 넓게)
		_hide_c = ArenaLook.center
		_hide_r2 = hr * hr
	var dk: float = 1.0 - 0.8 * ArenaLook.k
	if dk != _arena_dk:
		_arena_dk = dk
		_props_node.self_modulate = Color(dk, dk, dk)
		if _sc_node != null:
			_sc_node.visible = dk > 0.99
		if _sc_fx != null:
			_sc_fx.visible = dk > 0.99
	_props_node.queue_redraw()
	_motes_node.queue_redraw()


func _flick(i: int, rate: float) -> float:
	# 촛불 깜빡임: rate Hz 계단 난수(−1..1), 소품마다 위상이 다르다
	var step: int = int(floorf(_t * rate + _pph[i] * 7.0))
	return float(_hash2(step, i * 31 + 5) % 2001) / 1000.0 - 1.0


func _emit_prop_lights(view: Rect2) -> void:
	var grow: Rect2 = view.grow(140.0)
	var n: int = 0
	for i in _pn:
		var p: Vector2 = Vector2(_px[i], _py[i])
		if not grow.has_point(p) or not _is_lit(i) or (_hide_on and p.distance_squared_to(_hide_c) < _hide_r2):
			continue
		var f: float = _flick(i, 10.0)
		# (M1 A) 소품 빛은 작고 약하게: 시간대 밤 속의 따뜻한 점일 뿐, 바닥에 큰 빛 웅덩이를 만들지 않는다.
		match _pk[i]:
			P.CANDLE:
				Juice.light_frame(p + Vector2(0, -16), 2.0 * U + f * 2.0, 0.50 + f * 0.04, 0)
			P.SEOKDEUNG:
				Juice.light_frame(p + Vector2(0, -27), 2.4 * U + f * 2.0, 0.55 + f * 0.04, 0)
			P.ALTAR:
				Juice.light_frame(p + Vector2(0, -10), 2.4 * U + f * 2.0, 0.45 + f * 0.04, 0)
			P.POLE:
				Juice.light_frame(p + Vector2(_pw[i] * 0.5, -40), 1.8 * U + f * 2.0, 0.40 + f * 0.04, 0)
			P.DANGJIP:
				# 당집 창 세 칸의 등불(가운데 문 + 양 창)
				Juice.light_frame(p + Vector2(0, -36), 2.6 * U + f * 2.0, 0.55 + f * 0.04, 0)
				Juice.light_frame(p + Vector2(-36, -36), 1.8 * U + f * 2.0, 0.40 + f * 0.04, 0)
				Juice.light_frame(p + Vector2(36, -36), 1.8 * U - f * 2.0, 0.40 - f * 0.04, 0)
			_:
				continue                               # 장승·선바위·솟대·돌탑·소나무: 광원 없음(어둠 속 실루엣)
		n += 1
	stat_lights_max = maxi(stat_lights_max, n)


## 성역 소품 i 가 켜졌는가(바깥 해시 소품은 늘 켜져 있다).
func _is_lit(i: int) -> bool:
	if i >= _sanctum_n or not Game.run_active:
		return true
	return _ignite_t >= 0.0 and _gt >= _ignite_t + float(i) * IGNITE_STAGGER_S


func _ignite() -> void:
	_ignite_t = _gt
	var vp: VfxPlayer = get_parent() as VfxPlayer
	if vp == null or _gt > IGNITE_AT_S + 1.0:
		return                                     # 중간 시작(--start-sec)은 연출 없이 켠다
	for i in _sanctum_n:
		var at: Vector2 = Vector2(_px[i], _py[i])
		match _pk[i]:
			P.CANDLE:
				at += Vector2(0, -12)
			P.SEOKDEUNG:
				at += Vector2(0, -18)
			P.POLE:
				at += Vector2(_pw[i] * 0.5, -36)
			P.ALTAR:
				at += Vector2(0, -6)
			P.DANGJIP:
				at += Vector2(0, -36)
			_:
				continue
		vp.play(&"vfx_lamp_ignite", at, 0.0, 1.0, {"delay": float(i) * IGNITE_STAGGER_S, "snap": false})


func _alloc_mote() -> int:
	# 재설계 M3 P(성능, 그림 불변): 가득 찼으면(3:00 뒤 거의 늘 320/320) 빈칸 훑기(320칸)를 건너뛴다 — 훑어도 못 찾고 아래로 온다.
	# 처치마다 1~4개라 몰살(한 틱 100+ 처치) 때 이 훑기가 한 틱에 수만 번 돌았다.
	if mote_count < MOTE_CAP:
		for k in MOTE_CAP:
			var j: int = (_mhead + k) % MOTE_CAP
			if _mon[j] == 0:
				_mhead = (j + 1) % MOTE_CAP
				return j
	var j2: int = _mhead                         # 가득 차면 가장 오래된 자리부터 덮는다
	_mhead = (_mhead + 1) % MOTE_CAP
	return j2


func _rnd(a: float, b: float) -> float:
	return a + randf() * (b - a)                 # 연출 전용 난수(시뮬 Rng 스트림을 소모하지 않는다)


func spawn_mote(kind: int, pos: Vector2, vel: Vector2, life: float) -> void:
	var j: int = _alloc_mote()
	if _mon[j] == 0:
		mote_count += 1
	_mon[j] = 1
	_mk[j] = kind
	_mx[j] = pos.x
	_my[j] = pos.y
	_mvx[j] = vel.x
	_mvy[j] = vel.y
	_mage[j] = 0.0
	_mlife[j] = life
	_mph[j] = randf() * TAU
	stat_max_motes = maxi(stat_max_motes, mote_count)


## 해원 연출: 한지 재(넋전 조각)가 위로 흩날린다. 퇴치: 불티가 튀었다가 꺼진다.
func burst(pos: Vector2, haewon: bool, n: int = 5) -> void:
	for k in n:
		if haewon:
			spawn_mote(M.PAPER, pos + Vector2(_rnd(-6, 6), _rnd(-18, -4)), Vector2(_rnd(-10, 10), _rnd(-34, -18)), _rnd(0.9, 1.6))
		else:
			spawn_mote(M.EMBER, pos + Vector2(_rnd(-4, 4), _rnd(-14, -4)), Vector2(_rnd(-30, 30), _rnd(-40, -10)), _rnd(0.35, 0.6))


func _spawn_ambient(view: Rect2, dt: float) -> void:
	# 한지 재: 화면 전체에 초당 약 5개, 아래에서 위로 천천히(밤바람)
	_ash_acc += dt * (5.0 - 4.0 * ArenaLook.k)   # 무대가 열려 있으면 그 신령의 티끌에 자리를 내준다
	while _ash_acc >= 1.0:
		_ash_acc -= 1.0
		var p: Vector2 = Vector2(_rnd(view.position.x, view.end.x), _rnd(view.position.y + view.size.y * 0.3, view.end.y + 8.0))
		spawn_mote(M.ASH, p, Vector2(_rnd(-4, 5), _rnd(-9, -4)), _rnd(4.0, 7.5))
	# 불타는 밤 불티(TOD.ember): 화면 아래쪽에서 주황 불티가 천천히 피어오른다(초당 최대 9개, 장식·무해)
	var em: float = TOD.ember if Game.run_active else 0.0
	if em > 0.01:
		_spark_acc += dt * 9.0 * em
		while _spark_acc >= 1.0:
			_spark_acc -= 1.0
			var sp: Vector2 = Vector2(_rnd(view.position.x, view.end.x), _rnd(view.position.y + view.size.y * 0.55, view.end.y + 6.0))
			spawn_mote(M.SPARK, sp, Vector2(_rnd(-7, 7), _rnd(-22, -11)), _rnd(1.8, 3.4))
	# 향 연기·불티: 화면 안 촛대·석등·제상에서
	_smoke_acc += dt * 2.6
	var emit: bool = _smoke_acc >= 1.0
	if emit:
		_smoke_acc -= 1.0
	for i in _pn:
		var p2: Vector2 = Vector2(_px[i], _py[i])
		if not view.has_point(p2):
			continue
		var k: int = _pk[i]
		if not _is_lit(i) or (_hide_on and p2.distance_squared_to(_hide_c) < _hide_r2):
			continue
		if k == P.ALTAR and randf() < dt * 7.0:
			# 제상 향 두 대: 가늘고 끊이지 않는 연기 기둥
			var hx: float = -10.0 if randf() < 0.5 else 9.0
			spawn_mote(M.SMOKE, p2 + Vector2(hx, -20), Vector2(_rnd(-1.5, 1.5), _rnd(-13, -9)), _rnd(2.8, 4.0))
		elif emit and k == P.CANDLE and randf() < 0.45:
			spawn_mote(M.SMOKE, p2 + Vector2(_rnd(-4, 4), -20), Vector2(_rnd(-2, 2), _rnd(-12, -8)), _rnd(2.4, 3.6))
		if (k == P.CANDLE or k == P.SEOKDEUNG) and randf() < dt * 0.9:
			var ep: Vector2 = p2 + (Vector2(_rnd(-5, 5), -21) if k == P.CANDLE else Vector2(0, -30))
			spawn_mote(M.EMBER, ep, Vector2(_rnd(-6, 6), _rnd(-22, -12)), _rnd(0.5, 0.9))


func _step_motes(dt: float) -> void:
	var emit: bool = not _mote_legacy and _mote_rid.is_valid()
	var x0: float = 0.0
	var y0: float = 0.0
	var x1: float = 0.0
	var y1: float = 0.0
	if emit:
		RenderingServer.canvas_item_clear(_mote_rid)
		var vr: Rect2 = _view_rect().grow(24.0)   # 멈춘 프레임에 카메라가 조금 움직여도 가장자리 티끌이 비지 않게 넉넉히
		x0 = vr.position.x
		y0 = vr.position.y
		x1 = vr.end.x
		y1 = vr.end.y
	var nd: int = 0
	for j in MOTE_CAP:
		if _mon[j] == 0:
			continue
		_mage[j] += dt
		if _mage[j] >= _mlife[j]:
			_mon[j] = 0
			mote_count -= 1
			continue
		var k: int = _mk[j]
		var sway: float = 0.0
		match k:
			M.ASH:
				sway = sin(_mage[j] * 1.3 + _mph[j]) * 6.0
			M.SMOKE:
				sway = sin(_mage[j] * 1.7 + _mph[j]) * (2.0 + _mage[j] * 3.0)   # 위로 갈수록 크게 흔들리며 풀린다
			M.PAPER:
				sway = sin(_mage[j] * 4.0 + _mph[j]) * 14.0
				_mvy[j] *= 1.0 - 0.9 * dt                                        # 떠오르다 느려짐
			M.EMBER:
				_mvy[j] += 40.0 * dt                                             # 불티는 튀었다 떨어짐
			M.SPARK:
				sway = sin(_mage[j] * 2.3 + _mph[j]) * 9.0                       # 불타는 밤 불티: 흔들리며 떠오름
			M.NEEDLE:
				sway = sin(_mage[j] * 2.1 + _mph[j]) * 7.0
			M.BUBBLE:
				sway = sin(_mage[j] * 2.8 + _mph[j]) * 8.0
			M.PETAL:
				sway = sin(_mage[j] * 1.9 + _mph[j]) * 15.0
			M.DUST:
				_mvx[j] *= 1.0 - minf(1.0, 2.2 * dt)                             # 밀려나다 느려진다
				_mvy[j] *= 1.0 - minf(1.0, 2.2 * dt)
		_mx[j] += (_mvx[j] + sway) * dt
		_my[j] += _mvy[j] * dt
		if not emit:
			continue
		var x: float = floorf(_mx[j] + 0.5)
		var y: float = floorf(_my[j] + 0.5)
		if x < x0 or x > x1 or y < y0 or y > y1:
			continue
		var u: float = _mage[j] / _mlife[j]
		nd += 1
		match k:
			M.ASH:
				if u > 0.85 and int(_mage[j] * 15.0) % 2 == 0:
					continue                                # 소멸: 점멸(반투명 없음)
				var flip: bool = int(_mage[j] * 4.0 + _mph[j]) % 2 == 0   # 한지 조각이 뒤집히며 날린다(2×1 ↔ 1×1)
				RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y, 2.0 if flip and (j % 2) == 0 else 1.0, 1.0),
					C_ASH if (j % 3) != 0 else C_HANJI_DK)
				if (j % 11) == 0 and u < 0.6:
					RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x + 1.0, y, 1.0, 1.0), C_EMBER)   # 타다 남은 가장자리
			M.SMOKE:
				if u > 0.6 and ((int(x) + int(y) + int(_mage[j] * 12.0)) % 3) == 0:
					continue                                # 흩어짐: 픽셀 탈락
				if u > 0.85 and int(_mage[j] * 15.0) % 2 == 0:
					continue
				var sz: float = 1.0 if u < 0.35 else 2.0
				RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y, sz, sz), C_ASH if u < 0.5 else C_ASH_DK)
			M.EMBER:
				if u > 0.7 and int(_mage[j] * 20.0) % 2 == 0:
					continue
				RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y, 1.0, 1.0), C_EMBER_HW if u < 0.4 else C_EMBER)
			M.PAPER:
				if u > 0.8 and int(_mage[j] * 15.0) % 2 == 0:
					continue
				var wide: bool = int(_mage[j] * 6.0 + _mph[j]) % 2 == 0
				RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y, 2.0 if wide else 1.0, 1.0 if wide else 2.0), C_HANJI)
			M.SPARK:
				if u > 0.75 and int(_mage[j] * 12.0) % 2 == 0:
					continue                                # 꺼져 감: 점멸
				RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y, 1.0, 1.0),
					C_EMBER_HW if (u < 0.3 and (j % 3) == 0) else C_SPARK)
			M.NEEDLE:
				var nf: bool = int(_mage[j] * 3.0 + _mph[j]) % 2 == 0   # 빙글 도는 솔잎(세로 ↔ 가로)
				RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y, 1.0 if nf else 3.0, 3.0 if nf else 1.0), C_NEEDLE)
			M.BUBBLE:
				if u > 0.94:
					continue                                # 톡 꺼진다
				if (j % 3) == 0:                            # 큰 방울: 빈 동그라미 4px
					RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x + 1.0, y, 2.0, 1.0), C_BUBBLE)
					RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x + 1.0, y + 3.0, 2.0, 1.0), C_BUBBLE)
					RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y + 1.0, 1.0, 2.0), C_BUBBLE)
					RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x + 3.0, y + 1.0, 1.0, 2.0), C_BUBBLE)
					RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x + 1.0, y + 1.0, 1.0, 1.0), C_BUBBLE_HI)
				else:
					RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y, 2.0, 2.0), C_BUBBLE)
					RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y, 1.0, 1.0), C_BUBBLE_HI)
			M.STAR:
				var su: float = 1.0 - absf(u * 2.0 - 1.0)   # 켜졌다 꺼진다
				if su > 0.55 and (j % 2) == 0:
					RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x - 1.0, y, 3.0, 1.0), C_STAR)
					RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y - 1.0, 1.0, 3.0), C_STAR)
				elif su > 0.2:
					RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y, 1.0, 1.0), C_STAR)
			M.PETAL:
				var pf: int = int(_mage[j] * 4.0 + _mph[j]) % 3   # 뒤집히는 꽃잎 3×2 → 2×2 → 1×2
				RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y, float(3 - pf), 2.0), PETAL_COLS[j % 3])
			M.DUST:
				if u > 0.6 and int(_mage[j] * 20.0) % 2 == 0:
					continue
				var dz: float = 2.0 if u < 0.5 else 1.0
				RenderingServer.canvas_item_add_rect(_mote_rid, Rect2(x, y, dz, dz), dust_col)
	if emit:
		stat_mote_drawn = nd
		stat_mote_drawn_max = maxi(stat_mote_drawn_max, nd)


# ─── 밀도 감광 ───────────────────────────────────────────────────────

func _update_crowd_dim(real_dt: float) -> void:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null:
		return
	_dim_acc += real_dt
	if _dim_acc >= 0.25:
		_dim_acc = 0.0
		var view: Rect2 = _view_rect()
		var n: int = 0
		var skip: int = EnemyManager.F_PULLIL | EnemyManager.F_ELITE_PLUS | EnemyManager.F_DYING | EnemyManager.F_HIDDEN
		for k in em.active_count:
			var i: int = em.active[k]
			if (em.flags[i] & skip) != 0:
				continue
			if view.has_point(Vector2(em.px[i], em.py[i])):
				n += 1
		crowd_n = n
		var sc_v: Variant = Juice.get(&"crowd_dim_scale")
		var sc: float = 1.0 if sc_v == null else float(sc_v)
		_dim_target = clampf((float(n) - _dim_n0) / _dim_span * sc, 0.0, 1.0)
	# 0.5초 선형 보간(초당 2.0)
	var d0: float = move_toward(Juice.crowd_dim, _dim_target, real_dt * 2.0)
	Juice.crowd_dim = d0
	# 셰이더로 보내는 값만 상한(재설계 M1-C 요청): 일반 몹이 이미 채도 0.75·명도 0.9 상시라 감광이 겹치면 무리가 탁해진다.
	# Juice.crowd_dim(밀집 판정 신호)은 그대로 0..1.
	var d: float = minf(d0, CROWD_DIM_SHADER_CAP)
	# 새 종 머티리얼(감광이 멈춰 있을 때 처음 나온 종)도 같은 d 를 받게 머티리얼 수가 바뀌면 다시 보낸다
	if absf(d - _dim_sent) > 0.004 or (d == 0.0 and _dim_sent != 0.0) or em.sp_mat.size() != _dim_mat_n:
		_dim_sent = d
		_dim_mat_n = em.sp_mat.size()
		var nmat: int = mini(em.sp_mat.size(), em.sp_tier.size())
		for s in nmat:
			var tr: StringName = em.sp_tier[s]
			if tr == K.TIER_COMMON or tr == K.TIER_MINION:
				em.sp_mat[s].set_shader_parameter("crowd_dim", d)


# ─── 그리기 ──────────────────────────────────────────────────────────

## 밀집 때 풀릴 기색 머리 위 3×3 백 점(먹 1px 테) — 수백 마리 속에서도 '풀 수 있는 적'이 보이게(리뷰 vfx#10).
func _draw_pullil_marks() -> void:
	if not Game.run_active or (Juice.crowd_dim <= 0.3 and crowd_n <= 40):
		return
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null:
		return
	var view: Rect2 = _view_rect().grow(16.0)
	var need: int = EnemyManager.F_PULLIL
	var skip: int = EnemyManager.F_DYING | EnemyManager.F_HIDDEN
	var bob: float = 1.0 if _pulse_on else 0.0
	var pp: Vector2 = Vector2(1.0e9, 1.0e9)
	if Game.player != null:
		var rp: Variant = Game.player.get("render_pos")
		pp = (rp as Vector2) if rp is Vector2 else Game.player.global_position
	# 가까운 순 MARK_CAP 개(삽입 정렬, 할당 없음)
	var m: int = 0
	var skip_r2: float = MARK_SKIP_R * MARK_SKIP_R
	for k in em.active_count:
		var i: int = em.active[k]
		var f: int = em.flags[i]
		if (f & need) == 0 or (f & skip) != 0:
			continue
		var x0: float = floorf(em.px[i] + 0.5)
		var y0: float = floorf(em.py[i] + 0.5)
		if not view.has_point(Vector2(x0, y0)):
			continue
		var d2: float = Vector2(x0, y0).distance_squared_to(pp)
		if d2 < skip_r2:
			continue
		if m == MARK_CAP and d2 >= _mk_d[MARK_CAP - 1]:
			continue
		var j: int = mini(m, MARK_CAP - 1)
		while j > 0 and _mk_d[j - 1] > d2:
			_mk_d[j] = _mk_d[j - 1]
			_mk_i[j] = _mk_i[j - 1]
			j -= 1
		_mk_d[j] = d2
		_mk_i[j] = i
		m = mini(m + 1, MARK_CAP)
	for q in m:
		var i: int = _mk_i[q]
		var x: float = floorf(em.px[i] + 0.5)
		var y: float = floorf(em.py[i] + 0.5)
		var top: float = y - float(em.body_h_of(i)) - 7.0 - bob
		_motes_node.draw_rect(Rect2(x - 2.0, top - 2.0, 5.0, 5.0), C_MEOK)
		_motes_node.draw_rect(Rect2(x - 1.0, top - 1.0, 3.0, 3.0), C_BAEK)


func _frame_of(fx: Dictionary, i: int) -> int:
	var n: int = (fx["regions"] as Array).size()
	return int(floorf((_t + _pph[i]) * float(fx["fps"]))) % maxi(1, n)


func _draw_sheet(fx: Dictionary, i: int, p: Vector2) -> void:
	if fx.is_empty():
		return
	var r: Rect2 = (fx["regions"] as Array)[_frame_of(fx, i)]
	var pv: Vector2 = fx["pivot"]
	_props_node.draw_texture_rect_region(fx["texture"], Rect2(p - pv, r.size), r)


func _draw_props() -> void:
	var view: Rect2 = _view_rect().grow(72.0)
	var big_view: Rect2 = view.grow(100.0)
	# 1차: 큰 랜드마크(당집·선바위·소나무 언덕)를 먼저 — 작은 소품이 그 앞에 서게
	for i in _pn:
		var k0: int = _pk[i]
		if k0 != P.DANGJIP and k0 != P.SEONBAWI and k0 != P.PINE:
			continue
		var p0: Vector2 = Vector2(_px[i], _py[i])
		if not big_view.has_point(p0) or (_hide_on and p0.distance_squared_to(_hide_c) < _hide_r2):
			continue
		match k0:
			P.DANGJIP:
				if _is_lit(i):
					_draw_sheet(_dangjip, i, p0)
				else:
					_draw_unlit(_dangjip, p0)
			P.SEONBAWI:
				if _seonbawi_tex != null:
					_props_node.draw_texture(_seonbawi_tex, p0 - Vector2(64, 142))
			P.PINE:
				if _pine_tex != null:
					_props_node.draw_texture(_pine_tex, p0 - Vector2(80, 112))
	for i in _pn:
		var p: Vector2 = Vector2(_px[i], _py[i])
		var k: int = _pk[i]
		if k == P.DANGJIP or k == P.SEONBAWI or k == P.PINE or (_hide_on and p.distance_squared_to(_hide_c) < _hide_r2):
			continue
		if k == P.POLE:
			if not view.intersects(Rect2(p.x - 8.0, p.y - 64.0, _pw[i] + 16.0, 70.0)):
				continue
			_draw_lantern_line(i, p)
			continue
		if not view.has_point(p):
			continue
		match k:
			P.CANDLE:
				if _is_lit(i):
					_draw_sheet(_candle, i, p)
				else:
					_draw_unlit(_candle, p)
			P.SEOKDEUNG:
				if _is_lit(i):
					_draw_sheet(_seok, i, p)
				else:
					_draw_unlit(_seok, p)
			P.ALTAR:
				if _altar_tex != null:
					_props_node.draw_texture(_altar_tex, p - Vector2(32, 28))
			P.JANGSEUNG:
				if _jangseung_tex != null:
					_props_node.draw_texture(_jangseung_tex, p - Vector2(16, 61))
			P.SOTDAE:
				if _sotdae_tex != null:
					_props_node.draw_texture(_sotdae_tex, p - Vector2(8, 63))
			P.DOLTAP:
				_draw_sheet(_doltap, i, p)


## 꺼진 소품: 첫 프레임을 먹빛 실루엣으로(불꽃 없음 — 색 치환은 팔레트 먹 #221c2e 단색).
func _draw_unlit(fx: Dictionary, p: Vector2) -> void:
	if fx.is_empty():
		return
	var r: Rect2 = (fx["regions"] as Array)[0]
	var pv: Vector2 = fx["pivot"]
	_props_node.draw_texture_rect_region(fx["texture"], Rect2(p - pv, r.size), r, Color(0.36, 0.32, 0.42))


## 두 신장대 사이 금줄(1px, 정수 처짐) + 연등. 연등은 바람에 1px 흔들린다(계단).
func _draw_lantern_line(i: int, p: Vector2) -> void:
	var w: float = _pw[i]
	var top: float = p.y - 58.0
	if _pole_tex != null:
		_props_node.draw_texture(_pole_tex, Vector2(p.x - 8.0, p.y - 62.0))
		_props_node.draw_texture(_pole_tex, Vector2(p.x + w - 8.0, p.y - 62.0))
	var iw: int = int(w)
	var sag: float = 7.0
	# 금줄: 1px 계단 포물선. 같은 높이로 이어지는 픽셀은 가로 띠 하나로(같은 픽셀, draw_rect 224 → ~15번 — 재설계 M3 P)
	var run_x: int = 0
	var run_y: float = top
	for x in iw:
		var u: float = float(x) / maxf(w, 1.0)
		var y: float = top + floorf(sag * 4.0 * u * (1.0 - u) + 0.5)
		if x == 0:
			run_y = y
		elif y != run_y:
			_props_node.draw_rect(Rect2(p.x + float(run_x), run_y, float(x - run_x), 1.0), C_ROPE)
			run_x = x
			run_y = y
	if iw > 0:
		_props_node.draw_rect(Rect2(p.x + float(run_x), run_y, float(iw - run_x), 1.0), C_ROPE)
	var ltex: Texture2D = _lantern_tex if _is_lit(i) or _lantern_off_tex == null else _lantern_off_tex
	if ltex == null:
		return
	var nl: int = clampi(int(w / 48.0), 2, 4)
	for l in nl:
		var u2: float = (float(l) + 1.0) / (float(nl) + 1.0)
		var lx: float = p.x + floorf(w * u2)
		var ly: float = top + floorf(sag * 4.0 * u2 * (1.0 - u2) + 0.5)
		var sw: float = 1.0 if _flick(i + l * 7, 1.5) > 0.4 else 0.0
		_props_node.draw_texture(ltex, Vector2(lx - 8.0 + sw, ly))


func _draw_motes() -> void:
	_draw_pullil_marks()
	_draw_wind()
	var mu0: int = Time.get_ticks_usec()
	_draw_mote_dots()
	var mdu: int = Time.get_ticks_usec() - mu0
	if mote_count > 0:
		stat_mote_draw_us += mdu
		stat_mote_draw_n += 1
		stat_mote_draw_max = maxi(stat_mote_draw_max, mdu)


## 티끌 그리기(M4 반복 2 D): 기본 길은 여기서 그리지 않는다 — _step_motes 가 옮기는 루프에서 화면(+24px) 안 티끌만 MoteDots
## 캔버스 항목에 RenderingServer 사각형으로 채운다(멈춘 프레임엔 그대로 남는다). 같은 판·같은 시각 창 실행 측정(--sig-prof):
##   반복 1(티끌마다 _draw 에서 draw_rect, 옮기기와 그리기 루프 둘)         draw 0.107~0.108 + step 0.071~0.073 ms
##   한 번의 draw_multiline_colors 묶음(묶음 배열 쓰기가 GDScript 라 비쌈) draw 0.020 + step 0.286 ms — 더 나빠서 버림
##   화면 밖 거르기만 더한 draw_rect                                         draw 0.108~0.120 + step 0.071~0.075 ms — 이득 없음
## 그래서 호출 수가 아니라 GDScript 루프 수(그리기 루프 하나)와 멈춘 프레임 다시 그리기를 없앴다.
func _draw_mote_dots() -> void:
	if _mote_legacy:
		_draw_mote_dots_legacy()


## 검사용: 반복 1 의 티끌 그리기(티끌마다 draw_rect, 화면 밖도) 그대로 — --mote-legacy 로 같은 세션 전·후 비용을 잰다.
func _draw_mote_dots_legacy() -> void:
	stat_mote_drawn = mote_count
	for j in MOTE_CAP:
		if _mon[j] == 0:
			continue
		var u: float = _mage[j] / _mlife[j]
		var k: int = _mk[j]
		var x: float = floorf(_mx[j] + 0.5)
		var y: float = floorf(_my[j] + 0.5)
		match k:
			M.ASH:
				if u > 0.85 and int(_mage[j] * 15.0) % 2 == 0:
					continue
				var col: Color = C_ASH if (j % 3) != 0 else C_HANJI_DK
				var flip: bool = int(_mage[j] * 4.0 + _mph[j]) % 2 == 0
				_motes_node.draw_rect(Rect2(x, y, 2.0 if flip and (j % 2) == 0 else 1.0, 1.0), col)
				if (j % 11) == 0 and u < 0.6:
					_motes_node.draw_rect(Rect2(x + 1.0, y, 1.0, 1.0), C_EMBER)
			M.SMOKE:
				var sz: float = 1.0 if u < 0.35 else 2.0
				if u > 0.6 and ((int(x) + int(y) + int(_mage[j] * 12.0)) % 3) == 0:
					continue
				if u > 0.85 and int(_mage[j] * 15.0) % 2 == 0:
					continue
				_motes_node.draw_rect(Rect2(x, y, sz, sz), C_ASH if u < 0.5 else C_ASH_DK)
			M.EMBER:
				if u > 0.7 and int(_mage[j] * 20.0) % 2 == 0:
					continue
				_motes_node.draw_rect(Rect2(x, y, 1.0, 1.0), C_EMBER_HW if u < 0.4 else C_EMBER)
			M.PAPER:
				if u > 0.8 and int(_mage[j] * 15.0) % 2 == 0:
					continue
				var wide: bool = int(_mage[j] * 6.0 + _mph[j]) % 2 == 0
				_motes_node.draw_rect(Rect2(x, y, 2.0 if wide else 1.0, 1.0 if wide else 2.0), C_HANJI)
			M.SPARK:
				if u > 0.75 and int(_mage[j] * 12.0) % 2 == 0:
					continue
				_motes_node.draw_rect(Rect2(x, y, 1.0, 1.0), C_EMBER_HW if (u < 0.3 and (j % 3) == 0) else C_SPARK)


# ─── 용의 전조: 그림자 바람 · 그을린 땅 · 불씨 자국 (재설계 M3 반복 2, 패키지 O) ─────────────
## 연출 전용(시뮬 무관, 난수는 randf()/해시 — 시뮬 Rng 를 쓰지 않는다). 색은 한지·재·마른 잎·숯·주황 잉걸불뿐(자홍 금지, 04 §2).
##  · 그림자 바람(shadow_wind, vfx/dragon_shadow.gd 가 매 프레임): 용 머리 둘레에서 재·한지·마른 잎 가닥이 진행 방향으로 쓸려 간다.
##    전용 풀 WIND_CAP(처치 조각이 일반 풀 320 을 늘 채워 덮어쓰지 않게). 그리기 = 1px 선 묶음 1번.
##  · 그을린 땅(Events.omen &"scorch" {fade_sec} 부터, TOD.scorch 로 짙어짐): 월드 셀(SC_CELL) 해시 자리의 숯 얼룩(탄 가장자리 + 그을음
##    + 숯 속) + 잉걸불 점(6Hz 계단 깜빡임) + 금 간 불 줄 + 가끔 오르는 불티. fade_sec 동안 자리마다 차례로 불이 붙고(불티 터짐),
##    밀도 = SC_DENS_MAX × (0.45 + 0.55·TOD.scorch). 얼룩은 셀 범위·밀도 단계가 바뀔 때만 다시 그린다. 바닥 층 z −7(소품 −6 아래).
##  · 불씨 자국(scorch_mark, enemy_hazards 가 불씨 낙하 순간): 작은 숯 얼룩 + 잉걸불이 SC_MARK_LIFE 초 동안 식어 간다.
const WIND_CAP: int = 160
const C_LEAF: Color = Color(0.486, 0.404, 0.294)          # #7c674b 마른 잎(흙)
const SC_CELL: float = 112.0
const SC_CAP: int = 64
const SC_DENS_MAX: float = 0.6
const SC_LV0: float = 0.6                                  # 전조 순간 바로 이만큼 불붙는다(나머지는 fade_sec 동안)
const SC_MARK_CAP: int = 24
const SC_MARK_LIFE: float = 6.0
const C_CHAR: Color = Color(0.067, 0.055, 0.051)          # #110e0d 숯 속
const C_CHAR2: Color = Color(0.110, 0.090, 0.078)         # #1c1714 그을음
const C_SC_RIM: Color = Color(0.255, 0.149, 0.090)        # #412617 탄 가장자리(어두운 주황 갈색) — 불씨 자국(잠깐)에만
const C_SC_EDGE: Color = Color(0.118, 0.102, 0.094)       # #1e1a18 그을린 땅 가장자리(바닥보다 조금 어두운 무채 — 테·광채 없음, 재설계 M4 N)

var _wx: PackedFloat32Array = PackedFloat32Array()
var _wy: PackedFloat32Array = PackedFloat32Array()
var _wvx: PackedFloat32Array = PackedFloat32Array()
var _wvy: PackedFloat32Array = PackedFloat32Array()
var _wage: PackedFloat32Array = PackedFloat32Array()
var _wlife: PackedFloat32Array = PackedFloat32Array()
var _wc: PackedByteArray = PackedByteArray()              # 0 한지 · 1 재 · 2 마른 잎
var _whead: int = 0
var wind_count: int = 0
var _wind_acc: float = 0.0
var _w_pts: PackedVector2Array = PackedVector2Array()
var _w_cols: PackedColorArray = PackedColorArray()
var stat_wind_max: int = 0

var _sc_node: Node2D                                      # 숯 얼룩(정적, 바뀔 때만 다시 그림)
var _sc_fx: Node2D                                        # 잉걸불 점·불 줄·불씨 자국(6Hz)
var _sc_t0: float = -1.0
var _sc_fade: float = 8.0
var _sc_dens: float = 0.0
var _sc_sig: Vector4i = Vector4i(0, 0, -1, -1)
var _sc_sig_d: int = -1
var _sc_x: PackedFloat32Array = PackedFloat32Array()
var _sc_y: PackedFloat32Array = PackedFloat32Array()
var _sc_r: PackedFloat32Array = PackedFloat32Array()
var _sc_h: PackedInt32Array = PackedInt32Array()
var _sc_n: int = 0
var _sc_step: int = -1
var _sc_spark_acc: float = 0.0
var _mk_x: PackedFloat32Array = PackedFloat32Array()      # 불씨 자국
var _mk_y: PackedFloat32Array = PackedFloat32Array()
var _mk_t: PackedFloat32Array = PackedFloat32Array()      # 남은 초(0 = 빈칸)
var _mk_head: int = 0
var stat_scorch_n: int = 0


func _omen_ready() -> void:
	_wx.resize(WIND_CAP)
	_wy.resize(WIND_CAP)
	_wvx.resize(WIND_CAP)
	_wvy.resize(WIND_CAP)
	_wage.resize(WIND_CAP)
	_wlife.resize(WIND_CAP)
	_wc.resize(WIND_CAP)
	_wlife.fill(0.0)
	_sc_x.resize(SC_CAP)
	_sc_y.resize(SC_CAP)
	_sc_r.resize(SC_CAP)
	_sc_h.resize(SC_CAP)
	_mk_x.resize(SC_MARK_CAP)
	_mk_y.resize(SC_MARK_CAP)
	_mk_t.resize(SC_MARK_CAP)
	_mk_t.fill(0.0)
	_sc_node = Node2D.new()
	_sc_node.name = "Scorch"
	_sc_node.z_as_relative = false
	_sc_node.z_index = -7                                 # 바닥(−10..−8) 위, 소품(−6) 아래
	add_child(_sc_node)
	_sc_node.draw.connect(_draw_scorch)
	_sc_fx = Node2D.new()
	_sc_fx.name = "ScorchEmbers"
	_sc_fx.z_as_relative = false
	_sc_fx.z_index = -7
	add_child(_sc_fx)
	_sc_fx.draw.connect(_draw_scorch_fx)
	if Events.has_signal(&"omen"):
		Events.omen.connect(_on_omen)
	if Events.has_signal(&"dragon_died"):
		Events.dragon_died.connect(func(_p: Vector2) -> void: _sc_heal = 0.0)


## 용이 죽으면 그을린 땅이 아문다: 처치 SC_HEAL_AT 초 뒤부터 SC_HEAL_SEC 동안 얼룩·잉걸불이 걷힌다(흰 용이 오를 때 바닥이 깨끗하게).
const SC_HEAL_AT: float = 1.2
const SC_HEAL_SEC: float = 1.8
var _sc_heal: float = -1.0                                 # 처치 뒤 실초(−1 = 아님)


func _omen_reset() -> void:
	_sc_heal = -1.0
	if _sc_node != null:
		_sc_node.modulate.a = 1.0
		_sc_fx.modulate.a = 1.0
	if _wlife.is_empty():
		return
	_wlife.fill(0.0)
	wind_count = 0
	_wind_acc = 0.0
	_sc_t0 = -1.0
	_sc_dens = 0.0
	_sc_n = 0
	_sc_sig_d = -1
	_mk_t.fill(0.0)
	stat_wind_max = 0
	stat_scorch_n = 0
	if _sc_node != null:
		_sc_node.queue_redraw()
		_sc_fx.queue_redraw()


func _on_omen(kind: StringName, p: Dictionary) -> void:
	if kind == &"scorch":
		_sc_t0 = Game.stage_sec()
		_sc_fade = maxf(0.5, float(p.get("fade_sec", 8.0)))


## 용 그림자 바람(dragon_shadow 가 매 프레임). head = 머리 둘레(월드), spd = 그림자 속도(px/초), thick = 몸 굵기, k = 세기 0..1.
func shadow_wind(head: Vector2, dir: Vector2, spd: float, thick: float, dt: float, k: float) -> void:
	if dt <= 0.0 or k <= 0.0 or _wlife.is_empty():
		return
	var nrm: Vector2 = Vector2(-dir.y, dir.x)
	_wind_acc += dt * 240.0 * k
	while _wind_acc >= 1.0:
		_wind_acc -= 1.0
		var side: float = -1.0 if randf() < 0.5 else 1.0
		var p: Vector2 = head + dir * _rnd(-thick * 1.6, thick * 0.9) + nrm * side * _rnd(0.1, 1.6) * thick
		var v: Vector2 = dir * spd * _rnd(0.45, 0.9) + nrm * side * _rnd(25.0, 95.0)
		var j: int = _whead
		_whead = (_whead + 1) % WIND_CAP
		if _wlife[j] <= 0.0:
			wind_count += 1
		_wx[j] = p.x
		_wy[j] = p.y
		_wvx[j] = v.x
		_wvy[j] = v.y
		_wage[j] = 0.0
		_wlife[j] = _rnd(0.35, 0.75)
		var r: float = randf()
		_wc[j] = 0 if r < 0.45 else (1 if r < 0.75 else 2)
	stat_wind_max = maxi(stat_wind_max, wind_count)


## 불씨 낙하 자국(enemy_hazards 가 낙하 순간에): 숯 얼룩 + 잉걸불이 SC_MARK_LIFE 초 동안 식는다 + 주황 불티 터짐.
func scorch_mark(pos: Vector2, r_px: float = 12.0) -> void:
	if _mk_t.is_empty():
		return
	var j: int = _mk_head
	_mk_head = (_mk_head + 1) % SC_MARK_CAP
	_mk_x[j] = roundf(pos.x)
	_mk_y[j] = roundf(pos.y)
	_mk_t[j] = SC_MARK_LIFE
	var n: int = clampi(int(r_px * 0.5), 4, 10)
	for k2 in n:
		var a: float = randf() * TAU
		spawn_mote(M.SPARK, pos + Vector2(cos(a), sin(a) * 0.5) * _rnd(2.0, r_px * 0.6), Vector2(cos(a) * _rnd(10, 40), _rnd(-60, -25)), _rnd(0.6, 1.2))
	for k3 in 3:
		spawn_mote(M.SMOKE, pos + Vector2(_rnd(-6, 6), _rnd(-4, 2)), Vector2(_rnd(-4, 4), _rnd(-16, -9)), _rnd(1.4, 2.2))


func _omen_step(view: Rect2, dt: float) -> void:
	if _wlife.is_empty():
		return
	# 바람 가닥: 공기 저항으로 느려지며 사라진다
	if dt > 0.0 and wind_count > 0:
		var drag: float = maxf(0.0, 1.0 - 2.2 * dt)
		for j in WIND_CAP:
			if _wlife[j] <= 0.0:
				continue
			_wage[j] += dt
			if _wage[j] >= _wlife[j]:
				_wlife[j] = 0.0
				wind_count -= 1
				continue
			_wx[j] += _wvx[j] * dt
			_wy[j] += _wvy[j] * dt
			_wvx[j] *= drag
			_wvy[j] *= drag
	# 불씨 자국 식기
	if dt > 0.0:
		for j2 in SC_MARK_CAP:
			if _mk_t[j2] > 0.0:
				_mk_t[j2] = maxf(0.0, _mk_t[j2] - dt)
	if _sc_heal >= 0.0:
		_sc_heal += dt
		var ha: float = 1.0 - smoothstep(0.0, 1.0, (_sc_heal - SC_HEAL_AT) / SC_HEAL_SEC)
		_sc_node.modulate.a = ha
		_sc_fx.modulate.a = ha
	_scorch_step(view, dt)


## 그을린 땅 밀도·자리 갱신. 자리(셀 해시) 집합이 바뀔 때만 얼룩을 다시 그리고, 새로 불붙은 자리는 불티를 터뜨린다.
func _scorch_step(view: Rect2, dt: float) -> void:
	var sc: float = TOD.scorch if Game.run_active else 0.0
	var lv: float = 0.0
	if _sc_t0 >= 0.0:
		lv = SC_LV0 + (1.0 - SC_LV0) * clampf((Game.stage_sec() - _sc_t0) / _sc_fade, 0.0, 1.0)
	elif sc >= 0.6:
		lv = 1.0                                           # 중간 시작(--start-sec) 등 전조를 못 받은 판
	var dens: float = SC_DENS_MAX * (0.45 + 0.55 * clampf(sc, 0.0, 1.0)) * lv if lv > 0.0 else 0.0
	var dq: int = int(dens * 100.0)                        # 1% 단계로만 다시 셈
	var x0: int = int(floorf((view.position.x - 40.0) / SC_CELL))
	var y0: int = int(floorf((view.position.y - 40.0) / SC_CELL))
	var x1: int = int(floorf((view.end.x + 40.0) / SC_CELL))
	var y1: int = int(floorf((view.end.y + 40.0) / SC_CELL))
	var sig: Vector4i = Vector4i(x0, y0, x1, y1)
	if sig != _sc_sig or dq != _sc_sig_d:
		var prev_d: float = float(_sc_sig_d) / 100.0 if _sc_sig_d >= 0 else 0.0
		var same_cells: bool = sig == _sc_sig
		_sc_sig = sig
		_sc_sig_d = dq
		_sc_dens = float(dq) / 100.0
		_sc_n = 0
		for cy in range(y0, y1 + 1):
			for cx in range(x0, x1 + 1):
				var h: int = _hash2(cx * 7 + 3, cy * 13 - 11)
				var thr: float = float(h % 1000) / 1000.0
				if thr >= _sc_dens or _sc_n >= SC_CAP:
					continue
				var h2: int = _hash2(h, cx - cy)
				var px: float = float(cx) * SC_CELL + 18.0 + float(h2 % int(SC_CELL - 36.0))
				var py: float = float(cy) * SC_CELL + 18.0 + float((h2 >> 8) % int(SC_CELL - 36.0))
				_sc_x[_sc_n] = px
				_sc_y[_sc_n] = py
				_sc_r[_sc_n] = 13.0 + float((h2 >> 16) % 17)
				_sc_h[_sc_n] = h2
				_sc_n += 1
				# 이번에 막 불붙은 자리(밀도가 문턱을 넘음) — 화면 안이면 불티가 확 터진다
				if same_cells and thr >= prev_d and view.has_point(Vector2(px, py)):
					for k in 8:
						spawn_mote(M.SPARK, Vector2(px + _rnd(-8, 8), py + _rnd(-3, 3)), Vector2(_rnd(-14, 14), _rnd(-50, -22)), _rnd(0.8, 1.6))
					spawn_mote(M.SMOKE, Vector2(px, py - 2.0), Vector2(_rnd(-3, 3), _rnd(-14, -8)), _rnd(1.6, 2.4))
		stat_scorch_n = _sc_n
		_sc_node.queue_redraw()
	# 잉걸불 6Hz 계단 깜빡임 + 가끔 오르는 불티
	var step: int = int(floorf(_t * 6.0))
	var marks: bool = _any_mark()
	if (_sc_n > 0 or marks) and step != _sc_step:
		_sc_step = step
		_sc_fx.queue_redraw()
	elif _sc_n == 0 and not marks and _sc_step != -1:
		_sc_step = -1
		_sc_fx.queue_redraw()
	if _sc_n > 0 and dt > 0.0 and _sc_heal < SC_HEAL_AT:
		_sc_spark_acc += dt * 0.35 * float(_sc_n)
		while _sc_spark_acc >= 1.0:
			_sc_spark_acc -= 1.0
			var i: int = randi() % _sc_n
			var sp: Vector2 = Vector2(_sc_x[i] + _rnd(-_sc_r[i] * 0.5, _sc_r[i] * 0.5), _sc_y[i] + _rnd(-2.0, 2.0))
			if view.has_point(sp):
				spawn_mote(M.SPARK, sp, Vector2(_rnd(-6, 6), _rnd(-26, -12)), _rnd(1.2, 2.2))


func _any_mark() -> bool:
	for j in SC_MARK_CAP:
		if _mk_t[j] > 0.0:
			return true
	return false


## 숯 얼룩 하나: 지면 원근 타원(ry = rx·0.5), 줄마다 해시로 1~2px 들쭉날쭉. 가장자리(탄 갈색) → 그을음 → 숯 속.
func _blob(ci: Node2D, c: Vector2, rx: float, h: int, col: Color, k: float) -> void:
	var r: float = rx * k
	var ry: int = maxi(1, int(r * 0.5))
	for yy in range(-ry, ry + 1):
		var f: float = float(yy) / float(ry)
		var hw: float = r * sqrt(maxf(0.0, 1.0 - f * f)) + float((_hash2(h + yy * 17, 5) % 3) - 1)
		if hw < 1.0:
			continue
		var off: float = float((_hash2(h, yy * 3 + 1) % 3) - 1)
		ci.draw_rect(Rect2(floorf(c.x - hw + off), c.y + float(yy), floorf(hw * 2.0), 1.0), col)


## 그을린 땅(7:30 전조): 위험 장판이 아니라 바닥 장식 — 테 없이 번지는 낮은 대비 얼룩(재설계 M4 N, P1 요청 3).
func _draw_scorch() -> void:
	for i in _sc_n:
		var c: Vector2 = Vector2(_sc_x[i], _sc_y[i])
		# 꽉 찬 검은 타원은 구덩이로 읽혔다(M5 반복 2 리뷰 수정, 심사 11) → 옅은 바탕 하나 + 짧게 끊긴 재 줄(가장자리로 갈수록 성김)
		_blob(_sc_node, c, _sc_r[i] * 0.8, _sc_h[i], Color(C_SC_EDGE, 0.28), 1.0)
		_ash(c, _sc_r[i] + 5.0, _sc_h[i] + 1)


## 흩어진 재 한 자리: 두 줄마다 3~8px 토막을 해시로 고르되 가운데일수록 촘촘하게(구멍이 아니라 쓸린 그을음으로 읽히게). 바뀔 때만 다시 그린다.
func _ash(c: Vector2, rx: float, h: int) -> void:
	var ry: int = maxi(2, int(rx * 0.52))
	for yy in range(-ry, ry + 1, 2):
		var f: float = float(yy) / float(ry)
		var hw: float = rx * sqrt(maxf(0.0, 1.0 - f * f))
		var x: float = -hw + float(_hash2(h + yy * 17, 5) % 5)
		var k: int = 0
		while x < hw:
			var hh: int = _hash2(h + yy * 31, k * 13 + 3)
			var w: float = 3.0 + float(hh % 6)
			var d: float = maxf(absf(x + w * 0.5) / maxf(rx, 1.0), absf(f))
			if (hh >> 4) % 100 < int(88.0 - 78.0 * d):
				_sc_node.draw_rect(Rect2(floorf(c.x + x), c.y + float(yy), w, 1.0 + float((hh >> 9) % 2)), Color(C_CHAR2, 0.5 - 0.25 * d))
			x += w + 1.0 + float((hh >> 7) % 3)
			k += 1


## 잉걸불 점(얼룩당 둘, 어둠 주황만, 3Hz 계단) + 불씨 자국. 금 간 불 줄·밝은 잉걸불은 뺐다(장판과 헷갈림).
func _draw_scorch_fx() -> void:
	var st: int = maxi(_sc_step, 0)
	for i in _sc_n:
		var c: Vector2 = Vector2(_sc_x[i], _sc_y[i])
		var r: float = _sc_r[i]
		var h: int = _sc_h[i]
		for e in 2:
			var he: int = _hash2(h + e * 29, 7)
			var p: Vector2 = c + Vector2(float(he % int(r * 1.4 + 1.0)) - r * 0.7, float((he >> 6) % int(r * 0.7 + 1.0)) - r * 0.35)
			if _hash2(st >> 1, he) % 3 == 0:
				continue
			_sc_fx.draw_rect(Rect2(floorf(p.x), floorf(p.y), 1.0, 1.0), C_EMBER)
	# 불씨 자국: 처음 1초는 숯 + 밝은 잉걸불, 뒤로 갈수록 잉걸불이 줄고 마지막 1.5초는 픽셀이 빠지며 사라진다
	for j in SC_MARK_CAP:
		var tl: float = _mk_t[j]
		if tl <= 0.0:
			continue
		var c2: Vector2 = Vector2(_mk_x[j], _mk_y[j])
		var age: float = SC_MARK_LIFE - tl
		var hj: int = _hash2(int(c2.x), int(c2.y))
		if tl > 1.5 or (st + j) % 2 == 0:
			_blob(_sc_fx, c2, 9.0, hj, C_SC_RIM, 1.0)
			_blob(_sc_fx, c2, 7.0, hj + 1, C_CHAR, 1.0)
		var n_e: int = clampi(int(6.0 * tl / SC_MARK_LIFE) + 1, 1, 6)
		for e2 in n_e:
			var he2: int = _hash2(hj + e2 * 31, st)
			var p2: Vector2 = c2 + Vector2(float(he2 % 11) - 5.0, float((he2 >> 5) % 5) - 2.0)
			var col2: Color = C_EMBER_HW if age < 1.0 else (C_SPARK if (he2 % 3) != 0 else C_EMBER)
			_sc_fx.draw_rect(Rect2(floorf(p2.x), floorf(p2.y), 1.0, 1.0), col2)


## 그림자 바람 가닥: 속도 반대쪽으로 꼬리 3~10px 의 1px 선(한지·재·마른 잎). 끝 25%는 점멸.
func _draw_wind() -> void:
	if wind_count <= 0:
		return
	_w_pts.clear()
	_w_cols.clear()
	for j in WIND_CAP:
		if _wlife[j] <= 0.0:
			continue
		var u: float = _wage[j] / _wlife[j]
		if u > 0.75 and int(_wage[j] * 20.0) % 2 == 0:
			continue
		var v: Vector2 = Vector2(_wvx[j], _wvy[j])
		var sp: float = v.length()
		var tail: float = clampf(sp * 0.03, 3.0, 10.0)
		var p: Vector2 = Vector2(floorf(_wx[j]) + 0.5, floorf(_wy[j]) + 0.5)
		var q: Vector2 = p - (v / maxf(sp, 0.001)) * tail
		_w_pts.append(p)
		_w_pts.append(Vector2(floorf(q.x) + 0.5, floorf(q.y) + 0.5))
		var c: int = _wc[j]
		_w_cols.append(C_HANJI if c == 0 else (C_ASH if c == 1 else C_LEAF))
	if _w_pts.size() >= 2:
		_motes_node.draw_multiline_colors(_w_pts, _w_cols, -1.0)


# ─── 콜드 오픈 뒤 첫 20초(재설계 M5 반복 2 S, waves_stage1.story.aftermath) ────────────
## 콜드 오픈 마지막 장과 같은 자리에 불타는 집 둘·잔불·쓰러진 어머니를 두어 이야기와 판이 한 장소로 이어지게 한다.
## 런 메타 after_prologue 인 판만. 바닥 소품 층(z −6·−5) — 몹·픽업·예고·무당 밑, 충돌·시뮬 없음. 불은 장식 주황(#ff8a3a 계열)이다.
## 불길이 잦아들고(fire_out) 집은 픽셀 격자로 타서 무너지며(house_out) 사라진다. 노드는 런 시작에 한 번 만들고 끝나면 숨긴다.
## 자리(콜드 오픈 cold_open.gd _build_world 와 같은 월드 좌표): 집 가운데, 불 (x, 바닥 y, 폭, 높이), 어머니 발.
const AFTER_HOUSES: PackedVector2Array = [Vector2(-252.0, -118.0), Vector2(306.0, -132.0)]
const AFTER_MOTHER: Vector2 = Vector2(0.0, -70.0)
const AFTER_HZ: float = 12.0                          # 불꽃 깜박 계단(다시 그리기도 이 빠르기)
const AFTER_CODE: String = "shader_type canvas_item;\n" \
	+ "uniform float gone = 0.0;\n" \
	+ "uniform float val_mul = 0.62;\n" \
	+ "uniform float sat_mul = 0.6;\n" \
	+ "uniform float lamp = 1.0;\n" \
	+ "void fragment() {\n" \
	+ "\tvec4 t = texture(TEXTURE, UV);\n" \
	+ "\tvec2 g = floor(UV / TEXTURE_PIXEL_SIZE);\n" \
	+ "\tfloat n = fract(sin(dot(floor(g / 2.0), vec2(12.9898, 78.233))) * 43758.5453);\n" \
	+ "\tfloat edge = gone * 1.5 - (0.25 + UV.y * 0.6 + n * 0.4) * 1.0;\n" \
	+ "\tfloat l = dot(t.rgb, vec3(0.299, 0.587, 0.114));\n" \
	+ "\tvec3 c = mix(vec3(l), t.rgb, sat_mul) * val_mul;\n" \
	+ "\tif (lamp > 0.5 && l > 0.75 && t.r - t.b > 0.25) { c = mix(vec3(1.0, 0.541, 0.227), c, step(0.3, gone)); }\n" \
	+ "\tif (lamp > 0.5 && gone > 0.0 && edge > -0.10) { c = mix(vec3(0.76, 0.34, 0.16), vec3(1.0, 0.54, 0.23), n); }\n" \
	+ "\tCOLOR = vec4(c, (edge > 0.0 && gone > 0.0) ? 0.0 : t.a * COLOR.a);\n" \
	+ "}\n"
var _af_on: bool = false
var _af_node: Node2D = null                           # 집·어머니 스프라이트의 부모(z −6)
var _af_fire: Node2D = null                           # 불(z −5)
var _af_house_mat: ShaderMaterial = null
var _af_body_mat: ShaderMaterial = null
var _af_fires: PackedVector4Array = PackedVector4Array()
var _af_tq: float = -1.0
var _af_acc: float = 0.0
var _af_k: float = 0.0                                # 불 세기 1 → 0
var _af_fire_t: Vector2 = Vector2(9.0, 18.0)
var _af_house_t: Vector2 = Vector2(12.0, 20.0)
var _af_body_t: Vector2 = Vector2(8.0, 12.0)
var _af_rate: float = 16.0


static func _pair(key: String, d: Vector2) -> Vector2:
	var v: Variant = Data.get_value("waves_stage1", "story.aftermath." + key, null)
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float((v as Array)[0]), float((v as Array)[1]))
	return d


func _after_ready() -> void:
	_af_fires = fires_of_village(AFTER_HOUSES)


## 콜드 오픈과 판이 같이 쓰는 불 자리: 지붕 셋씩 + 집 앞 하나 + 마당 잔불 넷(x, 바닥 y, 폭, 높이).
static func fires_of_village(houses: PackedVector2Array) -> PackedVector4Array:
	var out: PackedVector4Array = PackedVector4Array()
	for i in houses.size():
		var c: Vector2 = houses[i]
		var sx: float = -1.0 if i == 1 else 1.0
		out.append(Vector4(c.x + sx * -46.0, c.y - 30.0, 30.0, 30.0))
		out.append(Vector4(c.x, c.y - 42.0, 40.0, 40.0))
		out.append(Vector4(c.x + sx * 44.0, c.y - 30.0, 30.0, 26.0))
		out.append(Vector4(c.x + sx * 70.0, c.y + 50.0, 14.0, 14.0))
	out.append(Vector4(-122.0, -40.0, 10.0, 12.0))
	out.append(Vector4(132.0, -64.0, 12.0, 14.0))
	out.append(Vector4(-70.0, 54.0, 8.0, 10.0))
	out.append(Vector4(96.0, 40.0, 10.0, 11.0))
	return out


func _after_reset() -> void:
	var on: bool = not Game.tutorial_mode and Game.run_root != null \
		and bool(Game.run_root.get_meta(&"after_prologue", false)) and Game.time_sec() < 0.5
	if not on:
		if _af_on:
			_after_end()
		return
	_af_fire_t = _pair("fire_out_sec", _af_fire_t)
	_af_house_t = _pair("house_out_sec", _af_house_t)
	_af_body_t = _pair("body_out_sec", _af_body_t)
	_af_rate = Data.num("waves_stage1", "story.aftermath.embers_per_sec", _af_rate)
	if _af_node == null:
		var sh: Shader = Shader.new()
		sh.code = AFTER_CODE
		_af_house_mat = ShaderMaterial.new()
		_af_house_mat.shader = sh
		_af_body_mat = ShaderMaterial.new()
		_af_body_mat.shader = sh
		_af_body_mat.set_shader_parameter("sat_mul", 0.0)
		_af_body_mat.set_shader_parameter("val_mul", 0.5)
		_af_body_mat.set_shader_parameter("lamp", 0.0)          # 등불·타들어 가는 테 없음(몸은 불타지 않고 잿빛 픽셀로 흩어진다)
		_af_node = Node2D.new()
		_af_node.name = "Aftermath"
		_af_node.z_as_relative = false
		_af_node.z_index = -6
		add_child(_af_node)
		for i in AFTER_HOUSES.size():
			var h: Sprite2D = Sprite2D.new()
			h.texture = SpriteLib.tex(PROP_ROOT + "lm_guksadang_dangjip.png")
			h.position = AFTER_HOUSES[i]
			h.flip_h = i == 1
			h.material = _af_house_mat
			_af_node.add_child(h)
		var m: Sprite2D = Sprite2D.new()
		m.texture = SpriteLib.tex("res://assets/sprites/char_dangol/death_south_7.png")
		m.centered = false
		m.offset = Vector2(-32.0, -58.0)
		m.position = AFTER_MOTHER
		m.material = _af_body_mat
		_af_node.add_child(m)
		_af_fire = Node2D.new()
		_af_fire.name = "AftermathFire"
		_af_fire.z_as_relative = false
		_af_fire.z_index = -5
		add_child(_af_fire)
		_af_fire.draw.connect(_draw_after_fire)
	_af_on = true
	_af_k = 1.0
	_af_tq = -1.0
	_af_node.visible = true
	_af_fire.visible = true


func _after_end() -> void:
	_af_on = false
	if _af_node != null:
		_af_node.visible = false
		_af_fire.visible = false


func _after_step(dt: float) -> void:
	var t: float = Game.time_sec()
	if t >= maxf(_af_house_t.y, maxf(_af_fire_t.y, _af_body_t.y)):
		_after_end()
		return
	_af_k = 1.0 - clampf((t - _af_fire_t.x) / maxf(0.1, _af_fire_t.y - _af_fire_t.x), 0.0, 1.0)
	_af_house_mat.set_shader_parameter("gone", clampf((t - _af_house_t.x) / maxf(0.1, _af_house_t.y - _af_house_t.x), 0.0, 1.0))
	_af_body_mat.set_shader_parameter("gone", clampf((t - _af_body_t.x) / maxf(0.1, _af_body_t.y - _af_body_t.x), 0.0, 1.0))
	for i in AFTER_HOUSES.size():
		Juice.light_frame(AFTER_HOUSES[i] + Vector2(0.0, -30.0), 5.0 * U + _flick(i, 9.0) * 4.0, 0.7 * _af_k, 0)
	if dt > 0.0 and _af_k > 0.05:
		_af_acc += dt * _af_rate * _af_k
		while _af_acc >= 1.0:
			_af_acc -= 1.0
			var f: Vector4 = _af_fires[randi() % _af_fires.size()]
			spawn_mote(M.SPARK, Vector2(f.x + _rnd(-f.z * 0.5, f.z * 0.5), f.y - f.w * 0.5), Vector2(_rnd(-4.0, 14.0), _rnd(-34.0, -18.0)), _rnd(0.9, 2.0))
	var tq: float = floorf(_t * AFTER_HZ) / AFTER_HZ
	if tq != _af_tq:
		_af_tq = tq
		_af_fire.queue_redraw()


func _draw_after_fire() -> void:
	if not _af_on or _af_k <= 0.02:
		return
	for j in _af_fires.size():
		var f: Vector4 = _af_fires[j]
		pixel_flame(_af_fire, Vector2(f.x, f.y), f.z * (0.5 + 0.5 * _af_k), f.w * _af_k, float(j) * 2.3, _af_tq)


## 픽셀 불꽃(콜드 오픈·첫 20초 공용): 2px 기둥마다 높이가 깜박이는 세 겹(어두운 주황 → 주황 → 심). 장식 불 — 자홍 아님.
## base = 바닥 가운데, w·h = 폭·높이(px), sd = 씨앗, tq = 계단 시각(초).
static func pixel_flame(ci: CanvasItem, base: Vector2, w: float, h: float, sd: float, tq: float) -> void:
	var n: int = maxi(2, int(w / 2.0))
	var x0: float = roundf(base.x - w * 0.5)
	var by: float = roundf(base.y)
	for i in n:
		var u: float = (float(i) + 0.5) / float(n)
		var env: float = pow(sin(u * PI), 0.8)
		var fl: float = 0.62 + 0.38 * sin(tq * 9.0 + sd + float(i) * 1.7) * sin(tq * 5.3 + float(i) * 0.9 + sd * 2.0)
		var hh: float = roundf(h * env * fl)
		if hh < 2.0:
			continue
		var x: float = x0 + float(i) * 2.0
		ci.draw_rect(Rect2(x, by - hh, 2.0, hh), C_FLAME_DK)
		var h2: float = roundf(hh * 0.7)
		ci.draw_rect(Rect2(x, by - h2, 2.0, h2), C_SPARK)
		var h3: float = roundf(hh * 0.38)
		if h3 >= 1.0:
			ci.draw_rect(Rect2(x, by - h3, 2.0, h3), C_EMBER_HW if (i % 3) != 1 else C_FLAME_CORE)
		# 떨어져 나간 불꽃 조각
		if fposmod(tq * 7.0 + float(i) * 0.37 + sd, 1.0) < 0.16:
			ci.draw_rect(Rect2(x, by - hh - 4.0, 2.0, 2.0), C_SPARK)
	# 그을음 띠(바닥 1px, 불타는 자리)
	ci.draw_rect(Rect2(x0, by, float(n) * 2.0, 1.0), C_SOOT)
