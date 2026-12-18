extends Node
## 검은 청룡(기획 2026-12 3단계, 10:00 하늘 보스). 시뮬 전용 — 그림은 vfx/dragon_renderer.gd 가 이 노드를 읽어 그린다.
##   SpawnDirector 가 EnemyManager 의 "Bigs" 아래 이름 "Dragon" 으로 붙인다(렌더러가 Game.enemies → "Bigs/Dragon" 을 찾는다).
##   몸 = 머리가 지나간 길 위에 마디 18(렌더러 계약: head_pos · seg_pos · … 아래 '읽기 API').
##   판정 = EM 슬롯 하나(boss_cheongryong). 하늘에 떠 있는 동안은 맞지 않고(F_INVULN · F_HIDDEN), 지쳐 내려온 동안만 맞는다.
## 싸움 흐름(값은 enemies.json boss_cheongryong "ai"):
##   등장 → [패턴 여러 개] → 지쳐 내려옴(공격 기회) → 다시 떠오름 → … 체력 1/2 에서 2페이즈(예고가 빨라지고 새 패턴 '쫓는 벼락').
##   천둥(thunder): 여러 자리에 작은 원 → fill_s 동안 차오름 → 번개와 함께 원 안에 피해. 원끼리 겹칠 수 있다.
##   불 뿜기(fire): 피할 수 있는 가로줄(나중에는 세로줄) 하나만 빼고 무대 전체를 예고 → tele_s 뒤 그 자리에 불.
##   쫓는 벼락(chase, 2페이즈): 무당이 선 자리에 벼락이 연달아 떨어진다 — 계속 움직여야 한다.
##   체력 0 → 검은 비늘이 타서 벗겨지고 흰 용으로 하늘에 오른다(렌더러 처치 그림) + 이야기 글 → '청룡의 혼'.
## 난수는 Rng &"ai"(시뮬 결정론). class_name 을 쓰지 않는다.

const Hz: GDScript = preload("res://enemies/enemy_hazards.gd")
const SEG_N: int = 18
const SPACING: float = 28.8
const F_INVULN: int = 2048
const F_AUTO_TARGET_EXEMPT: int = 4096
const F_HIDDEN: int = 262144
const F_NO_PULLIL: int = 2097152
const F_EXT_DRAW: int = 8388608
const CB_BOLT: int = 7                    # enemy_bigs.on_tg 코드(번개가 떨어지는 순간)

enum St { ENTER, FLY, DESCEND, TIRED, RISE, SHIFT, DEAD, GONE }

var em: Node = null
var slot: int = -1
var handle: int = -1
var sid: StringName = &"boss_cheongryong"
var rect: Rect2 = Rect2()
var stage: Node2D = null                  # run/sky_stage.gd(그림)
var hp_max: float = 16000.0
var p2: bool = false
var done: bool = false                    # 처치 이야기까지 끝남(SpawnDirector 가 읽고 판을 마친다)

var _ai: Dictionary = {}
var _st: int = St.ENTER
var _t: float = 0.0                       # 이 상태에 들어온 뒤 초
var _p2_pending: bool = false
var _dead_pending: bool = false
var _cycle: int = 0
var _fires_done: int = 0                  # 지금까지 뿜은 불 횟수(가로 몇 번 뒤부터 세로가 섞인다)
var _queue: Array[StringName] = []
var _pat: StringName = &""
var _pt: float = 0.0                      # 패턴 안 초
var _pstep: int = 0
var _pn: int = 0
var _pi: int = 0
var _gap: float = 0.0                     # 다음 패턴까지 쉼
var _fire_horiz: bool = true
var _fire_end: bool = false
var _fire_rc: Array[Rect2] = []
var _tele_left: float = 0.0
var _sfx_tick: int = -1000

# 몸
var _hp: Vector2 = Vector2.ZERO
var _hpv: Vector2 = Vector2.ZERO
var _hd: Vector2 = Vector2.LEFT
var _hh: float = 0.6                      # 그림 높이(0 땅 · 1 높이 뜸)
var _sky: bool = true
var _goal: Vector2 = Vector2.ZERO
var _speed: float = 260.0
var _fly_a: float = 0.0                   # 8자 길 매개변수
var _sp: PackedVector2Array = PackedVector2Array()
var _spv: PackedVector2Array = PackedVector2Array()
var _sr: PackedFloat32Array = PackedFloat32Array()
var _ft: PackedInt32Array = PackedInt32Array()
var _pop: PackedByteArray = PackedByteArray()
var _trail: PackedVector2Array = PackedVector2Array()
var _mouth: float = 0.0
var _coil_c: Vector2 = Vector2.ZERO       # 내려앉은 똬리 가운데(판정 자리)
var _coil_a0: float = 0.0
var _trans_t: float = 0.0
var _death_t: float = -1.0
var _death_pos: Vector2 = Vector2.INF
var _pop_i: int = SEG_N                   # 다음에 터질 마디(꼬리부터)
var _head_popped: bool = false


func _init() -> void:
	name = "Dragon"
	_sp.resize(SEG_N)
	_spv.resize(SEG_N)
	_sr.resize(SEG_N)
	_ft.resize(SEG_N + 1)
	_ft.fill(-100000)
	_pop.resize(SEG_N)
	for k in SEG_N:
		_sr[k] = lerpf(28.0, 10.0, float(k) / 17.0)


func _u(x: float) -> float:
	return x * K.UNIT_PX


func _hz() -> Node2D:
	return em.get("hazards") as Node2D


func _f(path: String, def: float) -> float:
	var cur: Variant = _ai
	for part: String in path.split("."):
		if cur is Dictionary and (cur as Dictionary).has(part):
			cur = (cur as Dictionary)[part]
		else:
			return def
	return float(cur) if (cur is float or cur is int) else def


## SpawnDirector: 슬롯을 만든 뒤 한 번.
func setup(p_em: Node, p_slot: int, p_handle: int, p_rect: Rect2, p_stage: Node2D) -> void:
	em = p_em
	slot = p_slot
	handle = p_handle
	rect = p_rect
	stage = p_stage
	sid = em.call("species_id_of", slot)
	var v: Variant = Data.enemy(String(sid)).get("ai", {})
	_ai = v as Dictionary if v is Dictionary else {}
	hp_max = _f("hp", 16000.0)
	em.call("set_han", slot, hp_max, hp_max)
	em.call("set_flag", slot, F_EXT_DRAW | F_NO_PULLIL, true)
	em.call("set_stat", slot, &"contact", 0.0)                # 몸에 닿아도 아프지 않다(피해는 예고된 공격만)
	em.call("set_move", slot, 1, 0.0)                         # MV_HOLD
	_set_vulnerable(false)
	# 오른쪽 위 화면 밖에서 들어온다
	var c: Vector2 = rect.get_center()
	_hp = c + Vector2(rect.size.x * 0.72, -rect.size.y * 0.85)
	_hpv = _hp
	_hd = Vector2(-1.0, 0.4).normalized()
	_trail.clear()
	for k in 80:
		_trail.append(_hp - _hd * float(80 - k) * 8.0)
	_place()
	for k in SEG_N:
		_spv[k] = _sp[k]
	_st = St.ENTER
	_t = 0.0
	_fly_a = 0.35
	if stage != null:
		stage.call("name_card", String(Data.enemy(String(sid)).get("name", "검은 청룡")), 2.6)
	_log("enter hp=%.0f rect=%s" % [hp_max, str(rect)])


func _log(s: String) -> void:
	if Game.autotest:
		print("[sky] %s %s" % [K.fmt_time(Game.stage_sec()), s])


func _set_vulnerable(on: bool) -> void:
	em.call("set_flag", slot, F_INVULN | F_HIDDEN | F_AUTO_TARGET_EXEMPT, not on)


func vulnerable() -> bool:
	return _st == St.TIRED


# ─── 틱(SpawnDirector, 시뮬) ────────────────────────────────────────────

func tick(dt: float, pp: Vector2) -> void:
	if _st == St.GONE or slot < 0:
		return
	_t += dt
	if _dead_pending and _st != St.DEAD:
		_begin_death()
	elif _p2_pending and not p2 and _st != St.DEAD and _st != St.SHIFT:
		_begin_shift()
	match _st:
		St.ENTER:
			_speed = 330.0
			_goal = _fly_point(_fly_a)
			_hh = 0.6
			_mouth = clampf(1.0 - absf(_t - 2.2) / 0.5, 0.0, 1.0)      # 들어와서 한 번 포효
			if _t >= 2.0 and _t - dt < 2.0:
				Juice.screen_shake(0.35)
			if _t >= 3.0:
				_enter_fly()
		St.FLY:
			_fly_step(dt, pp)
		St.DESCEND:
			# 똬리를 틀며 내려앉는다(머리가 나선으로 돌아 들어간다)
			var dur: float = _f("tired.descend_s", 2.2)
			var k: float = clampf(_t / dur, 0.0, 1.0)
			var ang: float = _coil_a0 + k * TAU * 1.45
			var rad: float = lerpf(_u(4.2), _u(1.5), k)
			_goal = _coil_c + Vector2(cos(ang), sin(ang)) * rad
			_speed = 520.0
			_hh = lerpf(0.6, 0.0, smoothstep(0.35, 1.0, k))
			if k >= 0.75:
				_sky = false
			if k >= 1.0:
				_st = St.TIRED
				_t = 0.0
				_set_vulnerable(true)
				em.call("set_stat", slot, &"radius", _u(_f("tired.hit_radius_u", 3.2)))
				em.call("add_dust", _coil_c, Vector2.LEFT)
				em.call("add_dust", _coil_c, Vector2.RIGHT)
				Juice.screen_shake(0.3)
				_log("tired cycle=%d hp=%.0f%%" % [_cycle, 100.0 * hp_ratio()])
		St.TIRED:
			_goal = _hp
			_hh = 0.0
			_mouth = 0.25 + 0.15 * sin(_t * 5.0)                        # 헐떡임
			if _t >= _f("tired.p2_sec" if p2 else "tired.sec", 8.0):
				_begin_rise()
		St.RISE:
			var rk: float = clampf(_t / 1.0, 0.0, 1.0)
			_hh = lerpf(0.0, 0.6, rk)
			_sky = rk > 0.2
			_speed = 300.0
			_goal = _fly_point(_fly_a)
			_mouth = 0.0
			if rk >= 1.0:
				_enter_fly()
		St.SHIFT:
			var sd: float = _f("p2.shift_s", 2.0)
			_trans_t = clampf(_t / sd, 0.0, 1.0)
			_goal = _hp
			_mouth = clampf(sin(_trans_t * PI) * 1.4, 0.0, 1.0)
			if _t >= sd:
				p2 = true
				_cycle = 0
				_log("phase 2")
				_begin_rise()
		St.DEAD:
			_death_step(dt)
	_move_head(dt)
	_write_em()


func _enter_fly() -> void:
	_st = St.FLY
	_t = 0.0
	_sky = true
	_hh = 0.6
	_pat = &""
	_gap = _f("p2.first_gap_s" if p2 else "first_gap_s", 1.0)
	_cycle += 1
	_queue.clear()
	var key: String = "p2.cycle" if p2 else "cycle"
	var v: Variant = (_ai.get("p2", {}) as Dictionary).get("cycle", []) if p2 else _ai.get("cycle", [])
	if v is Array:
		for x: Variant in (v as Array):
			_queue.append(StringName(String(x)))
	if _queue.is_empty():
		_queue = [&"thunder", &"fire", &"fire", &"thunder", &"fire"]
	_log("fly cycle=%d %s=%s" % [_cycle, key, str(_queue)])


func _begin_rise() -> void:
	_st = St.RISE
	_t = 0.0
	_set_vulnerable(false)
	_trans_t = 0.0
	_fly_a = 0.2 if _hp.x > rect.get_center().x else PI - 0.2


func _begin_shift() -> void:
	_p2_pending = false
	_st = St.SHIFT
	_t = 0.0
	_pat = &""
	_set_vulnerable(false)
	_hz().call("cancel_owner", handle)
	if stage != null:
		stage.call("set_storm", 1.0)
		stage.call("flash_white", 0.5)
	Juice.screen_shake(0.5)
	Audio.play_sfx(&"sfx_sys_wongwi_rise", &"SFX", -2.0)
	_log("shift -> phase 2")


# ─── 떠 있는 동안: 패턴 ─────────────────────────────────────────────────

func _fly_point(a: float) -> Vector2:
	var c: Vector2 = rect.get_center()
	return c + Vector2(cos(a) * rect.size.x * 0.37, -rect.size.y * 0.27 + sin(2.0 * a) * rect.size.y * 0.09)


func _fly_step(dt: float, pp: Vector2) -> void:
	_hh = 0.6
	if _pat == &"":
		_fly_a += dt * 0.5
		_goal = _fly_point(_fly_a)
		_speed = 240.0
		_mouth = move_toward(_mouth, 0.0, dt * 4.0)
		_gap -= dt
		if _gap > 0.0:
			return
		if _queue.is_empty():
			_begin_descend(pp)
			return
		_pat = _queue.pop_front()
		_pt = 0.0
		_pstep = 0
		_pi = 0
		_log("pattern %s" % _pat)
		match _pat:
			&"thunder":
				_pn = int(_f("p2.thunder_n" if p2 else "thunder.n", 7.0))
			&"chase":
				_pn = int(_f("p2.chase.n", 6.0))
			&"fire":
				_fire_horiz = _fires_done < int(_f("fire.vertical_after", 3.0)) or (_fires_done % 2) == 1
				_fire_end = Rng.randf_s(&"ai") < 0.5
				_fires_done += 1
		return
	_pt += dt
	match _pat:
		&"thunder":
			_fly_a += dt * 0.5
			_goal = _fly_point(_fly_a)
			_pat_thunder(pp)
		&"chase":
			_fly_a += dt * 0.7
			_goal = _fly_point(_fly_a)
			_pat_chase(pp)
		&"fire":
			_pat_fire(dt, pp)


func _tk() -> float:
	return _f("p2.time_mult", 0.7) if p2 else 1.0


func _end_pattern() -> void:
	_pat = &""
	_tele_left = 0.0
	_gap = _f("p2.gap_s" if p2 else "gap_s", 1.1)


func _strike(pos: Vector2, r: float, fill: float) -> void:
	var q: Vector2 = Game.clamp_to_map(pos, r * 0.4)
	var tg: int = _hz().call("add_tg", Hz.Shape.CIRCLE, q, Vector2.RIGHT, r, 0.0, fill, 1.0, handle, Hz.Act.HIT)
	if tg >= 0:
		_hz().call("set_src", tg, sid)
		_hz().call("set_callback", tg, slot * 16 + CB_BOLT)


## 천둥: 무당 둘레 aimed 개 + 나머지는 무대 아무 데나. stagger_s 간격으로 원이 생기고, fill_s 뒤 차례로 떨어진다.
func _pat_thunder(pp: Vector2) -> void:
	var stag: float = _f("thunder.stagger_s", 0.14)
	var fill: float = _f("thunder.fill_s", 2.0) * _tk()
	var r: float = _u(_f("thunder.radius_u", 1.5))
	_mouth = move_toward(_mouth, 0.5, 0.05)
	while _pi < _pn and _pt >= float(_pi) * stag:
		var pos: Vector2
		if _pi < int(_f("thunder.aimed", 2.0)):
			pos = pp + Vector2.from_angle(Rng.range_s(&"ai", 0.0, TAU)) * Rng.range_s(&"ai", 0.0, _u(2.0))
		else:
			pos = Vector2(Rng.range_s(&"ai", rect.position.x, rect.end.x), Rng.range_s(&"ai", rect.position.y, rect.end.y))
		_strike(pos, r, fill)
		_pi += 1
	_tele_left = maxf(0.0, float(_pn - 1) * stag + fill - _pt)
	if _pt >= float(_pn - 1) * stag + fill + 0.35:
		_end_pattern()


## 쫓는 벼락(2페이즈 새 패턴): every_s 마다 무당이 선 자리에 작은 원(fill_s 뒤 떨어짐) n 번.
func _pat_chase(pp: Vector2) -> void:
	var every: float = _f("p2.chase.every_s", 0.5)
	var fill: float = _f("p2.chase.fill_s", 0.85)
	var r: float = _u(_f("p2.chase.radius_u", 1.4))
	_mouth = move_toward(_mouth, 0.7, 0.05)
	while _pi < _pn and _pt >= float(_pi) * every:
		_strike(pp, r, fill)
		_pi += 1
	_tele_left = maxf(0.0, float(_pn - 1) * every + fill - _pt)
	if _pt >= float(_pn - 1) * every + fill + 0.35:
		_end_pattern()


## 불 뿜기: 0 자리 잡기 → 1 예고(안전한 줄만 빼고 무대 전체) → 2 불.
func _pat_fire(dt: float, pp: Vector2) -> void:
	var c: Vector2 = rect.get_center()
	var tele: float = _f("fire.tele_s", 1.5) * _tk()
	match _pstep:
		0:
			# 가로: 왼쪽·오른쪽 끝 가운데 높이 / 세로: 위·아래 끝 가운데
			if _fire_horiz:
				_goal = Vector2(rect.end.x - 70.0 if _fire_end else rect.position.x + 70.0, c.y - rect.size.y * 0.18)
			else:
				_goal = Vector2(c.x, rect.end.y - 60.0 if _fire_end else rect.position.y + 60.0)
			_speed = 420.0
			if _pt >= _f("fire.move_s", 0.8) * _tk() or _hp.distance_to(_goal) < 12.0:
				_pstep = 1
				_pt = 0.0
				_fire_telegraph(pp, tele)
		1:
			_goal = _hp + (c - _hp).normalized() * 2.0             # 무대 안쪽을 본다
			_speed = 30.0
			_mouth = move_toward(_mouth, 0.6, dt * 3.0)
			_tele_left = maxf(0.0, tele - _pt)
			if _pt >= tele:
				_pstep = 2
				_pt = 0.0
				_mouth = 1.0
				if stage != null:
					for rc: Rect2 in _fire_rc:
						stage.call("fire", rc, _fire_horiz, _fire_end)
				Juice.screen_shake(0.3)
				Audio.play_sfx(&"sfx_sys_wongwi_rise", &"SFX", -5.0)
		2:
			_goal = _hp
			_mouth = 1.0
			_tele_left = 0.0
			if _pt >= _f("fire.hold_s", 0.6):
				_end_pattern()


## 안전한 줄: 무당이 tele 안에 갈 수 있는 거리 안에서 고른다(무대 끝에 걸치지 않게).
func _fire_telegraph(pp: Vector2, tele: float) -> void:
	_fire_rc.clear()
	var band: float = _u(_f("p2.fire_band_u" if p2 else "fire.band_u", 2.4))
	var reach: float = _f("fire.reach_k", 0.55) * _u(4.0) * tele
	var hz: Node2D = _hz()
	if _fire_horiz:
		var lo: float = rect.position.y + band * 0.5
		var hi: float = rect.end.y - band * 0.5
		var cy: float = clampf(pp.y + Rng.range_s(&"ai", -reach, reach), lo, hi)
		var top: Rect2 = Rect2(rect.position.x, rect.position.y, rect.size.x, cy - band * 0.5 - rect.position.y)
		var bot: Rect2 = Rect2(rect.position.x, cy + band * 0.5, rect.size.x, rect.end.y - (cy + band * 0.5))
		for rc: Rect2 in [top, bot]:
			if rc.size.y < 4.0:
				continue
			_fire_rc.append(rc)
			var tg: int = hz.call("add_tg", Hz.Shape.LINE, Vector2(rc.position.x, rc.position.y + rc.size.y * 0.5), Vector2.RIGHT,
				rc.size.x, rc.size.y, tele, 1.0, handle, Hz.Act.HIT)
			if tg >= 0:
				hz.call("set_src", tg, sid)
	else:
		var lo2: float = rect.position.x + band * 0.5
		var hi2: float = rect.end.x - band * 0.5
		var cx: float = clampf(pp.x + Rng.range_s(&"ai", -reach, reach), lo2, hi2)
		var lef: Rect2 = Rect2(rect.position.x, rect.position.y, cx - band * 0.5 - rect.position.x, rect.size.y)
		var rig: Rect2 = Rect2(cx + band * 0.5, rect.position.y, rect.end.x - (cx + band * 0.5), rect.size.y)
		for rc2: Rect2 in [lef, rig]:
			if rc2.size.x < 4.0:
				continue
			_fire_rc.append(rc2)
			var tg2: int = hz.call("add_tg", Hz.Shape.LINE, Vector2(rc2.position.x + rc2.size.x * 0.5, rc2.position.y), Vector2.DOWN,
				rc2.size.y, rc2.size.x, tele, 1.0, handle, Hz.Act.HIT)
			if tg2 >= 0:
				hz.call("set_src", tg2, sid)


func _begin_descend(pp: Vector2) -> void:
	_st = St.DESCEND
	_t = 0.0
	_pat = &""
	_mouth = 0.0
	# 무대 가운데 위쪽. 무당이 그 자리에 있으면 반대편으로
	var c: Vector2 = rect.get_center()
	_coil_c = c + Vector2(0.0, -rect.size.y * 0.06)
	if pp.distance_to(_coil_c) < _u(4.5):
		_coil_c.x += _u(6.0) * (-1.0 if pp.x > c.x else 1.0)
	_coil_a0 = (_hp - _coil_c).angle()
	_log("descend")


# ─── 피해(enemy_bigs 가 넘긴다) ─────────────────────────────────────────

func filter_damage(_i: int, dmg: float, _white: bool, _src: int) -> float:
	if _st != St.TIRED:
		return 0.0
	var cur: float = float(em.get("han")[slot])
	var floor_v: float = 1.0
	if not p2:
		floor_v = hp_max * _f("p2.at_ratio", 0.5)
	return clampf(dmg, 0.0, maxf(0.0, cur - floor_v))


func after_hit(_i: int, _dmg: float, _white: bool) -> void:
	var cur: float = float(em.get("han")[slot])
	if not p2 and cur <= hp_max * _f("p2.at_ratio", 0.5) + 0.5:
		_p2_pending = true
	elif p2 and cur <= 1.5:
		_dead_pending = true


## 번개가 떨어지는 순간(예고 끝 콜백).
func on_bolt(c0: Vector2) -> void:
	if stage != null:
		stage.call("bolt", c0, _u(_f("thunder.radius_u", 1.5)))
	Juice.screen_shake(0.14)
	if Game.game_tick - _sfx_tick >= 6:
		_sfx_tick = Game.game_tick
		Audio.play_sfx(&"sfx_sys_wongwi_rise", &"SFX", -9.0)


func hp_ratio() -> float:
	if slot < 0 or not bool(em.call("is_alive", slot)):
		return 0.0
	return clampf(float(em.get("han")[slot]) / maxf(hp_max, 1.0), 0.0, 1.0)


## 디버그(--waves-boss-resolve): 바로 처치 연출.
func debug_kill() -> void:
	if _st != St.DEAD and _st != St.GONE:
		p2 = true
		_dead_pending = true


# ─── 처치 ───────────────────────────────────────────────────────────────

func _begin_death() -> void:
	_dead_pending = false
	_st = St.DEAD
	_t = 0.0
	_death_t = 0.0
	_death_pos = _hp
	_pat = &""
	_mouth = 0.6
	_sky = false
	_hh = 0.0
	_set_vulnerable(false)
	em.call("set_han", slot, 1.0)                              # 체력바를 비운다(디버그 처치 포함)
	_hz().call("cancel_owner", handle)
	_pop_i = SEG_N
	_head_popped = false
	if stage != null:
		stage.call("flash_white", 0.45)
		stage.call("set_storm", 0.0)
		var lines: Variant = _ai.get("story", [])
		var at: float = _f("death.story_at", 1.2)
		if lines is Array:
			for l: Variant in (lines as Array):
				stage.call("story", String(l), at, _f("death.line_sec", 2.6))
				at += _f("death.line_sec", 2.6) + 0.15
		stage.call("story", String(_ai.get("reward_ko", "청룡의 혼을 얻었다")), at + 0.2, _f("death.reward_sec", 2.8), true)
	Juice.screen_shake(0.6)
	Audio.stop_music()
	_log("died")


func _death_step(dt: float) -> void:
	_death_t += dt
	_goal = _hp
	var rend: Node = get_tree().get_first_node_in_group(&"dragon_renderer")
	# 마디가 꼬리부터 터진다(0.25 ~ 1.85초) → 머리(1.85초) → 흰 용 승천(렌더러가 death_t 로 그린다)
	var k: float = clampf((_death_t - 0.25) / 1.6, 0.0, 1.0)
	var upto: int = SEG_N - int(floorf(k * float(SEG_N)))
	while _pop_i > upto:
		_pop_i -= 1
		_pop[_pop_i] = 1
		if rend != null and rend.has_method(&"cine_pop"):
			rend.call(&"cine_pop", _pop_i, _sp[_pop_i])
	if not _head_popped and _death_t >= 1.85:
		_head_popped = true
		if rend != null and rend.has_method(&"cine_pop"):
			rend.call(&"cine_pop", -1, _hp)
		if stage != null:
			stage.call("flash_white", 0.6)
		Juice.screen_shake(0.7)
	if _death_t >= _f("death.total_s", 14.0):
		_st = St.GONE
		done = true
		_log("sequence done")


# ─── 몸 ─────────────────────────────────────────────────────────────────

func _move_head(dt: float) -> void:
	_hpv = _hp
	for k in SEG_N:
		_spv[k] = _sp[k]
	var d: Vector2 = _goal - _hp
	var l: float = d.length()
	if l > 0.5:
		var stp: float = minf(l, _speed * dt)
		var nd: Vector2 = d / l
		_hd = _hd.lerp(nd, clampf(dt * 8.0, 0.0, 1.0)).normalized() if _hd.dot(nd) > -0.95 else nd
		_hp += nd * stp
		if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(_hp) >= 4.0:
			_trail.append(_hp)
			if _trail.size() > 700:
				_trail.remove_at(0)
	_place()


## 마디를 머리가 지나온 길 위에 SPACING 간격으로 둔다.
func _place() -> void:
	var a: Vector2 = _hp
	var i: int = _trail.size() - 1
	var walked: float = 0.0
	var target: float = SPACING
	var k2: int = 0
	var back: Vector2 = -_hd
	var guard: int = 0
	while k2 < SEG_N and guard < 4000:
		guard += 1
		var b: Vector2 = _trail[i] if i >= 0 else a + back * 2000.0
		var l: float = a.distance_to(b)
		if l > 0.0001 and walked + l >= target:
			_sp[k2] = a.lerp(b, (target - walked) / l)
			k2 += 1
			target += SPACING
			continue
		if l > 0.0001:
			back = (b - a).normalized()
		walked += l
		a = b
		i -= 1


func _write_em() -> void:
	if slot < 0 or not bool(em.call("is_alive", slot)):
		return
	em.call("set_pos", slot, _coil_c if (_st == St.TIRED or _st == St.SHIFT) else _hp, false)
	var ft: PackedInt32Array = em.get("flash_tick")
	_ft[0] = ft[slot]
	if _st == St.TIRED:
		for k in SEG_N:
			_ft[1 + k] = ft[slot]


# ─── 읽기 API(vfx/dragon_renderer.gd · dragon_cinematics.gd 계약) ───────

func phase() -> int:
	if _st == St.GONE:
		return 10
	if _st == St.DEAD:
		return 9
	if _sky:
		return 2
	return 3 if p2 else 1

func entrance_stage() -> int: return 4
func entrance_t() -> float: return 1.0
func in_transition() -> bool: return _st == St.SHIFT
func transition_t() -> float: return _trans_t
func transition_to() -> int: return 3
func head_pos() -> Vector2: return _hp
func head_prev() -> Vector2: return _hpv
func head_dir() -> Vector2: return _hd
func head_height() -> float: return _hh
func seg_pos() -> PackedVector2Array: return _sp
func seg_prev() -> PackedVector2Array: return _spv
func seg_radius() -> PackedFloat32Array: return _sr
func flash_ticks() -> PackedInt32Array: return _ft
func seg_popped() -> PackedByteArray: return _pop
func is_sky() -> bool: return _sky
func is_burning() -> bool: return false
func is_cracked() -> bool: return p2 or _st == St.SHIFT
func mouth_open() -> float: return _mouth
func yeouiju_pos() -> Vector2: return Vector2.INF
func yeouiju_charge() -> float: return 0.0
func pattern(slot_i: int = 0) -> StringName:
	return (&"dr_breath" if _pat == &"fire" and _pstep >= 1 else &"") if slot_i == 0 else &""
func pattern_tele_left(slot_i: int = 0) -> float:
	return _tele_left if slot_i == 0 else 0.0
func pattern_aim(_slot_i: int = 0) -> Vector2: return Vector2.ZERO
func pattern_dir(_slot_i: int = 0) -> Vector2: return _hd
func arena_center() -> Vector2: return rect.get_center()
func arena_radius() -> float: return 0.0
func phase_ticks() -> PackedFloat32Array: return PackedFloat32Array([0.5, 0.0])
func pressure() -> float: return 0.0
func death_t() -> float: return _death_t
func death_pos() -> Vector2: return _death_pos
func head_slot() -> int: return slot
func head_handle() -> int: return handle
func roar_head_end() -> Vector2: return _hp
func one_hit_src() -> StringName: return &""
func one_hit_tick() -> int: return -100000
func death_focus() -> Vector2: return _death_pos
func death_bounds() -> Rect2: return rect
func death_pop_pos() -> Vector2: return _death_pos
