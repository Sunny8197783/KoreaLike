extends Node2D
## 흑룡 연출 미리보기(재설계 M4 묶음 N). 소유: N. 시뮬(L) 없이 가짜 용(MockDragon — 05 §7.4 읽기 API 그대로)을
## Game.enemies → "Bigs/Dragon" 자리에 두고 실제 vfx/dragon_cinematics.gd · vfx/screen_fx.gd(후처리 층 5) · (있으면) M 의
## vfx/dragon_renderer.gd 를 돌려, 등장 → 싸움(P1) → 전환 1(먹구름·번개) → P2 → 전환 2(불 금줄) → P3 → 처치 6.6초를 계약 신호
## (Events.dragon_*)로 그대로 흉내 낸다. 박자마다 PNG 를 남긴다. 시뮬·저장 데이터에 손대지 않는다(저장은 --profile 로 분리).
## 실행(창 실행 — 사용자 인자가 있으므로 BgWindow 가 창을 화면 밖·무포커스·무음으로 둔다. 헤드리스는 그림이 없어 PNG 가 비고 성능만 잰다):
##   godot --path game --audio-driver Dummy --fixed-fps 60 --disable-vsync res://tests/dragon_cine_preview.tscn -- --preview --profile=n_cine_prev
##   선택: --no-body(M 렌더러 빼기) · --no-shots(그림 저장 안 함, 성능만) · --out=<절대 폴더>
## 출력: game/captures/m4_cine/<박자>.png(640×360 ×2) · preview_log.txt · [cine_prev] 줄(검사 PASS/FAIL·성능).
## 검사: 새 소리 정의 · 등장 중 가운데 글 주인 · 보스 바 호출/지움(처치 1초 뒤) · dragon_sequence_done 1번(판 끝 박 death.total_beats 앞) ·
##   하늘 값(먹구름·불·새벽) · 금줄 반지름(9u → 7u) · 처치 입자 흡수 · 성능(밖 ≤ 0.3ms, 처치 ≤ 1.5ms 평균).
## M4 반복 2 D: 카메라는 실제 GameCamera(렌더 전용 끌림)를 쓰고, 머리를 무당에게서 멀리(오른쪽 아래 ~11u) 죽여
##   처치 틀(무당·머리 모두 화면 가장자리 60px 안쪽) · 흰 섬광(α ≥ 0.4 가 0.25초 이상, 설정 배율을 따름) · 빛기둥 = 흰 용 출발 자리 ·
##   연출 글 시간표(어머니 한 줄 → 끝 띠가 판 끝 박 안에 다 보임)를 확인한다.

const CINE := preload("res://vfx/dragon_cinematics.gd")
const CAM := preload("res://run/game_camera.gd")
const SCREEN_FX := preload("res://vfx/screen_fx.gd")
const TOD := preload("res://vfx/time_of_day.gd")
const GROUND: Color = Color(0.227, 0.2, 0.18)
const T0_SEC: float = 600.0                 # 10:00 — 시간대 키가 보스 밤이 되게
const T_E: float = 1.5                      # 등장 시작(미리보기 시작 뒤 초)
const DEATH_OFF: Vector2 = Vector2(340.0, 70.0)   # 처치 자리 = 무당 + 이만큼(≈ 10.6u 오른쪽 · 2.2u 아래 — 반복 1 시드 2 는 8u 오른쪽)
const FRAME_M: float = 60.0                 # 처치 틀 여백(px) — dragon_cinematics.FRAME_MARGIN
const NEW_SFX: Array[StringName] = [&"sfx_dragon_scales", &"sfx_dragon_thud", &"sfx_dragon_seg_pop", &"sfx_dragon_dash",
	&"sfx_dragon_orb", &"sfx_dragon_slam"]
const USED_SFX: Array[StringName] = [&"sfx_dragon_roar", &"sfx_dragon_roar_far", &"sfx_dragon_breath_charge", &"sfx_dragon_breath",
	&"sfx_dragon_thunder", &"sfx_dragon_death", &"sfx_ascend", &"sfx_vacuum", &"sfx_sys_haewon_elite"]


## 가짜 용 — dragon_boss.gd(L) 의 읽기 API(05 §7.4)와 같은 이름·반환형.
class MockDragon extends Node:
	const SEG_N: int = 18
	var ph: int = 0
	var est: int = 0
	var et: float = 0.0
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
	var ac: Vector2 = Vector2.ZERO
	var ar: float = 0.0
	var hpr: float = 1.0
	var dt_: float = -1.0
	var dpos: Vector2 = Vector2.INF
	var trail: PackedVector2Array = PackedVector2Array()
	var ticks: PackedFloat32Array = PackedFloat32Array([0.65, 0.30])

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
		for k in SEG_N:
			spv[k] = sp[k]
		var a: Vector2 = hp
		var i: int = trail.size() - 1
		var walked: float = 0.0
		var target: float = 28.8
		var k2: int = 0
		var back: Vector2 = -hd
		var guard: int = 0
		while k2 < SEG_N and guard < 4000:
			guard += 1
			var b: Vector2 = trail[i] if i >= 0 else a + back * 2000.0
			var l: float = a.distance_to(b)
			if l > 0.0001 and walked + l >= target:
				sp[k2] = a.lerp(b, (target - walked) / l)
				k2 += 1
				target += 28.8
				continue
			if l > 0.0001:
				back = (b - a).normalized()
			walked += l
			a = b
			i -= 1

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
	func pattern(_slot: int = 0) -> StringName: return &""
	func pattern_tele_left(_slot: int = 0) -> float: return 0.0
	func pattern_aim(_slot: int = 0) -> Vector2: return Vector2.ZERO
	func pattern_dir(_slot: int = 0) -> Vector2: return hd
	func arena_center() -> Vector2: return ac
	func arena_radius() -> float: return ar
	func hp_ratio() -> float: return hpr
	func phase_ticks() -> PackedFloat32Array: return ticks
	func pressure() -> float: return 0.0
	func death_t() -> float: return dt_
	func death_pos() -> Vector2: return dpos
	# M4 반복 2 B 읽기 API(처치 틀) — 처치 순간 머리 + 마디 18(그림 반지름 포함), 지금 터지는 마디(다 터지면 머리)
	var dbox: Rect2 = Rect2()
	func death_focus() -> Vector2: return dpos if dpos.x < INF else hp
	func death_bounds() -> Rect2: return dbox
	func death_pop_pos() -> Vector2:
		if dpos.x == INF:
			return hp
		for k in range(SEG_N - 1, -1, -1):
			if pop[k] == 0:
				return sp[k]
		return dpos
	func head_slot() -> int: return 0
	func head_handle() -> int: return 0


## 가짜 HUD — 보스 바 호출만 센다(05 §7.6: 처치 1.0초 뒤 clear_boss_bar).
class FakeHud extends Node:
	var set_n: int = 0
	var last_name: String = ""
	var last_ratio: float = -1.0
	var ticks_ok: bool = false
	var clear_n: int = 0
	var clear_beat: float = -1.0

	func set_boss_bar(boss_name: String, ratio: float, phase_ticks: Variant = null) -> void:
		set_n += 1
		last_name = boss_name
		last_ratio = ratio
		if phase_ticks is PackedFloat32Array and (phase_ticks as PackedFloat32Array).size() == 2:
			ticks_ok = true

	func clear_boss_bar() -> void:
		clear_n += 1
		clear_beat = Game.beat_sec()

	func top_bottom() -> float:
		return 60.0


class FakeRunRoot extends Node:
	var hud: Node = null


## 가짜 EnemyManager — 음악 디렉터의 밀도 질의(query_circle·flags)만 답한다(잡귀 0).
class FakeEnemies extends Node:
	var flags: PackedInt32Array = PackedInt32Array()
	var F_ELITE_PLUS: int = 4

	func query_circle(_pos: Vector2, _r: float, _out: PackedInt32Array, _max_out: int = -1) -> int:
		return 0


var _out: String = ""
var _shots_on: bool = true
var _body_on: bool = true
var _mock: MockDragon = null
var _em: Node = null
var _hud: FakeHud = null
var _rr: FakeRunRoot = null
var _cine: Node = null
var _fx: ColorRect = null
var _player: Sprite2D = null
var _cam: Camera2D = null
var _bg: Node2D = null
var _log: PackedStringArray = PackedStringArray()
var _fail: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# 각본 상태
var _t: float = 0.0              # 미리보기 시뮬 초(Game.time_sec() − T0_SEC)
var _ang: float = 0.0            # 머리 각(원 궤도)
var _death_bt0: int = -1
var _death_steps_done: int = 0
var _slowmo2: bool = false
var _head_sent: bool = false
var _seq_done_n: int = 0
var _seq_done_beat: float = -1.0
var _flash_shot: bool = false
var _center_ent: StringName = &""
var _center_fight: StringName = &"?"
var _storm_max: float = 0.0
var _fire_max: float = 0.0
var _dawn_max: float = 0.0
var _flash_max: float = 0.0
var _r_after_t2: float = 0.0
var _absorbed: int = 0
var _rain_us: int = -1           # dr_fire_rain 신호 처리기 합(µs)
# 처치 틀·섬광·빛기둥 관측(_death_watch)
var _fl_rt: float = 0.0          # 섬광 α ≥ 0.4 실초 합
var _fl_amax: float = 0.0
var _rt_since_death: float = -1.0
var _fm_pl_min: float = 1e9      # 틀 구간(박 0.35 ~ 어머니 앞) 무당·머리 화면 여백 최소
var _fm_hd_min: float = 1e9
var _fm_n: int = 0
var _pillar_dx_max: float = -1.0 # 빛기둥 x − 흰 용 출발 x(렌더러 white_origin) 최대 차
var _pillar_n: int = 0
var _cam_home_err: float = -1.0  # 어머니 한 줄 때 카메라 끌림 크기(px, 돌아왔는지)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--no-body":
			_body_on = false
		elif a == "--no-shots":
			_shots_on = false
		elif a.begins_with("--out="):
			_out = a.substr(6)
	if _out == "":
		_out = ProjectSettings.globalize_path("res://captures/m4_cine")
	DirAccess.make_dir_recursive_absolute(_out)
	if DisplayServer.get_name() == "headless":
		_shots_on = false
	_rng.seed = 7
	Events.dragon_sequence_done.connect(_on_seq_done)
	_build()
	_check_sfx()
	_run.call_deferred()


func _build() -> void:
	Game.run_active = true
	Game.state = Game.State.RUN
	Game.sim_speed = 1
	Game.game_tick = int(T0_SEC * K.TICK_HZ)
	Game.beat_tick = Game.game_tick
	Game.anim_tick_prev = Game.game_tick
	Game.anim_tick_cur = Game.game_tick
	_bg = Node2D.new()
	_bg.name = "Ground"
	_bg.z_index = -10
	_bg.z_as_relative = false
	add_child(_bg)
	_bg.draw.connect(_draw_ground)
	_cam = Camera2D.new()
	_cam.set_script(CAM)
	add_child(_cam)
	_cam.make_current()
	Game.camera = _cam
	# 크기 비교 잡귀(잡귀 z 0)
	for m: Array in [["enm_subi", Vector2(-200, 120)], ["enm_subi", Vector2(170, 130)], ["enm_dalgyal_gwisin", Vector2(230, -110)],
			["enm_subi", Vector2(-240, -120)]]:
		var s: Sprite2D = Sprite2D.new()
		s.texture = SpriteLib.dir_tex(String(m[0]), "south")
		s.position = m[1]
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)
	_player = Sprite2D.new()
	_player.texture = SpriteLib.dir_tex("char_mansin", "south")
	_player.position = Vector2(-30, 64)
	_player.z_index = 4
	_player.z_as_relative = false
	_player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_player)
	Game.player = _player
	_cam.set(&"target", _player)
	_cam.call(&"snap_to_target")
	_em = FakeEnemies.new()
	_em.name = "FakeEnemies"
	add_child(_em)
	var bigs: Node = Node.new()
	bigs.name = "Bigs"
	_em.add_child(bigs)
	_mock = MockDragon.new()
	bigs.add_child(_mock)
	Game.enemies = _em
	_hud = FakeHud.new()
	_rr = FakeRunRoot.new()
	_rr.hud = _hud
	add_child(_rr)
	_rr.add_child(_hud)
	Game.run_root = _rr
	if _body_on and ResourceLoader.exists("res://vfx/dragon_renderer.gd"):
		var rs: Script = load("res://vfx/dragon_renderer.gd") as Script
		if rs != null and rs.can_instantiate():
			var rn: Node = rs.new() as Node
			add_child(rn)
			_note("renderer M loaded")
	# 연출(N) — 후처리(ScreenFx)보다 트리 앞(같은 프레임에 넣는 광원을 후처리가 읽는다, 실제 판과 같은 순서)
	_cine = CINE.new() as Node
	_cine.name = "DragonCinematics"
	add_child(_cine)
	var post: CanvasLayer = CanvasLayer.new()
	post.layer = 5
	add_child(post)
	_fx = ColorRect.new()
	_fx.set_script(SCREEN_FX)
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post.add_child(_fx)
	# 보스 밤(screen_fx 의 boss_k) — 실제 판에서는 boss_spawned 가 이것을 켠다
	Events.boss_spawned.emit(0, &"boss_heukryong", &"sal")


func _draw_ground() -> void:
	_bg.draw_rect(Rect2(-700, -500, 1400, 1000), GROUND)
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 77
	for k in 16:
		var c: Vector2 = Vector2(r.randf_range(-360, 360), r.randf_range(-220, 220))
		var rad: float = r.randf_range(18, 42)
		_bg.draw_set_transform(c, 0.0, Vector2(1.0, 0.45))
		_bg.draw_circle(Vector2.ZERO, rad, Color(0.13, 0.11, 0.1))
	_bg.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for k in 260:
		var p: Vector2 = Vector2(r.randi_range(-360, 360), r.randi_range(-220, 220))
		_bg.draw_rect(Rect2(p, Vector2(1, 1)), GROUND.lightened(0.08) if (k & 1) == 0 else GROUND.darkened(0.12))


func _note(s: String) -> void:
	var line: String = "[cine_prev] " + s
	print(line)
	_log.append(line)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fail += 1
	_note(("PASS " if ok else "FAIL ") + what)


func _check_sfx() -> void:
	for id: StringName in NEW_SFX + USED_SFX:
		var d: int = Audio.def_of(id)
		var takes: int = (Audio.bank.takes[d] as Array).size() if d >= 0 else 0
		var lens: PackedStringArray = PackedStringArray()
		if d >= 0:
			for s: AudioStream in (Audio.bank.takes[d] as Array):
				lens.append("%.2f" % s.get_length())
		_check(d >= 0 and takes >= 1, "sfx %s def=%d takes=%d len=[%s]" % [id, d, takes, ", ".join(lens)])


func _on_seq_done() -> void:
	_seq_done_n += 1
	_seq_done_beat = float(Game.beat_tick - _death_bt0) / float(K.TICK_HZ) if _death_bt0 >= 0 else -1.0


# ─── 시계·가짜 시뮬 ────────────────────────────────────────────────────

func _physics_process(_delta: float) -> void:
	var tick0: int = Game.game_tick
	var adv: bool = Game.advance_tick()
	var slow: bool = Game.is_slowmo()
	if adv:
		Game.anim_tick_prev = (Game.game_tick - 1) if slow else tick0
		Game.anim_tick_cur = Game.game_tick
	elif not slow:
		Game.anim_tick_prev = Game.game_tick
		Game.anim_tick_cur = Game.game_tick
	_t = Game.time_sec() - T0_SEC
	if adv:
		_sim()
	if _death_bt0 >= 0:
		_death_sim()


func _process(delta: float) -> void:
	Game.update_anim_clock()
	_cam.call(&"render", 1.0, delta)              # run.gd R3 와 같다(끌림·흔들림 포함)
	_death_watch(delta)
	_storm_max = maxf(_storm_max, TOD.dr_storm)
	_fire_max = maxf(_fire_max, TOD.dr_fire)
	_dawn_max = maxf(_dawn_max, TOD.dr_dawn)
	_flash_max = maxf(_flash_max, TOD.dr_flash)


func _emit_ent(stage: int) -> void:
	_mock.est = stage
	var p: Dictionary = {"pos": _mock.hp, "dir": _mock.hd, "sec": [1.0, 1.2, 0.8, 0.0][stage - 1], "arena_center": Vector2.ZERO,
		"arena_r": 288.0}
	if stage == 3:
		p["name_ko"] = "흑룡"
	Events.dragon_entrance.emit(stage, p)


## 시뮬 틱마다(죽기 전): 각본대로 머리를 움직이고 신호를 낸다.
func _sim() -> void:
	var e: float = _t - T_E
	if e < 0.0 or _death_bt0 >= 0:
		return
	var c: Vector2 = Vector2.ZERO
	if e < 1.0:
		# 1 그림자(몸은 하늘 높이 — 렌더러는 바닥 그림자만)
		if _mock.est != 1:
			_mock.ph = 0
			_mock.hh = 1.0
			_mock.move_head(c + Vector2(0, -150))
			_emit_ent(1)
		_ang = -1.2 + e * 2.6
		_mock.move_head(c + Vector2(cos(_ang), sin(_ang) * 0.8) * 160.0)
		_mock.et = e
	elif e < 2.2:
		if _mock.est != 2:
			_emit_ent(2)
		var u: float = (e - 1.0) / 1.2
		_ang += 2.4 / 60.0
		_mock.hh = 1.0 - u
		_mock.move_head(c + Vector2(cos(_ang), sin(_ang) * 0.8) * lerpf(160.0, 90.0, u))
		_mock.et = u
	elif e < 3.0:
		if _mock.est != 3:
			_mock.hh = 0.0
			_mock.mouth = 1.0
			_emit_ent(3)
		_mock.et = (e - 2.2) / 0.8
		_mock.mouth = 1.0 - clampf((e - 2.75) / 0.25, 0.0, 1.0)
	else:
		if _mock.est != 4:
			_mock.est = 4
			_mock.ph = 1
			_mock.ac = c
			_mock.ar = 288.0
			_mock.mouth = 0.0
			_emit_ent(4)
			Events.dragon_phase_changed.emit(1, 1.0)
		_fight(e - 3.0, c)


func _fight(f: float, c: Vector2) -> void:
	_ang += 1.15 / 60.0
	var r: float = 150.0 + 30.0 * sin(f * 0.9)
	_mock.move_head(c + Vector2(cos(_ang), sin(_ang) * 0.75) * r)
	# 체력: P1 3.5초 → 0.65, P2 4초 → 0.30, P3 3초 → 0
	if f < 3.5:
		_mock.hpr = lerpf(1.0, 0.66, f / 3.5)
		if _once(&"p_breath", f >= 1.0):
			Events.dragon_pattern.emit(&"dr_breath", 1.0, {"pos": _mock.hp, "dir": _mock.hd, "aim": _player.position, "count": 1, "phase": 1})
	elif f < 5.0:
		if _once(&"t1", true):
			_mock.hpr = 0.65
			_mock.tr_on = true
			_mock.tr_to = 2
			_mock.mouth = 1.0
			Events.dragon_phase_changed.emit(2, 0.65)
		_mock.tr_t = (f - 3.5) / 1.5
		_mock.hh = clampf((f - 3.7) / 1.0, 0.0, 0.6)
		_mock.mouth = 1.0 - clampf((f - 4.2) / 0.3, 0.0, 1.0)
	elif f < 9.0:
		if _once(&"p2", true):
			_mock.tr_on = false
			_mock.ph = 2
			_mock.sky = true
			_mock.hh = 0.6
		_mock.hpr = lerpf(0.65, 0.31, (f - 5.0) / 4.0)
		_mock.yq = _mock.hp + Vector2(0, -40)
		_mock.ych = 0.5 + 0.5 * sin(f * 3.0)
		if _once(&"p_light", f >= 5.6):
			Events.dragon_pattern.emit(&"dr_lightning", 1.0, {"pos": _mock.hp, "dir": _mock.hd, "aim": _player.position, "count": 5, "phase": 2})
		if _once(&"p_orb", f >= 7.4):
			Events.dragon_pattern.emit(&"dr_orb_barrage", 0.8, {"pos": _mock.hp, "dir": _mock.hd, "aim": _player.position, "count": 3, "phase": 2})
	elif f < 10.5:
		if _once(&"t2", true):
			_mock.hpr = 0.30
			_mock.tr_on = true
			_mock.tr_to = 3
			_mock.mouth = 1.0
			_mock.yq = Vector2.INF
			Events.dragon_phase_changed.emit(3, 0.30)
		var u: float = (f - 9.0) / 1.5
		_mock.tr_t = u
		_mock.hh = 0.6 * (1.0 - u)
		_mock.cracked = u > 0.3
		_mock.ar = lerpf(288.0, 224.0, u)
		_mock.mouth = 1.0 - clampf((f - 9.6) / 0.3, 0.0, 1.0)
	elif f < 13.5:
		if _once(&"p3", true):
			_mock.tr_on = false
			_mock.ph = 3
			_mock.sky = false
			_mock.hh = 0.0
			_mock.burning = true
			_mock.cracked = true
			_mock.ar = 224.0
		_mock.hpr = lerpf(0.30, 0.02, (f - 10.5) / 3.0)
		if f >= 12.3:
			# 처치 틀 검사: 머리가 무당에게서 멀리(오른쪽 아래) 죽게 — 반복 1 에서는 이런 처치가 화면 가장자리였다
			var goal: Vector2 = _player.position + DEATH_OFF
			_mock.move_head(_mock.hp.move_toward(goal, 420.0 / 60.0))
		if _once(&"p_rain", f >= 11.0):
			# 불비 신호 처리기 합(연출 + 렌더러, vis_probe 없음) — M4 반복 2 D 목표 < 0.2ms
			var pu0: int = Time.get_ticks_usec()
			Events.dragon_pattern.emit(&"dr_fire_rain", 1.0, {"pos": _mock.hp, "dir": _mock.hd, "aim": _player.position, "count": 3, "phase": 3})
			_rain_us = Time.get_ticks_usec() - pu0
	else:
		# HP 0 — L 의 처치 0초 칸 흉내: 페이즈 9 → died, 히트스톱 250(200 으로 잘림) + 슬로 0.3×1초
		_mock.hpr = 0.0
		_mock.ph = 9
		_mock.dpos = _mock.hp
		_mock.dt_ = 0.0
		var bx: Rect2 = Rect2(_mock.hp, Vector2.ZERO).grow(36.0)
		for k in MockDragon.SEG_N:
			bx = bx.merge(Rect2(_mock.sp[k], Vector2.ZERO).grow(_mock.sr[k]))
		_mock.dbox = bx
		_death_bt0 = Game.beat_tick
		_r_after_t2 = _mock.ar
		Events.dragon_phase_changed.emit(9, 0.0)
		Events.dragon_died.emit(_mock.hp)
		Juice.hitstop(250, 3)
		Game.request_slowmo(0.3, 1.0, 3)


var _flags: Dictionary = {}


func _once(key: StringName, cond: bool) -> bool:
	if not cond or _flags.has(key):
		return false
	_flags[key] = true
	return true


## 처치 연출 박 시계(히트스톱·슬로 중에도 흐른다) — L 의 death_step 흉내.
func _death_sim() -> void:
	var bt: float = float(Game.beat_tick - _death_bt0) / float(K.TICK_HZ)
	_mock.dt_ = bt
	if not _slowmo2 and bt >= 0.85:
		_slowmo2 = true
		Game.request_slowmo(0.3, 1.0, 3)
	while _death_steps_done < 18:
		var k: int = 17 - _death_steps_done
		var at: float = 0.25 + float(_death_steps_done) * 1.6 / 18.0
		if bt < at:
			break
		_mock.pop[k] = 1
		Events.dragon_death_step.emit(&"seg", k, _mock.sp[k])
		_death_steps_done += 1
	if not _head_sent and bt >= 1.85:
		_head_sent = true
		Events.dragon_death_step.emit(&"head", -1, _mock.hp)
	if _seq_done_n > 0 and _mock.ph == 9:
		_mock.ph = 10


## 처치 뒤 매 프레임: 흰 섬광 α(실시간) · 틀 여백(무당·머리) · 빛기둥 자리.
func _death_watch(delta: float) -> void:
	if _death_bt0 < 0:
		return
	if _rt_since_death < 0.0:
		_rt_since_death = 0.0
	else:
		_rt_since_death += delta
	var fa: float = float(_cine.call(&"debug_flash_alpha"))
	_fl_amax = maxf(_fl_amax, fa)
	if fa >= 0.4:
		_fl_rt += delta
	var bt: float = float(Game.beat_tick - _death_bt0) / float(K.TICK_HZ)
	var tl: Dictionary = _cine.call(&"debug_timeline")
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if bt >= 0.35 and bt < float(tl.get("ascend_at", 2.65)):
		var sp: Vector2 = ct * _player.position     # 카메라 대상점(가짜 무당은 Player 가 아니라 노드 자리)
		var sh: Vector2 = ct * _mock.dpos
		_fm_pl_min = minf(_fm_pl_min, minf(minf(sp.x, vs.x - sp.x), minf(sp.y, vs.y - sp.y)))
		_fm_hd_min = minf(_fm_hd_min, minf(minf(sh.x, vs.x - sh.x), minf(sh.y, vs.y - sh.y)))
		_fm_n += 1
	var rn: Node = get_tree().get_first_node_in_group(&"dragon_renderer")
	var pk: float = float(_cine.call(&"debug_pillar_k"))
	if rn != null and rn.has_method(&"white_origin") and pk > 0.0:
		var wo: Vector2 = rn.call(&"white_origin")
		if wo.x < INF:
			var px: float = float(_cine.call(&"debug_pillar_x"))
			_pillar_dx_max = maxf(_pillar_dx_max, absf(px - wo.x))
			_pillar_n += 1
	var ma: float = float(tl.get("mother_at", 4.4))
	if bt >= ma + 0.3 and _cam_home_err < 0.0:
		var fb: Vector2 = _cam.call(&"focus_bias")
		_cam_home_err = fb.length()


# ─── 각본(PNG) ─────────────────────────────────────────────────────────

func _until(e: float) -> void:
	while _t - T_E < e:
		await get_tree().process_frame


func _until_beat(b: float) -> void:
	while _death_bt0 < 0 or float(Game.beat_tick - _death_bt0) / float(K.TICK_HZ) < b:
		await get_tree().process_frame


func _shot(nm: String) -> void:
	var line: String = "shot %-14s t=%6.2f %s" % [nm, _t - T_E, String(_cine.call(&"debug_line"))]
	_note(line)
	if not _shots_on:
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var raw: Vector2i = img.get_size()
	img.resize(raw.x * 2, raw.y * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(_out.path_join(nm + ".png"))


func _run() -> void:
	await _until(-0.5)
	await _until(0.5)
	await _shot("e1_shadow_a")
	_center_ent = Juice.center_current()
	await _until(0.92)
	await _shot("e1_shadow_b")
	await _until(1.6)
	await _shot("e2_descend")
	await _until(2.3)
	await _shot("e3_roar_a")
	await _until(2.7)
	await _shot("e3_roar_b")
	await _until(3.35)
	await _shot("e4_ring_a")
	await _until(4.3)
	await _shot("e4_ring_b")
	await _until(5.0)
	_center_fight = Juice.center_current()
	await _shot("p1_fight")
	await _until(6.62)
	await _shot("t1_roar")
	await _until(7.6)
	await _shot("t1_storm")
	# 번개 번쩍(낙뢰 패턴 1.0초 예고 뒤 0.45초 간격) — 번쩍인 프레임 하나
	while _t - T_E < 12.0 and not _flash_shot:
		if TOD.dr_flash > 0.3:
			_flash_shot = true
			await _shot("p2_flash")
			_check(int(_cine.get(&"stat_bolt_draws")) > 0, "lightning bolt drawn (%d frames)" % int(_cine.get(&"stat_bolt_draws")))
			break
		await get_tree().process_frame
	await _until(11.5)
	await _shot("p2_storm")
	await _until(12.3)
	await _shot("t2_crack")
	await _until(13.4)
	await _shot("t2_fire")
	await _until(15.2)
	await _shot("p3_fire_ring")
	await _until_beat(0.03)
	await _shot("d000_flash")
	await _until_beat(0.35)
	await _shot("d035_frame")
	await _until_beat(0.7)
	await _shot("d070_pops")
	await _until_beat(1.4)
	await _shot("d140_pops")
	await _until_beat(1.93)
	await _shot("d193_head")
	await _until_beat(2.25)
	await _shot("d225_orbs")
	await _until_beat(2.9)
	await _shot("d290_absorb")
	await _until_beat(3.5)
	await _shot("d350_pillar")
	await _until_beat(4.2)
	await _shot("d420_dawn")
	await _until_beat(4.9)
	await _shot("d490_mother")
	await _until_beat(5.95)
	await _shot("d595_banner")
	await _until_beat(6.5)
	await _shot("d650_banner_sub")
	var tl: Dictionary = _cine.call(&"debug_timeline")
	await _until_beat(float(tl.get("end", 7.4)) - 0.05)
	await _shot("d_end")
	await _until_beat(float(tl.get("end", 7.4)) + 0.1)
	_finish()


func _finish() -> void:
	_absorbed = int(String(_cine.call(&"debug_line")).get_slice("absorbed=", 1).get_slice(" ", 0))
	_check(_center_ent == &"dragon_cine", "entrance holds the center slot (owner=%s)" % _center_ent)
	_check(_center_fight != &"dragon_cine", "center slot released after the name (owner=%s)" % _center_fight)
	_check(_hud.set_n > 100 and _hud.last_name == "흑룡" and _hud.ticks_ok, "boss bar driven (calls=%d name=%s ticks=%s)" % [
		_hud.set_n, _hud.last_name, str(_hud.ticks_ok)])
	_check(_hud.clear_n == 1 and absf(_hud.clear_beat - (float(_death_bt0) / K.TICK_HZ + 1.0)) < 0.1,
		"boss bar cleared once ~1.0s after HP 0 (n=%d at beat+%.2f)" % [_hud.clear_n, _hud.clear_beat - float(_death_bt0) / K.TICK_HZ])
	var tl: Dictionary = _cine.call(&"debug_timeline")
	var end_b: float = float(tl.get("end", 7.4))
	_check(_seq_done_n == 1 and _seq_done_beat >= end_b - 0.45 and _seq_done_beat <= end_b,
		"dragon_sequence_done once at beat %.2f (run ends at %.2f)" % [_seq_done_beat, end_b])
	var m_end: float = float(tl.get("mother_at", 0.0)) + float(tl.get("mother_sec", 0.0))
	var b_at: float = float(tl.get("banner_at", 0.0))
	_check(m_end <= b_at + 0.001 and b_at + 0.25 + 0.9 <= end_b + 0.001 and float(tl.get("mother_sec", 0.0)) >= 0.8,
		"captions fit the beat clock (mother %.2f-%.2f, banner %.2f, fully shown %.2f s before end %.2f)" % [
		float(tl.get("mother_at", 0.0)), m_end, b_at, end_b - b_at - 0.25, end_b])
	_check(_rain_us >= 0 and _rain_us < 200, "dr_fire_rain listeners %.3fms (< 0.2ms)" % (float(_rain_us) / 1000.0))
	_check(_fl_amax >= 0.4 and _fl_rt >= 0.25, "death white flash alpha>=0.4 for %.2fs real (max %.2f)" % [_fl_rt, _fl_amax])
	_check(_fm_n > 10 and _fm_pl_min >= FRAME_M - 2.0 and _fm_hd_min >= FRAME_M - 2.0,
		"death framing: shaman margin min %.0fpx, head margin min %.0fpx (>= %.0f, %d frames, head died %.0fpx away)" % [
		_fm_pl_min, _fm_hd_min, FRAME_M, _fm_n, DEATH_OFF.length()])
	_check(_cam_home_err >= 0.0 and _cam_home_err < 6.0, "camera back on the shaman for the mother line (pull %.1fpx)" % _cam_home_err)
	if _body_on:
		_check(_pillar_n > 10 and _pillar_dx_max <= 1.0, "light pillar on the white dragon origin (max dx %.1fpx, %d frames)" % [
			_pillar_dx_max, _pillar_n])
	_check(_storm_max > 0.95 and _fire_max > 0.95 and _dawn_max > 0.95, "sky storm/fire/dawn reached (%.2f/%.2f/%.2f)" % [
		_storm_max, _fire_max, _dawn_max])
	_check(_flash_max > 0.3, "lightning flash seen (max %.2f)" % _flash_max)
	_check(_flash_shot or not _shots_on, "lightning frame captured")
	_check(absf(_r_after_t2 - 224.0) < 1.0, "arena radius 9u -> 7u followed (%.0f px)" % _r_after_t2)
	_check(_absorbed >= 100, "orbs absorbed by the shaman (%d)" % _absorbed)
	var avg: float = float(_cine.call(&"perf_avg_ms"))
	var mx: float = float(_cine.call(&"perf_max_ms"))
	var davg: float = float(_cine.call(&"perf_death_avg_ms"))
	var dmx: float = float(_cine.call(&"perf_death_max_ms"))
	_note("perf cine all avg=%.3fms max=%.3fms · death avg=%.3fms max=%.3fms" % [avg, mx, davg, dmx])
	_check(davg <= 1.5, "death sequence avg <= 1.5ms (%.3f)" % davg)
	_note("done fail=%d out=%s" % [_fail, _out])
	var f: FileAccess = FileAccess.open(_out.path_join("preview_log.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_log) + "\n")
		f.close()
	Game.run_active = false
	get_tree().quit(1 if _fail > 0 else 0)
