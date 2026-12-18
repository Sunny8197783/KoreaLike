extends Node2D
## 하늘 무대(기획 2026-12 3단계, 10:00 보스전). 그림만 맡는다 — 판정·시뮬은 enemies/sky_dragon.gd 와 SpawnDirector.
##   · 바닥: 구름(shaders/sky_clouds.gdshader). 무대 크기 = 화면 크기(시점은 맵 고정).
##   · 옮겨 가기: 흰 빛으로 덮였다가 걷힌다(fade_out → fade_in).
##   · 천둥: 번개 줄기 + 바닥 섬광(bolt). 불 뿜기: 불길이 덮는 직사각형(fire).
##   · 이름 띠(name_card) · 이야기 글(story) · 보상 글(reward).
## class_name 을 쓰지 않는다(쓰는 쪽은 preload).

const CLOUD_SHADER: String = "res://shaders/sky_clouds.gdshader"
const BOLT_SEC: float = 0.32
const FIRE_SEC: float = 0.55
const UI_LAYER: int = 15                # HUD(10) 위, 일시정지·점지 화면(20) 아래

var on: bool = false
var rect: Rect2 = Rect2()               # 무대(월드 px)

var _mat: ShaderMaterial = null
var _t: float = 0.0
var _flash: float = 0.0                 # 번개가 구름을 밝힘(1 → 0)
var _storm: float = 0.0                 # 2페이즈 먹구름(0..1)
var _storm_to: float = 0.0
var _fx: Node2D = null                  # 불길(바닥 위 · 귀신/무당 아래)
var _top: Node2D = null                 # 번개 줄기(모든 것 위)
var _ui: Control = null                 # 화면 좌표 글·덮개
var _bolts: Array[Dictionary] = []      # {p: Vector2, r: float, t: float, seed: int}
var _fires: Array[Dictionary] = []      # {rc: Rect2, t: float, horiz: bool, from_end: bool}
var _fade: float = 0.0                  # 흰 덮개 알파
var _fade_to: float = 0.0
var _fade_rate: float = 2.0
var _name: String = ""
var _name_t: float = -1.0
var _name_sec: float = 2.4
var _lines: Array[Dictionary] = []      # {text: String, t0: float, sec: float, big: bool}
var _clock: float = 0.0                 # 글 시계(시뮬 초)
var _last: float = -1.0                 # 지난 프레임의 시뮬 시각
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	z_as_relative = false
	z_index = -9                          # 바닥(−10) 바로 위
	visible = false
	var sh: Shader = load(CLOUD_SHADER) as Shader
	if sh != null:
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		material = _mat
	_fx = Node2D.new()
	_fx.name = "Fire"
	_fx.z_as_relative = false
	_fx.z_index = -1
	_fx.draw.connect(_draw_fire)
	add_child(_fx)
	_top = Node2D.new()
	_top.name = "Bolts"
	_top.z_as_relative = false
	_top.z_index = 12
	_top.draw.connect(_draw_bolts)
	add_child(_top)
	var cl: CanvasLayer = CanvasLayer.new()
	cl.name = "SkyUi"
	cl.layer = UI_LAYER
	add_child(cl)
	_ui = Control.new()
	_ui.name = "Ui"
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_ui)
	cl.add_child(_ui)
	_rng.seed = 20261218


# ─── 부르는 쪽(SpawnDirector · SkyDragon) ───────────────────────────────

## 흰 빛으로 덮는다(sec 초).
func fade_out(sec: float) -> void:
	_fade_to = 1.0
	_fade_rate = 1.0 / maxf(0.05, sec)
	_ui.queue_redraw()


## 무대를 켜고 흰 빛을 걷는다.
func begin(r: Rect2, fade_sec: float) -> void:
	rect = r
	on = true
	visible = true
	_storm = 0.0
	_storm_to = 0.0
	_fade = 1.0
	_fade_to = 0.0
	_fade_rate = 1.0 / maxf(0.05, fade_sec)
	queue_redraw()


func set_storm(k: float) -> void:
	_storm_to = clampf(k, 0.0, 1.0)


## 번개 한 줄기: p = 떨어지는 자리, r = 원 반지름(px).
func bolt(p: Vector2, r: float) -> void:
	if _bolts.size() >= 24:
		_bolts.pop_front()
	_bolts.append({"p": p, "r": r, "t": 0.0, "seed": _rng.randi()})
	_flash = 1.0


## 불길이 덮는 직사각형. horiz = 가로로 뿜음, from_end = 오른쪽(또는 아래)에서 시작.
func fire(rc: Rect2, horiz: bool, from_end: bool) -> void:
	if _fires.size() >= 8:
		_fires.pop_front()
	_fires.append({"rc": rc, "t": 0.0, "horiz": horiz, "from_end": from_end})


func name_card(text: String, sec: float) -> void:
	_name = text
	_name_t = 0.0
	_name_sec = sec


## 이야기 글 한 줄(화면 아래 가운데). delay 초 뒤부터 sec 초 동안. big = 보상처럼 크게(가운데).
func story(text: String, delay: float, sec: float, big: bool = false) -> void:
	_lines.append({"text": text, "t0": _clock + delay, "sec": sec, "big": big})


func flash_white(a: float) -> void:
	_fade = maxf(_fade, clampf(a, 0.0, 1.0))


# ─── 프레임 ─────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	var busy: bool = _fade != _fade_to or _fade > 0.0 or not _lines.is_empty() or _name_t >= 0.0
	if not on and not busy:
		return
	# 시뮬 시계를 따른다(일시정지·점지 화면에서는 멈추고, 배속이면 같이 빨라진다 — 이야기 글이 처치 연출 길이와 어긋나지 않게)
	var now: float = Game.time_sec()
	var dt: float = clampf(now - _last, 0.0, 0.25) if _last >= 0.0 else 0.0
	_last = now
	if delta <= 0.0:
		dt = 0.0
	_t += dt
	_clock += dt
	_fade = move_toward(_fade, _fade_to, dt * _fade_rate)
	_flash = move_toward(_flash, 0.0, dt * 4.5)
	_storm = move_toward(_storm, _storm_to, dt * 0.6)
	if _name_t >= 0.0:
		_name_t += dt
		if _name_t >= _name_sec:
			_name_t = -1.0
	var k: int = 0
	while k < _bolts.size():
		_bolts[k]["t"] = float(_bolts[k]["t"]) + dt
		if float(_bolts[k]["t"]) >= BOLT_SEC:
			_bolts.remove_at(k)
		else:
			k += 1
	k = 0
	while k < _fires.size():
		_fires[k]["t"] = float(_fires[k]["t"]) + dt
		if float(_fires[k]["t"]) >= FIRE_SEC:
			_fires.remove_at(k)
		else:
			k += 1
	k = 0
	while k < _lines.size():
		if _clock >= float(_lines[k]["t0"]) + float(_lines[k]["sec"]):
			_lines.remove_at(k)
		else:
			k += 1
	if _mat != null:
		_mat.set_shader_parameter(&"t", _t)
		_mat.set_shader_parameter(&"flash", _flash)
		_mat.set_shader_parameter(&"storm", _storm)
	_fx.queue_redraw()
	_top.queue_redraw()
	_ui.queue_redraw()


func _draw() -> void:
	if on:
		draw_rect(rect.grow(96.0), Color.WHITE)        # 셰이더가 색을 정한다(화면 흔들림 여유 96px)


func _draw_fire() -> void:
	for f: Dictionary in _fires:
		var rc: Rect2 = f["rc"]
		var kk: float = clampf(float(f["t"]) / FIRE_SEC, 0.0, 1.0)
		var horiz: bool = bool(f["horiz"])
		var from_end: bool = bool(f["from_end"])
		# 불길 머리가 0.35 까지 끝에 닿고, 뒤에서부터 식는다
		var head: float = clampf(kk / 0.35, 0.0, 1.0)
		var tail: float = clampf((kk - 0.45) / 0.55, 0.0, 1.0)
		var a: float = 1.0 - tail * tail
		var length: float = rc.size.x if horiz else rc.size.y
		var lo: float = length * tail * 0.6
		var hi: float = length * head
		if hi <= lo:
			continue
		var seg: Rect2
		if horiz:
			seg = Rect2(rc.position.x + (length - hi if from_end else lo), rc.position.y, hi - lo, rc.size.y)
		else:
			seg = Rect2(rc.position.x, rc.position.y + (length - hi if from_end else lo), rc.size.x, hi - lo)
		_fx.draw_rect(seg, Color(0.78, 0.16, 0.05, 0.78 * a))
		_fx.draw_rect(seg.grow(-3.0), Color(1.0, 0.45, 0.10, 0.70 * a))
		# 불꽃 혀(프레임마다 다르게 — 그림만)
		var n: int = int(clampf(seg.get_area() / 2600.0, 6.0, 90.0))
		for q in n:
			var px: float = seg.position.x + _rng.randf() * seg.size.x
			var py: float = seg.position.y + _rng.randf() * seg.size.y
			var w: float = _rng.randf_range(10.0, 34.0)
			var h: float = _rng.randf_range(5.0, 14.0)
			var col: Color = Color(1.0, 0.82, 0.32, 0.85 * a) if _rng.randf() < 0.7 else Color(1.0, 0.97, 0.78, 0.9 * a)
			var fr: Rect2 = Rect2(px - w * 0.5, py - h * 0.5, w, h) if horiz else Rect2(px - h * 0.5, py - w * 0.5, h, w)
			_fx.draw_rect(fr.intersection(seg), col)


func _draw_bolts() -> void:
	for b: Dictionary in _bolts:
		var kk: float = clampf(float(b["t"]) / BOLT_SEC, 0.0, 1.0)
		var p: Vector2 = b["p"]
		var r: float = float(b["r"])
		var a: float = 1.0 - kk
		var rr: RandomNumberGenerator = RandomNumberGenerator.new()
		rr.seed = int(b["seed"])
		# 바닥 섬광
		_top.draw_circle(p, r * (0.75 + 0.35 * kk), Color(0.80, 0.90, 1.0, 0.55 * a * a))
		_top.draw_arc(p, r, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, a), 2.0)
		# 줄기: 화면 위에서 떨어지는 지그재그
		var top_y: float = rect.position.y - 40.0
		var pts: PackedVector2Array = PackedVector2Array()
		var y: float = p.y
		var x: float = p.x
		pts.append(Vector2(x, y))
		while y > top_y:
			y -= rr.randf_range(22.0, 46.0)
			x += rr.randf_range(-22.0, 22.0)
			pts.append(Vector2(x, y))
		_top.draw_polyline(pts, Color(0.55, 0.72, 1.0, 0.55 * a), 7.0)
		_top.draw_polyline(pts, Color(0.86, 0.93, 1.0, 0.9 * a), 3.0)
		_top.draw_polyline(pts, Color(1.0, 1.0, 1.0, a), 1.0)


func _draw_ui() -> void:
	var sz: Vector2 = _ui.size
	if _fade > 0.0:
		_ui.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.98, 0.94, _fade))
	# 이름 띠(등장)
	if _name_t >= 0.0 and _name != "":
		var na: float = clampf(_name_t / 0.25, 0.0, 1.0) * clampf((_name_sec - _name_t) / 0.4, 0.0, 1.0)
		var f: Font = UiKit.brush()
		var fs: int = 28
		var w: float = f.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var y: float = roundf(sz.y * 0.36)
		_ui.draw_rect(Rect2(0.0, y - 30.0, sz.x, 44.0), Color(UiKit.MEOK, 0.72 * na))
		_ui.draw_rect(Rect2(0.0, y - 31.0, sz.x, 1.0), Color(K.THREAT, 0.9 * na))
		_ui.draw_rect(Rect2(0.0, y + 14.0, sz.x, 1.0), Color(K.THREAT, 0.9 * na))
		_ui.draw_string_outline(f, Vector2(roundf((sz.x - w) * 0.5), y), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(UiKit.MEOK, na))
		_ui.draw_string(f, Vector2(roundf((sz.x - w) * 0.5), y), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UiKit.HANJI_UI, na))
	# 이야기 글
	for l: Dictionary in _lines:
		var lt: float = _clock - float(l["t0"])
		if lt < 0.0:
			continue
		var sec: float = float(l["sec"])
		var la: float = clampf(lt / 0.35, 0.0, 1.0) * clampf((sec - lt) / 0.45, 0.0, 1.0)
		var big: bool = bool(l["big"])
		var text: String = String(l["text"])
		var lf: Font = UiKit.big() if not big else UiKit.brush()
		var ls: int = UiKit.SZ_BIG if not big else 24
		var lw: float = lf.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x
		var ly: float = roundf(sz.y * (0.80 if not big else 0.46))
		var pad: float = 12.0
		_ui.draw_rect(Rect2(roundf((sz.x - lw) * 0.5) - pad, ly - float(ls) - 4.0, lw + pad * 2.0, float(ls) + 14.0), Color(UiKit.MEOK, 0.78 * la))
		if big:
			_ui.draw_rect(Rect2(roundf((sz.x - lw) * 0.5) - pad, ly + 9.0, lw + pad * 2.0, 1.0), Color(UiKit.HWANG, la))
		_ui.draw_string_outline(lf, Vector2(roundf((sz.x - lw) * 0.5), ly), text, HORIZONTAL_ALIGNMENT_LEFT, -1, ls, 4, Color(UiKit.MEOK, la))
		_ui.draw_string(lf, Vector2(roundf((sz.x - lw) * 0.5), ly), text, HORIZONTAL_ALIGNMENT_LEFT, -1, ls,
			Color(UiKit.HWANG_HI if big else UiKit.HANJI_UI, la))
