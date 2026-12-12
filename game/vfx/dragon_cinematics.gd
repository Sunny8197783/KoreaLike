extends Node
## DragonCinematics — 흑룡 연출·소리 박자·하늘(재설계 M4 묶음 N, docs/redesign/05 §2·§5 · §7 구현 계약). 소유: N.
## WavePresenter 가 튜토리얼이 아닐 때 자식으로 만든다. 시뮬 상태를 바꾸지 않는다 — 하는 일은 그리기·소리·후처리 값뿐이고,
## 예외는 계약 §7.5 의 Events.dragon_sequence_done 1번(처치 연출이 끝났다는 알림, spawn_director 가 받아 판을 마친다).
## 읽기: Game.enemies → "Bigs/Dragon"(L 의 DragonBoss)을 .call() 로만 읽는다. 타입 이름을 쓰지 않는다(L 파일이 없어도 파싱된다).
## 받음: Events.dragon_entrance · dragon_phase_changed · dragon_pattern · dragon_died · dragon_death_step · dragon_left · run_started.
## 그림(04 §3·§7, 계약 §7.7 — 피해 없는 것만 그린다. 자홍은 쓰지 않는다):
##  · 굿청 금줄(월드 z −2, 셰이더 한 장): 싸움 시작(등장 4단계)에 용 쪽에서 양옆으로 이어지며 생긴다. 꼰 새끼줄(짚·금) + 한지 술.
##    전환 2부터 주황 장식 불길(#ff8a3a 계열)로 바뀌고 반지름은 dragon.arena_radius()(9u → 7u)를 따른다.
##  · 등장 ① 후처리 층 그림자(screen_fx.set_dragon_shadow 캡슐 실루엣)가 굿청 위를 돌며 커진다 ② 몸이 내려오며 그림자가 걷히고 착지 먼지 고리
##    ③ 포효: 흰·먹·금 충격파(roar_push_r_u) + 흔들림 1번 + 큰 붓글씨 이름 "흑룡"(가운데 글 슬롯 CENTER_PRIO).
##  · 전환 1: 포효 + 밀어내기 고리 + 하늘이 먹구름(TOD.dr_storm) + 번개 번쩍(TOD.dr_flash, 화면 위 가는 번개 줄기). 후처리 층이라 HUD 색은 그대로다.
##    전환 2: 포효 + 비늘 갈라짐 소리 + 하늘이 불(TOD.dr_fire) + 금줄이 불길로 바뀐다.
##  · 처치(박 시계 초, boss_heukryong.death.*): 0 흰 섬광 α0.3 + 깊은 쿵 → 마디마다 조각·금박·넋 구슬 분수(그림만) → 머리 대폭발 충격파 + 흔들림 1번
##    + 구슬 120·상자 1(그림만) → absorb_after 뒤 무당에게 빨려듦 → 검은 비늘 재 + 빛기둥 + 새벽(TOD.dr_dawn) → 어머니의 작은 빛 + 한 줄
##    → "굿이 끝났다" → Events.dragon_sequence_done. 흰 용 몸은 M(dragon_renderer)이 그린다.
##  · HUD 보스 바: 싸움 중 매 프레임 hud.set_boss_bar(이름, hp_ratio, phase_ticks), 처치 1.0초 뒤 clear_boss_bar.
## 소리(합성 tools/synth_sfx.py): 포효·먼 포효·비늘 스침·숨 모음·불 토함·돌진 바람·꼬리 내려찍기·여의주 맥동·낙뢰·깊은 쿵·마디 터짐·처치·승천.
##   패턴 소리는 dragon_pattern 예고 시작 틱에 받아 데이터(예고·간격·횟수)로 맞춘다(시뮬 초 ÷ 배속 = 실초).
## 시계: 등장 = Game.time_sec() · 처치 연출 = 박 시계(Game.beat_tick — 히트스톱·슬로모션 중에도 흐름, --speed 를 따름)
##   · 조각·구슬 움직임 = Game.anim_dt(슬로모션·히트스톱을 따른다) · 충격파 고리·번개 = 실시간(일시정지 중엔 멈춤).
## 성능(§7.8): 처치 연출 밖 ≤ 0.3ms/프레임, 처치 연출 6.6초 ≤ 1.5ms. 매 프레임 Array·Dictionary 할당 없음(버퍼는 _ready 에서 잡는다).
## 연출 난수는 자체 RandomNumberGenerator(시뮬 Rng 스트림을 쓰지 않는다).

const TOD = preload("res://vfx/time_of_day.gd")
const TBL: String = "boss_heukryong"
const TR_PULL_W: float = 0.6               # 전환 1(P1 → P2) 카메라 끌림 세기(리뷰 수정, 렌더 전용)
const TR_PULL_CAP: Vector2 = Vector2(176.0, 83.0)   # 전환 1 끌림 상한(px) — 반복 1 의 5.5u·2.6u 그대로(세기 0.6 → 105·50px)
const PILLAR_MX: float = 170.0             # 빛기둥 가로 화면 여백(px) — dragon_renderer.WHITE_MX(흰 용 출발 자리)와 같게(리뷰 수정)
const CAM_KEEP: float = -1000.0            # _cam_drive margin 기본값: 카메라 원래 여백(focus_margin)을 쓴다
const FRAME_FLOOR: float = 40.0            # 처치 틀: 무당·머리가 한 화면에 여백째 안 들 때 무당 여백을 여기까지 줄인다(무당 그림 반높이 23 + 틈)
# 흰 용 틀(재설계 M5 반복 2 H): 흰 용 머리 그림이 그리는 점(white_head_pos)에서 뻗는 px(크기 1 — 수염·사슴뿔 포함)
const WH_TOP: float = 84.0
const WH_BOT: float = 34.0
const WH_HW: float = 78.0
const WH_GAP: float = 12.0                 # 머리 그림과 화면 가장자리 사이
const WH_PL_OUT: float = 96.0              # 머리를 화면에 두려고 무당이 화면 밖으로 나가도 되는 px(오르는 1초 남짓 — 적도 위협도 없다)
const WH_RELEASE: float = 0.55             # 어머니 빛(mother_at) 이만큼 앞에서 세로가 무당에게 돌아가기 시작해 0.2초 뒤에 닿는다(빛을 따라 내려오는 눈길)
const WH_HOLD: float = 0.7                 # 가로는 어머니 말 첫 이만큼 더 흰 용 쪽에 둔다 — 무당이 걷는 동안 말이 뜨자마자 흰 용이 화면 가장자리로 밀렸다(M5 반복 2 리뷰 수정)
const NAME_MIN_SEC: float = 1.0            # 이름·둘째 줄을 읽을 최소 시간(머리가 띠에 닿아도 이만큼은 둔다)
const NAME_TOP: float = -6.0               # 이름 띠 위 끝 = _top_y() + 이것(등장 중에는 '다음' 칸이 비어 있다 — 띠가 10px 높아진 만큼 올려 아래 끝 152 를 지킨다)
const NAME_BH: float = 90.0                # 이름 띠 세로(둘째 줄 있음): 붓글씨 먹 11~63 · 둘째 줄 70~82(띠 위에서)
const NAME_TY: float = 46.0                # 이름 붓글씨 기준선(띠 위에서, 56px 먹 범위 −35..+17)
const HEAD_MARGIN: float = 92.0              # 처치 틀: 죽은 머리(그림 반높이 ≈ 85px)가 잘리지 않게 초점 쪽 여백(M5 반복 2 리뷰 수정)
const DEATH_SNAP_SEC: float = 0.4          # 처치 첫 순간(흰 섬광 밑)에는 끌림을 빠르게 — 0.2초 캡처에서 무당이 모서리, 머리가 화면 밖이었다
const DEATH_SNAP_RATE: float = 34.0
const WHITE_BIAS: float = 0.72             # 흰 용이 오를 때 화면 가운데를 무당(0) ↔ 흰 용(1) 사이 어디에 두나
const FRAME_MARGIN: float = 60.0           # 처치 틀: 머리·무당이 화면 가장자리에서 떨어질 최소 px(640×360 내부 px)
const SGN2: Array[float] = [-1.0, 1.0]       # 좌우 두 번 도는 고리(프레임마다 새 배열 리터럴을 만들지 않게 — M4 반복 2 리뷰)
const FIGHT_TOP_GAP: float = 30.0          # 싸움 틀(심사 3): 머리 그림 가운데가 HUD 위 묶음 아래 끝 + 이만큼보다 위에 있으면 화면을 끈다
const FIGHT_CAP_Y: float = 44.0            # 싸움 틀 세로 상한(px, 640×360) — 무당은 화면 가운데에서 이만큼만 내려간다(아래 여백 ≥ 130px)
const NAME_CUT_SEC: float = 0.2           # 싸움이 시작된 머리가 이름 띠 밑에 들면 이름 글을 이만큼에 거둔다(심사 1 — 10:05 이름과 머리가 겹침)
const ENT_BAND_GAP: float = 2.0            # 등장 틀: 이름 띠 아래 끝과 무당 머리 꼭대기 사이 최소 px(화면을 아래로 끌어 무당이 띠 밑에 들지 않게)
const D_FLASH_A: float = 0.45              # 처치 흰 섬광 알파(설정 flash_scale 을 곱한다) — 반복 1 의 Juice.flash(0.3·0.2초 계단)는 캡처에 안 잡혔다
const D_FLASH_HOLD: float = 0.26           # 처치 흰 섬광 유지(실초, 알파 그대로) — 뒤 D_FLASH_FADE 동안 사그라든다(합 0.56초, 한 번뿐)
const D_FLASH_FADE: float = 0.30
const DONE_LEAD: float = 0.25             # dragon_sequence_done 을 판 끝(total_beats)보다 이만큼 먼저(박초)
const POP_SFX_GAP: float = 0.17            # 마디 터짐 소리 최소 간격(실초) — 0.5초 소리 × 상한 3 = 0.167초. 18번/1.6초가 상한에 5~9번 잘렸다
const CENTER_OWNER: StringName = &"dragon_cine"
const CENTER_PRIO: int = 6                 # WavePresenter 보스 띠(5)보다 위 — 이름·어머니 한 줄·"굿이 끝났다"
const F_BRUSH: String = "res://assets/fonts/nanum_brush/NanumBrushScript-Regular.ttf"
const F_BODY: String = "res://assets/fonts/galmuri/Galmuri11.ttf"

# 팔레트(04 §2 — 자홍 없음)
const MK: Color = Color("0e0b16")
const OUTL: Color = Color("120e18")
const HJ: Color = Color("e9dcc0")
const HJ_UI: Color = Color("f6eedc")
const HJ2: Color = Color("d2c19c")
const HJ3: Color = Color("b29d76")
const HW: Color = Color("e8b931")
const HW1: Color = Color("a97c1b")
const GOLD_HI: Color = Color("ffe9a8")
const WHITE: Color = Color("fffaf0")
const BAEK: Color = Color("f2ece0")
const SCALE0: Color = Color("0e0c15")      # 떨어지는 비늘 = 새 몸 색(먹·찬 테, M5 반복 2 V-h)
const SCALE1: Color = Color("1f2032")
const SCALE_EDGE: Color = Color("5d6a80")
const ORB_S: Color = Color("4fe3c1")
const ORB_M: Color = Color("ffd75a")
const ORB_L: Color = Color("fff4c4")
const FIRE0: Color = Color("d96b2e")
const FIRE1: Color = Color("ff8a3a")
const FIRE2: Color = Color("ffc27a")
const BOLT: Color = Color("e6eeff")
const DUST: Color = Color("6f7780")

## 굿청 금줄 셰이더(월드 z −2 사각형 하나). 새 셰이더 파일을 만들지 않으려고 코드에 둔다(_ready 에서 한 번 컴파일).
const RING_SHADER: String = """
shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform vec2 center = vec2(0.0);
uniform float radius = 288.0;
uniform float reveal = 1.0;
uniform float reveal_ang = 0.0;
uniform float fire = 0.0;
uniform float tsec = 0.0;
uniform float alpha = 1.0;
varying vec2 wp;
const vec3 ROPE_L = vec3(0.961, 0.839, 0.420);
const vec3 ROPE_M = vec3(0.910, 0.725, 0.192);
const vec3 ROPE_D = vec3(0.663, 0.486, 0.106);
const vec3 OUTL = vec3(0.071, 0.055, 0.094);
const vec3 PAPER = vec3(0.965, 0.933, 0.863);
const vec3 PAPER_D = vec3(0.698, 0.616, 0.463);
const vec3 CHILI = vec3(0.784, 0.196, 0.176);
const vec3 F0 = vec3(0.851, 0.420, 0.180);
const vec3 F1 = vec3(1.0, 0.541, 0.227);
const vec3 F2 = vec3(1.0, 0.761, 0.478);
const vec3 F3 = vec3(1.0, 0.930, 0.800);
const vec3 GLINT = vec3(1.0, 0.914, 0.659);
void vertex() {
	wp = VERTEX;
}
float h11(float x) {
	return fract(sin(x * 91.3458) * 47453.5453);
}
float ang_gap(float a, float b) {
	return abs(mod(a - b + PI, TAU) - PI);
}
void fragment() {
	vec2 p = floor(wp) + 0.5;
	vec2 d = p - center;
	float r = length(d);
	float dr = r - radius;
	if (dr < -22.0 || dr > 22.0) {
		discard;
	}
	float a = atan(d.y, d.x);
	float a2 = mod(a, TAU);
	float circ = TAU * radius;
	float s = a2 * radius;
	float span = reveal * PI;
	bool shown = ang_gap(a, reveal_ang) <= span;
	vec4 col = vec4(0.0);
	// 불 금줄: 바닥에 번지는 주황 빛 띠(반투명, 고리 바깥 6px · 안 4px)
	if (fire > 0.01 && dr > -5.0 && dr < 7.0) {
		float fl = 0.75 + 0.25 * h11(floor(s / 6.0) + floor(tsec * 8.0) * 7.0);
		col = vec4(F1, 0.16 * fire * fl * (1.0 - abs(dr - 1.0) / 7.0));
	}
	// 꼰 새끼줄: 먹 테 1px + 몸 4px(세 가닥 꼬임 — 비스듬한 금·짚 줄무늬)
	if (shown && abs(dr) <= 3.0) {
		if (abs(dr) > 2.0) {
			col = vec4(OUTL, 1.0);
		} else {
			float tw = mod(floor(s * 0.8 + dr * 1.6), 6.0);
			vec3 c = tw < 2.0 ? ROPE_L : (tw < 4.0 ? ROPE_M : ROPE_D);
			if (dr < -1.0) {
				c = mix(c, ROPE_L, 0.35);
			}
			if (fire > 0.0) {
				float e = h11(floor(s / 3.0) + floor(tsec * 6.0) * 13.0);
				vec3 ch = e > 0.7 ? F2 : (e > 0.4 ? F1 : vec3(0.16, 0.11, 0.10));
				c = mix(c, ch, clamp(fire * 0.55, 0.0, 1.0));   // 리뷰 수정: 줄은 금빛을 남긴다(불길이 위협처럼 읽히지 않게)
			}
			col = vec4(c, 1.0);
		}
	}
	// 한지 술(지그재그 종이) — 셋에 하나는 붉은 고추
	if (fire < 0.95) {
		float n = max(6.0, floor(circ / 30.0));
		float sp = circ / n;
		float k0 = floor(s / sp + 0.5);
		for (int j = -1; j <= 1; j++) {
			float k = mod(k0 + float(j), n);
			float ak = k * sp / radius;
			if (ang_gap(ak, reveal_ang) > span) {
				continue;
			}
			vec2 q = floor(center + vec2(cos(ak), sin(ak)) * radius) + 0.5;
			bool chili = mod(k, 3.0) == 1.0;
			float len = (chili ? 5.0 : 8.0 + 3.0 * mod(k, 2.0)) * (1.0 - fire);
			float yy = p.y - q.y - 3.0;
			if (yy < 0.0 || yy > len) {
				continue;
			}
			float sway = floor(sin(tsec * 3.1 + k * 1.7) * 1.8 * (yy / max(len, 1.0)) + 0.5);
			float zig = chili ? 0.0 : mod(floor(yy / 2.0), 2.0);
			float x0 = q.x - 1.0 + sway + zig;
			float w = chili ? (yy < 1.0 ? 1.0 : 2.0) : 2.0;
			if (p.x >= x0 - 0.5 && p.x <= x0 + w - 0.5) {
				vec3 pc = chili ? (yy < 1.0 ? vec3(0.2, 0.35, 0.15) : CHILI) : (yy > len - 1.5 ? PAPER_D : PAPER);
				col = vec4(pc, 1.0);
			}
		}
	}
	// 장식 불길(주황 — 자홍 아님): 고리 위 12px 마다 혀 하나, 높이·기울기가 너울댄다.
	// 리뷰 수정(m4_it1 11:24·11:33): 높이 5–16px · 8px 간격이 자홍 위협 옆에서 위험처럼 읽혔다 → 3–9px · 12px 간격
	if (fire > 0.01) {
		float nf = max(12.0, floor(circ / 12.0));
		float spf = circ / nf;
		float kf = floor(s / spf + 0.5);
		float fl = floor(tsec * 12.0);
		for (int j = -2; j <= 2; j++) {
			float k = mod(kf + float(j), nf);
			float ak = k * spf / radius;
			vec2 q = floor(center + vec2(cos(ak), sin(ak)) * radius) + 0.5;
			float hh = (3.0 + 6.0 * h11(k * 1.37 + fl * 0.618)) * fire;
			float up = q.y - p.y;
			if (up < -1.0 || up > hh) {
				continue;
			}
			float u = clamp(up / max(hh, 1.0), 0.0, 1.0);
			float lean = floor(sin(tsec * 4.0 + k) * u * 2.0 + 0.5);
			float w = mix(2.2, 0.4, u);
			if (abs(p.x - q.x - lean) <= w) {
				vec3 fc = u < 0.25 ? F0 : (u < 0.55 ? F1 : (u < 0.8 ? F2 : F3));
				col = vec4(fc, 1.0);
			}
		}
	}
	// 줄이 이어지는 끝(생길 때만): 금 반짝 십자
	if (reveal < 1.0) {
		for (int j = 0; j < 2; j++) {
			float af = reveal_ang + (j == 0 ? -span : span);
			vec2 q = floor(center + vec2(cos(af), sin(af)) * radius) + 0.5;
			vec2 g = abs(p - q);
			if ((g.x < 0.5 && g.y < 3.5) || (g.y < 0.5 && g.x < 3.5)) {
				col = vec4(GLINT, 1.0);
			}
		}
	}
	if (col.a <= 0.0) {
		discard;
	}
	COLOR = vec4(col.rgb, col.a * alpha);
}
"""

# ─── 입자(조각·금박·구슬·상자·재·반짝임) SoA ───
const PCAP: int = 512
const P_NONE: int = 0
const P_SHARD: int = 1
const P_LEAF: int = 2
const P_ORB_S: int = 3
const P_ORB_M: int = 4
const P_ORB_L: int = 5
const P_CHEST: int = 6
const P_ASH: int = 7
const P_MOTE: int = 8
const GRAV: float = 430.0
# ─── 고리(충격파·먼지) ───
const RCAP: int = 10
const R_ROAR: int = 0
const R_GOLD: int = 1
const R_DUST: int = 2
const R_BLAST: int = 3
# ─── 그림자 캡슐 ───
const SH_CAP: int = 64
const SH_BODY: int = 20

var _ring: Node2D                 # 금줄(z −2, 셰이더)
var _ring_mat: ShaderMaterial
var _lo: Node2D                   # 바닥 먼지 고리(z −1)
var _mid: Node2D                  # 빛기둥(z 3 — 검은 몸(2) 위, 무당(4)·흰 용(6) 아래)
var _hi: Node2D                   # 충격파·입자·빛기둥·어머니 빛(z 6 — 내 공격 층, 위협 층 7 아래)
var _ui_layer: CanvasLayer        # 이름·어머니 한 줄·"굿이 끝났다"(층 11)
var _ui: Control
var _f_brush: Font
var _f_body: Font
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _dr_ref: Node = null
var _active: bool = false         # 이번 판에 용이 나왔다(등장 신호부터 끝까지)
var _gone: bool = false           # 용이 사라졌다(처치 끝·시간 초과) — 하늘을 거둔다
var _stage: int = 0               # 등장 단계 1..4(4 = 싸움 시작)
var _stage_t0: PackedFloat32Array = PackedFloat32Array()   # [단계] 시작 시뮬 초
var _ent_pos: Vector2 = Vector2.ZERO
var _ent_dir: Vector2 = Vector2.RIGHT
var _arena_c: Vector2 = Vector2.ZERO
var _arena_r_cache: float = 0.0
var _phase: int = 0
var _name_t0: float = -100.0      # 이름 글 시작(시뮬 초)
var _ring_t0: float = -100.0      # 금줄 생김 시작(시뮬 초)
var _reveal_ang: float = 0.0
var _fire_k: float = 0.0          # 금줄 불길 0..1(실시간으로 따라감)
var _rt: float = 0.0              # 실시간 누적(일시정지 중 멈춤)

# 하늘
var _storm: float = 0.0
var _fire_sky: float = 0.0
var _dawn: float = 0.0
var _fl_t0: float = -10.0
var _fl_s: float = 0.0
var _fl_next: float = -1.0
var _fl_q: PackedFloat32Array = PackedFloat32Array()      # 예약 번쩍 실시각(낙뢰 패턴)
var _fl_qs: PackedFloat32Array = PackedFloat32Array()
var _fl_qt0: PackedInt32Array = PackedInt32Array()     # 낙뢰 번쩍 예약의 패턴 시작 틱(-1 = 낙뢰 아님) — 한 번 맞음으로 거둔 낙뢰는 번쩍도 건너뜀
var _fl_qdue: PackedInt32Array = PackedInt32Array()    # 그 번쩍의 터짐 틱(_sq_due 와 같은 셈)
var _bolt: PackedVector2Array = PackedVector2Array()
var _bolt_n: int = 0
var _bolt_b: int = 0                                       # 갈래 시작 인덱스
var _bolt_t0: float = -10.0

# 처치 연출
var _death_bt0: int = -1          # HP 0 박 틱(−1 = 아님)
var _death_pos: Vector2 = Vector2.ZERO
var _head_done: bool = false
var _absorb: bool = false
var _absorb_snd: bool = false
var _asc_snd: bool = false
var _mother_snd: bool = false
var _bar_cleared: bool = false
var _done_sent: bool = false
var _ash_acc: float = 0.0
var _mote_acc: float = 0.0
var _absorbed_n: int = 0

# 입자 버퍼
var _pk: PackedByteArray = PackedByteArray()
var _px: PackedFloat32Array = PackedFloat32Array()
var _py: PackedFloat32Array = PackedFloat32Array()
var _ph: PackedFloat32Array = PackedFloat32Array()
var _pvx: PackedFloat32Array = PackedFloat32Array()
var _pvy: PackedFloat32Array = PackedFloat32Array()
var _pvh: PackedFloat32Array = PackedFloat32Array()
var _page: PackedFloat32Array = PackedFloat32Array()
var _plife: PackedFloat32Array = PackedFloat32Array()
var _pst: PackedByteArray = PackedByteArray()      # 0 날기 · 1 쉼 · 2 빨려듦
var _pseed: PackedFloat32Array = PackedFloat32Array()
var _p_live: int = 0
var _p_head: int = 0
# 고리 버퍼
var _rx: PackedFloat32Array = PackedFloat32Array()
var _ry: PackedFloat32Array = PackedFloat32Array()
var _rt0: PackedFloat32Array = PackedFloat32Array()
var _rdur: PackedFloat32Array = PackedFloat32Array()
var _rmax: PackedFloat32Array = PackedFloat32Array()
var _rsty: PackedByteArray = PackedByteArray()
var _r_live: int = 0
# 그림자 캡슐(화면 px)
var _sh_seg: PackedVector4Array = PackedVector4Array()
var _sh_rad: PackedVector2Array = PackedVector2Array()
var _sh_n: int = 0
var _sh_on: bool = false
var _sh_a0: float = 0.0
# 먹 번짐 띠 들쭉날쭉(이름 글 뒤)
var _smear_j: PackedFloat32Array = PackedFloat32Array()

# 데이터 수치(_load)
var _name_ko: String = "흑룡"
var _name_sub: String = "어머니의 넋을 삼킨 검은 용"
var _name_sec: float = 1.7
var _head_under_band: bool = false
var _ff_frames: int = 0           # 싸움 틀이 화면을 위로 끈 프레임 수(검사 로그)
var _ff_max: float = 0.0          # 그 최대 px
var stat_fight_bias: float = 0.0  # 싸움 틀 목표(px, 음수 = 화면을 위로) — 검사용
var _name_cut: float = -1.0       # 이름 글을 거두기 시작한 경과(초, 이름 시작부터). −1 = 안 거둠
var _tr_pull_on: bool = false       # 전환 1 카메라 끌림 중(리뷰 수정)
var _ent_shadow_sec: float = 1.0
var _ent_descend_sec: float = 1.2
var _roar_r: float = 14.0 * 32.0
var _trans_r: float = 12.0 * 32.0
var _trans_sec: float = 1.5
var _d_flash_a: float = 0.3
var _d_pop_start: float = 0.25
var _d_head: float = 1.85
var _d_orbs: int = 120
var _d_boxes: int = 1
var _d_absorb: float = 0.8
var _d_ascend_at: float = 2.65
var _d_ascend_sec: float = 2.0
var _d_dawn_at: float = 2.65
var _d_mother_at: float = 4.4
var _d_mother_sec: float = 1.3
var _d_mother_ko: String = "서리야, 잘 보내 주었구나."
var _d_banner_at: float = 5.7
var _d_banner_sec: float = 0.9
var _d_banner_ko: String = "굿이 끝났다"
var _d_banner_sub: String = "흰 용이 되어 하늘로 돌아갔다"
var _d_total: float = 6.6
var _d_end: float = 7.4            # 판이 끝나는 박 초(death.total_beats — 시뮬이 이 박에 판을 마친다). 글은 모두 이 앞에 다 보인다.
var _pat: Dictionary = {}          # boss_heukryong.patterns(읽기 전용)
# 처치 흰 섬광(자체 층 — Juice.flash 는 0.2초·3계단이라 캡처·눈에 안 남았다)
var _flash_layer: CanvasLayer
var _flash_rect: ColorRect
var _flash_t: float = -1.0         # 섬광 시작 뒤 실초(−1 = 꺼짐)
var _flash_a: float = 0.0
# 흰 용·빛기둥 자리
var _white_o: Vector2 = Vector2.INF        # 흰 용 출발 자리(렌더러 white_origin() 이 없을 때 승천 첫 프레임에 한 번 정함)
# 마디 터짐 소리 굴리기
var _pop_snd_next: float = -1.0           # 마지막 마디 터짐 소리 실시각(Audio.now)
# 등장 포효 틀
var _ent_pull_on: bool = false
var _ent_logged: bool = false
var _rf_xs: PackedFloat32Array = PackedFloat32Array()     # 포효 틀 후보 x·y(재설계 M5 Q, _ready 에서 잡아 매 프레임 할당 없음)
var _rf_ys: PackedFloat32Array = PackedFloat32Array()
var _rf_obs: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]   # 피할 화면 칸(무기 칸·시계 + 40, 이름 띠, Lv 칸)
var _rf_w: PackedFloat32Array = PackedFloat32Array([3.0, 3.0, 4.0, 1.0])   # 칸별 겹침 벌점 무게
# 포효 틀 검사 수치(--autotest 기록 전용, 실제 화면 — 캔버스 변환으로 잰다): 틀이 걸린 동안 최솟값·최댓값
var _rf_n: int = 0
var _rf_gap_tl: float = INF
var _rf_gap_clk: float = INF
var _rf_name_ovl: float = 0.0
var _rf_off: float = 0.0
var _rf_box: Rect2 = Rect2()
var _cam_m0: float = -1.0       # 처치 틀이 바꾸기 전 카메라 focus_margin(되돌릴 값, −1 = 안 바꿈)
var _cam_r0: float = -1.0       # 포효 틀이 바꾸기 전 카메라 focus_rate(되돌릴 값, −1 = 안 바꿈)
# 검사용 신호 처리기 계측(--autotest --sig-prof 일 때만, 렌더·시뮬 동작 그대로): 처리기마다 횟수·합·최대 µs
const PROF_SIGS: Array[StringName] = [&"omen", &"wave_event", &"dragon_pattern", &"dragon_entrance", &"dragon_phase_changed",
	&"dragon_died", &"dragon_death_step", &"boss_spawned", &"stage_banner"]
var _prof_on: bool = false
# 늦춘 소리 줄(_sfx → _sq_drain)
const SQ_CAP: int = 32
var _sq_t: PackedFloat64Array = PackedFloat64Array()
var _sq_d: PackedInt32Array = PackedInt32Array()
var _sq_v: PackedFloat32Array = PackedFloat32Array()
var _sq_p: PackedFloat32Array = PackedFloat32Array()
var _sq_pat: Array[StringName] = []
var _sq_t0: PackedInt32Array = PackedInt32Array()     # 예약한 틱(패턴 시작)
var _sq_due: PackedInt32Array = PackedInt32Array()    # 소리가 맞춘 시뮬 틱(원이 터지는 틱)
var _sq_n: int = 0
var _iframe_ticks: int = 24                           # combat_core player.iframe_hit(0.4초) × 60
var stat_sq_skipped: int = 0                          # 검사용: 거둔 원이라 건너뛴 예약 소리 수
var stat_fl_skipped: int = 0                          # 검사용: 거둔 낙뢰라 건너뛴 화면 번쩍 수(통합 M4 반복 2)
var _prof_printed: bool = false
var _log_q: PackedStringArray = PackedStringArray()
const PREWARM_SFX: Array[StringName] = [&"sfx_dragon_roar_far", &"sfx_dragon_roar", &"sfx_dragon_breath_charge", &"sfx_dragon_breath",
	&"sfx_dragon_thunder", &"sfx_dragon_death", &"sfx_dragon_scales", &"sfx_dragon_thud", &"sfx_dragon_seg_pop", &"sfx_dragon_dash",
	&"sfx_dragon_orb", &"sfx_dragon_slam", &"sfx_vacuum", &"sfx_ascend", &"sfx_sys_haewon_elite"]
var _prof_key: PackedStringArray = PackedStringArray()
var _prof_n: PackedInt32Array = PackedInt32Array()
var _prof_sum: PackedInt64Array = PackedInt64Array()
var _prof_max: PackedInt32Array = PackedInt32Array()
var _prof_at: PackedStringArray = PackedStringArray()     # 최대가 난 때(게임 시각 · 첫 인자)
var stat_frame_pf: Vector2 = Vector2.ZERO  # 검사용: 마지막 처치 틀의 무당 화면 px · 머리 화면 px(가장자리 여백 확인)
var stat_frame_hd: Vector2 = Vector2.ZERO

# 계측(처치 연출 밖 / 처치 연출 6.6초 따로 — §7.8 예산이 다르다)
var _perf_acc: int = 0
var _perf_n: int = 0
var _perf_max: int = 0
var _perf_d_acc: int = 0
var _perf_d_n: int = 0
var _perf_d_max: int = 0
var _perf_frame: int = 0           # 이번 프레임 그리기 µs(다음 _process 에서 더한다)
var _perf_next_log: float = 0.0
var _perf_log_now: bool = false    # 처치 연출이 끝난 프레임 — 계측 구간 밖에서 한 줄
var stat_seq_done_bt: float = -1.0
var stat_last_us: int = 0             # 지난 프레임 연출 비용(µs, vis_probe 창 통계 — 통합 M4)
var stat_bolt_draws: int = 0


func _ready() -> void:
	if Game.tutorial_mode:
		set_process(false)
		return
	_rng.seed = 20261211
	_sq_t.resize(SQ_CAP)
	_sq_d.resize(SQ_CAP)
	_sq_v.resize(SQ_CAP)
	_sq_p.resize(SQ_CAP)
	_sq_pat.resize(SQ_CAP)
	_sq_t0.resize(SQ_CAP)
	_sq_due.resize(SQ_CAP)
	_iframe_ticks = roundi(float(Data.get_value("combat_core", "player.iframe_hit", 0.4)) * float(K.TICK_HZ))
	_stage_t0.resize(5)
	_stage_t0.fill(-100.0)
	_fl_q.resize(8)
	_fl_q.fill(-1.0)
	_fl_qs.resize(8)
	_fl_qs.fill(0.0)
	_fl_qt0.resize(8)
	_fl_qt0.fill(-1)
	_fl_qdue.resize(8)
	_fl_qdue.fill(0)
	_bolt.resize(16)
	_alloc_particles()
	_alloc_rings()
	_sh_seg.resize(SH_CAP)
	_sh_rad.resize(SH_CAP)
	_smear_j.resize(24)
	for i in _smear_j.size():
		_smear_j[i] = _rng.randf_range(-1.0, 1.0)
	_load()
	_f_brush = _font(F_BRUSH)
	_f_body = _font(F_BODY)
	_prewarm_text()
	# 금줄(z −2): 셰이더 사각형 하나
	_ring = Node2D.new()
	_ring.name = "DragonRing"
	_ring.z_index = -2
	var sh: Shader = Shader.new()
	sh.code = RING_SHADER
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = sh
	_ring.material = _ring_mat
	_ring.visible = false
	add_child(_ring)
	_ring.draw.connect(_draw_ring)
	_lo = Node2D.new()
	_lo.name = "DragonCineLo"
	_lo.z_index = -1
	add_child(_lo)
	_lo.draw.connect(_draw_lo)
	_mid = Node2D.new()
	_mid.name = "DragonCineMid"
	_mid.z_index = 3
	add_child(_mid)
	_mid.draw.connect(_draw_mid)
	_hi = Node2D.new()
	_hi.name = "DragonCineHi"
	_hi.z_index = 6
	add_child(_hi)
	_hi.draw.connect(_draw_hi)
	# 어머니의 넋(M5 반복 2 리뷰 수정, 심사 5): 콜드 오픈에서 몸을 떠나던 그 흰 모습(같은 그림·같은 셰이더)이 딸 곁에 선다
	var gs: Shader = Shader.new()
	gs.code = COLD_OPEN.GHOST_CODE
	_mom_mat = ShaderMaterial.new()
	_mom_mat.shader = gs
	_mom_mat.set_shader_parameter("show", 0.0)
	for k in 4:
		_mom_tex.append(load(COLD_OPEN.MOTHER_DIR + "idle_south_%d.png" % k) as Texture2D)
	_mom = Sprite2D.new()
	_mom.name = "MotherSoul"
	_mom.centered = false
	_mom.offset = Vector2(-32.0, -58.0)
	_mom.material = _mom_mat
	_mom.texture = _mom_tex[0]
	_mom.show_behind_parent = true
	_mom.visible = false
	_hi.add_child(_mom)
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "DragonCineUI"
	_ui_layer.layer = 11
	add_child(_ui_layer)
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_layer.add_child(_ui)
	_ui.draw.connect(_draw_ui)
	# 처치 흰 섬광: HUD 까지 덮는 층 89(Juice 섬광 층 90 바로 아래). 평소엔 숨김.
	_flash_layer = CanvasLayer.new()
	_flash_layer.name = "DragonCineFlash"
	_flash_layer.layer = 89
	add_child(_flash_layer)
	_flash_rect = ColorRect.new()
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 0.99, 0.96, 0.0)
	_flash_rect.visible = false
	_flash_layer.add_child(_flash_rect)
	Events.run_started.connect(func(_c: StringName) -> void: _reset())
	if not Game.tutorial_mode:
		Audio.prewarm(PREWARM_SFX)   # 판 도중에 생겨도(이어하기) 미리 PCM 으로
	if Game.autotest and DebugTools.arg("sig-prof") != "":
		# 다른 노드가 모두 연결한 뒤(첫 프레임) 감싼다
		get_tree().process_frame.connect(_sig_prof_install, CONNECT_ONE_SHOT)
		Events.run_ended.connect(func(_r: Dictionary) -> void: _sig_prof_print())
	if Events.has_signal(&"dragon_entrance"):
		Events.dragon_entrance.connect(_on_entrance)
		Events.dragon_phase_changed.connect(_on_phase)
		Events.dragon_pattern.connect(_on_pattern)
		Events.dragon_died.connect(_on_died)
		Events.dragon_death_step.connect(_on_step)
		Events.dragon_left.connect(_on_left)
	_reset()


func _exit_tree() -> void:
	_sig_prof_print()                         # --sig-prof: 판이 끝나기 전에 나가면(--quit-at) 여기서 한 번
	TOD.reset_dragon()
	_release_center()
	_cam_off()


## 연출 글(이름·어머니 한 줄·끝 띠)을 판 시작에 한 번 재 둔다(M4 반복 2 D) — 처음 재는 (글꼴, 글, 크기)마다 글자 모양 짓기·글리프 굽기가
## 들어 첫 그리기 프레임이 튀었다. 그리기와 같은 (글꼴, 글, 크기)라 캐시를 그대로 쓴다.
func _prewarm_text() -> void:
	if _f_brush != null:
		_f_brush.get_string_size(_name_ko, HORIZONTAL_ALIGNMENT_LEFT, -1, 56)
		_f_brush.get_string_size(_d_banner_ko, HORIZONTAL_ALIGNMENT_LEFT, -1, 36)
	if _f_body != null:
		_f_body.get_string_size(_name_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		UiKit.bold().get_string_size(_d_mother_ko, HORIZONTAL_ALIGNMENT_LEFT, -1, MOTHER_SZ)
		_f_body.get_string_size(_d_banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)


func _font(p: String) -> Font:
	var f: FontFile = load(p) as FontFile
	if f != null and f.antialiasing != TextServer.FONT_ANTIALIASING_NONE:
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	return f


func _num(path: String, d: float) -> float:
	return Data.num(TBL, path, d)


func _str(path: String, d: String) -> String:
	var v: Variant = Data.get_value(TBL, path, d)
	return String(v) if v is String and String(v) != "" else d


## 데이터(boss_heukryong.json) 수치. 없으면 코드 기본값(05 §2·§5).
func _load() -> void:
	_name_ko = _str("name_ko", "흑룡")
	_name_sub = _str("cine.name_sub_ko", _name_sub)
	_name_sec = _num("cine.name_sec", _name_sec)
	_ent_shadow_sec = _num("entrance.shadow_sec", 1.0)
	_ent_descend_sec = _num("entrance.descend_sec", 1.2)
	_roar_r = _num("entrance.roar_push_r_u", 14.0) * K.UNIT_PX
	_trans_r = _num("phases.transition_push_r_u", 12.0) * K.UNIT_PX
	_trans_sec = _num("phases.transition_invuln_sec", 1.5)
	_d_flash_a = _num("death.flash_alpha", 0.3)
	_d_pop_start = _num("death.pop_start", 0.25)
	_d_head = _num("death.head_burst", 1.85)
	_d_orbs = int(_num("death.orbs", 120))
	_d_boxes = int(_num("death.boxes", 1))
	_d_absorb = _num("death.absorb_after", 0.8)
	_d_ascend_at = _num("death.ascend_at", 2.65)
	_d_ascend_sec = _num("death.ascend_sec", 2.0)
	_d_dawn_at = _num("death.dawn_at", 2.65)
	_d_mother_at = _num("death.mother_at", 4.4)
	_d_mother_sec = _num("death.mother_sec", 1.3)
	_d_mother_ko = "“%s”" % _str("death.mother_line_ko", _d_mother_ko)
	_d_banner_at = _num("death.banner_at", 5.7)
	_d_banner_sec = _num("death.banner_sec", 0.9)
	_d_banner_ko = _str("death.banner_ko", _d_banner_ko)
	_d_banner_sub = _str("cine.banner_sub_ko", _d_banner_sub)
	_d_total = maxf(_num("death.total", 6.6), _d_banner_at + _d_banner_sec)
	# 판 끝(시뮬 박 시계, M4 반복 2 B): death.total_beats(없으면 death.total). 연출 글이 모두 이 박 앞에 끝까지 보이게 당긴다 —
	# 끝 띠는 들어오는 0.3초 + 읽을 틈 0.9초는 남긴다. 어머니 한 줄은 끝 띠 앞에서 끝난다.
	_d_end = _num("death.total_beats", _num("death.total", 7.4))
	if _d_end > 1.0:
		var bsec: float = clampf(_d_banner_sec, 1.2, maxf(1.2, _d_end - 1.0))
		if _d_banner_at + bsec > _d_end:
			_d_banner_at = maxf(1.0, _d_end - bsec)
		_d_banner_sec = _d_end - _d_banner_at
		if _d_mother_at + _d_mother_sec > _d_banner_at:
			_d_mother_sec = maxf(0.8, _d_banner_at - _d_mother_at)
			_d_mother_at = minf(_d_mother_at, _d_banner_at - _d_mother_sec)
		# 끝 신호(로그용)는 판 끝 DONE_LEAD 박초 앞 — 10배속(한 프레임 0.17박초)에서도 시뮬 마침보다 먼저 남는다
		_d_total = maxf(_d_banner_at + 0.6, _d_end - DONE_LEAD)
	var pv: Variant = Data.get_value(TBL, "patterns", {})
	_pat = pv if pv is Dictionary else {}


func _reset() -> void:
	_cam_off()
	_sq_n = 0
	# 용 소리는 판 후반(5:45~)에 처음 운다 — 판 시작에 미리 PCM 으로(첫 OGG 디코더 0.4~0.6ms 가 등장·패턴 처리기에 들었다)
	if not Game.tutorial_mode:
		Audio.prewarm(PREWARM_SFX)
	_active = false
	_gone = false
	_stage = 0
	_stage_t0.fill(-100.0)
	_phase = 0
	_name_t0 = -100.0
	_name_set = false
	if _mom != null:
		_mom.visible = false
	_ring_t0 = -100.0
	_fire_k = 0.0
	_storm = 0.0
	_fire_sky = 0.0
	_dawn = 0.0
	_fl_s = 0.0
	_fl_t0 = -10.0
	_fl_next = -1.0
	_fl_q.fill(-1.0)
	_bolt_n = 0
	_death_bt0 = -1
	_head_done = false
	_absorb = false
	_absorb_snd = false
	_asc_snd = false
	_mother_snd = false
	_bar_cleared = false
	_done_sent = false
	_absorbed_n = 0
	_flash_t = -1.0
	if _flash_rect != null:
		_flash_rect.visible = false
	_white_o = Vector2.INF
	_pop_snd_next = -1.0
	_ent_pull_on = false
	_ent_logged = false
	_dr_ref = null
	_arena_r_cache = 0.0
	for i in PCAP:
		_pk[i] = P_NONE
	_p_live = 0
	for i in RCAP:
		_rsty[i] = 255
	_r_live = 0
	if _sh_on:
		_shadow_clear()
	TOD.reset_dragon()
	_release_center()
	if _ring != null:
		_ring.visible = false


# ─── 용 읽기(계약 §7.4) ────────────────────────────────────────────────

func _dragon() -> Node:
	if _dr_ref != null and is_instance_valid(_dr_ref) and _dr_ref.is_inside_tree():
		return _dr_ref
	_dr_ref = null
	var em: Node = Game.enemies
	if em != null:
		_dr_ref = em.get_node_or_null(^"Bigs/Dragon")
	return _dr_ref


func _dv2(d: Node, m: StringName, def: Vector2) -> Vector2:
	var v: Variant = d.call(m)
	return v if v is Vector2 else def


func _df(d: Node, m: StringName, def: float) -> float:
	var v: Variant = d.call(m)
	return float(v) if (v is float or v is int) else def


func _di(d: Node, m: StringName, def: int) -> int:
	var v: Variant = d.call(m)
	return int(v) if (v is int or v is float) else def


func _db(d: Node, m: StringName) -> bool:
	var v: Variant = d.call(m)
	return v is bool and bool(v)


## 머리 그림 자리(보간). 용이 없으면 마지막 등장 자리.
func _head_px(d: Node) -> Vector2:
	if d == null or not d.has_method(&"head_pos"):
		return _ent_pos
	var cur: Vector2 = _dv2(d, &"head_pos", _ent_pos)
	var prv: Vector2 = _dv2(d, &"head_prev", cur)
	return prv.lerp(cur, Game.render_alpha)


func _player_px() -> Vector2:
	var p: Node2D = Game.player
	if p == null or not is_instance_valid(p):
		return Vector2.ZERO
	var rp: Variant = p.get(&"render_pos")
	return rp if rp is Vector2 else p.global_position


func _screen_fx() -> Node:
	return get_tree().get_first_node_in_group(&"screen_fx") if is_inside_tree() else null


func _hud() -> Object:
	var rr: Node = Game.run_root
	return rr.get("hud") if rr != null else null


func _atmo() -> Atmosphere:
	var vp: Node = Game.vfx
	if vp == null:
		return null
	return vp.get("atmosphere") as Atmosphere


func _view() -> Rect2:
	var inv: Transform2D = get_viewport().get_canvas_transform().affine_inverse()
	var sz: Vector2 = get_viewport().get_visible_rect().size
	var a: Vector2 = inv * Vector2.ZERO
	return Rect2(a, inv * sz - a)


## 처치 연출 틀(M4 반복 2, 렌더 전용 — 시뮬은 카메라를 읽지 않는다). 반복 1 은 0.15→0.65초에 죽은 자리 쪽으로 차이 × 0.6
## (가로 ±5.5u · 세로 ±2.6u 고정 상한)만큼 끌어, 무당에게서 먼 곳에서 죽으면 첫 1초(마디가 꼬리→머리로 터지고 머리가 터짐)가
## 화면 가장자리에서 지나갔다(m4i1f_1151). 이제 처치 0박부터 머리(흰 용이 뜬 뒤엔 흰 용 출발 자리)와 무당을 둘 다 화면 가장자리
## FRAME_MARGIN px 안쪽에 두는 카메라 가운데를 매 프레임 구해(_frame_center) GameCamera 에 준다 — 카메라가 0.25초(끌림 평활 12/s)에
## 따라가고, 상한은 화면 크기 − 여백이다. 남은 마디 줄(터지는 길)은 들어가는 만큼. 어머니 빛(mother_at) 앞에 무당에게 돌아온다.
func _death_frame(d: Node, bt: float) -> void:
	var w: float = 0.0
	if bt >= 0.0 and bt < _d_total:
		w = 1.0 - smoothstep(_d_mother_at + WH_HOLD, _d_mother_at + WH_HOLD + 0.9, bt)
	if w <= 0.0:
		_cam_off()
		if Game.autotest and _wh_full >= 0.0 and bt > _d_mother_at + WH_HOLD:
			_log("white head full=%.2fs need>=1.0 top_min=%.0f pl_out_max=%.0f" % [_wh_full, _wh_top_min, _wh_pl_out])
			_wh_full = -1.0
		return
	var cam: Camera2D = Game.camera
	if cam == null or not is_instance_valid(cam) or not cam.has_method(&"view_half"):
		_cam_focus_legacy(_death_pos, w)
		return
	var pf: Vector2 = _cam_target(cam)
	var focus: Vector2 = _death_pos
	var box: Rect2 = Rect2(focus, Vector2.ZERO)
	var aim: Vector2 = focus
	var wo: Vector2 = _white_origin_now()
	if bt >= _d_head + 0.3 and wo.x < INF:
		_white_frame(cam, bt, w, pf, wo)
		return
	if bt >= _d_ascend_at and wo.x < INF:
		focus = wo
		box = Rect2(wo, Vector2.ZERO)
		aim = wo
	elif d != null:
		var fv: Variant = d.call(&"death_focus") if d.has_method(&"death_focus") else null
		if fv is Vector2 and (fv as Vector2).x < INF:
			focus = fv
		box = Rect2(focus, Vector2.ZERO)
		aim = focus
		if bt < _d_head + 0.3:
			# 터지는 길(B 의 death_bounds() — 처치 순간 머리 + 마디 18, 그림 반지름 포함). 머리가 터진 뒤엔 머리만.
			var bv: Variant = d.call(&"death_bounds") if d.has_method(&"death_bounds") else null
			if bv is Rect2 and (bv as Rect2).size != Vector2.ZERO:
				box = box.merge(bv as Rect2)
			elif bt < _d_head and d.has_method(&"seg_pos") and d.has_method(&"seg_popped"):
				# (옛 API) 아직 안 터진 마디 — 터지는 길이 들어가는 만큼
				var sp: PackedVector2Array = d.call(&"seg_pos")
				var pp: PackedByteArray = d.call(&"seg_popped")
				for k in mini(sp.size(), pp.size()):
					if pp[k] == 0:
						box = box.expand(sp[k])
			# 지금 터지는 마디(꼬리 17 → 0, 다 터지면 머리) — 길이 다 안 들어가면 이 점이 화면 안에 남도록 기운다
			var av: Variant = d.call(&"death_pop_pos") if d.has_method(&"death_pop_pos") else null
			if av is Vector2 and (av as Vector2).x < INF:
				aim = av
	var half: Vector2 = cam.call(&"view_half")
	var c: Vector2 = _frame_center(pf, focus, box, aim, half, FRAME_MARGIN, HEAD_MARGIN)
	_cam_drive(c, w, 1.0, Vector2.ZERO, FRAME_FLOOR, DEATH_SNAP_RATE if bt < DEATH_SNAP_SEC else -1.0)   # 카메라 상한은 FRAME_FLOOR 까지 — 틀 가운데가 무당 60px 을 지키는 건 _frame_center 몫
	var ct: Transform2D = get_viewport().get_canvas_transform()
	stat_frame_pf = ct * pf
	stat_frame_hd = ct * focus
	if Game.autotest:
		_frame_log(bt, ct, pf, focus, aim, box)


## 흰 용이 오르는 틀(M5 반복 2 H, 렌더 전용): 옛 틀은 출발 자리에 카메라를 세워 머리가 0.3초 만에 위로 잘려 나갔다(m5i1_1214).
## 이제 카메라가 오르는 머리를 따라간다 — 머리 그림 전체(수염·뿔)가 화면 안에 들고, 되는 만큼 무당도 함께(FRAME_FLOOR 여백).
## 둘이 함께 안 들면: 승천 앞에는 무당 먼저, 오르는 동안에는 머리 먼저(무당은 WH_PL_OUT 까지 화면 밖에 나가도 된다 — 적도 위협도 없는 때).
## 카메라 끌림은 지수 평활이라 움직이는 목표를 속도/rate 만큼 뒤쫓는다 → 머리 속도만큼 앞을 겨눈다. 돌아오기 시작하면 목표를 세워 둔다.
var _wh_prev: Vector2 = Vector2.INF
var _wh_c: Vector2 = Vector2.INF
var _wh_full: float = -1.0            # (검사용) 머리 그림이 화면 안에 다 든 박 초
var _wh_bt: float = -1.0
var _wh_top_min: float = 999.0
var _wh_pl_out: float = 0.0


func _white_frame(cam: Camera2D, bt: float, w: float, pf: Vector2, wo: Vector2) -> void:
	var up: bool = bt >= _d_ascend_at
	var hd: Vector2 = wo + Vector2(0.0, -8.0)
	var r: Node = _renderer()
	if up and r != null and r.has_method(&"white_head_pos"):
		var hv: Vector2 = r.call(&"white_head_pos")
		if hv.x < INF:
			hd = hv
	var k: float = clampf(1.0 - 0.35 * maxf(0.0, bt - _d_ascend_at) / maxf(_d_ascend_sec, 0.1), 0.45, 1.0)
	if w >= 1.0 or _wh_c.x == INF:
		var half: Vector2 = cam.call(&"view_half")
		var aim: Vector2 = hd
		var dt: float = get_process_delta_time()
		if up and _wh_prev.x < INF and dt > 0.0:
			var rate: float = maxf(1.0, float(cam.get(&"focus_rate"))) if &"focus_rate" in cam else 12.0
			aim.y += clampf((hd.y - _wh_prev.y) / dt / rate, -48.0, 0.0)
		_wh_prev = hd if up else Vector2.INF
		var bx: Rect2 = Rect2(aim.x - WH_HW * k, aim.y - WH_TOP * k, WH_HW * 2.0 * k, (WH_TOP + WH_BOT) * k)
		# 가로: 흰 용을 화면 가운데 쪽에(무당은 FRAME_MARGIN 안에 남는다) — 옛 가운데 맞춤은 멀리서 죽으면 흰 용이 왼쪽 가장자리에서 올랐다
		_wh_c.x = clampf(lerpf(pf.x, aim.x, WHITE_BIAS), pf.x - half.x + FRAME_MARGIN, pf.x + half.x - FRAME_MARGIN)
		var h_lo: float = bx.end.y + WH_GAP - half.y
		var h_hi: float = bx.position.y - WH_GAP + half.y
		var p_lo: float = pf.y - half.y + FRAME_FLOOR
		var p_hi: float = pf.y + half.y - FRAME_FLOOR
		var lo: float = maxf(h_lo, p_lo)
		var hi: float = minf(h_hi, p_hi)
		if lo <= hi:
			_wh_c.y = clampf((minf(bx.position.y, pf.y) + maxf(bx.end.y, pf.y)) * 0.5, lo, hi)
		elif up:
			_wh_c.y = clampf(pf.y, h_lo, h_hi)
		else:
			_wh_c.y = clampf(hd.y, p_lo, p_hi)
	# 세로만 먼저 무당에게 돌아온다(가로는 w 가 WH_HOLD 뒤에 푼다) — 어머니 말 · 무당 · 떠나는 흰 용이 한 장에
	var dn: float = smoothstep(_d_mother_at - WH_RELEASE, _d_mother_at + 0.2, bt)
	var wc: Vector2 = _wh_c
	if dn > 0.0:
		wc.y = lerpf(_wh_c.y, pf.y, dn)
	_cam_drive(wc, w, 1.0, Vector2.ZERO, -WH_PL_OUT if up else FRAME_FLOOR)
	var ct: Transform2D = get_viewport().get_canvas_transform()
	stat_frame_pf = ct * pf
	stat_frame_hd = ct * hd
	if not Game.autotest:
		return
	_frame_log(bt, ct, pf, hd, hd, Rect2(hd, Vector2.ZERO))
	if not up:
		return
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var sh: Vector2 = stat_frame_hd
	if _wh_full < 0.0:
		_wh_full = 0.0
		_wh_bt = bt
	var top: float = sh.y - WH_TOP * k
	if top >= 0.0 and sh.y + WH_BOT * k <= vs.y and sh.x - WH_HW * k >= 0.0 and sh.x + WH_HW * k <= vs.x:
		_wh_full += bt - _wh_bt
		_wh_top_min = minf(_wh_top_min, top)
	_wh_bt = bt
	_wh_pl_out = maxf(_wh_pl_out, stat_frame_pf.y - vs.y)


## 축마다 카메라 가운데 구간을 좁혀 간다: ① 무당이 여백 안 ∩ 초점(머리)이 여백 안 → ② 그 안에서 지금 터지는 자리(aim)도 여백 안이면
## 그 구간 → 그 구간 안에서 (무당 ∪ 초점 ∪ 터지는 길 box) 가운데에 가장 가까운 점. 길이 화면보다 짧으면 길 전체가 들어가고,
## 길면 터지는 자리를 따라 화면이 머리 쪽으로 구른다. 무당과 머리가 한 화면에 안 들어가면 무당을 여백에 두고 머리 쪽으로 끝까지
## (위계 무당 > 위협). 상한은 화면 반폭·반높이 − 여백(고정 u 아님).
static func _frame_center(pf: Vector2, focus: Vector2, box: Rect2, aim: Vector2, half: Vector2, m_pl: float, m_fc: float) -> Vector2:
	var out: Vector2 = pf
	for ax in 2:
		var p: float = pf[ax]
		var f: float = focus[ax]
		var hp: float = maxf(0.0, half[ax] - m_pl)
		var hf: float = maxf(0.0, half[ax] - m_fc)
		var lo: float = maxf(p - hp, f - hf)
		var hi: float = minf(p + hp, f + hf)
		var b0: float = minf(box.position[ax], minf(p, f))
		var b1: float = maxf(box.end[ax], maxf(p, f))
		if lo <= hi:
			var lo2: float = maxf(lo, aim[ax] - hf)
			var hi2: float = minf(hi, aim[ax] + hf)
			if lo2 <= hi2:
				lo = lo2
				hi = hi2
			out[ax] = clampf((b0 + b1) * 0.5, lo, hi)
		else:
			# 한 화면에 여백째 안 들어간다(세로 360 − 60×2 = 240px 넘게 떨어짐): 무당 여백을 FRAME_FLOOR 까지 줄여 머리를 여백 안에 —
			# 그래도 모자라면 무당을 FRAME_FLOOR 에 두고 머리 쪽으로 끝까지(무당 그림은 늘 다 보인다).
			var sg: float = signf(f - p)
			var hp2: float = maxf(0.0, half[ax] - FRAME_FLOOR)
			if absf(f - p) <= hp2 + hf:
				out[ax] = f - sg * hf
			else:
				out[ax] = p + sg * hp2
	return out


## 검사용(--autotest): 처치 틀 — 박 0.0/0.3/0.6/1.0/1.5/1.9/2.5/3.5 근처 첫 프레임에 무당·머리·터지는 자리의 화면 가장자리 여백(px, 640×360).
var _frame_log_i: int = 0
const FRAME_LOG_BT: Array[float] = [0.0, 0.3, 0.6, 1.0, 1.5, 1.9, 2.5, 3.5]


func _frame_log(bt: float, ct: Transform2D, pf: Vector2, focus: Vector2, aim: Vector2, box: Rect2) -> void:
	if _frame_log_i >= FRAME_LOG_BT.size() or bt < FRAME_LOG_BT[_frame_log_i]:
		return
	while _frame_log_i < FRAME_LOG_BT.size() and bt >= FRAME_LOG_BT[_frame_log_i]:
		_frame_log_i += 1
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var sp: Vector2 = ct * pf
	var sh: Vector2 = ct * focus
	var sa: Vector2 = ct * aim
	var m_pl: float = minf(minf(sp.x, vs.x - sp.x), minf(sp.y, vs.y - sp.y))
	var m_hd: float = minf(minf(sh.x, vs.x - sh.x), minf(sh.y, vs.y - sh.y))
	var m_am: float = minf(minf(sa.x, vs.x - sa.x), minf(sa.y, vs.y - sa.y))
	var cam: Camera2D = Game.camera
	var fb: Vector2 = cam.call(&"focus_bias") if cam != null and cam.has_method(&"focus_bias") else Vector2.ZERO
	_log("frame bt=%.2f view=%dx%d pl=(%.0f,%.0f) m=%.0f head=(%.0f,%.0f) m=%.0f pop=(%.0f,%.0f) m=%.0f path=%.0fx%.0f bias=(%.0f,%.0f) gap=(%.0f,%.0f)" % [bt,
		int(vs.x), int(vs.y), sp.x, sp.y, m_pl, sh.x, sh.y, m_hd, sa.x, sa.y, m_am, box.size.x, box.size.y, fb.x, fb.y,
		absf(focus.x - pf.x), absf(focus.y - pf.y)])


## 싸움 틀(M4 반복 2 리뷰 수정, 심사 3 — 렌더 전용, 시뮬은 카메라를 읽지 않는다): P3 에서 머리(금 간 모습)가 화면 위 보스 막대·시계 뒤에
## 숨어 예고의 출처가 안 보였다(m4i2_1118). 머리 그림 가운데(하늘이면 띄운 자리)가 화면 안 위쪽 HUD 띠(hud.top_bottom + FIGHT_TOP_GAP)
## 위에 있으면 그만큼 화면을 위로 끈다(상한 FIGHT_CAP_Y, GameCamera.frame_bias — 추종·룩어헤드는 그대로, 3/s 평활).
## 화면 위로 멀리 나간 머리(가장자리 표지가 맡음)는 쫓지 않는다. 끌림 틀(등장·전환·처치)이 걸리면 카메라가 이것을 거둔다.
func _fight_frame(on: bool) -> void:
	var cam: Camera2D = Game.camera
	if cam == null or not is_instance_valid(cam) or not (&"frame_bias" in cam):
		return
	var want: Vector2 = Vector2.ZERO
	if on:
		var r: Node = _renderer()
		var hs: Vector2 = r.call(&"head_screen_pos") if r != null and r.has_method(&"head_screen_pos") else Vector2.INF
		if hs.x < INF:
			var cur: Vector2 = cam.call(&"frame_bias_now") if cam.has_method(&"frame_bias_now") else Vector2.ZERO
			var vs: Vector2 = get_viewport().get_visible_rect().size
			var s0: float = hs.y + cur.y                     # 틀이 없을 때의 머리 화면 y(되먹임 없이)
			var hud: Object = _hud()
			var hb: float = float(hud.call(&"top_bottom")) if hud != null and hud.has_method(&"top_bottom") else 56.0
			if hud != null and hud.has_method(&"msg_bottom"):
				hb = maxf(hb, float(hud.call(&"msg_bottom")))     # 글 칸이 떠 있으면 그 아래로(M5 반복 2 H)
			var safe: float = hb + FIGHT_TOP_GAP
			if hs.x > -24.0 and hs.x < vs.x + 24.0 and s0 > -40.0 and s0 < safe:
				want.y = -clampf(safe - s0, 0.0, FIGHT_CAP_Y)
	if cam.get(&"frame_bias") != want:
		cam.set(&"frame_bias", want)
	stat_fight_bias = want.y
	if want.y < 0.0:
		_ff_frames += 1
		_ff_max = maxf(_ff_max, -want.y)


var _rnd_node: Node = null


## 흑룡 렌더러(그룹 dragon_renderer, 판마다 하나 — 한 번 찾아 둔다).
func _renderer() -> Node:
	if _rnd_node == null or not is_instance_valid(_rnd_node):
		_rnd_node = get_tree().get_first_node_in_group(&"dragon_renderer") if is_inside_tree() else null
	return _rnd_node


## 등장 포효 틀(렌더 전용 — 시뮬은 카메라를 읽지 않는다). 재설계 M5 Q 로 다시 짬: 반복 2 의 FACE_TOP·FACE_HUD_X 규칙은
## 얼굴 가운데 한 점만 봐서 사슴뿔(얼굴 위 ≈ 90px)이 무기 칸 옆에, 코끝이 이름 띠 왼쪽 끝에 닿았다(m4i2f_1004 — 봇은 그림자를 피해
## 아래 오른쪽으로 약 5u 걸어 포효 머리가 무당 왼쪽 위에 선다). 이제 머리 그림 전체(사슴뿔·턱·코끝 표본점, 렌더러 머리 변환)의
## 화면 상자를 구해, 무당 화면 자리 P 를 고른다:
##   · 무당: 가장자리 FRAME_FLOOR(40)px 안(처치 틀과 같게 카메라 focus_margin 도 그만큼 — 60 이면 봇처럼 그림자를 피해 걸어간 무당과
##     머리를 한 화면에 여백째 못 담았다) + 이름 띠 밑에 들지 않음(머리 꼭대기 ≥ 띠 아래 + ENT_BAND_GAP)
##   · 머리 상자: 화면 안(가장자리 RF_EDGE px), 무기 칸·시계에서 RF_HUD_GAP px 밖, 이름 띠와 겹치지 않음, Lv 칸과 겹치지 않음
## 모두 축 나란한 상자라 답은 후보 x·y(기본 자리·경계·각 칸 가장자리) 격자 위에 있다 → 격자 점마다 벌점(겹친 깊이 × 무게 +
## 화면 밖 깊이)을 재 가장 작은 것, 같으면 기본 자리(가운데)에 가까운 것. 다 지킬 수 없으면 벌점이 가장 작은 자리(위계: 무당 >
## 이름 띠 > 무기 칸·시계 > 화면 안). 단계 2 뒤쪽(진행 0.35~0.85)부터 시뮬이 정한 포효 머리 자리로 미리 끌어 포효 첫 프레임에 틀이
## 서 있게. 끌림 평활은 RF_RATE.
func _entrance_frame(d: Node) -> void:
	var now: float = Game.time_sec()
	var w: float = 0.0
	if _stage == 2 and d != null and d.has_method(&"entrance_t"):
		w = smoothstep(0.35, 0.85, _df(d, &"entrance_t", 0.0))
	elif _stage == 3:
		w = 1.0
	elif _stage == 4 and _stage_t0[4] > -50.0:
		w = 1.0 - smoothstep(0.3, 0.9, now - _stage_t0[4])
	var cam: Camera2D = Game.camera
	if w <= 0.0 or d == null or not d.has_method(&"head_pos") or cam == null or not is_instance_valid(cam) or not cam.has_method(&"view_half"):
		if _ent_pull_on:
			_ent_pull_on = false
			_cam_off()
			_rf_log()
		return
	_ent_pull_on = true
	var pf: Vector2 = _cam_target(cam)
	var half: Vector2 = cam.call(&"view_half")
	var vs: Vector2 = half * 2.0
	var box: Rect2 = _roar_head_box(d)
	var lift: float = 23.0
	var pl: Node2D = Game.player
	if pl != null and is_instance_valid(pl):
		var lv: Variant = pl.get(&"cam_lift")
		if lv is int or lv is float:
			lift = float(lv)
	var fm: float = FRAME_FLOOR
	var nr: Rect2 = _name_rect(vs)
	var p_lo: Vector2 = Vector2(fm, maxf(fm, nr.end.y + ENT_BAND_GAP + lift))
	var p_hi: Vector2 = Vector2(maxf(fm, vs.x - fm), maxf(fm, vs.y - fm))
	p_lo.y = minf(p_lo.y, p_hi.y)
	var p: Vector2 = _rf_solve(box, pf, vs, nr, p_lo, p_hi)
	# 무당 화면 자리 p → 카메라 가운데 = pf − p + half(끌림 k 1, 상한은 카메라가 화면에서 구한다)
	_cam_drive(pf - p + half, w, 1.0, Vector2.ZERO, FRAME_FLOOR, RF_RATE)
	if Game.autotest and (_stage == 3 or (_stage == 4 and now - _stage_t0[4] < 0.3)):
		_rf_measure(box, vs)
	if Game.autotest and not _ent_logged and _stage == 3 and now - _stage_t0[3] >= 0.4:
		_ent_logged = true
		var ct: Transform2D = get_viewport().get_canvas_transform()
		var sb: Rect2 = ct * box
		var sp: Vector2 = ct * pf
		_log("entrance frame head_box=(%.0f,%.0f %.0fx%.0f) pl=(%.0f,%.0f) want_pl=(%.0f,%.0f) pl_top=%.0f band_bot=%.0f" % [sb.position.x, sb.position.y,
			sb.size.x, sb.size.y, sp.x, sp.y, p.x, p.y, sp.y - lift, nr.end.y])


## 머리 그림 표본점(머리 로컬 px, 배율 1 — dragon_renderer._build_shapes: x = 앞(코), y = 아래). 가까운·먼 사슴뿔 끝, 뒷머리 갈기
## 다발 5 올 끝(포효 때 부풂 + 물결 몫 여유), 정수리·눈썹, 코끝, 벌린 아래턱 끝·턱 밑. 머리 그림의 바깥 테두리(수염 가닥은 빼고).
const RF_PTS: Array[Vector2] = [Vector2(-68, -64), Vector2(-64, -74), Vector2(-41, -82), Vector2(-33, -86), Vector2(-23, -75),
	Vector2(-6, -60), Vector2(2, -64), Vector2(-60, -68), Vector2(-62, -44), Vector2(-84, -8), Vector2(-76, 22), Vector2(-50, 40),
	Vector2(-24, 40), Vector2(-30, -45), Vector2(0, -38), Vector2(24, -30), Vector2(64, -8), Vector2(64, 10), Vector2(56, 34),
	Vector2(24, 36)]
const RF_PAD: float = 2.0                  # 머리 상자 여유(px)
const RF_EDGE: float = 4.0                 # 머리 상자가 화면 가장자리에서 떨어질 최소 px
const RF_HUD_GAP: float = 40.0             # 머리 상자와 무기 칸·시계 사이 최소 px(640×360 내부 px)
const RF_SKY_SCALE: float = 0.18          # dragon_renderer.SKY_SCALE·SKY_LIFT_PX 와 같게(높이 1 = 크기 +18%, 위로 30px)
const RF_SKY_LIFT: float = 30.0
const RF_RATE: float = 20.0                # 포효 틀 끌림 평활 1/s(카메라 기본 12 — 0.15초에 95%)
const RF_NAME_GAP: float = 24.0            # 고를 때 이름 띠 둘레 여유(px) — 싸움 첫 0.3초 머리가 움직이기 시작해도 띠에 닿지 않게(10 이면 6px, 18 이면 1px 겹침)
const RF_LAG: float = 10.0                 # 고를 때만 더하는 여유(px): 카메라 끌림 평활(12/s)이 걷는 무당·도는 머리를 쫓으며 늦는 몫
                                           # (봇 약 3u/s → 96px/s ÷ 12 = 8px, m5q_roar_b2 에서 잰 늦음 8px)


## 포효 머리 그림의 월드 상자. 단계 2(아직 내려오는 중)는 시뮬이 정한 포효 자리 + 무당 쪽 방향(렌더러가 포효 때 그쪽으로 돈다),
## 그 뒤는 렌더러의 실제 머리 변환(_xf_head — 뒤집기·배율 포함). 렌더러가 없으면 시뮬 머리 자리·방향.
func _roar_head_box(d: Node) -> Rect2:
	var xf: Transform2D = Transform2D.IDENTITY
	var ok: bool = false
	if _stage >= 3:
		var r: Node = _renderer()
		if r != null:
			var v: Transform2D = r.call(&"head_xform") as Transform2D if r.has_method(&"head_xform") else Transform2D.IDENTITY
			if v != Transform2D.IDENTITY:
				xf = v
				ok = true
	if not ok:
		var hp: Vector2 = _head_px(d)
		if _stage == 2 and d.has_method(&"roar_head_end"):
			var e: Vector2 = _dv2(d, &"roar_head_end", Vector2.INF)
			if e.x < INF:
				hp = e
		var dd: Vector2 = _dv2(d, &"head_dir", Vector2.RIGHT)
		var pp: Vector2 = _player_px()
		if pp.distance_squared_to(hp) > 1.0:
			dd = (pp - hp).normalized()
		var fy: float = 1.0 if dd.x >= 0.0 else -1.0
		# 렌더러의 지금 머리 배율(하늘 높이 평활 — 단계 2 끝에 약 1.08, 포효 0.4초 동안 1 로 내려옴)과 그만큼 위로 띄움을 그대로 쓴다.
		# 높이를 0 으로 잡으면 포효 첫 프레임 실제 상자가 예측보다 약 23px 위라 끌림이 늦었다(m5q_roar_j2).
		var hs: float = 1.0
		var r2: Node = _renderer()
		if r2 != null and r2.has_method(&"head_scale") and r2.has_method(&"head_k"):
			var hv: float = float(r2.call(&"head_scale"))
			var kv: float = float(r2.call(&"head_k"))
			if kv > 0.0:
				hs = hv
				hp.y -= maxf(0.0, hs / kv - 1.0) / RF_SKY_SCALE * RF_SKY_LIFT
		xf = Transform2D(dd * hs, Vector2(-dd.y, dd.x) * (fy * hs), hp)
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for q: Vector2 in RF_PTS:
		var wp: Vector2 = xf * q
		lo = lo.min(wp)
		hi = hi.max(wp)
	return Rect2(lo - Vector2(RF_PAD, RF_PAD), hi - lo + Vector2(RF_PAD, RF_PAD) * 2.0)


## 이름 띠 화면 사각형(_draw_name 과 같은 셈 — 띠 가로 = 이름·둘째 줄 중 긴 것 + 120, 최소 250).
func _name_rect(vs: Vector2) -> Rect2:
	var tw: float = _f_brush.get_string_size(_name_ko, HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x if _f_brush != null else 120.0
	var sw: float = _f_body.get_string_size(_name_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if (_name_sub != "" and _f_body != null) else 0.0
	var bw: float = maxf(maxf(tw, sw) + 120.0, 250.0)
	var bh: float = NAME_BH if _name_sub != "" else 72.0
	return Rect2(roundf(roundf(vs.x * 0.5) + _name_dx - bw * 0.5), _top_y() + NAME_TOP, bw, bh)


## 이름 띠 가로 자리(M5 반복 2 리뷰 수정, 심사 7): 화면 가운데 띠가 용의 목을 덮었다 → 머리 반대쪽으로 NAME_SHIFT 만큼 비켜 앉는다.
## 등장 2단계(시뮬이 포효 자리를 정한 뒤)에 한 번 정한다 — 포효 틀(_rf_solve)과 글이 같은 자리를 본다.
const NAME_SHIFT: float = 150.0
var _name_dx: float = 0.0
var _name_set: bool = false


func _name_side(d: Node) -> void:
	var hx: float = _head_px(d).x
	if d != null and d.has_method(&"roar_head_end"):
		var e: Vector2 = _dv2(d, &"roar_head_end", Vector2.INF)
		if e.x < INF:
			hx = e.x
	_name_dx = NAME_SHIFT if hx <= _player_px().x else -NAME_SHIFT


## 피할 화면 칸(640×360 내부 px — hud.gd 스테이지 1 배치): 0 왼쪽 위 무기 6칸(6 + i×20, 7, 18×18)·아이템 칸(y 31~47) + RF_HUD_GAP,
## 1 위 가운데 큰 시계(기준선 26, 24px ×2 — 화면 가운데 ±45) + RF_HUD_GAP, 2 이름 띠 + RF_NAME_GAP, 3 오른쪽 위 Lv·점수 칸 + 2.
## 0·1 은 + RF_LAG(카메라가 늦는 몫).
func _rf_obstacles(vs: Vector2, nr: Rect2) -> void:
	_rf_obs[0] = _rf_tl_rect().grow(RF_HUD_GAP + RF_LAG)
	_rf_obs[1] = _rf_clock_rect(vs).grow(RF_HUD_GAP + RF_LAG)
	_rf_obs[2] = nr.grow(RF_NAME_GAP)
	_rf_obs[3] = Rect2(vs.x - 50.0, 0.0, 50.0, 34.0).grow(2.0)


## HUD 칸(재설계 M5 통합 R-Q1: hud.top_left_rect·clock_rect 를 읽는다 — HUD 배치가 바뀌면 따라간다). HUD 가 없으면 같은 값.
func _rf_tl_rect() -> Rect2:
	var hud: Object = _hud()
	if hud != null and hud.has_method(&"top_left_rect"):
		return hud.call(&"top_left_rect") as Rect2
	return Rect2(5.0, 6.0, 121.0, 42.0)


func _rf_clock_rect(vs: Vector2) -> Rect2:
	var hud: Object = _hud()
	if hud != null and hud.has_method(&"clock_rect"):
		return hud.call(&"clock_rect") as Rect2
	return Rect2(roundf(vs.x * 0.5) - 45.0, 2.0, 90.0, 28.0)


## 무당 화면 자리 p 고르기(위 머리말). box = 머리 월드 상자, pf = 카메라 대상점, p_lo·p_hi = 무당 자리 범위.
func _rf_solve(box: Rect2, pf: Vector2, vs: Vector2, nr: Rect2, p_lo: Vector2, p_hi: Vector2) -> Vector2:
	_rf_obstacles(vs, nr)
	var o: Vector2 = box.position - pf       # 무당 자리 p 에서 머리 상자 왼쪽 위까지
	var s: Vector2 = box.size
	var p0: Vector2 = Vector2(clampf(vs.x * 0.5, p_lo.x, p_hi.x), clampf(vs.y * 0.5, p_lo.y, p_hi.y))
	var e: float = RF_EDGE + RF_LAG * 0.5
	_rf_xs.clear()
	_rf_ys.clear()
	_rf_xs.append(p0.x)
	_rf_ys.append(p0.y)
	_rf_xs.append(p_lo.x)
	_rf_xs.append(p_hi.x)
	_rf_ys.append(p_lo.y)
	_rf_ys.append(p_hi.y)
	_rf_xs.append(e - o.x)
	_rf_xs.append(vs.x - e - o.x - s.x)
	_rf_ys.append(e - o.y)
	_rf_ys.append(vs.y - e - o.y - s.y)
	for k in _rf_obs.size():
		var ob: Rect2 = _rf_obs[k]
		_rf_xs.append(ob.position.x - o.x - s.x - 1.0)
		_rf_xs.append(ob.end.x - o.x + 1.0)
		_rf_ys.append(ob.position.y - o.y - s.y - 1.0)
		_rf_ys.append(ob.end.y - o.y + 1.0)
	var best: Vector2 = p0
	var best_sc: float = INF
	for x: float in _rf_xs:
		if x < p_lo.x or x > p_hi.x:
			continue
		for y: float in _rf_ys:
			if y < p_lo.y or y > p_hi.y:
				continue
			var sc: float = _rf_pen(Rect2(o + Vector2(x, y), s), vs, e) * 1000.0 + Vector2(x, y).distance_to(p0)
			if sc < best_sc:
				best_sc = sc
				best = Vector2(x, y)
	return best


## 머리 화면 상자 b 의 벌점: 칸마다 겹친 깊이(작은 쪽 축) × 무게 + 화면 가장자리 e px 밖으로 나간 깊이.
func _rf_pen(b: Rect2, vs: Vector2, e: float) -> float:
	var pen: float = 0.0
	for k in _rf_obs.size():
		var ob: Rect2 = _rf_obs[k]
		var dx: float = minf(b.end.x, ob.end.x) - maxf(b.position.x, ob.position.x)
		var dy: float = minf(b.end.y, ob.end.y) - maxf(b.position.y, ob.position.y)
		if dx > 0.0 and dy > 0.0:
			pen += minf(dx, dy) * _rf_w[k]
	pen += maxf(0.0, e - b.position.x) + maxf(0.0, e - b.position.y)
	pen += maxf(0.0, b.end.x - (vs.x - e)) + maxf(0.0, b.end.y - (vs.y - e))
	return pen


## 검사 수치(--autotest): 실제 화면(캔버스 변환)에서 머리 상자와 무기 칸·시계 사이 틈(최솟값), 이름 띠와 겹친 깊이·화면 밖 깊이(최댓값).
## 포효(단계 3)와 싸움 첫 0.3초만 — 그 뒤는 틀이 풀리며 싸움 틀이 맡는다. 640×360 창·1배속(vis_capture LEAD 로 등장 전부터)에서만
## 뜻이 있다(헤드리스 ×10 은 카메라 평활이 실시간이라 몇 프레임만 잰다 — view·speed 를 함께 적는다).
func _rf_measure(box: Rect2, vs: Vector2) -> void:
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var b: Rect2 = ct * box
	var tl: Rect2 = _rf_tl_rect()
	var clk: Rect2 = _rf_clock_rect(vs)
	_rf_n += 1
	_rf_gap_tl = minf(_rf_gap_tl, _rect_gap(b, tl))
	_rf_gap_clk = minf(_rf_gap_clk, _rect_gap(b, clk))
	var nr: Rect2 = _name_rect(vs)
	if _name_t0 > -50.0 and Game.time_sec() - _name_t0 < _name_end():
		var dx: float = minf(b.end.x, nr.end.x) - maxf(b.position.x, nr.position.x)
		var dy: float = minf(b.end.y, nr.end.y) - maxf(b.position.y, nr.position.y)
		if dx > 0.0 and dy > 0.0:
			_rf_name_ovl = maxf(_rf_name_ovl, minf(dx, dy))
	_rf_off = maxf(_rf_off, maxf(maxf(-b.position.x, -b.position.y), maxf(b.end.x - vs.x, b.end.y - vs.y)))
	_rf_box = b


## 두 사각형 사이 틈(px, 겹치면 음수 = 겹친 깊이). 축마다 틈 중 큰 것(체비쇼프) — 가까운 모서리 사이 거리의 하한.
static func _rect_gap(a: Rect2, b: Rect2) -> float:
	var gx: float = maxf(b.position.x - a.end.x, a.position.x - b.end.x)
	var gy: float = maxf(b.position.y - a.end.y, a.position.y - b.end.y)
	return maxf(gx, gy)


func _rf_log() -> void:
	if not Game.autotest or _rf_n <= 0:
		return
	var vs: Vector2 = get_viewport().get_visible_rect().size
	_log("roar frame frames=%d gap_weapons_min=%.0f gap_clock_min=%.0f name_overlap_max=%.0f offscreen_max=%.0f last_box=(%.0f,%.0f %.0fx%.0f) view=%.0fx%.0f speed=%d" % [
		_rf_n, _rf_gap_tl, _rf_gap_clk, _rf_name_ovl, _rf_off, _rf_box.position.x, _rf_box.position.y, _rf_box.size.x, _rf_box.size.y,
		vs.x, vs.y, Game.sim_speed])
	_rf_n = 0


## 카메라 대상점(GameCamera._target_point 와 같은 무당 보간 발 − cam_lift). 없으면 무당 그림 자리.
func _cam_target(_cam: Camera2D) -> Vector2:
	var p: Node2D = Game.player
	if p != null and is_instance_valid(p):
		var ip: Variant = p.get(&"interp_pos")
		var lift: Variant = p.get(&"cam_lift")
		if ip is Vector2:
			return (ip as Vector2) - Vector2(0.0, float(lift) if (lift is int or lift is float) else 0.0)
	return _player_px()


## GameCamera 끌림 구동(M4 반복 2 API: focus_k·focus_cap). 옛 카메라(속성 없음)면 옛 길.
## margin 을 주면(CAM_KEEP 이 아니면 — 음수면 무당이 화면 밖으로 그만큼 나가도 된다, 흰 용 틀) 카메라의 무당 여백 상한(focus_margin)을 그 값으로 — 처치 틀이 FRAME_FLOOR 로 내려갈 때. _cam_off 가 되돌린다.
## rate > 0 이면 끌림 평활 빠르기(focus_rate, 1/s)를 그 값으로 — 포효 틀이 걷는 무당·도는 머리를 덜 늦게 쫓게. _cam_off 가 되돌린다.
func _cam_drive(pt: Vector2, w: float, k: float, cap: Vector2, margin: float = CAM_KEEP, rate: float = -1.0) -> void:
	var cam: Camera2D = Game.camera
	if cam == null or not is_instance_valid(cam) or not (&"focus_w" in cam):
		return
	if not (&"focus_k" in cam):
		_cam_focus_legacy(pt, w)
		return
	if &"focus_margin" in cam:
		if margin != CAM_KEEP:
			if _cam_m0 < 0.0:
				_cam_m0 = float(cam.get(&"focus_margin"))
			cam.set(&"focus_margin", margin)
		elif _cam_m0 >= 0.0:
			cam.set(&"focus_margin", _cam_m0)
			_cam_m0 = -1.0
	if &"focus_rate" in cam:
		if rate > 0.0:
			if _cam_r0 < 0.0:
				_cam_r0 = float(cam.get(&"focus_rate"))
			cam.set(&"focus_rate", rate)
		elif _cam_r0 >= 0.0:
			cam.set(&"focus_rate", _cam_r0)
			_cam_r0 = -1.0
	cam.set(&"focus_pt", pt)
	cam.set(&"focus_k", k)
	cam.set(&"focus_cap", cap)
	cam.set(&"focus_w", clampf(w, 0.0, 1.0))


func _cam_off() -> void:
	var cam: Camera2D = Game.camera
	if cam == null or not is_instance_valid(cam) or not (&"focus_w" in cam):
		return
	if _cam_m0 >= 0.0 and &"focus_margin" in cam:
		cam.set(&"focus_margin", _cam_m0)
		_cam_m0 = -1.0
	if _cam_r0 >= 0.0 and &"focus_rate" in cam:
		cam.set(&"focus_rate", _cam_r0)
		_cam_r0 = -1.0
	if float(cam.get(&"focus_w")) != 0.0:
		cam.set(&"focus_w", 0.0)


func _cam_focus_legacy(pt: Vector2, w: float) -> void:
	var cam: Camera2D = Game.camera
	if cam == null or not is_instance_valid(cam) or not (&"focus_w" in cam):
		return
	if w <= 0.0:
		_cam_off()
		return
	cam.set(&"focus_pt", pt)
	cam.set(&"focus_w", w)


## 전환 1(P1 → P2) 카메라 끌림(M4 반복 1 리뷰 수정, 렌더 전용 — 시뮬은 카메라를 읽지 않는다): 용이 무적 1.5초 동안 하늘로 솟으며
## 굿청 테두리(8.4u)로 날아가는 첫 장면이 화면 밖에서 지나갔다(m4_it1 10:41, 가장자리 자홍 표지만). 머리 쪽으로 TR_PULL_W 만큼
## 끌었다가(차이 × 0.6, 상한 TR_PULL_CAP → 가로 ≤ 105px · 세로 ≤ 50px, 무당은 늘 화면 안) 전환 끝에 돌려놓는다.
func _trans_pull(d: Node) -> void:
	var t: float = _df(d, &"transition_t", 0.0)
	var w: float = TR_PULL_W * smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.7, 1.0, t))
	_tr_pull_on = w > 0.0
	if w <= 0.0:
		_cam_off()
		return
	_cam_drive(_head_px(d), w, 0.6, TR_PULL_CAP)


## 흰 용 출발 자리: 렌더러(A)의 white_origin() 이 있으면 그것, 없으면 렌더러가 승천 첫 프레임에 고정한 _white_o(읽기만), 그것도 없으면 승천 첫 프레임에 렌더러와 같은 식으로
## 한 번 정한 자리(죽은 자리를 그때 화면 안으로 — 가로 여백 PILLAR_MX, 위 80 · 아래 34px). 승천 전이면 INF.
func _white_origin_now() -> Vector2:
	var r: Node = get_tree().get_first_node_in_group(&"dragon_renderer") if is_inside_tree() else null
	if r != null:
		var v: Variant = r.call(&"white_origin") if r.has_method(&"white_origin") else r.get(&"_white_o")
		if v is Vector2 and (v as Vector2).x < INF:
			return v
	return _white_o


func _white_origin_latch() -> void:
	if _white_o.x < INF:
		return
	var v: Rect2 = _view()
	_white_o = Vector2(roundf(clampf(_death_pos.x, v.position.x + PILLAR_MX, v.end.x - PILLAR_MX)),
		roundf(clampf(_death_pos.y, v.position.y + 80.0, v.end.y - 34.0)))


func _now_beat() -> float:
	return float(Game.beat_tick - _death_bt0) / float(K.TICK_HZ) if _death_bt0 >= 0 else -1.0


func _log(msg: String) -> void:
	if Game.autotest:
		# 신호 처리 중엔 쌓기만(콘솔 쓰기·flush 가 처리기·시뮬 틱 시간에 안 들게) — 다음 _process 첫머리에 한 번에
		_log_q.append("[dragon_cine] %s %s" % [K.fmt_time(Game.time_sec()), msg])


func _log_flush() -> void:
	if not _log_q.is_empty():
		print("\n".join(_log_q))
		_log_q.clear()


# ─── 소리 ──────────────────────────────────────────────────────────────

## 합성 소리 한 번. delay_sim = 시뮬 초(배속으로 나눠 실초). 없는 id 는 조용히 건너뛴다.
## pat: 여러 원 패턴(꼬리·낙뢰·불비)의 뒤 소리면 그 패턴 id — 무당이 한 번 맞아 남은 원이 거둬지면(B 의 pacing.one_hit) 울리지 않는다.
func _sfx(id: StringName, vol: float = 0.0, pitch: float = 1.0, delay_sim: float = 0.0, pat: StringName = &"") -> void:
	var d: int = Audio.def_of(id)
	if d < 0:
		return
	var dl: float = delay_sim / float(maxi(1, Game.sim_speed))
	if dl <= 0.004:
		Audio.play_def(d, vol, pitch)
	elif _sq_n < SQ_CAP:
		# 늦춘 소리는 이 노드의 작은 줄에 넣고 _process 에서 낸다(M4 반복 2 D): Audio.schedule 은 요청마다 64칸 줄을 두 번 훑어
		# 패턴 신호 처리기(시뮬 틱 안)에서 소리 6개 = ~0.1ms 였다(불비 dr_fire_rain). 소리 나는 때는 같은 실시간 시계(Audio.now).
		_sq_t[_sq_n] = Audio.now() + dl
		_sq_d[_sq_n] = d
		_sq_v[_sq_n] = vol
		_sq_p[_sq_n] = pitch
		_sq_pat[_sq_n] = pat
		_sq_t0[_sq_n] = Game.game_tick
		_sq_due[_sq_n] = Game.game_tick + roundi(delay_sim * float(K.TICK_HZ))
		_sq_n += 1
	else:
		Audio.schedule(dl, d, vol, pitch)
	Audio.note_ext(d, dl)


## 늦춘 소리 줄 비우기(_process, 프레임마다): 때가 된 것을 낸다(순서 무관 — 같은 프레임 안).
## 패턴 뒤 소리(pat 있음)는 울리기 직전에 B 의 한 번 맞음 거둠(one_hit_src·one_hit_tick)을 본다: 그 패턴이 시작한 뒤 거둬졌고
## 이 소리의 터짐 틱이 맞은 틱 + 무적(combat_core player.iframe_hit) 뒤면 원이 없으니 울리지 않는다(B 요청 R-5).
func _sq_drain() -> void:
	var now: float = Audio.now()
	var hit_src: StringName = &""
	var hit_tick: int = -1
	var hit_read: bool = false
	var i: int = 0
	while i < _sq_n:
		if _sq_t[i] <= now:
			var play: bool = true
			if _sq_pat[i] != &"":
				if not hit_read:
					hit_read = true
					var dr: Node = _dragon()
					if dr != null and dr.has_method(&"one_hit_src") and dr.has_method(&"one_hit_tick"):
						hit_src = dr.call(&"one_hit_src")
						hit_tick = int(dr.call(&"one_hit_tick"))
				if hit_src == _sq_pat[i] and hit_tick >= _sq_t0[i] and _sq_due[i] > hit_tick + _iframe_ticks:
					play = false
					stat_sq_skipped += 1
			if play:
				Audio.play_def(_sq_d[i], _sq_v[i], _sq_p[i])
			_sq_n -= 1
			_sq_t[i] = _sq_t[_sq_n]
			_sq_d[i] = _sq_d[_sq_n]
			_sq_v[i] = _sq_v[_sq_n]
			_sq_p[i] = _sq_p[_sq_n]
			_sq_pat[i] = _sq_pat[_sq_n]
			_sq_t0[i] = _sq_t0[_sq_n]
			_sq_due[i] = _sq_due[_sq_n]
		else:
			i += 1


## M 의 렌더러 훅(있으면): 포효·전환 강조 — 갈기 부풂 + 흰 테.
func _flare(sec: float) -> void:
	var r: Node = get_tree().get_first_node_in_group(&"dragon_renderer") if is_inside_tree() else null
	if r != null and r.has_method(&"cine_flare"):
		r.call(&"cine_flare", sec)


func _shake(trauma: float, kick_px: int, dir: Vector2, boss_sec: float) -> void:
	Juice.allow_boss_shake(boss_sec)
	Juice.add_trauma(trauma)
	if kick_px > 0:
		Juice.kick(dir if dir != Vector2.ZERO else Vector2.DOWN, kick_px)


func _claim_center(sec: float) -> bool:
	return Juice.claim_center(CENTER_OWNER, CENTER_PRIO, sec)


func _release_center() -> void:
	Juice.release_center(CENTER_OWNER)


# ─── 신호 ──────────────────────────────────────────────────────────────

func _on_entrance(stage: int, p: Dictionary) -> void:
	_active = true
	_gone = false
	var now: float = Game.time_sec()
	_stage = clampi(stage, 1, 4)
	_stage_t0[_stage] = now
	var pp: Variant = p.get("pos", null)
	if pp is Vector2:
		_ent_pos = pp
	var pd: Variant = p.get("dir", null)
	if pd is Vector2 and (pd as Vector2) != Vector2.ZERO:
		_ent_dir = (pd as Vector2).normalized()
	var pc: Variant = p.get("arena_center", null)
	if pc is Vector2:
		_arena_c = pc
	match _stage:
		1:
			# 그림자가 굿청 위를 돈다: 먼 포효가 다가온다(정적을 깨는 첫 소리)
			_sh_a0 = _rng.randf_range(0.0, TAU)
			_sfx(&"sfx_dragon_roar_far", -1.0, 0.92)
		2:
			_sfx(&"sfx_dragon_dash", -3.0, 0.85)
			_sfx(&"sfx_dragon_scales", -2.0, 1.0, _ent_descend_sec * 0.35)
		3:
			var hp: Vector2 = _head_px(_dragon())
			_sfx(&"sfx_dragon_roar", 1.0)
			_ring_add(hp, _roar_r, 0.5, R_ROAR)
			_ring_add(hp, _roar_r * 0.72, 0.62, R_GOLD)
			_ring_add(hp, 3.0 * K.UNIT_PX, 0.55, R_DUST)
			_shake(0.65, 2, _ent_dir, 0.9)
			_flare(0.8)
			_name_t0 = now
			_name_cut = -1.0
		4:
			_ring_t0 = now
			var hp4: Vector2 = _head_px(_dragon())
			var c: Vector2 = _arena_c
			_reveal_ang = (hp4 - c).angle() if hp4.distance_squared_to(c) > 4.0 else 0.0
			_sfx(&"sfx_dragon_scales", -6.0, 1.15)
	_log("entrance stage=%d" % _stage)


func _on_phase(ph: int, _r: float) -> void:
	_active = true
	var d: Node = _dragon()
	var hp: Vector2 = _head_px(d)
	match ph:
		1:
			if _ring_t0 < -50.0:
				_ring_t0 = Game.time_sec()
		2:
			# 전환 1: 포효 + 밀어내기 + 솟구침 → 먹구름 + 큰 번개
			_sfx(&"sfx_dragon_roar", 0.0, 1.06)
			_sfx(&"sfx_dragon_dash", -4.0, 0.8, 0.35)
			_ring_add(hp, _trans_r, 0.45, R_ROAR)
			_shake(0.4, 1, Vector2.DOWN, 0.6)
			_flare(1.0)
			_flash_queue(_rt + 0.55 / float(maxi(1, Game.sim_speed)), 1.0)
			_sfx(&"sfx_dragon_thunder", -3.0, 0.9, 0.6)
		3:
			# 전환 2: 포효 + 비늘이 갈라지는 소리 → 불타는 용·불 금줄
			_sfx(&"sfx_dragon_roar", 0.0, 0.94)
			_sfx(&"sfx_dragon_seg_pop", -2.0, 0.55, 0.15)
			_sfx(&"sfx_dragon_scales", -1.0, 0.7, 0.1)
			_ring_add(hp, _trans_r, 0.45, R_ROAR)
			_shake(0.4, 1, Vector2.DOWN, 0.6)
			_flare(1.0)
	_phase = ph
	_log("phase=%d" % ph)


## 패턴 소리(계약 §7.3 id). 예고 시작 틱에 받는다. 시각은 데이터(예고·간격·횟수) — 판정 기하는 hazards(L)가 그린다.
func _on_pattern(pat: StringName, tele: float, p: Dictionary) -> void:
	var pd: Dictionary = _pat.get(String(pat), {}) as Dictionary
	match pat:
		&"dr_charge":
			_sfx(&"sfx_dragon_scales", -3.0, 1.0)
			_sfx(&"sfx_dragon_dash", 0.0, 1.0, tele)
		&"dr_breath":
			_sfx(&"sfx_dragon_breath_charge", -2.0, 1.0 / clampf(tele, 0.6, 1.4))
			_sfx(&"sfx_dragon_breath", 0.0, 1.0, tele)
		&"dr_tail_slam":
			var n: int = int(p.get("count", pd.get("count", 3)))
			var iv: float = float(pd.get("interval", 0.35))
			for k in clampi(n, 1, 6):
				_sfx(&"sfx_dragon_slam", -1.0 - float(k), 1.0 + 0.06 * float(k), tele + iv * float(k), pat)
		&"dr_orb_barrage":
			_sfx(&"sfx_dragon_orb", -2.0)
			var rings: int = int(p.get("count", pd.get("rings", 3)))
			var ri: float = float(pd.get("ring_interval", 0.5))
			for k in clampi(rings, 1, 5):
				_sfx(&"sfx_dragon_orb", -9.0, 1.35 + 0.1 * float(k), tele + ri * float(k))
		&"dr_lightning":
			var n2: int = int(p.get("count", pd.get("count", 5)))
			var iv2: float = float(pd.get("interval", 0.45))
			for k in clampi(n2, 1, 8):
				var at: float = tele + iv2 * float(k)
				_sfx(&"sfx_dragon_thunder", -2.0 - 0.5 * float(k), 1.0 + 0.04 * float(k % 3), at, pat)
				_flash_queue(_rt + at / float(maxi(1, Game.sim_speed)), 0.55, Game.game_tick, Game.game_tick + roundi(at * float(K.TICK_HZ)))
		&"dr_dive":
			_sfx(&"sfx_dragon_roar_far", -4.0, 1.15)
			_sfx(&"sfx_dragon_dash", 0.0, 0.9, tele)
			_sfx(&"sfx_dragon_slam", 0.0, 0.8, tele + 0.12)
		&"dr_charge_breath":
			# 돌진(예고 tele) → 숨결(예고 tele). 숨결 시작은 돌진 길이/속도(dr_charge 수치)로 잡는다.
			var cd: Dictionary = _pat.get("dr_charge", {}) as Dictionary
			# 돌진 거리 = 길이 + 움찔 − 머리 반지름(dragon_boss._charge_step, 리뷰 수정)
			var dash_u: float = float(cd.get("length_u", 18.0)) + float(cd.get("recoil_u", 0.4)) - _num("body.head_hit_radius_u", 1.3)
			var dash_t: float = maxf(0.0, dash_u) / maxf(1.0, float(cd.get("dash_speed_u", 16.0)))
			_sfx(&"sfx_dragon_scales", -3.0, 1.1)
			_sfx(&"sfx_dragon_dash", 0.0, 1.05, tele)
			_sfx(&"sfx_dragon_breath_charge", -2.0, 1.1, tele + dash_t)
			_sfx(&"sfx_dragon_breath", 0.0, 1.05, tele * 2.0 + dash_t)
		&"dr_fire_rain":
			# 8:30 전조 불씨와 같은 소리(배운 소리를 다시 듣는다): 예고 숨 모음 −6dB, 떨어질 때 불 토함 −4dB 음높이 0.8
			var w: int = int(pd.get("waves", 3))
			var wi: float = float(pd.get("wave_interval", 0.8))
			for k in clampi(w, 1, 5):
				_sfx(&"sfx_dragon_breath_charge", -6.0 - float(k), 1.0, wi * float(k), pat)
				_sfx(&"sfx_dragon_breath", -4.0 - float(k), 0.8, tele + wi * float(k), pat)
		&"dr_coil":
			_sfx(&"sfx_dragon_scales", 0.0, 0.85)
			_sfx(&"sfx_dragon_scales", -2.0, 0.78, float(pd.get("dur", 3.0)) * 0.5)
		&"dr_summon":
			_sfx(&"sfx_dragon_roar_far", -8.0, 1.2)


func _on_died(pos: Vector2) -> void:
	_active = true
	_death_bt0 = Game.beat_tick
	_death_pos = pos
	_head_done = false
	_absorb = false
	_fl_q.fill(-1.0)
	_fl_s = 0.0
	_flash_begin()
	_pop_snd_next = -1.0
	_white_o = Vector2.INF
	_frame_log_i = 0
	_wh_prev = Vector2.INF
	_wh_c = Vector2.INF
	_wh_full = -1.0
	_wh_top_min = 999.0
	_wh_pl_out = 0.0
	_sfx(&"sfx_dragon_thud", 1.0)
	var hud: Object = _hud()
	if hud != null and hud.has_method(&"set_boss_bar"):
		hud.call(&"set_boss_bar", _name_ko, 0.0, null)
	_log("died bt0=%d" % _death_bt0)
	_log("fight_frame frames=%d max_px=%.0f" % [_ff_frames, _ff_max])


## 처치 흰 섬광(05 §5 "흰 섬광"): 알파 D_FLASH_A(데이터 death.flash_alpha 가 더 크면 그것, 0.6 상한) × 설정 flash_scale,
## D_FLASH_HOLD 실초 유지 뒤 D_FLASH_FADE 동안 사그라든다(한 번뿐 — 초당 3번 넘는 번쩍임 없음). 설정에서 번쩍임을 끄면 없다.
func _flash_begin() -> void:
	var sc: float = Juice.flash_scale if Juice.flash_enabled else 0.0
	_flash_a = clampf(maxf(D_FLASH_A, _d_flash_a), 0.0, 0.6) * clampf(sc, 0.0, 1.0)
	if _flash_a <= 0.01 or _flash_rect == null:
		_flash_t = -1.0
		return
	_flash_t = 0.0
	_flash_rect.color = Color(1.0, 0.99, 0.96, _flash_a)
	_flash_rect.visible = true


## 실시간(일시정지 중엔 멈춤). 히트스톱·슬로모션과 무관하게 같은 길이로 보인다.
func _flash_step(dt: float) -> void:
	if _flash_t < 0.0 or _flash_rect == null:
		return
	if not Game.is_sim_paused():
		_flash_t += dt
	var a: float = _flash_a
	if _flash_t > D_FLASH_HOLD:
		var u: float = clampf((_flash_t - D_FLASH_HOLD) / D_FLASH_FADE, 0.0, 1.0)
		a = _flash_a * (1.0 - u) * (1.0 - u)
	if _flash_t >= D_FLASH_HOLD + D_FLASH_FADE:
		_flash_t = -1.0
		_flash_rect.visible = false
		return
	_flash_rect.color.a = a


func _on_step(step: StringName, index: int, pos: Vector2) -> void:
	if step == &"seg":
		_seg_burst(pos, index)
	elif step == &"head":
		_head_burst(pos)


func _on_left(reason: StringName) -> void:
	_gone = true
	_stage = 0
	_name_t0 = -100.0
	_fight_frame(false)
	_fl_q.fill(-1.0)
	if _sh_on:
		_shadow_clear()
	var hud: Object = _hud()
	if hud != null and hud.has_method(&"clear_boss_bar") and reason != &"timeout":
		hud.call(&"clear_boss_bar")
	_log("left reason=%s" % reason)


# ─── 매 프레임 ─────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_log_flush()
	if _sq_n > 0:
		_sq_drain()
	if not _active:
		return
	var t0: int = Time.get_ticks_usec()
	var paused: bool = Game.is_sim_paused()
	if not paused:
		_rt += delta
	var d: Node = _dragon()
	var ph: int = _di(d, &"phase", _phase) if d != null and d.has_method(&"phase") else _phase
	var dying: bool = _death_bt0 >= 0
	var bt: float = _now_beat()
	# 0 등장 3초 + 이름 글 동안 가운데 글 자리를 쥔다(다른 위쪽 글이 끼지 않게 — 05 §2)
	if _stage >= 1 and _stage_t0[1] > -50.0:
		var ent_end: float = (_name_t0 + _name_sec) if _name_t0 > -50.0 else (_stage_t0[1] + _ent_shadow_sec + _ent_descend_sec + _name_sec)
		var left: float = ent_end - Game.time_sec()
		if left > 0.0:
			_claim_center(left)
	# 1 등장 그림자(후처리 층)
	if _stage == 1 or (_stage == 2 and Game.time_sec() - _stage_t0[2] < _ent_descend_sec * 0.6):
		_shadow_update(delta)
	elif _sh_on:
		_shadow_clear()
	# 2 HUD 보스 바(싸움 중)
	if d != null and not dying and (ph == 1 or ph == 2 or ph == 3):
		var hud: Object = _hud()
		if hud != null and hud.has_method(&"set_boss_bar"):
			hud.call(&"set_boss_bar", _name_ko, _df(d, &"hp_ratio", 1.0), d.call(&"phase_ticks"))
	# 이름 띠 밑에 머리 그림이 들면(포효가 끝나 움직이기 시작한 뒤) 글을 거둔다 — 위협을 덮지 않는다(M5 반복 2 H: 머리 한 점이 아니라 그림 상자로)
	_head_under_band = false
	if d != null and _name_t0 > -50.0 and Game.time_sec() - _name_t0 <= _name_sec:
		_head_under_band = (_phase >= 1 or _stage >= 4) and (get_viewport().get_canvas_transform() * _roar_head_box(d)).intersects(
			_name_rect(get_viewport().get_visible_rect().size))
		if _head_under_band and _name_cut < 0.0:
			_name_cut = maxf(Game.time_sec() - _name_t0, NAME_MIN_SEC)
	# 3 하늘(먹구름·불·새벽·번개)
	_sky_step(d, ph, delta, paused, bt)
	# 4 금줄(셰이더) — 싸움 시작부터, 처치 0.5초까지
	_ring_step(d, ph, delta, bt)
	# 5 처치 연출 박자 · 카메라 틀(렌더 전용)
	if dying:
		_flash_step(delta)
		_death_step(bt, delta)
		_death_lights(bt)
		_mother_figure(bt)
		_death_frame(d, bt)
	elif d != null and ph == 2 and _db(d, &"in_transition") and _di(d, &"transition_to", 0) == 2:
		_trans_pull(d)
	elif _tr_pull_on:
		_tr_pull_on = false
		_cam_off()
	elif _stage >= 2 and _stage <= 4 and ph <= 1:
		if not _name_set and (_stage >= 3 or _df(d, &"entrance_t", 0.0) >= 0.3):
			_name_set = true
			_name_side(d)
		_entrance_frame(d)
	elif _ent_pull_on:
		_ent_pull_on = false
		_cam_off()
		_rf_log()
	_fight_frame(d != null and not dying and ph >= 1 and ph <= 3 and not _tr_pull_on and not _ent_pull_on and not _db(d, &"in_transition"))
	# 6 입자·고리
	var adt: float = Game.anim_dt if not paused else 0.0
	if _p_live > 0:
		_particles_step(adt)
	_rings_step()
	_hi.queue_redraw()
	_lo.queue_redraw()
	_ui.queue_redraw()
	if dying:
		_mid.queue_redraw()
	# 계측(이번 프레임 처리 + 지난 프레임 그리기)
	var us: int = Time.get_ticks_usec() - t0 + _perf_frame
	_perf_frame = 0
	stat_last_us = us
	if dying:
		_perf_d_acc += us
		_perf_d_n += 1
		_perf_d_max = maxi(_perf_d_max, us)
	else:
		_perf_acc += us
		_perf_n += 1
		_perf_max = maxi(_perf_max, us)
	if Game.autotest:
		if _perf_next_log <= 0.0:
			_perf_next_log = Game.time_sec() + 120.0        # 첫 계측 프레임 — 한 줄 찍기는 120초 뒤·연출 끝
		elif _perf_log_now or Game.time_sec() >= _perf_next_log:
			_perf_next_log = Game.time_sec() + 120.0
			_perf_log_now = false
			_perf_print()


func _perf_print() -> void:
	if _perf_n <= 0:
		return
	var s: String = "[dragon] perf cine=%.3f/%.3f" % [float(_perf_acc) / float(_perf_n) / 1000.0, float(_perf_max) / 1000.0]
	if _perf_d_n > 0:
		s += " death=%.3f/%.3f" % [float(_perf_d_acc) / float(_perf_d_n) / 1000.0, float(_perf_d_max) / 1000.0]
	if stat_sq_skipped > 0 or stat_fl_skipped > 0:
		s += " one_hit_skip snd=%d flash=%d" % [stat_sq_skipped, stat_fl_skipped]   # 거둔 원의 늦춘 소리·낙뢰 번쩍(검사용)
	print(s)


## 등장 1–2단계 그림자: 굿청 가운데 하늘을 원을 그리며 돌다(1단계, 커짐) 내려오는 몸에 자리를 넘기며 걷힌다(2단계 앞 60%).
func _shadow_update(dt: float) -> void:
	var sfx: Node = _screen_fx()
	if sfx == null or not sfx.has_method(&"set_dragon_shadow"):
		return
	var now: float = Game.time_sec()
	var e1: float = now - _stage_t0[1] if _stage_t0[1] > -50.0 else 0.0
	var amt: float = 1.0
	var radius: float = 165.0
	var thick: float = 26.0
	if _stage == 1:
		var u: float = clampf(e1 / maxf(_ent_shadow_sec, 0.1), 0.0, 1.0)
		var ue: float = 1.0 - (1.0 - u) * (1.0 - u)
		amt = clampf(e1 / 0.25, 0.0, 1.0)
		radius = lerpf(64.0, 165.0, ue)
		thick = lerpf(9.0, 26.0, ue)
	else:
		var e2: float = now - _stage_t0[2]
		var u2: float = clampf(e2 / maxf(_ent_descend_sec * 0.6, 0.1), 0.0, 1.0)
		amt = 1.0 - u2 * u2
		radius = 165.0 * (1.0 - 0.45 * u2)
		thick = 26.0 * (1.0 - 0.3 * u2)
	var xf: Transform2D = get_viewport().get_canvas_transform()
	var cs: Vector2 = xf * _arena_c
	var head_a: float = _sh_a0 + e1 * 2.6
	# 용 API 가 있으면 실제 몸 자리를 따라(M 의 바닥 그림자와 한 길 — 두 겹으로 갈라 보이지 않게), 없으면 원호 실루엣
	var grow: float = thick / 26.0
	var d: Node = _dragon()
	var hs: Vector2 = cs + Vector2(cos(head_a), sin(head_a) * 0.82) * radius
	var tg: Vector2 = Vector2(-sin(head_a), cos(head_a) * 0.82).normalized()
	var soft: float = 5.0
	if d != null and _shadow_build_body(d, xf, 0.95 + 0.75 * grow):
		hs = xf * (d.call(&"head_pos") as Vector2)
		var hd: Vector2 = d.call(&"head_dir")
		tg = hd.normalized() if hd.length_squared() > 0.0001 else tg
		soft = 7.0
	else:
		_shadow_build(cs, radius, head_a, thick)
	var bb: Vector4 = _shadow_bbox()
	sfx.call(&"set_dragon_shadow", _sh_n, _sh_seg, _sh_rad, bb, amt, Color(0.42, 0.47, 0.64), soft, 0.4)
	sfx.call(&"set_shadow_dim", 0.08 * amt)
	_sh_on = true
	# 그림자 바람: 머리 둘레 재·잎이 진행 방향으로 쓸린다
	var at: Atmosphere = _atmo()
	if at != null and dt > 0.0:
		var inv: Transform2D = xf.affine_inverse()
		at.shadow_wind(inv * hs, tg, 2.6 * radius, thick, dt, amt)


func _shadow_clear() -> void:
	_sh_on = false
	var sfx: Node = _screen_fx()
	if sfx != null and sfx.has_method(&"clear_dragon_shadow"):
		sfx.call(&"clear_dragon_shadow")
		sfx.call(&"set_shadow_dim", 0.0)


func _cap(a: Vector2, b: Vector2, ra: float, rb: float) -> void:
	if _sh_n >= SH_CAP:
		return
	_sh_seg[_sh_n] = Vector4(a.x, a.y, b.x, b.y)
	_sh_rad[_sh_n] = Vector2(ra, rb)
	_sh_n += 1


## 몸 두께 비율(목 → 어깨 → 꼬리), x = 0..1.
static func _prof(x: float) -> float:
	if x < 0.18:
		return lerpf(0.62, 1.0, x / 0.18)
	if x < 0.55:
		return lerpf(1.0, 0.82, (x - 0.18) / 0.37)
	return lerpf(0.82, 0.08, (x - 0.55) / 0.45)


## 화면 px 캡슐 실루엣: 원호(위에서 내려다본 타원, 세로 0.82)를 따라 도는 몸 20마디 + 머리·턱·뿔 둘 + 다리 넷 + 꼬리 술.
func _shadow_build(c: Vector2, radius: float, head_a: float, thick: float) -> void:
	_sh_n = 0
	var span: float = 4.3
	var prev: Vector2 = Vector2.ZERO
	var prev_r: float = 0.0
	for i in SH_BODY + 1:
		var x: float = float(i) / float(SH_BODY)
		var a: float = head_a - span * x
		var rr: float = radius * (1.0 + 0.12 * x)
		var p: Vector2 = c + Vector2(cos(a), sin(a) * 0.82) * rr
		var w: float = thick * 0.5 * _prof(x)
		if i > 0:
			_cap(prev, p, prev_r, w)
		prev = p
		prev_r = w
		if i == 4 or i == 12:
			var n: Vector2 = Vector2(cos(a), sin(a) * 0.82).normalized()
			var t: Vector2 = Vector2(-sin(a), cos(a) * 0.82).normalized()
			for sgn: float in SGN2:
				var k0: Vector2 = p + n * sgn * w * 0.8
				var k1: Vector2 = k0 + n * sgn * thick * 0.55 - t * thick * 0.25
				_cap(k0, k1, thick * 0.16, thick * 0.11)
				_cap(k1, k1 + t * thick * 0.28, thick * 0.1, thick * 0.05)
	# 꼬리 술
	var at: float = head_a - span
	var tp: Vector2 = c + Vector2(cos(at), sin(at) * 0.82) * radius * 1.12
	var tt: Vector2 = -Vector2(-sin(at), cos(at) * 0.82).normalized()
	var tn: Vector2 = Vector2(cos(at), sin(at) * 0.82).normalized()
	_cap(tp, tp + tt * thick * 0.7 + tn * thick * 0.35, thick * 0.12, thick * 0.03)
	_cap(tp, tp + tt * thick * 0.7 - tn * thick * 0.35, thick * 0.12, thick * 0.03)
	# 머리: 진행 방향(접선) 앞으로 두개골 + 턱, 뒤로 뿔 둘
	var hp: Vector2 = c + Vector2(cos(head_a), sin(head_a) * 0.82) * radius
	var ht: Vector2 = Vector2(-sin(head_a), cos(head_a) * 0.82).normalized()
	var hn: Vector2 = Vector2(cos(head_a), sin(head_a) * 0.82).normalized()
	var hw: float = thick * 0.62
	_cap(hp, hp + ht * thick * 1.25, hw, hw * 0.55)
	_cap(hp + ht * thick * 0.7 + hn * hw * 0.35, hp + ht * thick * 1.55 + hn * hw * 0.5, hw * 0.32, hw * 0.18)
	for sgn2: float in SGN2:
		var h0: Vector2 = hp + ht * thick * 0.35 + hn * sgn2 * hw * 0.55
		var h1: Vector2 = h0 - ht * thick * 0.9 + hn * sgn2 * thick * 0.75
		_cap(h0, h1, thick * 0.13, thick * 0.05)
		_cap(h1 - (h1 - h0) * 0.45, h1 - (h1 - h0) * 0.45 + hn * sgn2 * thick * 0.3, thick * 0.07, thick * 0.03)


## 용 몸 자리 실루엣(화면 px): 머리(주둥이 앞·뿔 둘) → 마디 18 → 꼬리 술, 다리 넷. 마디 반지름 × grow(하늘 높이라 넓다).
func _shadow_build_body(d: Node, xf: Transform2D, grow: float) -> bool:
	var sp: PackedVector2Array = d.call(&"seg_pos")
	var n: int = sp.size()
	if n < 2:
		return false
	var sr: PackedFloat32Array = d.call(&"seg_radius")
	_sh_n = 0
	var hp: Vector2 = xf * (d.call(&"head_pos") as Vector2)
	var hd: Vector2 = d.call(&"head_dir")
	hd = hd.normalized() if hd.length_squared() > 0.0001 else (hp - xf * sp[0]).normalized()
	var hn: Vector2 = Vector2(-hd.y, hd.x)
	var hw: float = 20.0 * grow
	_cap(hp - hd * hw * 0.4, hp + hd * hw * 1.5, hw, hw * 0.5)
	for sgn: float in SGN2:
		var h0: Vector2 = hp - hd * hw * 0.2 + hn * sgn * hw * 0.55
		var h1: Vector2 = h0 - hd * hw * 1.4 + hn * sgn * hw * 0.8
		_cap(h0, h1, hw * 0.24, hw * 0.08)
	var prev: Vector2 = hp
	var prev_r: float = hw * 0.85
	var last_t: Vector2 = -hd
	for k in n:
		var p: Vector2 = xf * sp[k]
		var r0: float = sr[k] if k < sr.size() else lerpf(28.0, 10.0, float(k) / float(maxi(1, n - 1)))
		var r: float = r0 * 0.62 * grow
		if p.distance_squared_to(prev) > 0.25:
			last_t = (p - prev).normalized()
		_cap(prev, p, prev_r, r)
		if k == 3 or k == 11:
			var nn: Vector2 = Vector2(-last_t.y, last_t.x)
			for sgn: float in SGN2:
				var k0: Vector2 = p + nn * sgn * r * 0.8
				var k1: Vector2 = k0 + nn * sgn * r * 1.2 + last_t * r * 0.45
				_cap(k0, k1, r * 0.32, r * 0.2)
				_cap(k1, k1 - last_t * r * 0.6, r * 0.2, r * 0.08)
		prev = p
		prev_r = r
	var tn: Vector2 = Vector2(-last_t.y, last_t.x)
	var tr: float = 12.0 * grow
	_cap(prev, prev + last_t * tr * 1.6 + tn * tr * 0.7, tr * 0.3, tr * 0.06)
	_cap(prev, prev + last_t * tr * 1.6 - tn * tr * 0.7, tr * 0.3, tr * 0.06)
	return true


func _shadow_bbox() -> Vector4:
	var x0: float = 1e9
	var y0: float = 1e9
	var x1: float = -1e9
	var y1: float = -1e9
	for i in _sh_n:
		var s: Vector4 = _sh_seg[i]
		var r: float = maxf(_sh_rad[i].x, _sh_rad[i].y) + 6.0
		x0 = minf(x0, minf(s.x, s.z) - r)
		y0 = minf(y0, minf(s.y, s.w) - r)
		x1 = maxf(x1, maxf(s.x, s.z) + r)
		y1 = maxf(y1, maxf(s.y, s.w) + r)
	return Vector4(floorf(x0), floorf(y0), ceilf(x1), ceilf(y1))


## 하늘: 페이즈에 맞춰 먹구름·불을 1.5초에 걸쳐 들이고, 처치 뒤에는 거두고 새벽을 연다. 번개는 먹구름에서만.
func _sky_step(d: Node, ph: int, dt: float, paused: bool, bt: float) -> void:
	var storm_t: float = 0.0
	var fire_t: float = 0.0
	var dawn_t: float = 0.0
	if not _gone and bt < 0.0 and d != null:
		var tr: bool = d.has_method(&"in_transition") and _db(d, &"in_transition")
		var to: int = _di(d, &"transition_to", 0) if tr else 0
		# 전환 중 phase() 가 옛 값이든 새 값이든: 전환 1 = 먹구름이 들고, 전환 2 = 먹구름이 걷히며 불이 든다
		if to == 2 or (ph == 2 and to != 3):
			storm_t = 1.0
		if ph == 3 or to == 3:
			fire_t = 1.0
	if bt >= 0.0:
		dawn_t = clampf((bt - _d_dawn_at) / maxf(_d_ascend_sec, 0.1), 0.0, 1.0)
	var rate: float = dt / maxf(_trans_sec, 0.2) if not paused else 0.0
	_storm = move_toward(_storm, storm_t, rate)
	_fire_sky = move_toward(_fire_sky, fire_t, rate)
	_dawn = dawn_t if bt >= 0.0 else move_toward(_dawn, 0.0, rate)
	if _gone and bt < 0.0:
		_dawn = move_toward(_dawn, 0.0, rate)
	# 번개: 예약(낙뢰 패턴·전환 1) + 먹구름 속 무작위(2.6~6초)
	if not paused:
		for i in _fl_q.size():
			if _fl_q[i] >= 0.0 and _rt >= _fl_q[i]:
				if not _fl_withdrawn(i):
					_flash_start(_fl_qs[i])
				else:
					stat_fl_skipped += 1
				_fl_q[i] = -1.0
		if _storm > 0.6 and bt < 0.0:
			if _fl_next < 0.0:
				_fl_next = _rt + _rng.randf_range(1.2, 3.0)
			elif _rt >= _fl_next:
				_fl_next = _rt + _rng.randf_range(2.6, 6.0)
				_flash_start(_rng.randf_range(0.45, 0.8))
				if _rng.randf() < 0.55:
					_sfx(&"sfx_dragon_thunder", -14.0, 0.7, _rng.randf_range(0.3, 0.9) * float(Game.sim_speed))
		else:
			_fl_next = -1.0
	var fe: float = _rt - _fl_t0
	var fv: float = 0.0
	if fe < 0.05:
		fv = _fl_s
	elif fe < 0.11:
		fv = _fl_s * 0.3
	elif fe < 0.16:
		fv = _fl_s * 0.75
	elif fe < 0.24:
		fv = _fl_s * 0.2
	elif _fl_s > 0.0:
		_fl_s = 0.0
		_bolt_n = 0
	TOD.dr_storm = _storm
	TOD.dr_fire = _fire_sky
	TOD.dr_dawn = _dawn
	# 접근성: 설정의 화면 번쩍임 배율(Juice.flash_scale, 0 = 끔)을 따른다 — 번개 줄기는 남고 화면 밝힘만 줄어든다
	var fsc: float = Juice.flash_scale if Juice.flash_enabled else 0.0
	TOD.dr_flash = fv * maxf(_storm, 0.5) * fsc


func _flash_queue(at_rt: float, s: float, t0: int = -1, due: int = 0) -> void:
	for i in _fl_q.size():
		if _fl_q[i] < 0.0:
			_fl_q[i] = at_rt
			_fl_qs[i] = s
			_fl_qt0[i] = t0
			_fl_qdue[i] = due
			return


## 낙뢰 번쩍 예약 i 가 B 의 한 번 맞음(pacing.one_hit)으로 거둔 원의 것인가 — 늦춘 소리(_sq_drain)와 같은 규칙(통합 M4 반복 2:
## 소리만 건너뛰고 화면 번쩍은 남아 '보이지 않는 낙뢰'처럼 보였다). 렌더 전용(시뮬 값을 읽기만).
func _fl_withdrawn(i: int) -> bool:
	if _fl_qt0[i] < 0:
		return false
	var dr: Node = _dragon()
	if dr == null or not dr.has_method(&"one_hit_src") or not dr.has_method(&"one_hit_tick"):
		return false
	var src: StringName = dr.call(&"one_hit_src")
	var tick: int = int(dr.call(&"one_hit_tick"))
	return src == &"dr_lightning" and tick >= _fl_qt0[i] and _fl_qdue[i] > tick + _iframe_ticks


## 번개 번쩍 + 화면 위쪽 가는 번개 줄기(가운데 HUD 묶음은 피한다). 번쩍임은 초당 1.6번 이하(04 — 0.62초 간격).
func _flash_start(s: float) -> void:
	if _rt - _fl_t0 < 0.62:
		return
	_fl_t0 = _rt
	_fl_s = clampf(s, 0.0, 1.0)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var x: float = _rng.randf_range(24.0, vs.x * 0.32) if _rng.randf() < 0.5 else _rng.randf_range(vs.x * 0.68, vs.x - 24.0)
	var y: float = -2.0
	var y_end: float = _rng.randf_range(70.0, 112.0)
	var n: int = 7
	for i in n:
		_bolt[i] = Vector2(roundf(x), roundf(y))
		y += (y_end + 2.0) / float(n - 1)
		x += _rng.randf_range(-9.0, 9.0)
	_bolt_b = n
	var bx: Vector2 = _bolt[3]
	for j in 4:
		_bolt[n + j] = Vector2(roundf(bx.x), roundf(bx.y))
		bx += Vector2(_rng.randf_range(4.0, 11.0) * (1.0 if x > vs.x * 0.5 else -1.0), _rng.randf_range(5.0, 9.0))
	_bolt_n = n + 4
	_bolt_t0 = _rt


## 금줄: 싸움 시작부터 그린다. 반지름·가운데는 용 API, 전환 2 부터 불길.
func _ring_step(d: Node, ph: int, dt: float, bt: float) -> void:
	var on: bool = _ring_t0 > -50.0 and not _gone and (bt < 0.0 or bt < 0.6)
	var r: float = 0.0
	var c: Vector2 = _arena_c
	if d != null and d.has_method(&"arena_radius"):
		r = _df(d, &"arena_radius", 0.0)
		c = _dv2(d, &"arena_center", _arena_c)
		_arena_c = c
	if r > 1.0:
		_arena_r_cache = r
	elif bt >= 0.0:
		r = _arena_r_cache
	on = on and r > 1.0
	_ring.visible = on
	if not on:
		return
	var burn_t: float = 0.0
	if d != null and (ph == 3 or _db(d, &"is_burning") or (_db(d, &"in_transition") and _di(d, &"transition_to", 0) == 3)):
		burn_t = 1.0
	_fire_k = move_toward(_fire_k, burn_t, dt / maxf(_trans_sec, 0.2))
	var reveal: float = clampf((Game.time_sec() - _ring_t0) / 0.6, 0.0, 1.0)
	var alpha: float = 1.0 if bt < 0.0 else clampf(1.0 - bt / 0.6, 0.0, 1.0)
	_ring_mat.set_shader_parameter(&"center", c)
	_ring_mat.set_shader_parameter(&"radius", r)
	_ring_mat.set_shader_parameter(&"reveal", 1.0 - (1.0 - reveal) * (1.0 - reveal))
	_ring_mat.set_shader_parameter(&"reveal_ang", _reveal_ang)
	_ring_mat.set_shader_parameter(&"fire", _fire_k)
	_ring_mat.set_shader_parameter(&"tsec", Game.anim_time())
	_ring_mat.set_shader_parameter(&"alpha", alpha)
	_ring.queue_redraw()
	if _fire_k > 0.05:
		_ring_fire_fx(c, r, dt)


## 불 금줄: 화면 안 고리 위 몇 점에 주황 빛(후처리 광원) + 불티(분위기 층 입자).
func _ring_fire_fx(c: Vector2, r: float, dt: float) -> void:
	var view: Rect2 = _view().grow(16.0)
	for k in 8:
		var a: float = TAU * float(k) / 8.0 + 0.3
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * r
		if view.has_point(p):
			Juice.light_frame(p + Vector2(0, -6), 44.0, 0.18 * _fire_k, 0)
	var at: Atmosphere = _atmo()
	if at == null or dt <= 0.0:
		return
	_mote_acc += dt * 8.0 * _fire_k
	var guard: int = 0
	while _mote_acc >= 1.0 and guard < 6:
		_mote_acc -= 1.0
		guard += 1
		var a2: float = _rng.randf_range(0.0, TAU)
		var p2: Vector2 = c + Vector2(cos(a2), sin(a2)) * r
		if view.has_point(p2):
			at.spawn_mote(Atmosphere.M.SPARK, p2 + Vector2(0, -4), Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-26, -12)),
				_rng.randf_range(0.8, 1.6))


# ─── 처치 연출 ─────────────────────────────────────────────────────────

func _death_step(bt: float, dt: float) -> void:
	if not _bar_cleared and bt >= 1.0:
		_bar_cleared = true
		var hud: Object = _hud()
		if hud != null and hud.has_method(&"clear_boss_bar"):
			hud.call(&"clear_boss_bar")
	if _head_done and not _absorb and bt >= _d_head + _d_absorb:
		_absorb = true
		for i in PCAP:
			var k: int = _pk[i]
			if k == P_ORB_S or k == P_ORB_M or k == P_ORB_L or k == P_CHEST:
				_pst[i] = 2
				_page[i] = 0.0
	if _absorb and not _absorb_snd:
		_absorb_snd = true
		_sfx(&"sfx_vacuum", -3.0)
	# 검은 비늘이 타서 떨어짐(머리 폭발 뒤 ~1초)
	if _head_done and bt < _d_ascend_at + 0.4 and dt > 0.0:
		_ash_acc += dt * 46.0
		while _ash_acc >= 1.0:
			_ash_acc -= 1.0
			var o: Vector2 = Vector2(_rng.randf_range(-54.0, 54.0), _rng.randf_range(-20.0, 20.0))
			_spawn(P_ASH, _death_pos + o, _rng.randf_range(4.0, 26.0), Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-8.0, 4.0)),
				_rng.randf_range(20.0, 60.0), _rng.randf_range(0.9, 1.6))
	if not _asc_snd and bt >= _d_ascend_at:
		_asc_snd = true
		_white_origin_latch()
		_sfx(&"sfx_ascend", 0.0)
		_log("ascend bt=%.2f" % bt)
	# 빛기둥 속 오르는 반짝임
	var asc_e: float = bt - _d_ascend_at
	if asc_e >= 0.0 and asc_e < _d_ascend_sec and dt > 0.0:
		_mote_acc += dt * 26.0
		while _mote_acc >= 1.0:
			_mote_acc -= 1.0
			var px: float = _pillar_x() + _rng.randf_range(-12.0, 12.0)
			_spawn(P_MOTE, Vector2(px, _pillar_base_y()), _rng.randf_range(0.0, 40.0), Vector2(_rng.randf_range(-6.0, 6.0), 0.0),
				_rng.randf_range(90.0, 170.0), _rng.randf_range(0.7, 1.3))
	if not _mother_snd and bt >= _d_mother_at + 0.15:
		_mother_snd = true
		_sfx(&"sfx_sys_haewon_elite", -2.0)
	if bt >= _d_mother_at - 0.1 and bt < _d_banner_at + _d_banner_sec:
		_claim_center(0.25)
	if not _done_sent and bt >= _d_total:
		_done_sent = true
		stat_seq_done_bt = bt
		_release_center()
		_log("sequence done bt=%.2f absorbed=%d" % [bt, _absorbed_n])
		_perf_log_now = true
		Events.dragon_sequence_done.emit()


## 마디 하나가 터짐: 조각 8 + 금박 4 + 넋 구슬 분수 4 + 작은 금 고리 + 터지는 소리(꼬리 → 머리로 음이 오른다).
func _seg_burst(pos: Vector2, idx: int) -> void:
	var u: float = 1.0 - clampf(float(idx) / 17.0, 0.0, 1.0)      # 0 꼬리 … 1 머리 쪽
	for k in 8:
		var a: float = _rng.randf_range(0.0, TAU)
		var sp: float = _rng.randf_range(50.0, 120.0)
		_spawn(P_SHARD, pos, _rng.randf_range(4.0, 14.0), Vector2(cos(a), sin(a) * 0.7) * sp, _rng.randf_range(60.0, 150.0), _rng.randf_range(0.55, 0.9))
	for k2 in 4:
		var a2: float = _rng.randf_range(0.0, TAU)
		_spawn(P_LEAF, pos, _rng.randf_range(8.0, 18.0), Vector2(cos(a2), sin(a2) * 0.7) * _rng.randf_range(20.0, 60.0),
			_rng.randf_range(80.0, 140.0), _rng.randf_range(1.2, 1.8))
	for k3 in 4:
		var kind: int = P_ORB_M if k3 == 0 else P_ORB_S
		var a3: float = _rng.randf_range(0.0, TAU)
		_spawn(kind, pos, 6.0, Vector2(cos(a3), sin(a3) * 0.7) * _rng.randf_range(20.0, 70.0), _rng.randf_range(150.0, 230.0), 30.0)
	_ring_add(pos, 30.0 + 10.0 * u, 0.3, R_GOLD)
	# 소리는 굴리기: 18번이 1.6박초(0.094초 간격)에 몰려 0.5초 소리가 보이스 상한(3)에 5~9번 잘렸다 → 꼬리부터 하나 걸러
	# (17, 15, … 1 — 9번, 1배속 0.19초 간격) 울리고, 실시간 POP_SFX_GAP 안에 또 오면(빨리 감기) 건너뛴다 → 겹침 ≤ 3,
	# 음이 오르며 굴러가는 사슬.
	if (17 - idx) % 2 == 1:
		return
	var t: float = Audio.now()
	if _pop_snd_next >= 0.0 and t - _pop_snd_next < POP_SFX_GAP:
		return
	_pop_snd_next = t
	_sfx(&"sfx_dragon_seg_pop", -3.0 + 2.0 * u, 0.82 + 0.4 * u)


## 머리 대폭발: 충격파(흰·먹·금) + 흔들림 1번 + 금빛 섬광 + 구슬 120·상자 1 분수 + 조각·금박.
func _head_burst(pos: Vector2) -> void:
	_head_done = true
	_death_pos = pos
	_ring_add(pos, 430.0, 0.5, R_BLAST)
	_ring_add(pos, 300.0, 0.62, R_GOLD)
	_ring_add(pos, 4.0 * K.UNIT_PX, 0.6, R_DUST)
	_shake(0.9, 3, Vector2.DOWN, 1.2)
	Juice.flash(GOLD_HI, 0.22, 0.15, 3)
	_sfx(&"sfx_dragon_death", 1.0)
	var no: int = clampi(_d_orbs, 0, 200)
	for k in no:
		var kind: int = P_ORB_S
		if k % 12 == 0:
			kind = P_ORB_L
		elif k % 4 == 0:
			kind = P_ORB_M
		var a: float = _rng.randf_range(0.0, TAU)
		var sp: float = _rng.randf_range(40.0, 190.0)
		_spawn(kind, pos, 10.0, Vector2(cos(a), sin(a) * 0.72) * sp, _rng.randf_range(120.0, 280.0), 30.0)
	for b in clampi(_d_boxes, 0, 3):
		_spawn(P_CHEST, pos + Vector2(float(b) * 12.0, 0), 12.0, Vector2(_rng.randf_range(-20.0, 20.0), 18.0), 260.0, 30.0)
	for k2 in 24:
		var a2: float = _rng.randf_range(0.0, TAU)
		_spawn(P_SHARD, pos, _rng.randf_range(6.0, 20.0), Vector2(cos(a2), sin(a2) * 0.7) * _rng.randf_range(80.0, 200.0),
			_rng.randf_range(80.0, 200.0), _rng.randf_range(0.6, 1.0))
	for k3 in 20:
		var a3: float = _rng.randf_range(0.0, TAU)
		_spawn(P_LEAF, pos, _rng.randf_range(10.0, 24.0), Vector2(cos(a3), sin(a3) * 0.7) * _rng.randf_range(30.0, 90.0),
			_rng.randf_range(100.0, 180.0), _rng.randf_range(1.4, 2.2))
	_log("head burst orbs=%d live=%d" % [no, _p_live])


## 빛기둥 = 흰 용 출발 자리 바로 뒤(M4 반복 2): 반복 1 은 기둥을 죽은 자리를 매 프레임 화면에 끼운 곳에, 흰 용은 승천 첫 프레임에 끼운
## 곳에 그려 둘이 떨어져 보였다(m4i1f_1153 — 기둥 왼쪽 위, 흰 용 가운데). 이제 둘 다 같은 월드 점(white_origin)이다.
func _pillar_x() -> float:
	var o: Vector2 = _white_origin_now()
	if o.x < INF:
		return o.x
	var v: Rect2 = _view()
	return roundf(clampf(_death_pos.x, v.position.x + PILLAR_MX, v.end.x - PILLAR_MX))


func _pillar_base_y() -> float:
	var o: Vector2 = _white_origin_now()
	if o.x < INF:
		return o.y + 10.0
	var v: Rect2 = _view()
	return roundf(clampf(_death_pos.y, v.position.y + 80.0, v.end.y - 34.0)) + 10.0


# ─── 입자 ──────────────────────────────────────────────────────────────

func _alloc_particles() -> void:
	_pk.resize(PCAP)
	_px.resize(PCAP)
	_py.resize(PCAP)
	_ph.resize(PCAP)
	_pvx.resize(PCAP)
	_pvy.resize(PCAP)
	_pvh.resize(PCAP)
	_page.resize(PCAP)
	_plife.resize(PCAP)
	_pst.resize(PCAP)
	_pseed.resize(PCAP)
	_pk.fill(P_NONE)


## 입자 하나(가득 차면 가장 오래된 자리를 덮는다). pos = 땅 자리, h = 높이(px, 위로 +), vel = 땅 위 속도, vh = 위로 속도.
func _spawn(kind: int, pos: Vector2, h: float, vel: Vector2, vh: float, life: float) -> void:
	var j: int = -1
	if _p_live < PCAP:
		for k in PCAP:
			var i: int = (_p_head + k) % PCAP
			if _pk[i] == P_NONE:
				j = i
				break
	if j < 0:
		j = _p_head
		_p_live -= 1
	_p_head = (j + 1) % PCAP
	_pk[j] = kind
	_px[j] = pos.x
	_py[j] = pos.y
	_ph[j] = h
	_pvx[j] = vel.x
	_pvy[j] = vel.y
	_pvh[j] = vh
	_page[j] = 0.0
	_plife[j] = life
	_pst[j] = 0
	_pseed[j] = _rng.randf()
	_p_live += 1


func _particles_step(dt: float) -> void:
	if dt <= 0.0:
		return
	var pl: Vector2 = _player_px()
	for i in PCAP:
		var k: int = _pk[i]
		if k == P_NONE:
			continue
		_page[i] += dt
		var st: int = _pst[i]
		if st == 2:
			# 무당에게 빨려듦: 가속하며 몸 가운데(발 −14px)로
			var tx: float = pl.x - _px[i]
			var ty: float = (pl.y - 14.0 + _ph[i]) - _py[i]
			var dist: float = sqrt(tx * tx + ty * ty)
			var acc: float = 1500.0 if k != P_CHEST else 900.0
			var spd: float = minf(sqrt(_pvx[i] * _pvx[i] + _pvy[i] * _pvy[i]) + acc * dt, 620.0)
			# 이번 걸음에 닿으면 바로 흡수(무당이 움직여도 한 프레임 뒤를 쫓기만 하는 일이 없게 — 빠른 배속·대시)
			if dist < 7.0 or spd * dt >= dist - 7.0:
				_pk[i] = P_NONE
				_p_live -= 1
				_absorbed_n += 1
				continue
			var step: float = spd * dt
			_pvx[i] = tx / dist * spd
			_pvy[i] = ty / dist * spd
			_px[i] += tx / dist * step
			_py[i] += ty / dist * step
			_ph[i] = move_toward(_ph[i], 10.0, 60.0 * dt)
			continue
		if _page[i] >= _plife[i]:
			_pk[i] = P_NONE
			_p_live -= 1
			continue
		match k:
			P_LEAF:
				_pvh[i] = maxf(_pvh[i] - 150.0 * dt, -22.0)
				_px[i] += (_pvx[i] + sin(_page[i] * 7.0 + _pseed[i] * 9.0) * 16.0) * dt
				_py[i] += _pvy[i] * dt
				_pvx[i] *= 1.0 - 1.2 * dt
				_pvy[i] *= 1.0 - 1.2 * dt
			P_ASH:
				_pvh[i] = maxf(_pvh[i] - 30.0 * dt, 8.0)
				_px[i] += (_pvx[i] + sin(_page[i] * 3.0 + _pseed[i] * 7.0) * 10.0) * dt
				_py[i] += _pvy[i] * dt
			P_MOTE:
				_px[i] += (_pvx[i] + sin(_page[i] * 5.0 + _pseed[i] * 6.0) * 6.0) * dt
			_:
				_pvh[i] -= GRAV * dt
				_px[i] += _pvx[i] * dt
				_py[i] += _pvy[i] * dt
				if st == 1:
					_pvx[i] = 0.0
					_pvy[i] = 0.0
		_ph[i] += _pvh[i] * dt
		if _ph[i] <= 0.0 and k != P_MOTE:
			_ph[i] = 0.0
			if k == P_SHARD or k == P_LEAF or k == P_ASH:
				_pvx[i] *= 0.4
				_pvy[i] *= 0.4
				_pvh[i] = 0.0
				_pst[i] = 1
			elif absf(_pvh[i]) > 40.0:
				_pvh[i] = -_pvh[i] * 0.35
				_pvx[i] *= 0.6
				_pvy[i] *= 0.6
			else:
				_pvh[i] = 0.0
				_pst[i] = 1


# ─── 고리 ──────────────────────────────────────────────────────────────

func _alloc_rings() -> void:
	_rx.resize(RCAP)
	_ry.resize(RCAP)
	_rt0.resize(RCAP)
	_rdur.resize(RCAP)
	_rmax.resize(RCAP)
	_rsty.resize(RCAP)
	_rsty.fill(255)


func _ring_add(c: Vector2, rmax: float, dur: float, style: int) -> void:
	var j: int = -1
	var oldest: float = 1e9
	for i in RCAP:
		if _rsty[i] == 255:
			j = i
			break
		if _rt0[i] < oldest:
			oldest = _rt0[i]
			j = i
	if _rsty[j] == 255:
		_r_live += 1
	_rx[j] = c.x
	_ry[j] = c.y
	_rt0[j] = _rt
	_rdur[j] = dur / float(maxi(1, Game.sim_speed)) if Game.sim_speed > 1 else dur
	_rmax[j] = rmax
	_rsty[j] = style


func _rings_step() -> void:
	if _r_live <= 0:
		return
	for i in RCAP:
		if _rsty[i] != 255 and _rt - _rt0[i] > _rdur[i]:
			_rsty[i] = 255
			_r_live -= 1


# ─── 그리기 ────────────────────────────────────────────────────────────

func _draw_ring() -> void:
	var t0: int = Time.get_ticks_usec()
	var c: Vector2 = _arena_c
	var r: float = _arena_r_cache + 22.0
	_ring.draw_rect(Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), Color.WHITE)
	_perf_frame += Time.get_ticks_usec() - t0


## 바닥 층(z −1): 먼지 고리(착지·머리 폭발).
func _draw_lo() -> void:
	if _r_live <= 0:
		return
	var t0: int = Time.get_ticks_usec()
	for i in RCAP:
		if _rsty[i] != R_DUST:
			continue
		var u: float = clampf((_rt - _rt0[i]) / maxf(_rdur[i], 0.01), 0.0, 1.0)
		var r: float = _rmax[i] * (1.0 - (1.0 - u) * (1.0 - u))
		var c: Vector2 = Vector2(roundf(_rx[i]), roundf(_ry[i]))
		var col: Color = DUST
		col.a = 0.55 * (1.0 - u)
		_lo.draw_arc(c, r, 0.0, TAU, 48, col, 3.0, false)
		col.a = 0.3 * (1.0 - u)
		_lo.draw_arc(c, r * 0.8, 0.0, TAU, 40, col, 2.0, false)
	_perf_frame += Time.get_ticks_usec() - t0


## 위 층(z 6): 충격파 고리 · 입자 · 빛기둥 · 어머니의 빛.
func _draw_hi() -> void:
	var t0: int = Time.get_ticks_usec()
	if _r_live > 0:
		_draw_shockwaves()
	if _p_live > 0:
		_draw_particles()
	if _death_bt0 >= 0:
		_draw_mother()
	if _bolt_n > 0 and _rt - _bolt_t0 <= 0.12:
		_draw_bolt()
	_perf_frame += Time.get_ticks_usec() - t0


## 가운데 층(z 3): 빛기둥.
func _draw_mid() -> void:
	if _death_bt0 < 0:
		return
	var t0: int = Time.get_ticks_usec()
	_draw_pillar()
	_perf_frame += Time.get_ticks_usec() - t0


func _draw_shockwaves() -> void:
	for i in RCAP:
		var sty: int = _rsty[i]
		if sty == 255 or sty == R_DUST:
			continue
		var u: float = clampf((_rt - _rt0[i]) / maxf(_rdur[i], 0.01), 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - u, 3.0)
		var r: float = maxf(2.0, _rmax[i] * e)
		var c: Vector2 = Vector2(roundf(_rx[i]), roundf(_ry[i]))
		var a: float = 1.0 - u
		var segs: int = clampi(int(r * 0.35), 24, 120)
		match sty:
			R_ROAR, R_BLAST:
				var wcore: float = 3.0 if sty == R_BLAST else 2.0
				_hi.draw_arc(c, r + 2.0, 0.0, TAU, segs, Color(MK, 0.7 * a), 2.0, false)
				_hi.draw_arc(c, r, 0.0, TAU, segs, Color(WHITE, 0.95 * a), wcore, false)
				_hi.draw_arc(c, r - wcore - 1.0, 0.0, TAU, segs, Color(BAEK, 0.35 * a), -1.0, false)
				# 금 부스러기 점(고리 위 12점, 고리마다 위상이 다르다)
				for k in 12:
					var aa: float = TAU * float(k) / 12.0 + float(i) * 0.37
					var q: Vector2 = c + Vector2(cos(aa), sin(aa)) * (r - 4.0)
					_hi.draw_rect(Rect2(roundf(q.x), roundf(q.y), 2, 2), Color(HW, a))
				if sty == R_BLAST and u < 0.5:
					# 방사 속도선(흰): 고리 안쪽 60%~95%
					var la: float = (1.0 - u * 2.0)
					for k2 in 16:
						var ab: float = TAU * float(k2) / 16.0 + 0.2
						var dv: Vector2 = Vector2(cos(ab), sin(ab))
						_hi.draw_line((c + dv * r * 0.6).round(), (c + dv * r * 0.95).round(), Color(WHITE, 0.75 * la), -1.0)
			R_GOLD:
				_hi.draw_arc(c, r, 0.0, TAU, segs, Color(HW, 0.8 * a), -1.0, false)
				_hi.draw_arc(c, r + 1.0, 0.0, TAU, segs, Color(GOLD_HI, 0.35 * a), -1.0, false)


func _draw_particles() -> void:
	var tick: int = Engine.get_process_frames()
	for i in PCAP:
		var k: int = _pk[i]
		if k == P_NONE:
			continue
		var x: float = roundf(_px[i])
		var y: float = roundf(_py[i] - _ph[i])
		var age: float = _page[i]
		var lf: float = _plife[i]
		var fading: bool = _pst[i] != 2 and age > lf * 0.7
		if fading and ((tick + int(_pseed[i] * 7.0)) & 1) == 1:
			continue
		match k:
			P_SHARD:
				var sv: int = int(_pseed[i] * 3.0)
				var w: float = 3.0 if sv == 0 else 2.0
				var h: float = 2.0 if sv == 1 else 3.0
				_hi.draw_rect(Rect2(x - 1.0, y - 1.0, w + 1.0, h + 1.0), OUTL)
				_hi.draw_rect(Rect2(x, y, w, h), SCALE0 if sv == 2 else SCALE1)
				_hi.draw_rect(Rect2(x, y, w, 1.0), SCALE_EDGE)
			P_LEAF:
				var flip: bool = int(age * 12.0 + _pseed[i] * 4.0) % 2 == 0
				_hi.draw_rect(Rect2(x, y, 2.0 if flip else 1.0, 1.0 if flip else 2.0), HW if _pseed[i] < 0.6 else GOLD_HI)
			P_ORB_S:
				_hi.draw_rect(Rect2(x - 1.0, y - 1.0, 3.0, 3.0), ORB_S)
				_hi.draw_rect(Rect2(x, y, 1.0, 1.0), WHITE)
			P_ORB_M:
				_hi.draw_rect(Rect2(x - 1.0, y - 2.0, 3.0, 5.0), ORB_M)
				_hi.draw_rect(Rect2(x - 2.0, y - 1.0, 5.0, 3.0), ORB_M)
				_hi.draw_rect(Rect2(x, y, 1.0, 1.0), WHITE)
			P_ORB_L:
				_hi.draw_rect(Rect2(x - 2.0, y - 3.0, 5.0, 7.0), HW)
				_hi.draw_rect(Rect2(x - 3.0, y - 2.0, 7.0, 5.0), HW)
				_hi.draw_rect(Rect2(x - 2.0, y - 2.0, 5.0, 5.0), ORB_L)
				_hi.draw_rect(Rect2(x - 1.0, y - 1.0, 2.0, 2.0), WHITE)
			P_CHEST:
				# 빛기둥(흰) + 금 상자(먹 테·띠·흰 자물쇠)
				_hi.draw_rect(Rect2(x - 2.0, y - 30.0, 4.0, 24.0), Color(WHITE, 0.35))
				_hi.draw_rect(Rect2(x - 6.0, y - 6.0, 12.0, 10.0), OUTL)
				_hi.draw_rect(Rect2(x - 5.0, y - 5.0, 10.0, 8.0), HW)
				_hi.draw_rect(Rect2(x - 5.0, y - 2.0, 10.0, 1.0), HW1)
				_hi.draw_rect(Rect2(x - 5.0, y - 5.0, 10.0, 1.0), GOLD_HI)
				_hi.draw_rect(Rect2(x - 1.0, y - 2.0, 2.0, 2.0), WHITE)
			P_ASH:
				var u: float = age / maxf(lf, 0.01)
				_hi.draw_rect(Rect2(x, y, 2.0, 2.0), SCALE1 if u < 0.6 else Color(0.33, 0.32, 0.36))
				if u < 0.45:
					_hi.draw_rect(Rect2(x, y, 2.0, 1.0), FIRE1 if u < 0.25 else FIRE0)
			P_MOTE:
				_hi.draw_rect(Rect2(x, y, 1.0, 1.0), WHITE if _pseed[i] < 0.5 else GOLD_HI)


## 빛기둥(승천): 무당 쪽 화면 안 x 에 하늘 끝까지 — 바깥 금 → 흰 심. 들어올 때 0.3초 넓어지고 끝에 0.4초 좁아진다.
func _pillar_k(bt: float) -> float:
	var e: float = bt - _d_ascend_at
	if e < 0.0 or e > _d_ascend_sec + 0.4:
		return 0.0
	if e > _d_ascend_sec:
		return clampf(1.0 - (e - _d_ascend_sec) / 0.4, 0.0, 1.0)
	return clampf(e / 0.3, 0.0, 1.0)


func _draw_pillar() -> void:
	var k: float = _pillar_k(_now_beat())
	if k <= 0.0:
		return
	var x: float = _pillar_x()
	var yb: float = _pillar_base_y()
	var v: Rect2 = _view()
	var top: float = v.position.y - 4.0
	var h: float = yb - top
	var bands: Array[float] = [84.0, 30.0, 12.0, 4.0]   # 바깥 띠 56 → 84(±42px): S 자로 흔들리는 흰 용(±18 + 몸 ±22)이 늘 기둥 안(m4b_requests_A R-A2)
	var cols: Array[Color] = [Color(HW, 0.12), Color(GOLD_HI, 0.2), Color(WHITE, 0.5), Color(WHITE, 0.9)]
	for b in 4:
		var w: float = roundf(bands[b] * k * 0.5) * 2.0
		if w < 1.0:
			continue
		_mid.draw_rect(Rect2(x - w * 0.5, top, w, h), cols[b])
	# 바닥 빛 웅덩이(납작한 타원 계단 3단)
	for s in 3:
		var rw: float = (60.0 - 16.0 * float(s)) * k
		var rh: float = (12.0 - 3.0 * float(s)) * k
		_mid.draw_rect(Rect2(roundf(x - rw * 0.5), roundf(yb - rh * 0.5), roundf(rw), roundf(rh)), Color(GOLD_HI, 0.16 + 0.12 * float(s)))


## 어머니의 넋: 위에서 무당 곁(왼쪽 위)으로 내려와 잠시 머물다 위로 흩어진다(작은 흰 빛 + 후처리 광원).
## 어머니 빛 자리(z = 세기 0..1, 0 이면 안 보임).
func _mother_at(bt: float) -> Vector3:
	var e: float = bt - _d_mother_at
	if e < 0.0 or e > _d_mother_sec + 0.5:
		return Vector3.ZERO
	var pl: Vector2 = _player_px()
	var dst: Vector2 = pl + MOM_AT + Vector2(0.0, -25.0)      # 어머니 가슴 자리 — 빛이 먼저 내려와 모습이 피어난다
	var src: Vector2 = pl + Vector2(-44.0, -170.0)
	var u: float = clampf(e / 0.6, 0.0, 1.0)
	var ue: float = 1.0 - (1.0 - u) * (1.0 - u)
	var p: Vector2 = src.lerp(dst, ue) + Vector2(0.0, roundf(sin(e * 4.0) * 1.5 * u))
	var fade: float = 1.0
	if e > _d_mother_sec:
		fade = clampf(1.0 - (e - _d_mother_sec) / 0.5, 0.0, 1.0)
		p.y -= (e - _d_mother_sec) * 40.0
	return Vector3(roundf(p.x), roundf(p.y), maxf(fade, 0.001))


## 처치 연출 광원(후처리가 이 프레임 _process 에서 읽는다 — 그리기 콜백에서 넣으면 늦는다).
func _death_lights(bt: float) -> void:
	var k: float = _pillar_k(bt)
	if k > 0.0:
		Juice.light_frame(Vector2(_pillar_x(), _pillar_base_y() - 24.0), 120.0 * k, 0.8 * k, 1)
	var m: Vector3 = _mother_at(bt)
	if m.z > 0.0:
		Juice.light_frame(Vector2(m.x, m.y + 8.0), 60.0, 0.8 * m.z, 1)


## 어머니 넋의 모습: 내려온 빛(가슴 자리)에서 0.4초에 피어나 딸 왼쪽에 서 있다가, 말이 끝나면 빛과 함께 떠오르며 흩어진다.
## 셰이더는 처치 첫 순간(흰 섬광 밑)에 show 0 으로 한 번 그려 미리 짓는다.
const MOM_AT: Vector2 = Vector2(-30.0, 1.0)      # 무당 발에서 어머니 발까지 px
var _mom: Sprite2D = null
var _mom_mat: ShaderMaterial = null
var _mom_tex: Array[Texture2D] = []


func _mother_figure(bt: float) -> void:
	if _mom == null:
		return
	if bt < 0.0 or bt > _d_mother_at + _d_mother_sec + 0.6:
		_mom.visible = false
		return
	var e: float = bt - _d_mother_at
	if e < 0.0:
		_mom.visible = bt < 0.4
		if _mom.visible:
			_mom.position = _player_px().round()
			_mom_mat.set_shader_parameter("show", 0.0)
		return
	var show: float = clampf((e - 0.35) / 0.4, 0.0, 1.0)
	var up: float = 0.0
	if e > _d_mother_sec:
		show *= clampf(1.0 - (e - _d_mother_sec) / 0.5, 0.0, 1.0)
		up = (e - _d_mother_sec) * 40.0
	_mom.visible = show > 0.0
	if not _mom.visible:
		return
	_mom.texture = _mom_tex[int(e * 5.0) % 4]
	_mom.position = (_player_px() + MOM_AT + Vector2(0.0, -2.0 - sin(e * 3.0) * 1.2 - up)).round()
	_mom_mat.set_shader_parameter("show", show)


func _draw_mother() -> void:
	var bt: float = _now_beat()
	var m: Vector3 = _mother_at(bt)
	if m.z <= 0.0:
		return
	var e: float = bt - _d_mother_at
	var u: float = clampf(e / 0.6, 0.0, 1.0)
	var fade: float = m.z
	var p: Vector2 = Vector2(m.x, m.y)
	var pulse: float = 0.85 + 0.15 * sin(e * 6.0)
	fade *= 1.0 - 0.65 * clampf((e - 0.45) / 0.4, 0.0, 1.0)      # 모습이 피어나면 빛은 가슴의 작은 불씨로
	_hi.draw_rect(Rect2(p.x - 8.0, p.y - 6.0, 17.0, 13.0), Color(BAEK, 0.08 * fade * pulse))
	_hi.draw_rect(Rect2(p.x - 5.0, p.y - 5.0, 11.0, 11.0), Color(BAEK, 0.16 * fade * pulse))
	# 넋 빛살 십자(가로 9 · 세로 7, 1px) — 작은 빛이 '별'로 읽히게
	_hi.draw_rect(Rect2(p.x - 9.0, p.y, 19.0, 1.0), Color(BAEK, 0.45 * fade * pulse))
	_hi.draw_rect(Rect2(p.x, p.y - 8.0, 1.0, 17.0), Color(BAEK, 0.45 * fade * pulse))
	_hi.draw_rect(Rect2(p.x - 3.0, p.y - 4.0, 7.0, 9.0), Color(BAEK, 0.4 * fade))
	_hi.draw_rect(Rect2(p.x - 4.0, p.y - 3.0, 9.0, 7.0), Color(BAEK, 0.4 * fade))
	_hi.draw_rect(Rect2(p.x - 2.0, p.y - 2.0, 5.0, 5.0), Color(WHITE, 0.9 * fade))
	_hi.draw_rect(Rect2(p.x - 1.0, p.y - 1.0, 3.0, 3.0), Color(1.0, 1.0, 1.0, fade))
	# 따라 내려오는 반짝임 꼬리(위쪽 3점)
	for k in 3:
		var q: Vector2 = p + Vector2(roundf(sin(e * 3.0 + float(k)) * 2.0), -6.0 - 5.0 * float(k))
		_hi.draw_rect(Rect2(q.x, q.y, 1.0, 1.0), Color(GOLD_HI, (0.8 - 0.25 * float(k)) * fade * (1.0 - u * 0.5)))


## 화면 위쪽 번개 줄기: 화면 px 로 잡은 점을 월드로 옮겨 위 층(z 6)에 그린다 — 월드 층이라 후처리(층 5)가 먹구름 색으로
## 다시 칠한다(위협 층 7 아래). 0.12초만.
func _draw_bolt() -> void:
	# 2D 꼭짓점 맞춤(snap_2d_vertices_to_pixel)이 켜져 있어 폭 1.0 사선은 0폭으로 접힌다 — 폭 −1(선 원형)으로 1px 를 지킨다.
	stat_bolt_draws += 1
	var inv: Transform2D = get_viewport().get_canvas_transform().affine_inverse()
	var main_n: int = mini(_bolt_b, _bolt_n)
	for i in main_n - 1:
		var a: Vector2 = (inv * _bolt[i]).round()
		var b: Vector2 = (inv * _bolt[i + 1]).round()
		_hi.draw_line(a, b, BOLT, -1.0)
		_hi.draw_line(a + Vector2(1, 0), b + Vector2(1, 0), Color(BOLT, 0.55), -1.0)
	for j in range(main_n, _bolt_n - 1):
		_hi.draw_line((inv * _bolt[j]).round(), (inv * _bolt[j + 1]).round(), Color(BOLT, 0.8), -1.0)


# ─── UI(층 11): 이름 · 어머니 한 줄 · "굿이 끝났다" ────────────────────

func _draw_ui() -> void:
	if _f_brush == null or _f_body == null:
		return
	var vs: Vector2 = _ui.get_viewport_rect().size
	var now: float = Game.time_sec()
	var e: float = now - _name_t0
	var n_end: float = _name_end()
	if e >= 0.0 and e <= n_end:
		if _claim_center(maxf(0.05, n_end - e)):
			_draw_name(e, vs)
	var bt: float = _now_beat()
	if bt < 0.0:
		return
	var me: float = bt - (_d_mother_at + 0.15)
	if me >= 0.0 and me <= _d_mother_sec - 0.15:
		_draw_caption(me, _d_mother_sec - 0.15, vs, _d_mother_ko)
	else:
		_cap_cx = -1.0
	var be: float = bt - _d_banner_at
	if be >= 0.0:
		_draw_end_banner(be, vs)


## 이름 글이 끝나는 경과(초): 보통 name_sec, 싸움 머리가 띠 밑에 들었으면 그때 + NAME_CUT_SEC(더 이르면).
func _name_end() -> float:
	return _name_sec if _name_cut < 0.0 else minf(_name_sec, _name_cut + NAME_CUT_SEC)


func _top_y() -> float:
	var hud: Object = _hud()
	var hb: float = 60.0
	if hud != null and hud.has_method(&"top_bottom"):
		hb = float(hud.call(&"top_bottom"))
	return maxf(hb + 8.0, 68.0)


## 큰 붓글씨 이름: 먹 붓 획 띠가 왼쪽에서 쓸고(0.16초) 이름이 내려앉는다. 둘째 줄(이야기 한 줄)도 띠 안에 둔다.
## 띠 = 가로 획 10줄(줄마다 시작·끝이 들쭉날쭉, 오른쪽 끝은 마른 붓처럼 갈라짐). 금 1px 줄 + 끝 마름모.
func _draw_name(e: float, vs: Vector2) -> void:
	var a: float = clampf(minf(e / 0.18, (_name_end() - e) / (0.45 if _name_cut < 0.0 else NAME_CUT_SEC)), 0.0, 1.0)
	# 글자 뒤로 귀신·바닥 무늬가 비치지 않게 거의 꽉 찬 먹(M5 반복 2 H — 옛 0.86·가장자리 0.56). 싸움 머리가 띠 밑에 들면 옅게 두지 않고
	# 글째 NAME_CUT_SEC 에 거둔다(_name_end).
	var band_k: float = 0.97
	var sp: float = clampf(e / 0.16, 0.0, 1.0)
	sp = 1.0 - (1.0 - sp) * (1.0 - sp)
	var cx: float = roundf(vs.x * 0.5) + _name_dx
	var top: float = _top_y() + NAME_TOP
	var size: int = 56
	var tw: float = _f_brush.get_string_size(_name_ko, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var sw: float = _f_body.get_string_size(_name_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if _name_sub != "" else 0.0
	var bw: float = maxf(maxf(tw, sw) + 120.0, 250.0)
	var bh: float = NAME_BH if _name_sub != "" else 72.0
	var x0: float = roundf(cx - bw * 0.5)
	var rows: int = 10
	var hrow: float = ceilf(bh / float(rows))
	for r in rows:
		var yy: float = top + float(r) * hrow
		var j0: float = _smear_j[r]
		var j1: float = _smear_j[(r + 7) % _smear_j.size()]
		var edge: float = absf(float(r) / float(rows - 1) * 2.0 - 1.0)
		var inset: float = 14.0 * edge * edge + 6.0 * (j0 + 1.0)
		var l0: float = x0 + roundf(inset)
		var l1: float = x0 + roundf((bw - inset * 0.7 + 10.0 * j1) * sp)
		var ra: float = band_k * a * (1.0 - 0.1 * edge * edge)
		if l1 <= l0:
			continue
		# 마른 붓 끝: 셋에 한 줄은 오른쪽 끝 가까이에서 끊긴다(같은 줄 두 토막)
		var gx: float = l1 - roundf(18.0 + 6.0 * j0)
		if r % 3 == 1 and gx > l0 + 8.0:
			var gw: float = 3.0 + roundf(2.0 * (j1 + 1.0))
			_ui.draw_rect(Rect2(l0, yy, gx - l0, hrow), Color(MK, ra))
			if l1 > gx + gw:
				_ui.draw_rect(Rect2(gx + gw, yy, l1 - gx - gw, hrow), Color(MK, ra * 0.8))
		else:
			_ui.draw_rect(Rect2(l0, yy, l1 - l0, hrow), Color(MK, ra))
	if e < 0.08:
		return
	var drop: float = roundf((1.0 - clampf((e - 0.08) / 0.2, 0.0, 1.0)) * -6.0)
	var ty: float = top + NAME_TY + drop
	var tx: float = roundf(cx - tw * 0.5)
	_ui.draw_string_outline(_f_brush, Vector2(tx, ty), _name_ko, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(MK, a))
	_ui.draw_string(_f_brush, Vector2(tx + 1.0, ty + 1.0), _name_ko, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(HW1, a * 0.8))
	_ui.draw_string(_f_brush, Vector2(tx, ty), _name_ko, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(HJ_UI, a))
	# 금 1px 줄 + 끝 마름모(이름 좌우)
	var gc: Color = Color(HW, a)
	var lw: float = roundf(40.0 * sp)
	var ly: float = top + NAME_TY - 9.0
	for sgn: float in SGN2:
		var lx: float = cx + sgn * (tw * 0.5 + 12.0)
		var x_a: float = lx if sgn > 0.0 else lx - lw
		_ui.draw_rect(Rect2(roundf(x_a), ly, lw, 1.0), gc)
		var dx: float = roundf(lx + sgn * lw)
		_ui.draw_rect(Rect2(dx - 1.0, ly, 3.0, 1.0), gc)
		_ui.draw_rect(Rect2(dx, ly - 1.0, 1.0, 3.0), gc)
	if _name_sub != "" and e > 0.3:
		var sa: float = a * clampf((e - 0.3) / 0.25, 0.0, 1.0)
		var sx: float = roundf(cx - sw * 0.5)
		var sy: float = top + bh - 10.0          # 글 위 끝 = 띠 위 + 70 — 붓글씨 먹 아래 끝(+63)과 7px 사이
		_ui.draw_string(_f_body, Vector2(sx + 1.0, sy + 1.0), _name_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(MK, sa))
		_ui.draw_string(_f_body, Vector2(sx, sy), _name_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(HJ2, sa))


## 어머니 한 줄: 테 없는 옅은 먹 띠 + 한지 글(느린 페이드, 전조 자막 결).
const COLD_OPEN := preload("res://ui/intro/cold_open.gd")      # 넋 빛 표(draw_soul_mark)
const MOTHER_SZ: int = 15
const MOTHER_MARK: float = 17.0
const C_MOTHER: Color = Color("fff4dc")       # 콜드 오픈·이야기 줄의 어머니 글 빛


func _draw_caption(e: float, dur: float, vs: Vector2, s: String) -> void:
	var a: float = clampf(minf(e / 0.35, (dur - e) / 0.4), 0.0, 1.0)
	a = a * a * (3.0 - 2.0 * a)
	if a <= 0.0:
		return
	# 콜드 오픈·판 안 이야기 줄과 같은 목소리로 읽히게 굵은 15 + 앞의 넋 빛 표(M5 반복 2 통합) — 배 속에서 부르던 어머니가 이제 풀려났다
	var size: int = MOTHER_SZ
	var f: Font = UiKit.bold()
	var tw: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + MOTHER_MARK
	var bw: float = tw + 80.0
	var cx: float = _caption_cx(vs, bw)
	var top: float = _top_y() + 10.0
	var bh: float = 28.0
	var x0: float = roundf(cx - bw * 0.5)
	# 먹판을 짙게(M5 반복 2 통합, 옛 0.55): 카메라가 무당에게 돌아오는 동안 흰 용 몸이 글 뒤로 지나가 첫 글자가 흰 몸에 묻혔다
	_ui.draw_rect(Rect2(x0 + 20.0, top, bw - 40.0, bh), Color(MK, CAPTION_PLATE_A * a))
	for i in 5:
		var aa: float = CAPTION_PLATE_A * a * float(i + 1) / 6.0
		_ui.draw_rect(Rect2(x0 + float(i) * 4.0, top, 4.0, bh), Color(MK, aa))
		_ui.draw_rect(Rect2(x0 + bw - float(i + 1) * 4.0, top, 4.0, bh), Color(MK, aa))
	var drift: float = roundf(-2.0 * clampf(e / dur, 0.0, 1.0))
	var tx: float = roundf(cx - tw * 0.5)
	COLD_OPEN.draw_soul_mark(_ui, Vector2(tx + 5.0, top + 13.0 + drift), a, e)
	tx += MOTHER_MARK
	_ui.draw_string(f, Vector2(tx + 1.0, top + 19.0 + drift + 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(MK, a))
	_ui.draw_string(f, Vector2(tx, top + 19.0 + drift), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(C_MOTHER, a))


## 어머니 한 줄 가로 가운데(화면 px): 빛기둥(흰 용 S 자 ±42px)이 아직 서 있고 글 띠와 겹치면 기둥에서 먼 쪽 빈 곳 가운데로 옮긴다
## (M4 반복 2 심사 7 — '서리야, 잘 보내 주었구나.' 위로 흰 용 몸이 지나갔다). 기둥이 없거나 안 겹치면 화면 가운데.
## 자리는 글이 처음 그려질 때 한 번 정하고, 카메라가 무당에게 돌아올 때(WH_HOLD 뒤 0.9초) 함께 가운데로 온다(M5 반복 2 리뷰 수정 — 무당은 가운데인데 글만 옆에 남았다).
const CAPTION_PLATE_A: float = 0.9
const CAPTION_PILLAR_HW: float = 46.0
var _cap_cx: float = -1.0


func _caption_cx(vs: Vector2, bw: float) -> float:
	if _cap_cx >= 0.0:
		return roundf(lerpf(_cap_cx, vs.x * 0.5, smoothstep(_d_mother_at + WH_HOLD, _d_mother_at + WH_HOLD + 0.9, _now_beat())))
	var cx: float = roundf(vs.x * 0.5)
	if _pillar_k(_now_beat()) > 0.0:
		var px: float = (get_viewport().get_canvas_transform() * Vector2(_pillar_x(), 0.0)).x
		if absf(px - cx) < bw * 0.5 + CAPTION_PILLAR_HW:
			var left_room: float = px - CAPTION_PILLAR_HW
			var right_room: float = vs.x - (px + CAPTION_PILLAR_HW)
			if left_room >= right_room:
				cx = roundf(clampf(left_room * 0.5, bw * 0.5 + 4.0, vs.x - bw * 0.5 - 4.0))
			else:
				cx = roundf(clampf(px + CAPTION_PILLAR_HW + right_room * 0.5, bw * 0.5 + 4.0, vs.x - bw * 0.5 - 4.0))
	_cap_cx = cx
	if Game.autotest:
		_log("caption cx=%.0f pillar_k=%.2f" % [cx, _pillar_k(_now_beat())])
	return cx


## "굿이 끝났다": 막 배너 결(먹 띠 + 금 1px 줄 + 붓 제목 + 작은 둘째 줄). 결과 화면으로 넘어갈 때까지 남는다.
func _draw_end_banner(e: float, vs: Vector2) -> void:
	var a: float = clampf(e / 0.2, 0.0, 1.0)
	var size: int = 36
	var tw: float = _f_brush.get_string_size(_d_banner_ko, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var sw: float = _f_body.get_string_size(_d_banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if _d_banner_sub != "" else 0.0
	var cx: float = roundf(vs.x * 0.5)
	var top: float = _top_y() + 4.0
	var bh: float = 66.0 if _d_banner_sub != "" else 46.0
	var bw: float = clampf(maxf(tw, sw) + 130.0, 280.0, vs.x - 40.0)
	var x0: float = roundf(cx - bw * 0.5)
	var fade: float = 24.0
	_ui.draw_rect(Rect2(x0 + fade, top, bw - fade * 2.0, bh), Color(MK, 0.76 * a))
	for i in 6:
		var aa: float = 0.76 * a * float(i + 1) / 7.0
		_ui.draw_rect(Rect2(x0 + float(i) * 4.0, top, 4.0, bh), Color(MK, aa))
		_ui.draw_rect(Rect2(x0 + bw - float(i + 1) * 4.0, top, 4.0, bh), Color(MK, aa))
	var gc: Color = Color(HW, a)
	var lx0: float = x0 + fade + 10.0
	var lx1: float = x0 + bw - fade - 10.0
	var lw: float = roundf((lx1 - lx0) * clampf(e / 0.3, 0.0, 1.0))
	var lm: float = roundf((lx0 + lx1) * 0.5)
	for li in 2:
		var ly: float = top + 3.0 if li == 0 else top + bh - 4.0
		_ui.draw_rect(Rect2(lm - roundf(lw * 0.5), ly, lw, 1.0), gc)
	var ty: float = top + 31.0
	var tx: float = roundf(cx - tw * 0.5)
	_ui.draw_string(_f_brush, Vector2(tx + 2.0, ty + 2.0), _d_banner_ko, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(MK, a))
	_ui.draw_string(_f_brush, Vector2(tx, ty), _d_banner_ko, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(HJ_UI, a))
	if _d_banner_sub != "":
		# 리뷰 수정: 밑글이 띠 바탕과 거의 같은 밝기로 늦게 번져 읽히지 않았다 → 제목 바로 뒤(0.1→0.25초) 한지 밝은 색 + 먹 테
		var sa: float = a * clampf((e - 0.1) / 0.15, 0.0, 1.0)
		var sx: float = roundf(cx - sw * 0.5)
		var sy: float = top + bh - 10.0
		_ui.draw_string_outline(_f_body, Vector2(sx, sy), _d_banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(MK, sa))
		_ui.draw_string(_f_body, Vector2(sx, sy), _d_banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(HJ_UI, sa))


# ─── 검사용 ────────────────────────────────────────────────────────────

## 지금 연출 상태 한 줄(미리보기·검사용).
func debug_line() -> String:
	return "stage=%d phase=%d bt=%.2f storm=%.2f fire=%.2f dawn=%.2f flash=%.2f bolt=%d/%.2fs ring=%s r=%.0f fire_k=%.2f p=%d rings=%d absorbed=%d done=%s" % [
		_stage, _phase, _now_beat(), _storm, _fire_sky, _dawn, TOD.dr_flash, _bolt_n, _rt - _bolt_t0, str(_ring.visible), _arena_r_cache,
		_fire_k, _p_live, _r_live, _absorbed_n, str(_done_sent)]


## 검사용: 처치 흰 섬광 지금 알파(0 = 꺼짐).
func debug_flash_alpha() -> float:
	return _flash_rect.color.a if _flash_rect != null and _flash_rect.visible else 0.0


## 검사용: 처치 연출 시간표(박 초) — 판 끝(death.total_beats)에 맞춰 당긴 뒤 값.
func debug_timeline() -> Dictionary:
	return {"ascend_at": _d_ascend_at, "mother_at": _d_mother_at, "mother_sec": _d_mother_sec, "banner_at": _d_banner_at,
		"banner_sec": _d_banner_sec, "done": _d_total, "end": _d_end}


## 검사용: 빛기둥 세기(0 = 안 보임)·가로 자리(월드 px).
func debug_pillar_k() -> float:
	return _pillar_k(_now_beat()) if _death_bt0 >= 0 else 0.0


func debug_pillar_x() -> float:
	return _pillar_x()


func perf_avg_ms() -> float:
	return float(_perf_acc) / float(maxi(1, _perf_n)) / 1000.0


func perf_max_ms() -> float:
	return float(_perf_max) / 1000.0


func perf_death_avg_ms() -> float:
	return float(_perf_d_acc) / float(maxi(1, _perf_d_n)) / 1000.0


func perf_death_max_ms() -> float:
	return float(_perf_d_max) / 1000.0


# ─── 검사용: 신호 처리기 계측(--sig-prof) ────────────────────────────────

## PROF_SIGS 의 모든 (지연 아닌) 연결을 끊고 같은 순서로 계측 감싸개를 다시 건다(부르는 순서·인자는 그대로).
func _sig_prof_install() -> void:
	if _prof_on:
		return
	_prof_on = true
	for sig: StringName in PROF_SIGS:
		if not Events.has_signal(sig):
			continue
		var argc: int = -1
		for sd: Dictionary in Events.get_signal_list():
			if StringName(sd.get("name", "")) == sig:
				argc = (sd.get("args", []) as Array).size()
				break
		if argc < 0 or argc > 4:
			continue
		var conns: Array = Events.get_signal_connection_list(sig)
		for c: Dictionary in conns:
			var cb: Callable = c.get("callable")
			var fl: int = int(c.get("flags", 0))
			if (fl & CONNECT_DEFERRED) != 0 or not cb.is_valid():
				continue
			var o: Object = cb.get_object()
			var nm: String = String(cb.get_method())
			var who: String = "?"
			if o != null:
				var scr: Script = o.get_script() as Script
				who = scr.resource_path.get_file().get_basename() if scr != null and scr.resource_path != "" else o.get_class()
			var i: int = _prof_key.size()
			_prof_key.append("%s>%s.%s" % [sig, who, nm])
			_prof_n.append(0)
			_prof_sum.append(0)
			_prof_max.append(0)
			_prof_at.append("")
			Events.disconnect(sig, cb)
			Events.connect(sig, _prof_wrap(argc, cb, i), fl)
	var pt0: int = Time.get_ticks_usec()
	print("[sigprof] print probe")
	var pt1: int = Time.get_ticks_usec()
	print("[sigprof] installed %d handlers (one print line costs %.3fms here)" % [_prof_key.size(), float(pt1 - pt0) / 1000.0])


## 연결마다 다른 Callable 이 되도록 람다로 감싼다(같은 메서드 + bind 는 Godot 가 같은 연결로 본다).
func _prof_wrap(argc: int, cb: Callable, i: int) -> Callable:
	match argc:
		0:
			return func() -> void: _pw0(cb, i)
		1:
			return func(a: Variant) -> void: _pw1(a, cb, i)
		2:
			return func(a: Variant, b: Variant) -> void: _pw2(a, b, cb, i)
		3:
			return func(a: Variant, b: Variant, c: Variant) -> void: _pw3(a, b, c, cb, i)
	return func(a: Variant, b: Variant, c: Variant, e: Variant) -> void: _pw4(a, b, c, e, cb, i)


func _prof_rec(i: int, us: int, a0: Variant) -> void:
	_prof_n[i] += 1
	_prof_sum[i] += us
	if us > _prof_max[i]:
		_prof_max[i] = us
		_prof_at[i] = "%s/%s" % [K.fmt_time(Game.time_sec()), str(a0).left(24)]
	if us >= 300:
		print("[sigprof] spike %s %.3fms at %s arg=%s" % [_prof_key[i], float(us) / 1000.0, K.fmt_time(Game.time_sec()), str(a0).left(24)])


func _pw0(cb: Callable, i: int) -> void:
	var t: int = Time.get_ticks_usec()
	cb.call()
	_prof_rec(i, Time.get_ticks_usec() - t, null)


func _pw1(a: Variant, cb: Callable, i: int) -> void:
	var t: int = Time.get_ticks_usec()
	cb.call(a)
	_prof_rec(i, Time.get_ticks_usec() - t, a)


func _pw2(a: Variant, b: Variant, cb: Callable, i: int) -> void:
	var t: int = Time.get_ticks_usec()
	cb.call(a, b)
	_prof_rec(i, Time.get_ticks_usec() - t, a)


func _pw3(a: Variant, b: Variant, c: Variant, cb: Callable, i: int) -> void:
	var t: int = Time.get_ticks_usec()
	cb.call(a, b, c)
	_prof_rec(i, Time.get_ticks_usec() - t, a)


func _pw4(a: Variant, b: Variant, c: Variant, e: Variant, cb: Callable, i: int) -> void:
	var t: int = Time.get_ticks_usec()
	cb.call(a, b, c, e)
	_prof_rec(i, Time.get_ticks_usec() - t, a)


func _sig_prof_print() -> void:
	if not _prof_on or _prof_printed:
		return
	_prof_printed = true
	var at: Atmosphere = _atmo()
	if at != null and at.stat_mote_draw_n > 0:
		print("[sigprof] atmosphere motes draw avg=%.3fms max=%.3fms frames=%d max_motes=%d" % [float(at.stat_mote_draw_us) / float(at.stat_mote_draw_n) / 1000.0,
			float(at.stat_mote_draw_max) / 1000.0, at.stat_mote_draw_n, at.stat_max_motes])
		if at.stat_mote_step_n > 0:
			print("[sigprof] atmosphere motes step+emit avg=%.3fms max=%.3fms frames=%d drawn_max=%d" % [float(at.stat_mote_step_us) / float(at.stat_mote_step_n) / 1000.0,
				float(at.stat_mote_step_max) / 1000.0, at.stat_mote_step_n, at.stat_mote_drawn_max])
	for i in _prof_key.size():
		if _prof_n[i] <= 0:
			continue
		print("[sigprof] %s n=%d avg=%.3fms max=%.3fms at=%s" % [_prof_key[i], _prof_n[i],
			float(_prof_sum[i]) / float(_prof_n[i]) / 1000.0, float(_prof_max[i]) / 1000.0, _prof_at[i]])
