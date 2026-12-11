extends Control
## 콜드 오픈 8초(재설계 M5 N, docs/redesign/03 §2 0:00–0:08). 소유: N. 연출 전용 — 런 시계 전(시뮬 없음), 저장 안 함.
## 불타는 마을의 굿판, 흰 옷의 어머니(은실 만신)와 신딸 서리. 흑룡이 오른쪽 위에서 내려와 어머니의 넋(흰 빛)을 빨아들여
## 삼키고, 포효한 뒤 왼쪽 위로 떠난다. 위·아래 먹 띠, 아래 띠에 자막 두 줄(한 번에 한 줄), 끝에 먹 띠가 닫힌다.
## 흑룡 = 판의 렌더러 그대로(cold_open_dragon.gd: 대본 모형이 05 §7.4 읽기 API 를 흉내).
## 세계는 자체 SubViewport(640×360 원점 가운데 카메라) — 타이틀 위에서도, 런 앞에서도 같은 노드.
## 건너뛰기: 아무 키·마우스 단추·터치·패드 단추를 skip_hold_sec(0.6초) 동안 누르고 있으면. 1초 뒤 위 띠 오른쪽에 안내 + 누름 막대.
##   콜드 오픈이 시작된 뒤 눌린 것만 센다(앞 화면에서 누르던 키를 떼는 것은 무시). 기능 키·Ctrl/Alt 조합은 세지도 막지도 않는다.
## 설정: Juice.shake_scale·reduce_motion(흔들림 상한 1px)·flash_enabled·flash_scale(번쩍 α ≤ 0.3) 을 따른다.
## 신호: finished(skipped). 로그(자동 테스트·--cold-open-test·--intro-test): [cold_open] start/caption/swallow/skip/end t=<초>.
## 테스트: open(..., test=true) 이면 0.3초에 가짜 키 누름을 넣어 길게 눌러 건너뛰기 경로를 돈다(--cold-open-skip-at=<초> 로 시각 바꿈).
## 데이터: waves_stage1.intro.*(길이·자막·건너뛰기 시간·안내 글).

signal finished(skipped: bool)

const DRAGON := preload("res://ui/intro/cold_open_dragon.gd")
const GROUND_SHADER: Shader = preload("res://shaders/ground_stage1.gdshader")
const MOON_SHADER: Shader = preload("res://shaders/red_moon.gdshader")
const PROP_SHADER: Shader = preload("res://shaders/prop_dim.gdshader")
const PROP_DIR: String = "res://assets/props/"
const MOTHER_DIR: String = "res://assets/sprites/char_dangol/"
const SEORI_DIR: String = "res://assets/sprites/char_mansin/"

const BAR_H: float = 40.0                  # 먹 띠 높이(화면 px)
const CAM_A: Vector2 = Vector2(0.0, -56.0) # 처음 카메라(어머니·용이 같이 보이게)
const CAM_B: Vector2 = Vector2(0.0, -12.0) # 끝 카메라(서리가 가운데 — 런 첫 화면과 같은 자리)
const MOTHER_AT: Vector2 = Vector2(0.0, -70.0)   # 어머니 발
const SEORI_AT: Vector2 = Vector2(0.0, 0.0)      # 서리 발(런 시작 자리)
const SOUL_UP: Vector2 = Vector2(-6.0, -138.0)   # 넋이 떠오른 자리
const LIFT: Vector2 = Vector2(0.0, 30.0)         # 하늘 용: 그린 머리 = 그림자 자리 − 30px(렌더러 SKY_LIFT_PX × 1)

# 대본(초)
const T_THUNDER: float = 0.55
const T_ENTER: float = 0.5
const T_ARRIVE: float = 2.3
const T_FACE: float = 2.0
const T_PULL0: float = 2.45                # 넋이 몸에서 떠오름
const T_PULL1: float = 2.95                # 입으로 끌려감
const T_SWALLOW: float = 3.45
const T_ROAR: float = 3.6
const T_ROAR_END: float = 4.25
const T_EXIT: float = 4.25
const T_GONE: float = 6.3
const T_TURN: float = 5.2                  # 서리가 돌아섬(금빛 테)
const T_CLOSE: float = 0.7                 # 끝에서 먹 띠가 닫히는 길이

# 소리 [시각, id, 로그 이름] — 판의 합성 SFX 그대로
const CUES: Array = [
	[0.05, &"sfx_dragon_roar_far", ""],
	[T_THUNDER, &"sfx_dragon_thunder", ""],
	[0.95, &"sfx_dragon_dash", ""],
	[1.7, &"sfx_dragon_scales", ""],
	[T_PULL0, &"sfx_dragon_breath_charge", ""],
	[T_SWALLOW, &"sfx_dragon_thud", "swallow"],
	[T_ROAR, &"sfx_dragon_roar", ""],
	[T_EXIT + 0.2, &"sfx_dragon_dash", ""],
]

const C_FIRE_DK: Color = Color("c2562a")
const C_FIRE: Color = Color("ff8a3a")
const C_FIRE_HI: Color = Color("ffc27a")
const C_FIRE_CORE: Color = Color("ffd49a")
const C_GOLD: Color = Color("f5d66b")
const C_SOOT: Color = Color("1c1820")

const WHITEN_CODE: String = "shader_type canvas_item;\n" \
	+ "uniform float life = 1.0;\n" \
	+ "void fragment() {\n" \
	+ "\tvec4 t = texture(TEXTURE, UV);\n" \
	+ "\tfloat l = dot(t.rgb, vec3(0.299, 0.587, 0.114));\n" \
	+ "\tvec3 w = clamp(vec3(l * 1.12 + 0.1) * vec3(1.0, 0.985, 0.95), 0.0, 1.0);\n" \
	+ "\tvec3 c = mix(t.rgb, w, 0.72);\n" \
	+ "\tc = mix(vec3(l * 0.5 + 0.04), c, life);\n" \
	+ "\tCOLOR = vec4(c, t.a * COLOR.a);\n" \
	+ "}\n"
const RIM_CODE: String = "shader_type canvas_item;\n" \
	+ "uniform vec4 rim_col : source_color = vec4(0.961, 0.839, 0.420, 1.0);\n" \
	+ "uniform float rim = 0.0;\n" \
	+ "void fragment() {\n" \
	+ "\tvec4 t = texture(TEXTURE, UV);\n" \
	+ "\tvec2 px = TEXTURE_PIXEL_SIZE;\n" \
	+ "\tfloat n = texture(TEXTURE, UV + vec2(px.x, 0.0)).a + texture(TEXTURE, UV - vec2(px.x, 0.0)).a\n" \
	+ "\t\t+ texture(TEXTURE, UV + vec2(0.0, px.y)).a + texture(TEXTURE, UV - vec2(0.0, px.y)).a;\n" \
	+ "\tif (t.a < 0.5 && n > 0.5 && rim > 0.01) {\n" \
	+ "\t\tCOLOR = vec4(rim_col.rgb, rim);\n" \
	+ "\t} else {\n" \
	+ "\t\tCOLOR = t * COLOR;\n" \
	+ "\t}\n" \
	+ "}\n"

var _dur: float = 8.0
var _hold_need: float = 0.6
var _hint_after: float = 1.0
var _hint: String = "길게 눌러 건너뛰기"
var _caps: Array[Dictionary] = []          # {t0, t1, text, voice}
var _cap_done: int = 0                      # 로그 찍은 자막 수

var _t: float = 0.0
var _on: bool = false
var _done: bool = false
var _skipping: bool = false
var _skip_t: float = 0.0
var _held: Dictionary = {}                  # 누르고 있는 것(키 → true)
var _hold_t: float = 0.0
var _log: bool = false
var _mode: String = "run"
var _test_skip_at: float = -1.0
var _test_pressed: bool = false
var _test_released: bool = false
var _ev: int = 0                            # 한 번씩 일(소리·로그) 비트
var _saved_clock: Array = []                # 타이틀 다시 보기: 원래 연출 시계 값
var _tick0: int = 0

# 세계
var _svc: SubViewportContainer
var _sv: SubViewport
var _world: Node2D
var _cam: Camera2D
var _ground_mat: ShaderMaterial
var _moon: Sprite2D
var _fire: Node2D
var _soul: Node2D
var _mother: Sprite2D
var _mother_mat: ShaderMaterial
var _seori: Sprite2D
var _seori_mat: ShaderMaterial
var _dragon: Node2D
var _fg: Control
var _f_cap: Font
var _f_small: Font
var _tex_m: Dictionary = {}                 # 이름 → 텍스처(어머니)
var _tex_s: Dictionary = {}                 # 이름 → 텍스처(서리)
var _fires: Array[Vector4] = []             # (x, 바닥 y, 폭, 높이) 월드
var _emb: PackedVector4Array = PackedVector4Array()   # (x, y, 남은 수명, 씨앗)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _emb_acc: float = 0.0
var _soul_pos: Vector2 = Vector2.INF
var _soul_k: float = 0.0
var _soul_trail: PackedVector2Array = PackedVector2Array()
var _burst_t: float = -1.0
var _burst_at: Vector2 = Vector2.ZERO
var _mouth_last: Vector2 = Vector2.INF
var _face_hold: Vector2 = Vector2.INF      # 삼키는 순간 넋이 있던 자리(꿀꺽 동안 고개를 그대로)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_priority = -5                    # 흑룡 렌더러(_process)보다 먼저 모형·시계를 움직인다
	visible = false
	set_process(false)
	UiKit.setup_fonts()
	_f_cap = UiKit.bold()
	_f_small = UiKit.small()
	_rng.seed = 0x5e011
	_read_data()


func _read_data() -> void:
	_dur = maxf(3.0, Data.num("waves_stage1", "intro.cold_open_sec", 8.0))
	_hold_need = maxf(0.2, Data.num("waves_stage1", "intro.skip_hold_sec", 0.6))
	_hint_after = Data.num("waves_stage1", "intro.skip_hint_after_sec", 1.0)
	_hint = String(Data.get_value("waves_stage1", "intro.skip_hint_ko", _hint))
	_caps.clear()
	var raw: Variant = Data.get_value("waves_stage1", "intro.captions", [])
	if raw is Array:
		for e: Variant in raw:
			if e is Dictionary:
				var d: Dictionary = e
				_caps.append({"t0": float(d.get("t0", 0.0)), "t1": float(d.get("t1", 0.0)),
					"text": String(d.get("text_ko", "")), "voice": String(d.get("voice", "narration"))})
	if _caps.is_empty():
		_caps.append({"t0": 1.0, "t1": 4.5, "text": "동짓날 밤, 흑룡이 어머니의 넋을 삼켰다.", "voice": "narration"})
		_caps.append({"t0": 4.8, "t1": 7.7, "text": "“서리야, 굿판을 지켜 다오. 용은 다시 온다.”", "voice": "mother"})


## mode: &"run"(첫 실전 앞) | &"replay"(타이틀 다시 보기 — 연출 시계를 돌려놓는다). test: 가짜 길게 누름으로 건너뛰기.
func open(mode: StringName = &"run", test: bool = false) -> void:
	_mode = String(mode)
	_t = 0.0
	_on = true
	_done = false
	_skipping = false
	_held.clear()
	_hold_t = 0.0
	_ev = 0
	_cap_done = 0
	var a: Dictionary = DebugTools.args
	_log = Game.autotest or test or a.has("cold-open-test") or a.has("intro-test") or a.has("cold-open-log")
	_test_skip_at = -1.0
	if a.has("cold-open-skip-at"):
		_test_skip_at = float(a["cold-open-skip-at"])
	elif test:
		_test_skip_at = 0.3
	_test_pressed = false
	_test_released = false
	_saved_clock = [Game.anim_tick_prev, Game.anim_tick_cur, Game.render_alpha]
	_tick0 = 0
	_build_world()
	visible = true
	set_process(true)
	_step(0.0)
	if _log:
		print("[cold_open] start t=0.00 mode=%s dur=%.1f" % [_mode, _dur])


# ─── 세계 만들기 ─────────────────────────────────────────────────────────

func _build_world() -> void:
	if _svc != null:
		return
	_svc = SubViewportContainer.new()
	_svc.name = "World"
	_svc.stretch = true
	_svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_svc)
	_sv = SubViewport.new()
	_sv.name = "View"
	_sv.disable_3d = true
	_sv.transparent_bg = false
	_sv.handle_input_locally = false
	_sv.snap_2d_transforms_to_pixel = true
	_sv.snap_2d_vertices_to_pixel = true
	_sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_sv.audio_listener_enable_2d = false
	_svc.add_child(_sv)
	_world = Node2D.new()
	_world.name = "W"
	_sv.add_child(_world)
	_cam = Camera2D.new()
	_cam.position = CAM_A
	_world.add_child(_cam)
	_cam.make_current()
	# 바닥: 판의 셰이더 바닥(밤·불탄 땅)
	var g: Node2D = Node2D.new()
	g.name = "Ground"
	g.z_index = -10
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = GROUND_SHADER
	_ground_mat.set_shader_parameter("base_col", Color(0.205, 0.176, 0.163))
	_ground_mat.set_shader_parameter("scorch", 1.0)
	_ground_mat.set_shader_parameter("yard_r", Vector2(170.0, 120.0))
	g.material = _ground_mat
	_world.add_child(g)
	g.draw.connect(func() -> void: g.draw_rect(Rect2(-1000.0, -800.0, 2000.0, 1600.0), Color.WHITE))
	# 붉은 달(화면 오른쪽 위에 고정, 바닥 위·소품 아래)
	_moon = Sprite2D.new()
	_moon.name = "Moon"
	_moon.z_index = -8
	var img: Image = Image.create(96, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_moon.texture = ImageTexture.create_from_image(img)
	var mm: ShaderMaterial = ShaderMaterial.new()
	mm.shader = MOON_SHADER
	mm.set_shader_parameter("tex_px", 96.0)
	mm.set_shader_parameter("reveal", 1.0)
	_moon.material = mm
	_world.add_child(_moon)
	# 소품(판과 같은 감광 — 켜진 불꽃 픽셀만 주황)
	var pm: ShaderMaterial = ShaderMaterial.new()
	pm.shader = PROP_SHADER
	pm.set_shader_parameter("val_mul", 0.62)
	pm.set_shader_parameter("sat_mul", 0.6)
	var hl: Sprite2D = _prop("lm_guksadang_dangjip.png", Vector2(-252.0, -118.0), pm, 0)
	var hr: Sprite2D = _prop("lm_guksadang_dangjip.png", Vector2(306.0, -132.0), pm, 0)
	hr.flip_h = true
	_prop("prop_pine_a.png", Vector2(-170.0, -168.0), pm, 0)
	_prop("prop_gutsang.png", Vector2(0.0, -112.0), pm, 0)
	_prop("prop_chotdae_pair.png", Vector2(-42.0, -112.0), pm, 0)
	_prop("prop_chotdae_pair.png", Vector2(42.0, -112.0), pm, 0)
	_prop("prop_obanggi_bundle.png", Vector2(-80.0, -116.0), pm, 0)
	_prop("prop_sotdae.png", Vector2(84.0, -124.0), pm, 0)
	_prop("prop_jangseung_pair.png", Vector2(-150.0, 18.0), pm, 0)
	_prop("prop_jangseung_pair.png", Vector2(150.0, 18.0), pm, 0)
	# 불: 지붕 셋씩 + 마당 잔불(월드 x, 바닥 y, 폭, 높이)
	for hs: Array in [[hl.position, false], [hr.position, true]]:
		var c: Vector2 = hs[0]
		var sx: float = -1.0 if bool(hs[1]) else 1.0
		_fires.append(Vector4(c.x + sx * -46.0, c.y - 30.0, 30.0, 30.0))
		_fires.append(Vector4(c.x + sx * 0.0, c.y - 42.0, 40.0, 40.0))
		_fires.append(Vector4(c.x + sx * 44.0, c.y - 30.0, 30.0, 26.0))
		_fires.append(Vector4(c.x + sx * 70.0, c.y + 50.0, 14.0, 14.0))
	_fires.append(Vector4(-122.0, -40.0, 10.0, 12.0))
	_fires.append(Vector4(132.0, -64.0, 12.0, 14.0))
	_fires.append(Vector4(-70.0, 54.0, 8.0, 10.0))
	_fires.append(Vector4(96.0, 40.0, 10.0, 11.0))
	_fire = Node2D.new()
	_fire.name = "Fire"
	_fire.z_index = 2
	_world.add_child(_fire)
	_fire.draw.connect(_draw_fire)
	# 어머니(흰 옷) · 서리
	for nm: String in ["idle_south_0", "idle_south_1", "idle_south_2", "idle_south_3", "hurt_south_0", "hurt_south_1",
			"death_south_0", "death_south_1", "death_south_2", "death_south_3", "death_south_4", "death_south_5",
			"death_south_6", "death_south_7"]:
		_tex_m[nm] = load(MOTHER_DIR + nm + ".png") as Texture2D
	for nm2: String in ["idle_north_0", "idle_north_1", "idle_north_2", "idle_north_3", "hurt_north_0", "hurt_north_1",
			"idle_south_0", "idle_south_1", "idle_south_2", "idle_south_3"]:
		_tex_s[nm2] = load(SEORI_DIR + nm2 + ".png") as Texture2D
	_mother = _actor(MOTHER_AT)
	var ws: Shader = Shader.new()
	ws.code = WHITEN_CODE
	_mother_mat = ShaderMaterial.new()
	_mother_mat.shader = ws
	_mother.material = _mother_mat
	_seori = _actor(SEORI_AT)
	var rs: Shader = Shader.new()
	rs.code = RIM_CODE
	_seori_mat = ShaderMaterial.new()
	_seori_mat.shader = rs
	_seori.material = _seori_mat
	# 흑룡(판의 렌더러)
	_dragon = DRAGON.new() as Node2D
	_world.add_child(_dragon)
	# 넋 빛(용 몸 위 — 층 8, 카메라 따라감)
	var cl: CanvasLayer = CanvasLayer.new()
	cl.name = "SoulLayer"
	cl.layer = 8
	cl.follow_viewport_enabled = true
	_sv.add_child(cl)
	_soul = Node2D.new()
	_soul.name = "Soul"
	cl.add_child(_soul)
	_soul.draw.connect(_draw_soul)
	# 앞(먹 띠·자막·안내)
	_fg = Control.new()
	_fg.name = "Fg"
	_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fg)
	_fg.draw.connect(_draw_fg)
	# 용 길 미리 깔기(첫 프레임에 몸이 화면 밖 길 위에 있게)
	_dragon_step(0.0)


func _prop(file: String, pos: Vector2, m: ShaderMaterial, z: int) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = load(PROP_DIR + file) as Texture2D
	s.position = pos
	s.material = m
	s.z_index = z
	_world.add_child(s)
	return s


func _actor(feet: Vector2) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.centered = false
	s.offset = Vector2(-32.0, -58.0)
	s.position = feet
	s.z_index = 1
	_world.add_child(s)
	return s


# ─── 매 프레임 ───────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if not _on:
		return
	var dt: float = clampf(delta / maxf(0.01, Engine.time_scale), 0.0, 0.1)
	_test_input()
	if not _held.is_empty():
		_hold_t += dt
		if _hold_t >= _hold_need and not _skipping:
			_begin_skip()
	else:
		_hold_t = 0.0
	if _skipping:
		_skip_t += dt
		if _skip_t >= 0.25:
			_finish(true)
			return
	else:
		_t += dt
		if _t >= _dur:
			_finish(false)
			return
	_step(dt)


func _step(dt: float) -> void:
	var tick: int = _tick0 + int(floorf(_t * 60.0))
	Game.anim_tick_prev = tick
	Game.anim_tick_cur = tick
	Game.render_alpha = 0.0
	_events()
	_dragon_step(dt)
	_actors_step()
	_soul_step(dt)
	_embers_step(dt)
	_camera_step()
	_ground_mat.set_shader_parameter("fx_time", _t)
	_fire.queue_redraw()
	_soul.queue_redraw()
	_fg.queue_redraw()


## 한 번씩 일어나는 일: 소리·로그(시각 순서대로 비트)
func _events() -> void:
	var cues: Array = CUES
	for i in cues.size():
		var bit: int = 1 << i
		if (_ev & bit) != 0 or _t < float(cues[i][0]):
			continue
		_ev |= bit
		Audio.play_sfx(cues[i][1] as StringName)
		if String(cues[i][2]) == "swallow" and _log:
			print("[cold_open] swallow t=%.2f" % _t)
	# 자막 로그 + 어머니 목소리(여성 구음 한 호흡)
	while _cap_done < _caps.size() and _t >= float(_caps[_cap_done]["t0"]):
		var c: Dictionary = _caps[_cap_done]
		_cap_done += 1
		if String(c["voice"]) == "mother":
			Audio.play_sfx(&"sfx_sys_haewon_elite")
		if _log:
			print("[cold_open] caption %d t=%.2f '%s'" % [_cap_done, _t, String(c["text"])])


# ─── 흑룡 대본 ───────────────────────────────────────────────────────────

## 그림자(판정) 자리 = 그린 머리 + 30px. 오른쪽 위 → 어머니 위에서 멈칫 → 왼쪽 위로.
func _dragon_path(t: float) -> Vector2:
	var p0: Vector2 = Vector2(500.0, -340.0)
	var p3: Vector2 = Vector2(156.0, -100.0)
	if t <= T_ENTER:
		return p0 + (p0 - Vector2(380.0, -60.0)).normalized() * (T_ENTER - t) * 200.0
	if t <= T_ARRIVE:
		var s: float = (t - T_ENTER) / (T_ARRIVE - T_ENTER)
		var u: float = 1.0 - (1.0 - s) * (1.0 - s)
		return _bez(p0, Vector2(380.0, -50.0), Vector2(270.0, -50.0), p3, u)
	var h1: Vector2 = Vector2(140.0, -106.0)
	if t <= T_EXIT:
		var s2: float = (t - T_ARRIVE) / (T_EXIT - T_ARRIVE)
		return p3.lerp(h1, s2 * (2.0 - s2))
	var s3: float = clampf((t - T_EXIT) / (T_GONE - T_EXIT), 0.0, 1.0)
	var u3: float = s3 * s3 * (1.6 - 0.6 * s3)
	return _bez(h1, Vector2(80.0, -150.0), Vector2(-170.0, -210.0), Vector2(-660.0, -360.0), u3)


static func _bez(a: Vector2, b: Vector2, c: Vector2, d: Vector2, u: float) -> Vector2:
	var v: float = 1.0 - u
	return a * (v * v * v) + b * (3.0 * v * v * u) + c * (3.0 * v * u * u) + d * (u * u * u)


func _dragon_step(_dt: float) -> void:
	var m: Object = _dragon.get(&"mock")
	if m == null:
		return
	var t: float = _t
	# 길: 처음 한 번은 지나온 길을 미리 깐다
	if (m.get(&"trail") as PackedVector2Array).is_empty():
		var k: int = 0
		while k <= 40:
			m.call(&"move_head", _dragon_path(-2.0 + float(k) * 0.05))
			k += 1
	m.call(&"move_head", _dragon_path(t))
	var est: int = 2
	var et: float = 0.0
	var mouth: float = 0.12
	if t >= T_FACE and t < T_PULL0:
		et = 1.0                                         # 고개를 어머니(넋) 쪽으로
		mouth = lerpf(0.12, 0.55, (t - T_FACE) / (T_PULL0 - T_FACE))
	elif t >= T_PULL0 and t < T_SWALLOW:
		est = 3                                          # 빨아들임: 갈기 부풂 + 입 크게
		et = clampf((t - T_PULL0) / (T_ROAR_END - T_PULL0), 0.0, 1.0)
		mouth = 1.0
	elif t >= T_SWALLOW and t < T_ROAR:
		# 꿀꺽: 입만 닫는다. 단계(갈기 부풂)·고개는 그대로 이어 간다(재설계 M5 통합 — 예전 est 2 는 갈기가 0.15초 꺼졌다 켜지고
		# 고개가 위로 튀었다가 포효에 아래로 꺾였다)
		est = 3
		et = clampf((t - T_PULL0) / (T_ROAR_END - T_PULL0), 0.0, 1.0)
		mouth = 0.0
	elif t >= T_ROAR and t < T_ROAR_END:
		est = 3
		et = clampf((t - T_PULL0) / (T_ROAR_END - T_PULL0), 0.0, 1.0)
		mouth = 1.0
	m.set(&"est", est)
	m.set(&"et", et)
	m.set(&"mouth", mouth)
	var mom: Vector2 = MOTHER_AT + Vector2(0.0, -30.0)
	var fa: Vector2 = mom
	if _soul_pos.x < INF:
		fa = _soul_pos
	elif _face_hold.x < INF and t < T_ROAR + 0.3:
		# 삼킨 자리 → 쓰러지는 어머니 쪽으로 0.45초에 걸쳐 고개를 돌린다(포효 첫 프레임에 꺾이지 않게)
		var fk: float = clampf((t - T_SWALLOW) / (T_ROAR + 0.3 - T_SWALLOW), 0.0, 1.0)
		fa = _face_hold.lerp(mom, fk * fk * (3.0 - 2.0 * fk))
	_dragon.set(&"face_at", fa)


# ─── 어머니·서리 ─────────────────────────────────────────────────────────

func _actors_step() -> void:
	var t: float = _t
	var mn: String
	if t < T_PULL0:
		mn = "idle_south_%d" % (int(t * 5.0) % 4)
	elif t < T_SWALLOW:
		mn = "hurt_south_%d" % (int(t * 9.0) % 2)
	else:
		mn = "death_south_%d" % mini(7, int((t - T_SWALLOW) * 11.0))
	_mother.texture = _tex_m.get(mn) as Texture2D
	# 넋이 빠지는 동안 흰빛이 바래 잿빛으로
	_mother_mat.set_shader_parameter("life", clampf(1.0 - (t - T_PULL1) / (T_SWALLOW + 0.4 - T_PULL1), 0.0, 1.0))
	var sn: String
	if t < T_SWALLOW:
		sn = "idle_north_%d" % (int(t * 5.0) % 4)
	elif t < T_SWALLOW + 0.35:
		sn = "hurt_north_%d" % (int(t * 9.0) % 2)
	elif t < T_TURN:
		sn = "idle_north_%d" % (int(t * 5.0) % 4)
	else:
		sn = "idle_south_%d" % (int(t * 5.0) % 4)
	_seori.texture = _tex_s.get(sn) as Texture2D
	_seori_mat.set_shader_parameter("rim", clampf((t - T_TURN) / 0.4, 0.0, 1.0))


# ─── 넋 빛 ───────────────────────────────────────────────────────────────

func _soul_step(_dt: float) -> void:
	var t: float = _t
	var mw: Vector2 = _dragon.call(&"mouth_world") as Vector2
	if mw.x < INF:
		_mouth_last = mw
	var chest: Vector2 = MOTHER_AT + Vector2(0.0, -24.0)
	if t < T_PULL0 or t >= T_SWALLOW:
		_soul_pos = Vector2.INF
		_soul_trail.clear()
		if t >= T_SWALLOW and _burst_t < 0.0:
			_burst_t = t
		if _burst_t >= 0.0:
			_burst_at = _mouth_last if _mouth_last.x < INF else SOUL_UP     # 고리는 입을 따라간다
		return
	if t < T_PULL1:
		var s: float = (t - T_PULL0) / (T_PULL1 - T_PULL0)
		_soul_pos = chest.lerp(SOUL_UP, 1.0 - (1.0 - s) * (1.0 - s))
		_soul_k = s
	else:
		var s2: float = (t - T_PULL1) / (T_SWALLOW - T_PULL1)
		var u: float = s2 * s2
		var target: Vector2 = _mouth_last if _mouth_last.x < INF else SOUL_UP + Vector2(80.0, -20.0)
		var ctl: Vector2 = SOUL_UP + Vector2(36.0, -30.0)
		_soul_pos = SOUL_UP.lerp(ctl, u).lerp(ctl.lerp(target, u), u)
		_soul_k = 1.0 - 0.45 * u
	_face_hold = _soul_pos
	_soul_trail.append(_soul_pos)
	if _soul_trail.size() > 7:
		_soul_trail.remove_at(0)


func _draw_soul() -> void:
	var t: float = _t
	# 몸에서 빠져나가는 실(점선) — 넋이 떠오르는 동안
	if _soul_pos.x < INF:
		var chest: Vector2 = MOTHER_AT + Vector2(0.0, -24.0)
		if t < T_PULL1 + 0.25:
			var ka: float = 1.0 - clampf((t - T_PULL1) / 0.25, 0.0, 1.0)
			var n: int = 6
			for i in n:
				var q: Vector2 = chest.lerp(_soul_pos, (float(i) + 0.5) / float(n)).round()
				_soul.draw_rect(Rect2(q, Vector2(1, 1)), Color(UiKit.BAEK, 0.7 * ka))
		# 꼬리(금빛 점)
		for i in _soul_trail.size() - 1:
			var q2: Vector2 = _soul_trail[i].round()
			var a2: float = float(i + 1) / float(_soul_trail.size())
			_soul.draw_rect(Rect2(q2 - Vector2(1, 1), Vector2(2, 2)), Color(C_GOLD, 0.55 * a2))
		_draw_light(_soul_pos.round(), _soul_k, t)
	# 삼킨 순간: 입에서 흰 고리 한 번
	if _burst_t >= 0.0:
		# 고리는 포효로 입이 다시 열리기 전에 끝낸다(재설계 M5 통합: 0.3초 고리가 벌린 입 안에 3.7초까지 남았다)
		var bk: float = (t - _burst_t) / maxf(0.08, T_ROAR - _burst_t)
		if bk >= 0.0 and bk < 1.0:
			var r: float = 4.0 + 14.0 * bk
			_soul.draw_arc(_burst_at.round(), r, 0.0, TAU, 20, Color(UiKit.BAEK, 0.85 * (1.0 - bk)), 2.0)


## 어머니 넋 빛(dragon_cinematics 끝 장면의 어머니 빛과 같은 모양): 흰 몸 + 십자 반짝 + 금빛 점.
## 크기 k(0..1): 몸에서 막 나올 때 작고, 떠오르며 커진다. 반투명 덩어리 대신 계단 테(04 §3: 안개 채움 없음).
func _draw_light(c: Vector2, k: float, t: float) -> void:
	var g: float = roundf(lerpf(2.0, 5.0, k))
	var pulse: float = 1.0 if fposmod(t, 0.24) < 0.12 else 0.0
	# 금빛 겉테(마름모) → 흰 몸(십자형) → 흰 심
	var o: float = g + 4.0 + pulse
	var dia: PackedVector2Array = PackedVector2Array([c + Vector2(0, -o - 2.0), c + Vector2(o, 0), c + Vector2(0, o + 2.0), c + Vector2(-o, 0)])
	_soul.draw_colored_polygon(dia, Color(C_GOLD, 0.35))
	_soul.draw_rect(Rect2(c - Vector2(g + 1.0, g - 1.0), Vector2(g * 2.0 + 3.0, g * 2.0 - 1.0)), Color(UiKit.BAEK, 0.85))
	_soul.draw_rect(Rect2(c - Vector2(g - 1.0, g + 1.0), Vector2(g * 2.0 - 1.0, g * 2.0 + 3.0)), Color(UiKit.BAEK, 0.85))
	_soul.draw_rect(Rect2(c - Vector2(g - 1.0, g - 1.0), Vector2(g * 2.0 - 1.0, g * 2.0 - 1.0)), Color.WHITE)
	# 십자 반짝(길게)
	var ln: float = g * 3.0 + 4.0 + pulse * 2.0
	_soul.draw_rect(Rect2(c + Vector2(-ln, 0.0), Vector2(ln * 2.0 + 1.0, 1.0)), Color(UiKit.BAEK, 0.7))
	_soul.draw_rect(Rect2(c + Vector2(0.0, -ln), Vector2(1.0, ln * 2.0 + 1.0)), Color(UiKit.BAEK, 0.7))
	for i in 3:
		_soul.draw_rect(Rect2(c + Vector2(-1 + (i % 2) * 2, -o - 5.0 - float(i) * 3.0), Vector2(1, 1)), Color(C_GOLD, 0.9 - 0.25 * float(i)))


# ─── 불·불씨 ─────────────────────────────────────────────────────────────

func _embers_step(dt: float) -> void:
	# 살아 있는 불씨 움직이기
	var i: int = 0
	while i < _emb.size():
		var e: Vector4 = _emb[i]
		e.z -= dt
		if e.z <= 0.0:
			_emb.remove_at(i)
			continue
		e.y -= dt * (22.0 + 14.0 * fposmod(e.w, 1.0))
		e.x += sin(_t * 3.0 + e.w * 7.0) * dt * 10.0 + dt * 6.0
		_emb[i] = e
		i += 1
	# 새 불씨(초당 28, 최대 60)
	_emb_acc += dt * 28.0
	while _emb_acc >= 1.0:
		_emb_acc -= 1.0
		if _emb.size() >= 60 or _fires.is_empty():
			continue
		var f: Vector4 = _fires[_rng.randi_range(0, _fires.size() - 1)]
		_emb.append(Vector4(f.x + _rng.randf_range(-f.z * 0.5, f.z * 0.5), f.y - f.w * 0.6, _rng.randf_range(1.0, 2.2),
			_rng.randf()))


func _draw_fire() -> void:
	var tq: float = floorf(_t * 12.0) / 12.0               # 12Hz 계단 깜박(픽셀 불)
	for j in _fires.size():
		var f: Vector4 = _fires[j]
		_flame(Vector2(f.x, f.y), f.z, f.w, float(j) * 2.3, tq)
	for e: Vector4 in _emb:
		var col: Color = C_FIRE_HI if e.z > 1.2 else (C_FIRE if e.z > 0.5 else C_FIRE_DK)
		_fire.draw_rect(Rect2(Vector2(e.x, e.y).round(), Vector2(1, 1)), col)


## 픽셀 불꽃: 2px 기둥마다 높이가 깜박이는 세 겹(어두운 주황 → 주황 → 심). 장식 불(#ff8a3a 계열) — 자홍 아님.
func _flame(base: Vector2, w: float, h: float, sd: float, tq: float) -> void:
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
		_fire.draw_rect(Rect2(x, by - hh, 2.0, hh), C_FIRE_DK)
		var h2: float = roundf(hh * 0.7)
		_fire.draw_rect(Rect2(x, by - h2, 2.0, h2), C_FIRE)
		var h3: float = roundf(hh * 0.38)
		if h3 >= 1.0:
			_fire.draw_rect(Rect2(x, by - h3, 2.0, h3), C_FIRE_HI if (i % 3) != 1 else C_FIRE_CORE)
		# 떨어져 나간 불꽃 조각
		if fposmod(tq * 7.0 + float(i) * 0.37 + sd, 1.0) < 0.16:
			_fire.draw_rect(Rect2(x, by - hh - 4.0, 2.0, 2.0), C_FIRE)
	# 그을음 띠(바닥 1px, 불타는 자리)
	_fire.draw_rect(Rect2(x0, by, float(n) * 2.0, 1.0), C_SOOT)


# ─── 카메라 ──────────────────────────────────────────────────────────────

func _camera_step() -> void:
	var s: float = clampf((_t - 4.6) / (_dur - T_CLOSE - 4.6), 0.0, 1.0)
	var c: Vector2 = CAM_A.lerp(CAM_B, s * s * (3.0 - 2.0 * s))
	# 흔들림: 삼키고 포효하는 동안만(설정 배율, 동작 줄이기면 상한 1px)
	var amp: float = 0.0
	if _t >= T_SWALLOW and _t < T_ROAR_END:
		amp = 2.0 * (1.0 - (_t - T_SWALLOW) / (T_ROAR_END - T_SWALLOW))
	amp *= Juice.shake_scale
	if Juice.reduce_motion:
		amp = minf(amp, 1.0)
	var off: Vector2 = Vector2.ZERO
	if amp > 0.05:
		var q: float = floorf(_t * 30.0)
		off = Vector2(sin(q * 12.9898) , cos(q * 78.233)) * amp
	_cam.position = (c + off).round()
	# 달: 화면 오른쪽 위에 고정(먹 띠 아래)
	var vs: Vector2 = _sv.size if _sv != null else Vector2(640.0, 360.0)
	_moon.position = (_cam.position + Vector2(vs.x * 0.5 - 196.0, -vs.y * 0.5 + BAR_H + 50.0)).round()


# ─── 앞 그림: 먹 띠·자막·번쩍·안내 ───────────────────────────────────────

func _draw_fg() -> void:
	var w: float = _fg.size.x
	var h: float = _fg.size.y
	var t: float = _t
	# 번쩍(낙뢰·삼킴) — α ≤ 0.3, 설정 따름
	var fl: float = 0.0
	if t >= T_THUNDER and t < T_THUNDER + 0.1:
		fl = 0.22
	elif t >= T_SWALLOW and t < T_SWALLOW + 0.1:
		fl = 0.26
	if fl > 0.0 and Juice.flash_enabled and not _skipping:
		_fg.draw_rect(Rect2(0, 0, w, h), Color(UiKit.HANJI_UI, minf(0.3, fl * Juice.flash_scale)))
	# 먹 띠(끝에 닫힘)
	var bar: float = BAR_H
	var close_k: float = clampf((t - (_dur - T_CLOSE)) / T_CLOSE, 0.0, 1.0)
	if _skipping:
		close_k = maxf(close_k, clampf(_skip_t / 0.22, 0.0, 1.0))
	bar = lerpf(BAR_H, h * 0.5 + 1.0, close_k * close_k)
	_fg.draw_rect(Rect2(0, 0, w, bar), UiKit.MEOK)
	_fg.draw_rect(Rect2(0, h - bar, w, bar), UiKit.MEOK)
	# 시작: 먹색에서 밝아짐
	var fin: float = 1.0 - clampf(t / 0.5, 0.0, 1.0)
	if fin > 0.0:
		_fg.draw_rect(Rect2(0, bar, w, h - bar * 2.0), Color(UiKit.MEOK, fin))
	if close_k >= 0.98:
		return
	# 자막(아래 띠 안, 한 번에 한 줄)
	for c: Dictionary in _caps:
		var t0: float = float(c["t0"])
		var t1: float = float(c["t1"])
		if t < t0 or t >= t1:
			continue
		var a: float = minf(clampf((t - t0) / 0.25, 0.0, 1.0), clampf((t1 - t) / 0.3, 0.0, 1.0)) * (1.0 - close_k)
		var s: String = String(c["text"])
		var shown: int = int(ceilf(float(s.length()) * clampf((t - t0) / 0.55, 0.0, 1.0)))
		var tw: float = _f_cap.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BIG).x
		var x: float = roundf(w * 0.5 - tw * 0.5)
		var col: Color = UiKit.HANJI_UI if String(c["voice"]) != "mother" else Color("fff4dc")
		UiKit.text(_fg, _f_cap, UiKit.SZ_BIG, Vector2(x, roundf(h - BAR_H * 0.5 + 5.0)), s.left(shown), Color(col, a))
		break
	# 건너뛰기 안내(1초 뒤 또는 누르기 시작하면) + 누름 막대
	var ha: float = clampf((t - _hint_after) / 0.3, 0.0, 1.0)
	if _hold_t > 0.0:
		ha = 1.0
	ha *= 1.0 - close_k
	if ha > 0.0:
		var hw: float = _f_small.get_string_size(_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
		var hx: float = roundf(w - 10.0 - hw)
		UiKit.text(_fg, _f_small, UiKit.SZ_SMALL, Vector2(hx, 23.0), _hint, Color(UiKit.HANJI_3 if _hold_t <= 0.0 else UiKit.HANJI_UI, ha))
		_fg.draw_rect(Rect2(hx, 28.0, hw, 1.0), Color(UiKit.HANJI_5, ha))
		var hk: float = clampf(_hold_t / _hold_need, 0.0, 1.0)
		if hk > 0.0:
			_fg.draw_rect(Rect2(hx, 27.0, roundf(hw * hk), 2.0), Color(UiKit.HANJI_UI, ha))


# ─── 입력: 길게 눌러 건너뛰기 ────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if not _on or _done:
		return
	if _consume(event):
		get_viewport().set_input_as_handled()


## 누름·뗌을 센다. 반환: 이 입력을 막을지(기능 키·조합 키는 통과).
func _consume(event: InputEvent) -> bool:
	var key: String = ""
	var pressed: bool = false
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.echo:
			return true
		var kc: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if (kc >= KEY_F1 and kc <= KEY_F12) or k.ctrl_pressed or k.alt_pressed or k.meta_pressed:
			return false
		key = "k%d" % int(kc)
		pressed = k.pressed
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN \
				or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
			return true
		key = "m%d" % int(mb.button_index)
		pressed = mb.pressed
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		key = "t%d" % st.index
		pressed = st.pressed
	elif event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		key = "j%d_%d" % [jb.device, int(jb.button_index)]
		pressed = jb.pressed
	else:
		return event is InputEventMouseMotion or event is InputEventScreenDrag or event is InputEventJoypadMotion
	if pressed:
		_held[key] = true
	else:
		_held.erase(key)                     # 콜드 오픈 전에 눌린 것을 떼면 그냥 지나감
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_held.clear()


## 테스트: 정한 시각에 가짜 키(스페이스)를 눌러 skip_hold_sec + 0.3초 뒤 뗀다 — 실제 입력 경로(Input.parse_input_event).
func _test_input() -> void:
	if _test_skip_at < 0.0:
		return
	if not _test_pressed and _t >= _test_skip_at:
		_test_pressed = true
		if _log:
			print("[cold_open] test_hold t=%.2f" % _t)
		Input.parse_input_event(_test_key(true))
	elif _test_pressed and not _test_released and _t >= _test_skip_at + _hold_need + 0.3:
		_test_released = true
		Input.parse_input_event(_test_key(false))


static func _test_key(down: bool) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = down
	return e


func _begin_skip() -> void:
	_skipping = true
	_skip_t = 0.0
	Audio.play_sfx(&"sfx_ui_skip", &"UI")
	if _log:
		print("[cold_open] skip t=%.2f hold=%.2f" % [_t, _hold_t])


func _finish(skipped: bool) -> void:
	if _done:
		return
	_done = true
	_on = false
	set_process(false)
	if _log:
		print("[cold_open] end t=%.2f skipped=%s" % [_t, str(skipped)])
	# 테스트 가짜 키를 아직 안 뗐으면 뗀다(다음 화면에 눌린 키가 남지 않게)
	if _test_pressed and not _test_released:
		_test_released = true
		Input.parse_input_event(_test_key(false))
	if _mode == "replay" and _saved_clock.size() == 3:
		Game.anim_tick_prev = int(_saved_clock[0])
		Game.anim_tick_cur = int(_saved_clock[1])
		Game.render_alpha = float(_saved_clock[2])
	finished.emit(skipped)


## 끝난 뒤 세계를 떼어 낸다(타이틀 다시 보기 — 다음에 열면 새로 만든다).
func teardown() -> void:
	visible = false
	if _svc != null:
		_svc.queue_free()
		_svc = null
		_sv = null
		_dragon = null
	if _fg != null:
		_fg.queue_free()
		_fg = null
	_fires.clear()
	_emb.clear()
	_burst_t = -1.0
	_mouth_last = Vector2.INF
	_face_hold = Vector2.INF
	_soul_pos = Vector2.INF
	_soul_trail.clear()


func is_playing() -> bool:
	return _on and not _done
