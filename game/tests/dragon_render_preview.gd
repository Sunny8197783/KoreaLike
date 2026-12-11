extends Node2D
## 흑룡 렌더러 미리보기(재설계 M4 묶음 M). 소유: M. 시뮬(L) 없이 가짜 용(MockDragon — 05 §7.4 읽기 API 그대로)을
## Game.enemies → "Bigs/Dragon" 자리에 두고 vfx/dragon_renderer.gd 를 그려 PNG 로 남긴다. 시뮬·저장 데이터에 손대지 않는다.
## 실행(창 실행 — 사용자 인자가 있으므로 BgWindow 가 창을 화면 밖·무포커스·무음으로 둔다. 헤드리스는 그림이 없어 안 됨):
##   godot --path game --audio-driver Dummy res://tests/dragon_render_preview.tscn -- --preview --profile=m4_render_prev
##   선택: --only=<장면 이름 일부> · --perf-frames=<N>(기본 360) · --out=<절대 폴더>
##   · --renderer=<res:// 경로>(다른 렌더러 스크립트로 성능 짝 비교 — 기본은 vfx/dragon_renderer.gd)
## 출력: game/captures/m4_render/<장면>.png(640×360 ×2) · <장면>_zoom.png(관심 영역 ×4) · [dragon_prev] 줄(장면·성능).
## 배경: 보스 밤 바닥색(M3 10:05 캡처의 화면 값에 맞춤) + 그을린 자국, CanvasModulate 로 월드 층만 시간대 어둠 흉내
##   (위협 층 7·신호 층 6 은 실제 게임처럼 어둠을 받지 않는다). 크기 비교용 무당·수비·달걀귀신 그림.

const RENDERER := preload("res://vfx/dragon_renderer.gd")
const GRADE: Color = Color(0.82, 0.79, 0.88)          # 보스 밤(tint × bright, 무당 빛 안쪽 근사)
const GROUND: Color = Color(0.227, 0.2, 0.18)          # 보정 뒤 ≈ (47, 40, 40) — M3 1005 캡처 바닥

var _out: String = ""
var _only: String = ""
var _perf_frames: int = 360
var _mock: MockDragon = null
var _em: Node = null
var _rend: Node2D = null
var _player: Sprite2D = null
var _cam: Camera2D = null
var _tick: int = 0
var _bg: Node2D = null
var _log: PackedStringArray = PackedStringArray()
var _mask: bool = false                                 # --mask: 자홍 몫 재기용 1배 그림 3장(전체 · 그림자 뺌 · 용 뺀 바닥)
var _rend_path: String = ""
var _settle: bool = true            # 장면마다 렌더러 머리 뒤집기 등을 바로 맞춤(뒤집기 장면만 끔)
const CRUISE_END: float = 5.8      # 순항 장면 끝(머리가 화면 안 — 반복 2 에서 6.3 → 5.8)
const MASK_SET: PackedStringArray = ["p1_cruise", "p1_left", "p1_breath", "p1_charge", "p2_sky", "p3_burn", "ent_3_roar", "trans_2"]


## 가짜 용 — dragon_boss.gd(L) 의 읽기 API(05 §7.4)와 같은 이름·반환형.
class MockDragon extends Node:
	const SEG_N: int = 18
	var ph: int = 1
	var est: int = 4
	var et: float = 1.0
	var tr_on: bool = false
	var tr_t: float = 0.0
	var tr_to: int = 2
	var hp: Vector2 = Vector2.ZERO
	var hpv: Vector2 = Vector2.ZERO
	var hd: Vector2 = Vector2.RIGHT
	var hh: float = 0.0
	var sp: PackedVector2Array = PackedVector2Array()
	var spv: PackedVector2Array = PackedVector2Array()
	var sr: PackedFloat32Array = PackedFloat32Array()
	var ft: PackedInt32Array = PackedInt32Array()
	var pop: PackedByteArray = PackedByteArray()
	var sky: bool = false
	var burning: bool = false
	var cracked: bool = false
	var mouth: float = 0.0
	var yq: Vector2 = Vector2.INF
	var ych: float = 0.0
	var pats: Array[StringName] = [&"", &""]
	var ptl: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
	var ac: Vector2 = Vector2.ZERO
	var ar: float = 0.0
	var dt_: float = -1.0
	var dpos: Vector2 = Vector2.INF
	var trail: PackedVector2Array = PackedVector2Array()

	func _init() -> void:
		name = "Dragon"
		sp.resize(SEG_N)
		spv.resize(SEG_N)
		sr.resize(SEG_N)
		ft.resize(SEG_N + 1)
		ft.fill(-100000)
		pop.resize(SEG_N)
		for k in SEG_N:
			sr[k] = lerpf(28.0, 10.0, float(k) / 17.0)

	func reset() -> void:
		ph = 1
		est = 4
		et = 1.0
		tr_on = false
		tr_t = 0.0
		hh = 0.0
		sky = false
		burning = false
		cracked = false
		mouth = 0.0
		yq = Vector2.INF
		ych = 0.0
		pats = [&"", &""]
		ptl = PackedFloat32Array([0.0, 0.0])
		dt_ = -1.0
		dpos = Vector2.INF
		ft.fill(-100000)
		pop.fill(0)
		trail.clear()

	## 머리를 옮기고(이동 경로 기록 4px) 마디를 경로 위 간격마다 둔다(L 의 breadcrumb 와 같은 방식).
	func move_head(p: Vector2) -> void:
		var d: Vector2 = p - hp
		if d.length_squared() > 0.0001:
			hd = d.normalized()
		hpv = hp
		hp = p
		if trail.is_empty() or trail[trail.size() - 1].distance_to(p) >= 4.0:
			trail.append(p)
			if trail.size() > 700:
				trail.remove_at(0)
		_place(28.8)

	func _place(spacing: float) -> void:
		for k in SEG_N:
			spv[k] = sp[k]
		var a: Vector2 = hp
		var i: int = trail.size() - 1
		var walked: float = 0.0
		var target: float = spacing
		var k2: int = 0
		var back: Vector2 = -hd
		var guard: int = 0
		while k2 < SEG_N and guard < 4000:
			guard += 1
			var b: Vector2
			if i >= 0:
				b = trail[i]
			else:
				b = a + back * 2000.0
			var l: float = a.distance_to(b)
			if l > 0.0001 and walked + l >= target:
				sp[k2] = a.lerp(b, (target - walked) / l)
				k2 += 1
				target += spacing
				continue
			if l > 0.0001:
				back = (b - a).normalized()
			walked += l
			a = b
			i -= 1

	func set_segments(pts: PackedVector2Array) -> void:
		for k in SEG_N:
			sp[k] = pts[k]
			spv[k] = pts[k]

	# ── 05 §7.4 읽기 API ──
	func phase() -> int: return ph
	func entrance_stage() -> int: return est
	func entrance_t() -> float: return et
	func in_transition() -> bool: return tr_on
	func transition_t() -> float: return tr_t
	func transition_to() -> int: return tr_to
	func head_pos() -> Vector2: return hp
	func head_prev() -> Vector2: return hpv
	func head_dir() -> Vector2: return hd
	func head_height() -> float: return hh
	func seg_pos() -> PackedVector2Array: return sp
	func seg_prev() -> PackedVector2Array: return spv
	func seg_radius() -> PackedFloat32Array: return sr
	func flash_ticks() -> PackedInt32Array: return ft
	func seg_popped() -> PackedByteArray: return pop
	func is_sky() -> bool: return sky
	func is_burning() -> bool: return burning
	func is_cracked() -> bool: return cracked
	func mouth_open() -> float: return mouth
	func yeouiju_pos() -> Vector2: return yq
	func yeouiju_charge() -> float: return ych
	func pattern(slot: int = 0) -> StringName: return pats[slot]
	func pattern_tele_left(slot: int = 0) -> float: return ptl[slot]
	func pattern_aim(_slot: int = 0) -> Vector2: return Vector2.ZERO
	func pattern_dir(_slot: int = 0) -> Vector2: return hd
	func arena_center() -> Vector2: return ac
	func arena_radius() -> float: return ar
	func hp_ratio() -> float: return 1.0
	func phase_ticks() -> PackedFloat32Array: return PackedFloat32Array([0.65, 0.30])
	func pressure() -> float: return 0.0
	func death_t() -> float: return dt_
	func death_pos() -> Vector2: return dpos
	func head_slot() -> int: return 0
	func head_handle() -> int: return 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
		elif a.begins_with("--perf-frames="):
			_perf_frames = int(a.substr(14))
		elif a.begins_with("--out="):
			_out = a.substr(6)
		elif a == "--mask":
			_mask = true
		elif a.begins_with("--renderer="):
			_rend_path = a.substr(11)
	if _out == "":
		_out = ProjectSettings.globalize_path("res://captures/m4_render")
	DirAccess.make_dir_recursive_absolute(_out)
	_build_scene()
	_run.call_deferred()


func _build_scene() -> void:
	var cm: CanvasModulate = CanvasModulate.new()
	cm.color = GRADE
	add_child(cm)
	_bg = Node2D.new()
	_bg.name = "Ground"
	_bg.z_index = -10
	_bg.z_as_relative = false
	add_child(_bg)
	_bg.draw.connect(_draw_ground)
	_cam = Camera2D.new()
	_cam.position = Vector2.ZERO
	add_child(_cam)
	_cam.make_current()
	# 크기 비교: 수비·달걀귀신(잡귀 z 0), 무당(z 4)
	var mobs: Array = [["enm_subi", Vector2(-230, 120)], ["enm_subi", Vector2(-205, 132)], ["enm_dalgyal_gwisin", Vector2(250, -120)],
		["enm_subi", Vector2(180, 140)], ["enm_dalgyal_gwisin", Vector2(-260, -130)]]
	for m: Array in mobs:
		var s: Sprite2D = Sprite2D.new()
		s.texture = SpriteLib.dir_tex(String(m[0]), "south")
		s.position = m[1]
		s.z_index = 0
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.self_modulate = Color(0.85, 0.82, 0.84)
		add_child(s)
	_player = Sprite2D.new()
	_player.texture = SpriteLib.dir_tex("char_mansin", "south")
	_player.position = Vector2(-30, 108)
	_player.z_index = 4
	_player.z_as_relative = false
	_player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_player)
	# 가짜 EnemyManager → Bigs → Dragon
	_em = Node.new()
	_em.name = "FakeEnemies"
	add_child(_em)
	var bigs: Node = Node.new()
	bigs.name = "Bigs"
	_em.add_child(bigs)
	_mock = MockDragon.new()
	bigs.add_child(_mock)
	Game.enemies = _em
	var rs: Script = RENDERER
	if _rend_path != "":
		rs = load(_rend_path) as Script                 # 성능 짝 비교용(예: 반복 1 렌더러 사본) — 같은 시각·같은 부하에서 번갈아 잰다
		print("[dragon_prev] renderer=%s" % _rend_path)
	_rend = rs.new() as Node2D
	add_child(_rend)


func _draw_ground() -> void:
	_bg.draw_rect(Rect2(-480, -300, 960, 600), GROUND)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	for k in 14:
		var c: Vector2 = Vector2(rng.randf_range(-330, 330), rng.randf_range(-190, 190))
		var r: float = rng.randf_range(18, 42)
		_bg.draw_set_transform(c, 0.0, Vector2(1.0, 0.45))
		_bg.draw_circle(Vector2.ZERO, r, Color(0.13, 0.11, 0.1))
		_bg.draw_circle(Vector2(r * 0.2, 0), r * 0.25, Color(0.55, 0.25, 0.1))
	_bg.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for k in 220:
		var p: Vector2 = Vector2(rng.randi_range(-330, 330), rng.randi_range(-190, 190))
		_bg.draw_rect(Rect2(p, Vector2(1, 1)), GROUND.lightened(0.08) if (k & 1) == 0 else GROUND.darkened(0.12))


# ─── 시계 ───────────────────────────────────────────────────────────────

func _step_clock() -> void:
	_tick += 1
	Game.game_tick = _tick
	Game.beat_tick = _tick
	Game.anim_tick_prev = _tick
	Game.anim_tick_cur = _tick
	Game.render_alpha = 0.0


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
		_step_clock()


## 경로 함수 f(s) 를 s0..s1 까지 1/60 초 간격으로 따라가 머리·마디를 둔다.
func _sim_path(f: Callable, s0: float, s1: float) -> void:
	_mock.trail.clear()
	var s: float = s0
	_mock.hp = f.call(s0)
	while s < s1:
		s += 1.0 / 60.0
		_mock.move_head(f.call(s))


func _shot(nm: String, zoom: Rect2i = Rect2i()) -> void:
	if _settle and _rend.has_method(&"debug_settle"):
		_rend.call(&"debug_settle")
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var raw: Vector2i = img.get_size()
	if zoom.size.x > 0:
		var z: Image = img.get_region(zoom)
		z.resize(zoom.size.x * 4, zoom.size.y * 4, Image.INTERPOLATE_NEAREST)
		z.save_png(_out.path_join(nm + "_zoom.png"))
	var one: Image = img.duplicate() as Image
	img.resize(raw.x * 2, raw.y * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(_out.path_join(nm + ".png"))
	if _mask and MASK_SET.has(nm):
		await _shot_mask(nm, one)
	var line: String = "[dragon_prev] shot %s raw=%dx%d last=%.3fms cmds=%d" % [nm, raw.x, raw.y, float(_rend.get(&"stat_last_ms")), int(_rend.get(&"stat_draw_cmds"))]
	print(line)
	_log.append(line)


## 자홍 몫 재기(game/captures/m4_render/tools/magenta_share.py): <장면>_1x.png(그대로) · _1x_ns.png(바닥 그림자만 숨김 —
## 같은 프레임 시각을 다시 그리므로 흔들림이 조금 다를 수 있다) · _1x_bg.png(용 없음 = phase 10). 마스크 = ns ≠ bg.
func _shot_mask(nm: String, full: Image) -> void:
	full.save_png(_out.path_join(nm + "_1x.png"))
	var shn: Node2D = _rend.get_node_or_null(^"DragonShadow") as Node2D
	if shn != null:
		shn.visible = false
	await RenderingServer.frame_post_draw
	var ns: Image = get_viewport().get_texture().get_image()
	ns.save_png(_out.path_join(nm + "_1x_ns.png"))
	if shn != null:
		shn.visible = true
	var ph0: int = _mock.ph
	_mock.ph = 10
	await _frames(3)
	await RenderingServer.frame_post_draw
	var bg: Image = get_viewport().get_texture().get_image()
	bg.save_png(_out.path_join(nm + "_1x_bg.png"))
	_mock.ph = ph0
	await _frames(2)


func _want(nm: String) -> bool:
	return _only == "" or nm.contains(_only)


# ─── 장면 ───────────────────────────────────────────────────────────────

func _path_cruise(s: float) -> Vector2:
	return Vector2(-330.0 + 92.0 * s, 70.0 * sin(1.25 * s) - 20.0)


func _path_down(s: float) -> Vector2:
	return Vector2(-300.0 + 80.0 * s + 40.0 * sin(0.9 * s), -150.0 + 26.0 * s + 60.0 * sin(1.4 * s))


func _path_left(s: float) -> Vector2:
	return Vector2(330.0 - 88.0 * s, 60.0 * sin(1.1 * s + 0.6) - 10.0)


func _run() -> void:
	await _frames(4)
	var a0: float = 0.0
	# 1 땅(P1) 순항 — 오른쪽으로 S 자
	if _want("p1_cruise"):
		_mock.reset()
		_sim_path(_path_cruise, a0, CRUISE_END)
		_player.position = Vector2(-30, 108)
		await _shot("p1_cruise", _zoom_at(_mock.hp))
	# 2 왼쪽으로 — 머리 반대 방향
	if _want("p1_left"):
		_mock.reset()
		_sim_path(_path_left, a0, 6.0)
		await _shot("p1_left", _zoom_at(_mock.hp))
	# 3 숨결 예고(입 벌림) — 아래로 내려오며 무당 쪽
	if _want("p1_breath"):
		_mock.reset()
		_sim_path(_path_down, a0, 5.0)
		_mock.mouth = 1.0
		_mock.pats = [&"dr_breath", &""]
		_mock.ptl = PackedFloat32Array([0.6, 0.0])
		_player.position = _mock.hp + _mock.hd * 120.0
		await _shot("p1_breath", _zoom_at(_mock.hp + _mock.hd * 10.0))
	# 4 돌진 예고(움찔·떨림)
	if _want("p1_charge"):
		_mock.reset()
		_sim_path(_path_cruise, a0, 5.4)
		_mock.pats = [&"dr_charge", &""]
		_mock.ptl = PackedFloat32Array([0.7, 0.0])
		_player.position = Vector2(-30, 108)
		await _frames(10)
		await _shot("p1_charge", _zoom_at(_mock.hp))
	# 5 맞음 반짝임(머리 + 마디 3~6)
	if _want("p1_hit"):
		_mock.reset()
		_sim_path(_path_cruise, a0, CRUISE_END)
		await _frames(1)
		_mock.ft[0] = _tick + 2
		for k in range(3, 7):
			_mock.ft[1 + k] = _tick + 2
		await _shot("p1_hit")
	# 6 하늘(P2) — 몸이 떠오르고 그림자 따로, 여의주
	if _want("p2_sky"):
		_mock.reset()
		_sim_path(_path_cruise, a0, CRUISE_END)
		_mock.ph = 2
		_mock.sky = true
		_mock.hh = 0.5
		_mock.yq = Vector2(-120, -60)
		_mock.ych = 0.5
		await _shot("p2_sky", Rect2i(-120 + 320 - 50, -60 + 180 - 40, 100, 80))
	if _want("p2_dive"):
		_mock.reset()
		_sim_path(_path_down, a0, 5.0)
		_mock.ph = 2
		_mock.sky = true
		_mock.hh = 1.0
		_mock.yq = Vector2(60, 20)
		_mock.ych = 1.0
		await _shot("p2_dive")
	# 7 불(P3) — 균열 + 불씨
	if _want("p3_burn"):
		_mock.reset()
		_sim_path(_path_cruise, a0, CRUISE_END)
		_mock.ph = 3
		_mock.burning = true
		_mock.cracked = true
		await _frames(50)
		await _shot("p3_burn", Rect2i(200, 80, 200, 140))
	# 8 똬리 — 무당을 둘러싼 원(틈 1)
	if _want("p3_coil"):
		_mock.reset()
		_mock.ph = 3
		_mock.burning = true
		_mock.cracked = true
		_mock.pats = [&"dr_coil", &""]
		var c: Vector2 = Vector2(0, 10)
		_player.position = c
		var rc: float = 112.0
		var pts: PackedVector2Array = PackedVector2Array()
		pts.resize(18)
		var th0: float = -0.6
		for k in 18:
			var th: float = th0 - float(k + 1) * 28.8 / rc
			pts[k] = c + Vector2(cos(th), sin(th)) * rc
		_mock.set_segments(pts)
		_mock.hp = c + Vector2(cos(th0), sin(th0)) * rc
		_mock.hpv = _mock.hp
		_mock.hd = Vector2(-sin(th0), cos(th0)).rotated(0.5)
		await _frames(20)
		await _shot("p3_coil")
	# 9 전환(→2: 흰 테 흐름 + 갈기 부풂, →3: 균열이 퍼짐)
	if _want("trans_2"):
		_mock.reset()
		_sim_path(_path_cruise, a0, CRUISE_END)
		_mock.tr_on = true
		_mock.tr_to = 2
		_mock.tr_t = 0.5
		_mock.mouth = 0.8
		await _shot("trans_2", _zoom_at(_mock.hp))
	if _want("trans_3"):
		_mock.reset()
		_sim_path(_path_cruise, a0, CRUISE_END)
		_mock.ph = 2
		_mock.tr_on = true
		_mock.tr_to = 3
		_mock.tr_t = 0.45
		_mock.cracked = true
		await _shot("trans_3")
	# 10 등장: 1 그림자 → 3 포효
	if _want("ent_1"):
		_mock.reset()
		_sim_path(_path_cruise, a0, CRUISE_END)
		_mock.ph = 0
		_mock.est = 1
		_mock.et = 0.6
		_mock.hh = 1.0
		await _shot("ent_1_shadow")
	# 포효(반복 2): 실제 시뮬 자리 — 소용돌이 가운데 = 무당 + (±5.0u, +1.2u), 반지름 2.6u, 포효 = 그 원의 148°(왼쪽 32°)
	#   → 머리가 무당 옆 아래 약 (2.8u, 2.6u). 카메라 = 무당(화면 가운데). 렌더러는 Game.player 쪽으로 고개를 돌린다.
	for side: float in [1.0, -1.0]:
		var nm_r: String = "ent_3_roar" if side > 0.0 else "ent_3_roar_left"
		if not _want(nm_r):
			continue
		_mock.reset()
		_player.position = Vector2.ZERO
		Game.player = _player
		var cc: Vector2 = Vector2(160.0 * side, 38.4)
		var a_end: float = deg_to_rad(148.0) if side > 0.0 else deg_to_rad(32.0)
		var spin: float = 1.0 if side > 0.0 else -1.0
		_sim_path(func(s: float) -> Vector2: return cc + Vector2.from_angle(a_end - spin * (6.0 - s) * 1.1) * 83.2, 0.0, 6.0)
		_mock.ph = 0
		_mock.est = 3
		_mock.et = 0.2
		_mock.mouth = 1.0
		await _frames(40)
		_mock.et = 0.55
		await _shot(nm_r, _zoom_at(_mock.hp))
		Game.player = null
		_player.position = Vector2(-30, 108)
	# 머리 뒤집기: 왼쪽 → 오른쪽으로 돌아서는 동안 0.05초 간격(한 프레임 튐 없는지)
	if _want("flip"):
		_settle = false
		_mock.reset()
		var fpath: Callable = func(s: float) -> Vector2: return Vector2(-40.0 + 90.0 * cos(2.0 * s), 10.0 + 60.0 * sin(2.0 * s))
		_sim_path(fpath, 0.0, 1.3)
		await _frames(40)
		var s2: float = 1.3
		for j in 10:
			for f in 6:
				s2 += 1.0 / 60.0
				_mock.move_head(fpath.call(s2))
				await _frames(1)
			await _shot("flip_%d" % j, _zoom_at(_mock.hp))
		_settle = true
	# 세로로 오르기(머리가 위를 봄)
	if _want("p1_up"):
		_mock.reset()
		_sim_path(func(s: float) -> Vector2: return Vector2(40.0 * sin(s * 1.3), 230.0 - 80.0 * s), 0.0, 4.6)
		await _shot("p1_up", _zoom_at(_mock.hp))
	# 11 처치: 마디 터짐 + 타서 벗겨짐 → 머리 감춤 → 흰 용 승천
	if _want("death"):
		_mock.reset()
		_sim_path(_path_cruise, a0, CRUISE_END)
		_mock.ph = 9
		_mock.cracked = true
		_mock.dpos = _mock.hp
		var steps: Array = [[0.2, -1], [0.7, 12], [1.0, 9], [1.45, 3], [1.75, 0]]
		for st: Array in steps:
			_mock.dt_ = float(st[0])
			var upto: int = int(st[1])
			if upto >= 0:
				for k in range(17, upto - 1, -1):
					if _mock.pop[k] == 0:
						_mock.pop[k] = 1
						Events.dragon_death_step.emit(&"seg", k, _mock.sp[k])
			await _frames(4)
			await _shot("death_%03d" % int(float(st[0]) * 100.0), _zoom_at(_mock.hp))
		_mock.dt_ = 1.9
		Events.dragon_death_step.emit(&"head", -1, _mock.hp)
		await _frames(2)
		await _shot("death_190_head")
		for tt: float in [2.9, 3.4, 4.0, 4.6]:
			_mock.dt_ = tt
			await _frames(2)
			await _shot("death_%03d_white" % int(tt * 100.0))
	# 12 화면 밖 머리 표지
	if _want("offscreen"):
		_mock.reset()
		_sim_path(_path_cruise, a0, 8.6)
		await _shot("offscreen_right")
		_mock.reset()
		_sim_path(func(s: float) -> Vector2: return Vector2(-80.0 + 30.0 * sin(s), 300.0 - 92.0 * s), 0.0, 6.0)
		await _shot("offscreen_top")
	# 13 무당 몸 구멍: 무당이 등 갈기 위에 섰을 때 위협 층이 무당 몸을 비우는가
	if _want("hole"):
		_mock.reset()
		_sim_path(_path_cruise, a0, CRUISE_END)
		var p: Vector2 = _mock.sp[2]
		_player.position = p + Vector2(4, -10)
		_set_hole()
		await _shot("hole", _zoom_at(_player.position))
		_clear_hole()
		_player.position = Vector2(-30, 108)
	if _want("hole_p3"):
		# P3 균열·갈기 빛(캐시 메시, 위협 층 7) 위에 무당 — 구멍이 메시 변환까지 따라가는지(반복 2)
		_mock.reset()
		_sim_path(_path_cruise, a0, CRUISE_END)
		_mock.ph = 3
		_mock.burning = true
		_mock.cracked = true
		await _frames(50)
		var p3p: Vector2 = _mock.sp[7]
		_player.position = p3p + Vector2(0, -6)
		_set_hole()
		await _frames(2)
		await _shot("hole_p3", _zoom_at(_player.position))
		_clear_hole()
		_player.position = Vector2(-30, 108)
	# 14 성능
	if _want("perf"):
		await _perf("perf_p1", false)
		await _perf("perf_p3", true)
	var f: FileAccess = FileAccess.open(_out.path_join("preview_log.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_log) + "\n")
		f.close()
	print("[dragon_prev] done out=%s" % _out)
	get_tree().quit(0)


func _zoom_at(world: Vector2) -> Rect2i:
	var sp: Vector2 = get_viewport().get_canvas_transform() * world
	var r: Rect2i = Rect2i(int(sp.x) - 80, int(sp.y) - 55, 160, 110)
	r.position.x = clampi(r.position.x, 0, 640 - 160)
	r.position.y = clampi(r.position.y, 0, 360 - 110)
	return r


func _set_hole() -> void:
	var tn: Node2D = _rend.call(&"debug_threat_node") as Node2D
	var m: ShaderMaterial = tn.material as ShaderMaterial
	if m == null:
		return
	var tex: Texture2D = _player.texture
	m.set_shader_parameter(&"body_tex", tex)
	m.set_shader_parameter(&"body_tl", (_player.global_position - tex.get_size() * 0.5).round())
	m.set_shader_parameter(&"cell_origin", Vector2.ZERO)
	m.set_shader_parameter(&"cell_size", tex.get_size())
	m.set_shader_parameter(&"flip", 0.0)


func _clear_hole() -> void:
	var tn: Node2D = _rend.call(&"debug_threat_node") as Node2D
	var m: ShaderMaterial = tn.material as ShaderMaterial
	if m != null:
		m.set_shader_parameter(&"cell_size", Vector2.ZERO)


## 성능: 몸 전체가 움직이는 상태로 N 프레임 — 렌더러가 잰 _process + _draw 합(ms).
func _perf(nm: String, p3: bool) -> void:
	_mock.reset()
	_sim_path(_path_cruise, 0.0, CRUISE_END)
	if p3:
		_mock.ph = 3
		_mock.burning = true
		_mock.cracked = true
		_mock.yq = Vector2(0, 0)
		_mock.mouth = 1.0
	await _frames(30)
	_rend.call(&"perf_reset")
	var s: float = CRUISE_END
	var samples: PackedFloat32Array = PackedFloat32Array()
	for i in _perf_frames:
		s += 1.0 / 60.0
		var base: Vector2 = _path_cruise(CRUISE_END + 0.6 * sin(s * 0.7))
		_mock.move_head(base + Vector2(0, 10.0 * sin(s * 2.0)))
		if (i % 20) == 0:
			_mock.ft[1 + (i / 20) % 18] = _tick + 1
		await _frames(1)
		samples.append(float(_rend.get(&"stat_last_ms")))
	samples.sort()
	var med: float = samples[samples.size() / 2] if samples.size() > 0 else 0.0
	var p90: float = samples[int(samples.size() * 0.9)] if samples.size() > 0 else 0.0
	var st: Vector3 = _rend.call(&"perf_stats") as Vector3
	var line: String = "[dragon_prev] %s frames=%d avg=%.3fms median=%.3fms p90=%.3fms max=%.3fms (budget 0.6)" % [nm, int(st.z), st.x, med, p90, st.y]
	print(line)
	_log.append(line)
