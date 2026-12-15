extends ColorRect
## 화면 후처리(오컬트 분위기): occult_post.gdshader 구동. 소유: vfx(재설계 M1 패키지 A). (run.tscn PostLayer = CanvasLayer 5 / ScreenFx)
## ── 층 계약(docs/redesign/04 §3) ──
##   이 후처리는 CanvasLayer 5 의 ColorRect 가 hint_screen_texture 로 '그 아래(층 < 5, World 포함)'를 다시 칠한다.
##   위협 층(패키지 B: 예고·장판 CanvasLayer 7 = K.THREAT_LAYER, 적 탄 9 = K.THREAT_SHOT_LAYER, follow_viewport)·무당 금 테(8 = K.PLAYER_ECHO_LAYER)와
##   HUD(10+)는 이 보정·어둠·비네트를 받지 않는다(6 = 해원 신명 테두리).
##   이 층을 5 위로 올리지 않는다.
##  1 시간대 색보정(주 보정): TimeOfDay(키 {t, tint, sat, bright, ember (+ground, sky, scorch)}, 코드 기본값 = 03 타임라인,
##     data/waves_stage1.json → tod_keys 가 있으면 그것). 보스가 살아 있으면 '보스 밤' 쪽으로 섞는다.
##  2 빛: 무당 빛(반경 PLAYER_LIGHT_R_U = 6u, 평평한 원판 — 밤에도 둘레는 늘 밝다) + Juice 광원 ≤ 24
##     (수명/지속 광원 + 프레임 광원[굿판 소품·영가]). 광원 안은 시간대 어둠을 되돌린다. 난색 광원은 10Hz 계단 깜빡임.
##     앰비언트(Events.ambient_changed ← waves_stage1.lighting)는 이제 '연출 암전'(시작 3초·보스 정적)에만 쓴다:
##     AMBIENT_FLOOR 이상이면 추가 어둠 없음.
##  3 거리 색조: geori 마다 다른 밤 색 — 시간대가 주인이라 GEORI_TINT_WEIGHT 만큼만(3초에 걸쳐 옮겨 간다).
##  4 잉걸 테: 불타는 밤(TOD.ember)에 화면 가장자리 붉은 주황 너울.
##  5 먹 비네트: 기본 VIGNETTE_BASE 0.25(약하게), 살기·저체력·피격으로 짙어짐 + 시련 신령색 + 빙의·합일 + 보스 붉은 달.
##     달 원반·헤일로는 후처리가 아니라 월드 층(vfx/red_moon.gd, z −8)에 그린다 — 적·적탄을 가리지 않게. 여기서는 비네트 적빛만.
##  6 신명 오름: 황빛 데움(가장자리 색동 테는 haewon_system 의 vfx_sinmyeong_oreum_border — 셰이더 saekdong 은 예비, 0).
##  7 한지 그레인: 끔(04 §3 — 더러워 보이는 주원인). 셰이더 경로는 grain > 0 일 때만 돈다.
##  8 용 그림자(재설계 M3 반복 2, 패키지 O): vfx/dragon_shadow.gd 가 화면 px 캡슐(최대 SH_CAP)로 실루엣을 set_dragon_shadow 로 보낸다.
##     이 층(5) 아래 전부(땅·몹·픽업·내 공격)를 먹-청으로 곱해 누르고, 무당 몸 셀 픽셀만 비운다(threat_hole 과 같은 방식).
##     위협(7·9)·무당 테(8)·HUD(10+)는 이 뒤라 그 위에 그대로 남는다. 머리가 들어올 때 화면 전체 잠깐 어둡게(set_shadow_dim).
##     찾기: 그룹 &"screen_fx".
##  9 정적(10:00, Events.omen &"silence" {sec}): sec 동안 채도를 거의 빼고(SIL_DESAT) 먹 비네트를 조인다(SIL_VIG) — HUD 는 그대로.
## 10 흑룡 하늘(재설계 M4 N): vfx/dragon_cinematics.gd 가 TimeOfDay.dr_storm·dr_fire·dr_dawn·dr_flash 를 넣으면 1 의 시간대 보정이
##    먹구름(P2)·불타는 용(P3)·새벽(처치 뒤)으로 섞이고 번개가 하늘빛 띠를 밝힌다. 등장 1단계 그림자는 8 의 set_dragon_shadow 를 쓴다.
##    모두 이 층(5) 안이라 위협(7·9)·HUD(10+) 색은 그대로다. 먹구름·새벽에는 붉은 달이 가려지거나 진다.
## 시계: 실시간(일시정지 메뉴 위에서도 깜빡임이 돈다). 시뮬 상태를 바꾸지 않는다(시각은 Game.time_sec() 를 읽기만).

const TOD = preload("res://vfx/time_of_day.gd")   # 시간대 색보정(static 공유)
const ArenaLook = preload("res://vfx/arena_look.gd")   # 신령의 무대(static 공유, 재설계 M6)
const DESAT_BASE: float = 0.0              # 시간대 sat 이 평상시 채도를 정한다
const DESAT_MAX: float = 0.20
const SALGI_KNEE: float = 0.5
const VIGNETTE_BASE: float = 0.25
const MAX_LIGHTS: int = 24
const AMBIENT_FLOOR: float = 0.18          # 이 값 이상 = 추가 어둠 없음(시간대가 밤을 맡는다). 시작 3초·정적만 아래로
const PLAYER_LIGHT_R_U: float = 6.0        # 04 §3: 밤에도 무당 둘레 반경 6u 는 늘 밝다
const PLAYER_LIGHT_I: float = 1.0
const BOSS_NIGHT_RATE: float = 0.25        # 보스 밤으로 섞이는 속도(초당)
const GEORI_TINT_WEIGHT: float = 0.25      # 거리 색조는 시간대 보정에 밀려 약하게만(예전 값의 25%)

## 거리별 밤 색(곱). 모두 1 근처 — GEORI_TINT_WEIGHT 로 더 줄여서 쓴다(예전 경로 유지).
const GEORI_TINT: Dictionary = {
	&"geori_jutang_bujeong": Color(0.95, 0.97, 1.04),            # 부정거리: 차가운 먹청
	&"geori_gamang_sansin": Color(0.94, 1.01, 0.98),             # 산신거리: 솔숲 청록
	&"geori_byeolsang_daegam_jeseok": Color(1.00, 0.95, 1.01),   # 별상·대감: 자줏빛 밤
	&"geori_janggun_gunung_changbu": Color(1.04, 0.98, 0.92),    # 장군거리: 횃불 호박
	&"geori_jakdu": Color(1.07, 0.94, 0.90),                     # 작두거리: 붉은 열기
	&"geori_dwitjeon": Color(1.03, 1.00, 0.94),                  # 뒷전: 공물상 촛불
	&"geori_myeongbu": Color(0.90, 0.94, 1.07),                  # 명부: 저승 청백
}
const OBANG: Array[Color] = [Color(0.165, 0.36, 0.667), Color(0.784, 0.196, 0.176), Color(0.91, 0.725, 0.192),
	Color(0.913, 0.863, 0.753), Color(0.20, 0.18, 0.24)]

var _mat: ShaderMaterial
var _lights: PackedVector4Array = PackedVector4Array()
var _tones: PackedFloat32Array = PackedFloat32Array()
var _cand_d: PackedFloat32Array = PackedFloat32Array()
var _t: float = 0.0

var _ambient: float = 1.0
var _ambient_target: float = 1.0
var _ambient_rate: float = 1.0
var _ambient_from_waves: bool = false
var _tint: Color = Color.WHITE
var _tint_target: Color = Color.WHITE
var _aura: float = 0.0
var _aura_target: float = 0.0
var _aura_col: Color = Color.WHITE
var _hapil: bool = false
var _possessed: StringName = &""
var _saek: float = 0.0
var _moon: float = 0.0
var _moon_target: float = 0.0
var _boss_alive: bool = false
var _beat_pulse: float = 0.0
var _vig_hit: float = 0.0
var _deity_defs: GDScript = null
var stat_light_max: int = 0
var _geori_seen: StringName = &""
var _boss_k: float = 0.0

# 8 용 그림자(dragon_shadow.gd 가 채운다)
const SH_CAP: int = 64
var _sh_on: bool = false
var _sh_dim_v: float = 0.0
var _sh_hole_tex: Texture2D = null
# 9 정적(10:00): 채도·비네트(코드 기본값, Events.omen silence 의 params desat/vignette 가 있으면 그것)
const SIL_DESAT: float = 0.85
const SIL_VIG: float = 0.45
var _sil_t0: float = -1.0
var _sil_sec: float = 2.0
var _sil_desat: float = SIL_DESAT
var _sil_vig: float = SIL_VIG
var sil_k: float = 0.0                     # 계측: 지금 정적 강도 0..1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/occult_post.gdshader") as Shader
	material = _mat
	_lights.resize(MAX_LIGHTS)
	_tones.resize(MAX_LIGHTS)
	_cand_d.resize(MAX_LIGHTS)
	if ResourceLoader.exists("res://deities/deity_defs.gd"):
		_deity_defs = load("res://deities/deity_defs.gd") as GDScript
	Events.run_started.connect(_on_run_started)
	Events.ambient_changed.connect(_on_ambient)
	Events.trial_start.connect(func(_s: int, d: StringName) -> void: _set_aura(d, 1.0))
	Events.trial_arena.connect(func(on: bool, d: StringName, _c: Vector2, _r: float) -> void: _on_trial_arena(on, d))
	Events.trial_end.connect(func(_s: int, _d: StringName, _w: StringName) -> void: _aura_end())
	Events.hapil_start.connect(func(_ids: Array) -> void: _hapil = true; _aura_target = 1.0)
	Events.possession_changed.connect(_on_possession)
	Events.boss_spawned.connect(func(_h: int, _sp: StringName, _f: StringName) -> void: _boss_alive = true)
	Events.boss_resolved.connect(func(_h: int, _k: StringName, _n: float) -> void: _boss_alive = false)
	Events.beat.connect(func(_i: int, down: bool) -> void: _beat_pulse = maxf(_beat_pulse, 1.0 if down else 0.5))
	Events.player_damaged.connect(func(_a: float, _s: StringName, _hp: float, _m: float) -> void: _vig_hit = 1.0)
	_mat.set_shader_parameter("grain", 0.0)
	add_to_group(&"screen_fx")
	if Events.has_signal(&"omen"):
		Events.omen.connect(_on_omen)
	_on_run_started(&"")


func _on_run_started(_c: StringName) -> void:
	_ambient = 0.10 if Game.run_active or Game.state == Game.State.RUN else 1.0
	_ambient_target = 0.30
	_ambient_rate = 0.1
	_ambient_from_waves = false
	_tint = _geori_tint(&"geori_jutang_bujeong")
	_tint_target = _tint
	_aura = 0.0
	_aura_target = 0.0
	_hapil = false
	_possessed = &""
	_saek = 0.0
	_moon = 0.0
	_moon_target = 0.0
	_boss_alive = false
	_boss_k = 0.0
	TOD.boss_k = 0.0
	TOD.reset_dragon()
	TOD.reset_trial()
	_geori_seen = &""
	stat_light_max = 0
	clear_dragon_shadow()
	_sil_t0 = -1.0
	sil_k = 0.0


# ─── 8 용 그림자 · 9 정적 (재설계 M3 반복 2, 패키지 O) ───────────────────

## dragon_shadow.gd 가 매 프레임 부른다. seg/rad 는 화면 px 캡슐(앞 n 개만 쓴다), bbox = (x0, y0, x1, y1) 화면 px.
## amt = 등장 포락선 0..1, tint = 코어 곱(먹-청), soft = 가장자리 px, desat = 그림자 안 채도 낮춤.
func set_dragon_shadow(n: int, seg: PackedVector4Array, rad: PackedVector2Array, bbox: Vector4, amt: float,
		tint: Color, soft: float, desat: float) -> void:
	if amt <= 0.001 or n <= 0:
		clear_dragon_shadow()
		return
	_sh_on = true
	_mat.set_shader_parameter(&"sh_seg", seg)
	_mat.set_shader_parameter(&"sh_rad", rad)
	_sp(&"sh_n", mini(n, SH_CAP))
	_sp(&"sh_bbox", bbox)
	_sp(&"sh_amt", amt)
	_sp(&"sh_tint", tint)
	_sp(&"sh_soft", soft)
	_sp(&"sh_desat", desat)


func clear_dragon_shadow() -> void:
	if _mat == null:
		return
	_sh_on = false
	_sp(&"sh_amt", 0.0)
	_sp(&"sh_n", 0)
	_sp(&"body_cell_size", Vector2.ZERO)


## 머리가 화면에 들어올 때 화면 전체 잠깐 어둡게(0..0.15). dragon_shadow 가 포락선을 매 프레임 보낸다.
func set_shadow_dim(v: float) -> void:
	_sh_dim_v = clampf(v, 0.0, 0.15)


func _on_omen(kind: StringName, p: Dictionary) -> void:
	if kind == &"silence":
		_sil_t0 = Game.stage_sec()
		_sil_sec = maxf(0.5, float(p.get("sec", 2.0)))
		_sil_desat = clampf(float(p.get("desat", SIL_DESAT)), 0.0, 1.0)
		_sil_vig = clampf(float(p.get("vignette", SIL_VIG)), 0.0, 0.7)


## 그림자가 켜져 있는 동안: 무당 몸 셀(화면 px)을 셰이더에 맞춘다 — 몸 픽셀은 그림자를 받지 않는다(위계 무당 > 전조).
func _sync_shadow_hole() -> void:
	var pn: Node2D = Game.player
	var pl: Player = (pn as Player) if is_instance_valid(pn) else null
	var spr: Sprite2D = pl.sprite if pl != null else null
	if spr == null or spr.texture == null or not spr.visible or not pl.is_visible_in_tree():
		_sp(&"body_cell_size", Vector2.ZERO)
		return
	if spr.texture != _sh_hole_tex:
		_sh_hole_tex = spr.texture
		_mat.set_shader_parameter(&"body_tex", _sh_hole_tex)
	var xf: Transform2D = get_viewport().get_canvas_transform()
	_sp(&"body_tl", (xf * (spr.global_position + spr.offset)).round())
	_sp(&"body_cell_origin", spr.region_rect.position)
	_sp(&"body_cell_size", spr.region_rect.size)
	_sp(&"body_flip", 1.0 if spr.flip_h else 0.0)


func _on_ambient(a: float, fade: float) -> void:
	_ambient_from_waves = true
	var floor_v: float = AMBIENT_FLOOR if Game.stage_sec() >= 3.0 else 0.0
	# 보스 직전 정적(연출 1~3초만 진짜 암흑): waves_stage1.boss_time_sec −0.5 ~ + boss.silence_sec (스테이지 1 = 10:00, 2초)
	var bt: float = Data.num("waves_stage1", "boss_time_sec", 600.0)
	if Game.stage_sec() >= bt - 0.5 and Game.stage_sec() < bt + Data.num("waves_stage1", "boss.silence_sec", 2.0):
		floor_v = 0.0
	_ambient_target = maxf(a, floor_v)
	_ambient_rate = absf(_ambient_target - _ambient) / maxf(fade, 0.25)


## 거리 색조(약하게): 1 에서 GEORI_TINT_WEIGHT 만큼만 옮긴다.
func _geori_tint(id: StringName) -> Color:
	var c: Color = GEORI_TINT.get(id, Color.WHITE)
	return Color.WHITE.lerp(c, GEORI_TINT_WEIGHT)


func _set_geori(id: StringName) -> void:
	_tint_target = _geori_tint(id)
	_moon_target = 0.35 if id == &"geori_myeongbu" else 0.0


func _deity_color(d: StringName) -> Color:
	if _deity_defs != null:
		var v: Variant = _deity_defs.call("color", d)
		if v is Color:
			return v
	return K.COL_HANJI


func _set_aura(d: StringName, s: float) -> void:
	_aura_col = _deity_color(d)
	_aura_target = s
	if ArenaLook.live():
		_aura_col = ArenaLook.theme_of(d).get("key", _aura_col)   # 무대 위에서는 그 무대의 빛(용왕의 신령색은 넋 구슬 청록과 겹친다)


## 신령의 무대(재설계 M6): 무대가 번지는 순간부터 화면 가장자리에 신령 빛이 들고, 걷히면 물러난다(빙의 중이면 빙의 빛이 남는다).
func _on_trial_arena(on: bool, d: StringName) -> void:
	if on:
		_aura_col = ArenaLook.theme_of(d).get("key", _deity_color(d))
		_aura_target = 1.0
	elif _possessed == &"":
		_aura_end()


func _aura_end() -> void:
	if _possessed != &"":
		_set_aura(_possessed, 0.55)
	elif not _hapil:
		_aura_target = 0.0


func _on_possession(d: StringName, active: bool) -> void:
	if active:
		_possessed = d
		_set_aura(d, 0.55)
	elif d == _possessed:
		_possessed = &""
		_aura_end()


## 재설계 M3 P(성능): 셰이더 유니폼은 값이 바뀐 것만 보낸다(매 프레임 20번 가까운 호출 → 바뀐 몇 개). 그림 불변.
var _sp_last: Dictionary = {}


func _sp(n: StringName, v: Variant) -> void:
	var o: Variant = _sp_last.get(n)
	if o != null and typeof(o) == typeof(v) and o == v:
		return
	_sp_last[n] = v
	_mat.set_shader_parameter(n, v)


## 실시간 1차 추종(초당 rate 만큼)
func _approach(v: float, target: float, rate: float, dt: float) -> float:
	return move_toward(v, target, rate * dt)


func _process(delta: float) -> void:
	_t += delta
	var in_run: bool = Game.run_active
	# 앰비언트: 웨이브 조명 신호가 없으면 시작 3초 0.10 → 0.30(design/08 §4.3)
	if in_run and not _ambient_from_waves and Game.stage_sec() >= 3.0 and _ambient_target < 0.3:
		_ambient_target = 0.30
		_ambient_rate = 0.2 / 1.5
	if not in_run:
		_ambient_target = 1.0
		_ambient_rate = 2.0
	_ambient = _approach(_ambient, _ambient_target, maxf(_ambient_rate, 0.05), delta)
	if in_run and Beat.geori_id != _geori_seen:
		_geori_seen = Beat.geori_id
		_set_geori(_geori_seen)
	var tk: float = minf(1.0, delta / 3.0)
	_tint = _tint.lerp(_tint_target, tk)
	_aura = _approach(_aura, _aura_target, 1.5, delta)
	if _hapil:
		# 합일: 오방색이 박마다 돈다
		_aura_col = OBANG[posmod(Beat.beat_index, OBANG.size())]
	_saek = _approach(_saek, 1.0 if Game.sinmyeong_oreum else 0.0, 3.3, delta)
	var mt: float = 1.0 if _boss_alive else _moon_target
	# 흑룡(M4): 먹구름(P2)이 달을 가리고, 처치 뒤 새벽이 오면 달이 진다(TOD.dr_* 는 dragon_cinematics 가 넣는다)
	mt *= 1.0 - maxf(TOD.dr_storm * 0.85, TOD.dr_dawn)
	# 새벽(처치 2.65초~)엔 달이 새벽빛(2초)과 함께 진다 — 평소 0.5/초로는 연출이 끝나도 달이 반쯤 남는다
	_moon = _approach(_moon, mt, 1.6 if TOD.dr_dawn > 0.001 else 0.5, delta)
	_beat_pulse = maxf(0.0, _beat_pulse - delta * 4.0)
	_vig_hit = maxf(0.0, _vig_hit - delta * 3.0)
	# 1 저채도 + 4 비네트
	var s: float = clampf(Game.salgi / 100.0, 0.0, 1.0)
	var ds: float = DESAT_BASE + (DESAT_MAX - DESAT_BASE) * clampf((s - SALGI_KNEE) / (1.0 - SALGI_KNEE), 0.0, 1.0)
	var low_hp: float = 0.0
	if in_run and Game.hp_max > 0.0:
		low_hp = clampf(1.0 - (Game.hp / Game.hp_max) / 0.3, 0.0, 1.0)     # 체력 30% 아래에서 먹빛이 조여 온다
	var vig: float = VIGNETTE_BASE + 0.10 * s + 0.15 * low_hp + 0.08 * _vig_hit + ArenaLook.vig
	# 9 정적: 0.25초에 걸쳐 조여 들고, 끝 0.5초에 풀린다(게임 시간 — 멈춤을 따른다)
	sil_k = 0.0
	if in_run and _sil_t0 >= 0.0:
		var se: float = Game.stage_sec() - _sil_t0
		if se >= 0.0 and se < _sil_sec + 0.5:
			sil_k = clampf(minf(se / 0.25, (_sil_sec + 0.5 - se) / 0.5), 0.0, 1.0)
		elif se >= _sil_sec + 0.5:
			_sil_t0 = -1.0
	vig += _sil_vig * sil_k
	_sp(&"vignette", minf(vig, 0.95))
	# 1 시간대 색보정(보스가 살아 있으면 보스 밤 쪽으로)
	_boss_k = _approach(_boss_k, 1.0 if _boss_alive else 0.0, BOSS_NIGHT_RATE, delta)
	TOD.boss_k = _boss_k
	TOD.sample(Game.stage_sec() if in_run else 0.0)
	var neutral: bool = not in_run
	_sp(&"tod_tint", Color.WHITE if neutral else TOD.tint)
	_sp(&"tod_sat", 1.0 if neutral else TOD.sat)
	_sp(&"tod_bright", 1.0 if neutral else TOD.bright)
	_sp(&"tod_sky", Color.WHITE if neutral else TOD.sky)
	_sp(&"tod_ember", 0.0 if neutral else TOD.ember)
	_sp(&"desaturate", maxf(ds, _sil_desat * sil_k))
	# 8 용 그림자: 켜져 있으면 무당 몸 구멍을 맞추고, 머리 진입 어둡게는 늘 보낸다(꺼지면 0)
	if _sh_on:
		_sync_shadow_hole()
	_sp(&"sh_dim", _sh_dim_v if in_run else 0.0)
	# 신명 오름: 가장자리 색동 테는 haewon 의 vfx_sinmyeong_oreum_border 가 그린다 → 셰이더 색동 줄무늬는 끄고 황빛 데움만
	var warm: Color = _tint * Color(1.0 + 0.06 * _saek, 1.0, 1.0 - 0.10 * _saek)
	_sp(&"tint", warm)
	_sp(&"aura", _aura)
	_sp(&"aura_col", _aura_col)
	_sp(&"saekdong", 0.0)
	_sp(&"red_moon", _moon)          # 비네트 적빛만(달 원반은 월드 층 RedMoon)
	var vp: VfxPlayer = Game.vfx as VfxPlayer
	if vp != null and vp.moon != null:
		vp.moon.amount = _moon
		vp.moon.beat_pulse = floorf(_beat_pulse * 4.0) / 4.0
	_sp(&"beat_pulse", floorf(_beat_pulse * 4.0) / 4.0)   # 계단(부드러운 맥동 금지)
	_sp(&"fx_time", _t)
	# 앰비언트는 '연출 암전'만: 하한 이상이면 1(추가 어둠 없음)
	_sp(&"ambient", clampf(_ambient / AMBIENT_FLOOR, 0.0, 1.0) if in_run else 1.0)
	_push_lights(in_run)


func _flick(i: int) -> float:
	var step: int = int(floorf(_t * 10.0)) * 7919 + i * 104729
	step = (step ^ (step >> 13)) * 1274126177
	return float(absi(step ^ (step >> 16)) % 2001) / 1000.0 - 1.0


## 광원 하나를 후보 목록에 넣는다(화면 밖이면 버림). 가득 차면 화면 중심에서 가장 먼 것을 바꾼다.
func _offer(n: int, sp: Vector2, r: float, i: float, tone: int, center: Vector2, vs: Vector2) -> int:
	if sp.x < -r or sp.y < -r or sp.x > vs.x + r or sp.y > vs.y + r or r <= 1.0 or i <= 0.001:
		return n
	var d: float = sp.distance_squared_to(center)
	var slot: int = n
	if n >= MAX_LIGHTS:
		var far: float = -1.0
		slot = -1
		for k in MAX_LIGHTS:
			if _cand_d[k] > far:
				far = _cand_d[k]
				slot = k
		if slot < 0 or far <= d:
			return n
	else:
		n += 1
	_lights[slot] = Vector4(floorf(sp.x + 0.5), floorf(sp.y + 0.5), r, i)
	_tones[slot] = float(tone)
	_cand_d[slot] = d
	return n


func _push_lights(in_run: bool) -> void:
	var n: int = 0
	if not in_run:
		_sp(&"player_light", Vector4(0, 0, 0, 0))
	if in_run:
		var xf: Transform2D = get_viewport().get_canvas_transform()
		var vs: Vector2 = get_viewport().get_visible_rect().size
		var center: Vector2 = vs * 0.5
		var pl: Node2D = Game.player
		if pl != null:
			# 무당 빛(04 §3): 몸 가운데(발 −23px), 반경 6u 평평한 원판 — 전용 유니폼(광원 슬롯 24개와 따로)
			var f0: float = _flick(0)
			var sp: Vector2 = xf * (pl.global_position + Vector2(0, -23))
			_sp(&"player_light", Vector4(floorf(sp.x + 0.5), floorf(sp.y + 0.5),
				PLAYER_LIGHT_R_U * K.UNIT_PX + f0 * 2.0, PLAYER_LIGHT_I))
		else:
			_sp(&"player_light", Vector4(0, 0, 0, 0))
		for li in Juice.LIGHT_CAP:
			if Juice.lt_on[li] == 0:
				continue
			var k: float = 1.0
			if Juice.lt_life[li] > 0.0:
				k = 1.0 - floorf(Juice.lt_age[li] / Juice.lt_life[li] * 4.0) / 4.0   # 수명 광원: 4단 계단 감쇠
			var tn: int = Juice.lt_tone[li]
			var fl: float = _flick(li + 1) if tn == 0 else 0.0
			n = _offer(n, xf * Vector2(Juice.lt_x[li], Juice.lt_y[li]), Juice.lt_r[li] * (1.0 + 0.03 * fl),
				Juice.lt_i[li] * k * (1.0 + 0.06 * fl), tn, center, vs)
		var fc: int = Juice.frame_light_count()
		for fi in fc:
			n = _offer(n, xf * Vector2(Juice.fl_x[fi], Juice.fl_y[fi]), Juice.fl_r[fi], Juice.fl_i[fi], Juice.fl_tone[fi], center, vs)
	stat_light_max = maxi(stat_light_max, n)
	_sp(&"light_count", n)
	if n > 0:
		_mat.set_shader_parameter("lights", _lights)
		_mat.set_shader_parameter("light_tone", _tones)
