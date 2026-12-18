extends Node2D
## 신령의 무대 그림(재설계 M6, docs/redesign/09 §3). 소유: vfx. VfxPlayer 가 자식으로 하나 둔다.
## 하는 일: TrialDirector 의 읽기 전용 값(arena_on·arena_k·arena_deity·anchor·arena_r)을 매 프레임 읽어
##   1) static 값으로 정리 → 바닥(run/ground.gd)·하늘빛(vfx/time_of_day.gd)·비네트(vfx/screen_fx.gd)·평소 소품(vfx/atmosphere.gd)이 읽는다.
##   2) 둘레 소품(vfx/arena_rim.gd — 아틀라스 한 장 + MultiMesh, draw call 1번)을 열 때 한 번 놓고, 티끌(솔잎·방울·꽃잎…)을 낸다.
##   3) 판 초반에 그 신령의 그림을 한 프레임에 하나씩 데운다(무대가 열리는 순간 버벅이지 않게).
## 모습은 모두 data/deities.json "arena"(색·바닥 무늬·소품 자리·티끌·하늘빛·소리 바탕) 에서 온다.
## 연출 전용: 시뮬 상태와 시뮬 난수를 건드리지 않는다. 할당은 무대가 열릴 때 한 번뿐이다.
## class_name 없음 → `const ArenaLook := preload("res://vfx/arena_look.gd")` 로 쓴다(static 값은 공유된다).

const TOD = preload("res://vfx/time_of_day.gd")
const ART = preload("res://vfx/arena_art.gd")
const RIM = preload("res://vfx/arena_rim.gd")
const Defs = preload("res://deities/deity_defs.gd")

## data "ground" 이름 → 셰이더 theme_id
const GROUND_ID: Dictionary = {"needles": 1, "water": 2, "stars": 3, "camp": 4, "flowers": 5, "mat": 6}
const OMEN_IN: float = 0.8                  # 예고: 세상이 어두워지는 시간(초)
const OMEN_DIM: float = 0.16                # 예고 동안 낮추는 밝기
const FAIL_SEC: float = 0.3                 # 진 시험: 빛이 꺼지는 시간(초)
const FAIL_LIT: float = 0.34                # 꺼진 뒤 남는 밝기
const WARM_BUDGET_US: int = 2000          # 데우기: 한 프레임에 쓰는 시간
const BURST_CAP: int = 48                   # 무대가 열릴 때 흩어지는 귀신 재(티끌 수 상한)
const DIPPER: PackedVector2Array = [Vector2(-1.0, -0.25), Vector2(-0.62, -0.5), Vector2(-0.2, -0.2), Vector2(-0.3, 0.3),
	Vector2(0.2, 0.35), Vector2(0.6, 0.15), Vector2(1.0, 0.42)]     # 별 과제가 없을 때의 북두칠성(반지름 224px 배)

# ─── 다른 그림이 읽는 값(static) ───
static var theme_id: int = 0                # 0 = 무대 없음
static var k: float = 0.0                   # 열린 정도 0..1
static var front: float = 0.0               # 무대가 번진 반지름(px)
static var edge: float = 0.0                # 번지는 테두리 빛
static var lit: float = 1.0                 # 무대 밝기(진 시험은 빛이 꺼진다)
static var rope: float = 0.0                # 금줄이 둘러진 정도
static var center: Vector2 = Vector2.ZERO
static var radius: float = 288.0
static var vig: float = 0.0                 # 비네트 더하기
static var theme: Dictionary = {}           # 지금 무대(정리한 값)
static var serial: int = 0                  # 무대가 바뀔 때마다 +1(바닥이 색을 다시 넣는다)
static var dipper: PackedVector2Array = PackedVector2Array()

static var stat_us: int = 0                 # 무대가 열린 동안 이 노드·바닥 값 넣기에 쓴 시간(µs 합·최대·프레임 수) — 검사 로그
static var stat_us_max: int = 0
static var stat_n: int = 0
static var _themes: Dictionary = {}         # 신령 id → 정리한 무대
static var _themes_src: Variant = null

var _td: TrialDirector = null
var _open: bool = false
var _logged_open: bool = false
var _failed: bool = false
var _deity: StringName = &""
var _omen: float = 0.0
var _t: float = 0.0
var _rim: MultiMeshInstance2D                          # 둘레 소품(vfx/arena_rim.gd)
var _mote_acc: float = 0.0
var _warm_q: Array[Callable] = []
var _warm_for: StringName = &""
var _warm_draw: int = 0                                # 남은 '보이지 않게 그려 보기' 프레임
var stat_warm_max_us: int = 0
var _off: bool = false                                 # 진단: --no-arena-look 이면 무대 그림을 켜지 않는다(성능 A/B)
var _warm_worst: String = ""


func _ready() -> void:
	z_as_relative = false
	_rim = RIM.new()
	add_child(_rim)
	Events.run_started.connect(func(_c: StringName) -> void: _reset())
	Events.trial_arena.connect(_on_trial_arena)
	Events.run_ended.connect(_on_run_ended)
	_off = OS.is_debug_build() and DebugTools.args.has("no-arena-look")
	_reset()


func _exit_tree() -> void:
	_clear_static()


static func _clear_static() -> void:
	theme_id = 0
	k = 0.0
	front = 0.0
	edge = 0.0
	lit = 1.0
	rope = 0.0
	vig = 0.0
	TOD.reset_trial()


func _reset() -> void:
	_clear_static()
	_open = false
	_logged_open = false
	_failed = false
	_omen = 0.0
	_mote_acc = 0.0
	_warm_for = &""
	_warm_q.clear()
	_warm_draw = 0
	_rim.visible = false


## 무대가 열려 있거나 걷히는 중인가(가장자리 소품·평소 소품 감추기 공용).
static func live() -> bool:
	return theme_id > 0


# ─── 자료 ─────────────────────────────────────────────────────────────

## 신령의 무대 자료(색·소품 목록을 한 번만 정리). 자료가 없으면 빈 사전 → 무대 그림 없이 진행한다.
static func theme_of(d: StringName) -> Dictionary:
	var src: Variant = Data.get_value("deities", "arena", {})
	if not is_same(src, _themes_src):
		_themes_src = src
		_themes.clear()
	if _themes.has(d):
		return _themes[d]
	var raw: Dictionary = (src as Dictionary).get(String(d), {}) if src is Dictionary else {}
	var out: Dictionary = {}
	if not raw.is_empty():
		var cols: PackedColorArray = PackedColorArray()
		for c: Variant in raw.get("cols", []):
			cols.append(Color.html(String(c)))
		while cols.size() < 8:
			cols.append(Color(0.2, 0.2, 0.2))
		var ropes: PackedColorArray = PackedColorArray()
		for c2: Variant in raw.get("rope", []):
			ropes.append(Color.html(String(c2)))
		while ropes.size() < 3:
			ropes.append(Color(0.6, 0.5, 0.35))
		var motes: Array = raw.get("motes", ["needle", 0.0])
		out = {"id": int(GROUND_ID.get(String(raw.get("ground", "")), 0)), "name": String(raw.get("name", "")), "cols": cols, "rope": ropes,
			"out": Color.html(String(raw.get("out", "#101010"))), "key": Color.html(String(raw.get("key", "#d0b060"))),
			"vig": float(raw.get("vig", 0.0)), "sky": TOD.trial_key(raw.get("sky", {})), "mote": String(motes[0]), "mote_rate": float(motes[1]),
			"rim": raw.get("rim", []), "amb": raw.get("amb", {})}
	_themes[d] = out
	return out


# ─── 갱신 ─────────────────────────────────────────────────────────────

func _director() -> TrialDirector:
	if not is_instance_valid(_td):
		_td = Game.run_root.get_node_or_null(^"Systems/TrialDirector") as TrialDirector if is_instance_valid(Game.run_root) else null
	return _td


func _process(_delta: float) -> void:
	var td: TrialDirector = _director()
	if td == null or _off:
		return
	var t0: int = Time.get_ticks_usec()
	_tick(td)
	if _open:
		add_cost(Time.get_ticks_usec() - t0)


## frame = 이 노드의 프레임 몫(프레임 수를 센다). 바닥(run/ground.gd)은 false 로 시간만 더한다(그 프레임 몫에 합쳐 평균을 낸다).
static func add_cost(us: int, frame: bool = true) -> void:
	stat_us += us
	if frame:
		stat_n += 1
	stat_us_max = maxi(stat_us_max, us)


func _tick(td: TrialDirector) -> void:
	var dt: float = Game.anim_dt if Game.run_active else 0.0
	_t += dt
	if td.st_enabled and not td.st_done:
		_warm(td)
	if _warm_draw > 0:
		_warm_draw -= 1
		if _warm_draw == 0 and not _open:
			_rim.visible = false
	# 예고: 세상이 조금 어두워진다. 무대가 번지면 무대의 하늘빛이 넘겨받는다.
	var want: float = 1.0 if td.st_live and td.ph == TrialDirector.Ph.OMEN else 0.0
	_omen = move_toward(_omen, want, dt / OMEN_IN)
	if td.arena_on and not _open:
		_open_theme(td)
	if not _open:
		TOD.trial_omen = _step8(_omen) * OMEN_DIM
		return
	k = td.arena_k if td.arena_on or td.arena_k > 0.0 else 0.0
	var e: float = 1.0 - (1.0 - k) * (1.0 - k)
	front = radius * e
	if td.arena_on:
		_failed = false
		edge = 1.0 if k < 1.0 else move_toward(edge, 0.0, dt * 3.0)
		lit = 1.0
		if k >= 1.0 and not _logged_open:
			_logged_open = true
			_log("open deity=%s place=%s props=%d lights=%d t=%.1f stage=%.1f" % [_deity, theme.get("name", ""), _rim.item_count(), _rim.light_count(),
				Game.time_sec(), Game.stage_sec()])
	else:
		# 걷힘: 이기면 신령의 빛 테두리가 가운데로 되돌아오고, 지면 빛만 꺼진다.
		_failed = td.trial_failed
		edge = 0.0 if _failed else 1.0
		lit = move_toward(lit, FAIL_LIT if _failed else 1.0, dt / FAIL_SEC * (1.0 - FAIL_LIT))
	rope = clampf((k - 0.45) / 0.55, 0.0, 1.0)
	vig = float(theme.get("vig", 0.0)) * _step8(k)
	TOD.trial_k = _step8(k)
	TOD.trial_omen = _step8(_omen) * OMEN_DIM * (1.0 - k)
	_update_dipper(td)
	_rim.update(k, lit, _t, _view())
	if dt > 0.0:
		_spawn_motes(dt)
	if not td.arena_on and k <= 0.0:
		_close()


## 8계단(하늘빛·비네트가 부드러운 띠로 미끄러지지 않게).
static func _step8(v: float) -> float:
	return floorf(clampf(v, 0.0, 1.0) * 8.0 + 0.5) / 8.0


func _open_theme(td: TrialDirector) -> void:
	var th: Dictionary = theme_of(td.arena_deity)
	if th.is_empty():
		return
	_open = true
	_logged_open = false
	_deity = td.arena_deity
	theme = th
	theme_id = int(th["id"])
	stat_us = 0
	stat_us_max = 0
	stat_n = 0
	center = td.anchor.round()
	radius = td.arena_r
	lit = 1.0
	_mote_acc = 0.0
	TOD.set_trial(th["sky"])
	dipper.resize(7)
	for i in 7:
		dipper[i] = center + DIPPER[i] * 224.0
	serial += 1
	_rim.build(_deity, th, center, radius)
	_rim.visible = true


func _close() -> void:
	_log("close deity=%s result=%s t=%.1f stage=%.1f cost_us avg=%d max=%d" % [_deity, "fail" if _failed else "win", Game.time_sec(), Game.stage_sec(),
		stat_us / maxi(1, stat_n), stat_us_max])
	_open = false
	_rim.visible = false
	_clear_static()


## 시험 도중 판이 끝나면: 결과 화면 뒤 세상은 그 모습 그대로 멈춘다(갑자기 바뀌지 않게). 값은 다음 판·장면을 떠날 때 지운다.
func _on_run_ended(_r: Dictionary) -> void:
	if _open:
		_log("run ended mid-trial deity=%s k=%.2f t=%.1f" % [_deity, k, Game.time_sec()])


func _log(s: String) -> void:
	if Game.autotest:
		print("[arena] ", s)


## 칠성 과제의 실제 별 자리를 따라간다(두 번째 별자리는 돌아가 있다).
func _update_dipper(td: TrialDirector) -> void:
	if theme_id != 3 or td.ph != TrialDirector.Ph.TRIAL:
		return
	var tk: RefCounted = td.task as RefCounted
	if tk == null or int(tk.get(&"kind")) != 3:
		return
	var ox: PackedFloat32Array = tk.get(&"ox")
	var oy: PackedFloat32Array = tk.get(&"oy")
	if ox.size() < 7 or (dipper[0].x == ox[0] and dipper[0].y == oy[0] and dipper[6].x == ox[6]):
		return
	for i in 7:
		dipper[i] = Vector2(ox[i], oy[i])
	serial += 1


func _view() -> Rect2:
	var cam: Camera2D = Game.camera
	var vs: Vector2 = get_viewport_rect().size / (cam.zoom if cam != null else Vector2.ONE)
	var c: Vector2 = cam.get_screen_center_position() if cam != null else Vector2.ZERO
	return Rect2(c - vs * 0.5, vs)


# ─── 티끌 ─────────────────────────────────────────────────────────────

func _atmo() -> Atmosphere:
	var vp: VfxPlayer = get_parent() as VfxPlayer
	return vp.atmosphere if vp != null else null


func _spawn_motes(dt: float) -> void:
	var at: Atmosphere = _atmo()
	if at == null or k < 0.4 or lit < 0.7:
		return
	_mote_acc += dt * float(theme.get("mote_rate", 0.0))
	if _mote_acc < 1.0:
		return
	_mote_acc -= 1.0
	var v: Rect2 = _view()
	var p: Vector2 = Vector2(randf_range(v.position.x, v.end.x), randf_range(v.position.y, v.end.y))
	match String(theme.get("mote", "")):
		"needle":
			at.spawn_mote(Atmosphere.M.NEEDLE, p - Vector2(0, 30), Vector2(randf_range(-10, -3), randf_range(16, 26)), randf_range(2.2, 3.4))
		"bubble":
			at.spawn_mote(Atmosphere.M.BUBBLE, p + Vector2(0, 40), Vector2(randf_range(-2, 2), randf_range(-30, -18)), randf_range(2.6, 4.4))
		"star":
			at.spawn_mote(Atmosphere.M.STAR, p, Vector2(0, randf_range(-5, -2)), randf_range(1.6, 2.6))
		"petal":
			at.spawn_mote(Atmosphere.M.PETAL, p - Vector2(0, 30), Vector2(randf_range(-16, -5), randf_range(9, 17)), randf_range(3.0, 4.6))
		"spark", "ember":
			at.spawn_mote(Atmosphere.M.SPARK, p + Vector2(0, 50), Vector2(randf_range(-7, 7), randf_range(-24, -12)), randf_range(1.6, 2.8))


## 무대가 열리는 순간: 사라지는 귀신마다 재 몇 점이 번지는 무대에 밀려 바깥으로 날아간다 — 귀신이 걷히는 일과 땅이 바뀌는 일이 한 사건으로 읽히게.
## 이긴 시험이 걷힐 때는 신령의 빛 티끌이 가운데로 모인다(진 시험은 아무것도 없이 꺼진다).
func _on_trial_arena(on: bool, d: StringName, c: Vector2, r_px: float) -> void:
	var at: Atmosphere = _atmo()
	if at == null or _off:
		return
	if on:
		var em: EnemyManager = Game.enemies as EnemyManager
		if em == null:
			return
		at.dust_col = theme_of(d).get("key", Atmosphere.C_ASH)   # 신령의 빛이 귀신을 쓸어낸다(무대 테두리 빛과 같은 색)
		var v: Rect2 = _view().grow(16.0)
		var n: int = 0
		for q in em.active_count:
			var i: int = em.active[q]
			if n >= BURST_CAP:
				break
			var p: Vector2 = Vector2(em.px[i], em.py[i])
			if not v.has_point(p):
				continue
			var u: Vector2 = (p - c).normalized()
			for m in 3:
				at.spawn_mote(Atmosphere.M.DUST, p + Vector2(randf_range(-6, 6), randf_range(-22, -2)), u.rotated(randf_range(-0.35, 0.35)) * randf_range(120, 260), randf_range(0.5, 0.95))
				n += 1
		return
	var td: TrialDirector = _director()
	if td != null and not td.trial_failed:
		at.dust_col = theme_of(d).get("key", Color.WHITE)
		for m2 in 36:
			var u2: Vector2 = Vector2.from_angle(TAU * float(m2) / 36.0)
			var r0: float = r_px * randf_range(0.45, 0.8)
			at.spawn_mote(Atmosphere.M.DUST, c + u2 * r0, -u2 * r0 * 0.9, randf_range(0.8, 1.05))


# ─── 데우기 ───────────────────────────────────────────────────────────

## 판 초반(무대가 열리기 전)에 이 신령이 쓸 그림을 프레임마다 하나씩 미리 만든다: 소품 텍스처(굽는 것 포함)·예고/강림 시트·화신 몸짓·둘레 셰이더.
func _warm(td: TrialDirector) -> void:
	if Game.stage_sec() < 1.0:
		return
	# 이번 판 신령은 판 안에서 바뀌지 않는다 — 한 번 정해 데웠으면 매 프레임 세이브를 묻지 않는다(할당 없음)
	if _warm_for != &"" and _warm_q.is_empty():
		return
	var d: StringName = td.st_deity
	if DebugTools.arg("st-deity", "") == "" and Save.has_method(&"trial_deity"):
		d = StringName(String(Save.call(&"trial_deity")))
	if d != _warm_for:
		_warm_for = d
		_warm_q.clear()
		var th: Dictionary = theme_of(d)
		for tn: String in RIM.tex_names(th):
			_warm_q.append(ART.image.bind(tn))
		_warm_q.append(_rim.make_atlas.bind(d, th))
		for pre: String in ["vfx_hwasin_won_", "vfx_trial_block_wall_", "vfx_sinjangdae_descend_", "vfx_bingui_pillar_"]:
			_warm_q.append(VfxLib.get_fx.bind(StringName(pre + Defs.vfx_key(d))))
		for v: Node in td.find_children("*", "Node2D", true, false):
			if v.has_method(&"warm_list"):
				_warm_q.append_array(v.call(&"warm_list", d))
		_warm_q.append(_warm_rim.bind(d))
		return
	if _warm_q.is_empty():
		return
	# 한 프레임에 WARM_BUDGET_US 까지(한 칸은 못 쪼갠다 — 그림 한 장·시트 하나)
	var t0: int = Time.get_ticks_usec()
	while not _warm_q.is_empty():
		var t1: int = Time.get_ticks_usec()
		var cb: Callable = _warm_q.pop_front()
		cb.call()
		var us: int = Time.get_ticks_usec() - t1
		if us > stat_warm_max_us:
			stat_warm_max_us = us
			_warm_worst = "%s%s" % [cb.get_method(), cb.get_bound_arguments()]
		if Time.get_ticks_usec() - t0 >= WARM_BUDGET_US:
			break
	if _warm_q.is_empty():
		_log("warm deity=%s worst_ms=%.1f (%s)" % [d, float(stat_warm_max_us) / 1000.0, _warm_worst])


## 둘레 소품을 화면 가운데에 '보이지 않게'(솟기 0) 몇 프레임 그려 셰이더·텍스처를 그래픽 카드에 올려 둔다.
func _warm_rim(d: StringName) -> void:
	if _open:
		return
	var th: Dictionary = theme_of(d)
	if th.is_empty():
		return
	_rim.warm_draw(d, th, _view().get_center(), radius)
	_warm_draw = 3
