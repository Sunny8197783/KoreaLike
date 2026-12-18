class_name Ground
extends Node2D
## 스테이지 1 바닥(재설계 M1 패키지 A, docs/redesign/04 §2·§3). 소유: run(M1 A).
## 기본: 셰이더 바닥(shaders/ground_stage1.gdshader) — 땅바닥 타일(흙·솔잎·풀·판석)을 맵 크기로 구운 한 장(run/ground_bake.gd)을
##   월드 px 로 읽고, 맵 벽 밖은 어둠으로 가라앉힌다. 불탄 땅·신령의 무대는 그 위에 얹는다. 사각형 하나 = 그리기 1회. 화면 둘레 256px 덩이가 바뀔 때만 다시 그린다.
##   바탕색은 시간대(TOD.ground = 화면에 '보일' 최종색)를 후처리 보정(tint×bright)으로 미리 나눠 넣는다
##   → 후처리를 거친 뒤 04 의 땅 색(해 질 녘 #3c382f, 밤 #23252f)에 맞는다. 바닥이 시간대 보정을 가장 세게 받는 층.
## 예전 경로(USE_TILES = true): PixelLab Wang 코너 타일셋(assets/tilesets/<id>.png + .metadata.json, 32px 16타일)을
##   격자 코너 노이즈로 이어 붙인다. 진녹·갈색 두 지형의 대비가 커서(01 진단 §3-1) 끔 — 코드는 비교용으로 남긴다.
## 연출 전용: 시뮬 상태·Rng 를 건드리지 않는다.

const TOD = preload("res://vfx/time_of_day.gd")   # 시간대 색보정(static 공유)
const ArenaLook = preload("res://vfx/arena_look.gd")   # 신령의 무대 값(static 공유, 재설계 M6)
const TILE: int = 32
const TILESET: String = "stage1_earth_grass"
const USE_TILES: bool = false               # true = 예전 Wang 타일 바닥(진단 비교용)
const CHUNK: float = 256.0                  # 셰이더 사각형을 다시 잡는 단위(px)
const TILE_TINT: Color = Color(0.62, 0.62, 0.7)

var _tex: Texture2D
var _lookup: Dictionary = {}       # 4비트 코너 키(NW|NE<<1|SW<<2|SE<<3, 1=upper) -> Rect2
var _noise: FastNoiseLite
var _threshold: float = 0.18
var _corner_cache: Dictionary = {}  # Vector2i -> 0|1 (_corner 결과; 4096 넘으면 비운다)
var _last_key: PackedInt32Array = PackedInt32Array([0, 0, -1, -1, 0, 0])   # 지난 _draw 의 범위·화면 크기
var _mat: ShaderMaterial
var _t: float = 0.0
var _sent_base: Color = Color(-1, -1, -1)
var _sent_scorch: float = -1.0
var _sent_serial: int = -1                 # 무대 색을 넣은 번호(arena_look.serial)
var _sent_div: Vector3 = Vector3(-1, -1, -1)
var _arena_was: bool = false
var _sent_half: float = -1.0               # 바닥 텍스처를 넣은 맵 반폭(px)


func _ready() -> void:
	z_index = -10
	if not USE_TILES:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/ground_stage1.gdshader") as Shader
		material = _mat
		_push_map()
		_push_tod()
		return
	_noise = FastNoiseLite.new()
	_noise.seed = 1171
	_noise.frequency = 0.09
	_noise.fractal_octaves = 3
	_tex = SpriteLib.tex("res://assets/tilesets/%s.png" % TILESET)
	var meta_path: String = "res://assets/tilesets/%s.metadata.json" % TILESET
	if _tex != null and FileAccess.file_exists(meta_path):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
		if d is Dictionary:
			for t: Variant in d.get("tileset_data", {}).get("tiles", []):
				var c: Dictionary = t.get("corners", {})
				var key: int = (1 if c.get("NW") == "upper" else 0) | ((1 if c.get("NE") == "upper" else 0) << 1) \
					| ((1 if c.get("SW") == "upper" else 0) << 2) | ((1 if c.get("SE") == "upper" else 0) << 3)
				var bb: Dictionary = t.get("bounding_box", {})
				_lookup[key] = Rect2(float(bb.get("x", 0)), float(bb.get("y", 0)), float(bb.get("width", TILE)), float(bb.get("height", TILE)))


func _corner(x: int, y: int) -> int:
	var key: Vector2i = Vector2i(x, y)
	var cv: Variant = _corner_cache.get(key)
	if cv != null:
		return cv
	if _corner_cache.size() >= 4096:
		_corner_cache.clear()
	var r: int = _corner_raw(x, y)
	_corner_cache[key] = r
	return r


func _corner_raw(x: int, y: int) -> int:
	# 성역(원점 근처 마당)은 흙, 바깥으로 갈수록 풀
	var v: float = _noise.get_noise_2d(float(x), float(y))
	var d: float = Vector2(x, y).length() / 10.0
	return 1 if v + clampf(d - 1.0, -0.6, 0.3) * 0.5 > _threshold else 0


## 범위(또는 화면 크기)가 바뀔 때만 다시 그린다. 셰이더 경로는 시간대 바탕색·불탄 땅·잉걸불 시계를 매 프레임 넣는다.
func _process(delta: float) -> void:
	var r: PackedInt32Array = _range()
	if r != _last_key:
		queue_redraw()
	if _mat != null:
		_t += delta
		if not is_equal_approx(_sent_half, Game.map_half):
			_push_map()
		_push_tod()
		_push_arena()


## 맵 바닥: 땅바닥 타일을 맵 크기로 구운 한 장(run/ground_bake.gd)과 맵 반폭·평균색을 셰이더에 넣는다(맵 크기가 바뀔 때만).
func _push_map() -> void:
	_sent_half = Game.map_half
	_mat.set_shader_parameter("map_tex", GroundBake.texture(Game.map_half))
	_mat.set_shader_parameter("map_half", Game.map_half)
	_mat.set_shader_parameter("ref_col", GroundBake.ref_color())


## 시간대 바닥색 → 셰이더 바탕색. TOD.ground 는 '후처리 뒤 보일 색'이라 후처리 곱(tint × bright)을 미리 나눈다.
func _push_tod() -> void:
	TOD.sample(Game.stage_sec())
	var tn: Color = TOD.tint
	var br: float = maxf(0.2, TOD.bright)
	var g: Color = TOD.ground
	var base: Color = Color(clampf(g.r / maxf(0.2, tn.r * br), 0.0, 1.0), clampf(g.g / maxf(0.2, tn.g * br), 0.0, 1.0),
		clampf(g.b / maxf(0.2, tn.b * br), 0.0, 1.0))
	# 값이 거의 같으면 다시 보내지 않는다(유니폼 갱신 최소화)
	if absf(base.r - _sent_base.r) + absf(base.g - _sent_base.g) + absf(base.b - _sent_base.b) > 0.0015:
		_sent_base = base
		_mat.set_shader_parameter("base_col", base)
	var sc: float = TOD.scorch
	if absf(sc - _sent_scorch) > 0.005 or (sc == 0.0 and _sent_scorch != 0.0):
		_sent_scorch = sc
		_mat.set_shader_parameter("scorch", sc)
	if sc > 0.001:
		_mat.set_shader_parameter("fx_time", _t)


## 신령의 무대(재설계 M6): vfx/arena_look.gd 가 정리한 값을 바닥 셰이더에 넣는다. 무대가 없으면 theme_id 0 한 번뿐(예전 바닥 그대로).
func _push_arena() -> void:
	if ArenaLook.theme_id <= 0:
		if _arena_was:
			_arena_was = false
			_mat.set_shader_parameter("theme_id", 0)
		return
	var t0: int = Time.get_ticks_usec()
	if _sent_serial != ArenaLook.serial:
		_sent_serial = ArenaLook.serial
		var th: Dictionary = ArenaLook.theme
		_mat.set_shader_parameter("theme_col", th["cols"])
		_mat.set_shader_parameter("rope_col", th["rope"])
		_mat.set_shader_parameter("theme_out", th["out"])
		_mat.set_shader_parameter("theme_key", th["key"])
		_mat.set_shader_parameter("arena_c", ArenaLook.center)
		_mat.set_shader_parameter("arena_r", ArenaLook.radius)
		_mat.set_shader_parameter("dipper", ArenaLook.dipper)
	if not _arena_was:
		_arena_was = true
		_mat.set_shader_parameter("theme_id", ArenaLook.theme_id)
	# 무대 색도 '화면에 보일 색'이다 → 후처리 곱을 미리 나눈다
	var tn: Color = TOD.tint
	var br: float = maxf(0.2, TOD.bright)
	var dv: Vector3 = Vector3(1.0 / maxf(0.2, tn.r * br), 1.0 / maxf(0.2, tn.g * br), 1.0 / maxf(0.2, tn.b * br))
	if not dv.is_equal_approx(_sent_div):
		_sent_div = dv
		_mat.set_shader_parameter("theme_div", dv)
	_mat.set_shader_parameter("front", ArenaLook.front)
	_mat.set_shader_parameter("open_k", ArenaLook.k)
	_mat.set_shader_parameter("edge_k", ArenaLook.edge)
	_mat.set_shader_parameter("lit_k", ArenaLook.lit)
	_mat.set_shader_parameter("rope_k", ArenaLook.rope)
	_mat.set_shader_parameter("fx_time", _t)
	var pl: Player = Game.player as Player
	if pl != null:
		_mat.set_shader_parameter("near_p", pl.render_pos)
	ArenaLook.add_cost(Time.get_ticks_usec() - t0, false)


## 지금 그릴 범위. 타일: [x0, y0, x1, y1](타일 칸), 셰이더: 256px 덩이 칸. 끝 두 값은 화면 폭·높이.
func _range() -> PackedInt32Array:
	var cam: Camera2D = Game.camera
	var c: Vector2 = cam.get_screen_center_position() if cam != null else Vector2.ZERO
	var vs: Vector2 = get_viewport_rect().size / (cam.zoom if cam != null else Vector2.ONE)
	if not USE_TILES:
		var hx: Vector2 = vs * 0.5 + Vector2(CHUNK, CHUNK)
		return PackedInt32Array([int(floor((c.x - hx.x) / CHUNK)), int(floor((c.y - hx.y) / CHUNK)),
			int(floor((c.x + hx.x) / CHUNK)), int(floor((c.y + hx.y) / CHUNK)), int(vs.x), int(vs.y)])
	var half: Vector2 = vs * 0.5 + Vector2(TILE * 2, TILE * 2)
	return PackedInt32Array([int(floor((c.x - half.x) / TILE)), int(floor((c.y - half.y) / TILE)),
		int(floor((c.x + half.x) / TILE)), int(floor((c.y + half.y) / TILE)), int(vs.x), int(vs.y)])


func _draw() -> void:
	var rk: PackedInt32Array = _range()
	_last_key = rk
	if not USE_TILES:
		# 셰이더 바닥: 덩이 범위를 덮는 사각형 하나(색은 셰이더가 월드 좌표로 정한다)
		var p0: Vector2 = Vector2(float(rk[0]) * CHUNK, float(rk[1]) * CHUNK)
		var p1: Vector2 = Vector2(float(rk[2] + 1) * CHUNK, float(rk[3] + 1) * CHUNK)
		draw_rect(Rect2(p0, p1 - p0), Color.WHITE)
		return
	var x0: int = rk[0]
	var y0: int = rk[1]
	var x1: int = rk[2]
	var y1: int = rk[3]
	var tint: Color = TILE_TINT
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			var r: Rect2 = Rect2(tx * TILE, ty * TILE, TILE, TILE)
			if _lookup.is_empty():
				var shade: float = 0.06 + 0.02 * float(((tx * 7 + ty * 13) & 3))
				draw_rect(r, Color(shade, shade * 0.85, shade * 1.3))
				continue
			var key: int = _corner(tx, ty) | (_corner(tx + 1, ty) << 1) | (_corner(tx, ty + 1) << 2) | (_corner(tx + 1, ty + 1) << 3)
			var src: Variant = _lookup.get(key)
			if src == null:
				src = _lookup.get(0, Rect2(0, 0, TILE, TILE))
			draw_texture_rect_region(_tex, r, src, tint)
