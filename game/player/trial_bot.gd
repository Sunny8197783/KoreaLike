extends RefCounted
## --autotest 봇의 신령의 시험(재설계 M6, 스테이지 시험만 — 예전 시련·연습 굿판은 player_bot._trial_goal 그대로). 소유: trial.
## --bot-trial=fight(기본) : 신령 곁(REACH_U)을 돌며 싸운다 · task : 모심(할 일)만 한다 · idle : 신령에게서 멀리 달아나고 할 일도 하지 않는다.
## 피하기는 처음 하는 사람만큼만: 예고가 뜨고 REACT_S 뒤에야 알아채고, 0.1초마다 한 번만 방향을 고친다(--bot-react=초 로 바꾼다. 9 = 안 피함).
## 걷는 방향 16개 + 제자리마다 앞으로 1초의 자리를 짚어 위험을 더하고, 목표 쪽을 조금 더 친다. 시뮬 상태만 읽는다 → 결정론.

const Avatar := preload("res://deities/trial_avatar.gd")
const Task := preload("res://deities/trial_task.gd")
const REACH_U: float = 3.1             # 가장 짧은 무기도 닿는 거리(stage_trial.reach.min_u + 몸)
const DIRS: int = 16
const STEP_TICKS: int = 6
const SAMPLES: Array[float] = [0.1, 0.25, 0.45, 0.7, 1.0]
const MARGIN: float = 6.0
const PR: float = 11.2                 # 무당 몸 반지름(px)
const IDLE_R: PackedFloat32Array = [3.0, 5.5, 7.8]   # idle 봇이 고르는 자리의 반지름(u)

var mode: String = "fight"
var react: float = 0.25
var _dir: Vector2 = Vector2.ZERO
var _last: int = -1000
var _q: PackedInt32Array = PackedInt32Array()
var _b: PackedInt32Array = PackedInt32Array()
var _bn: int = 0


func _init() -> void:
	_q.resize(48)
	_b.resize(64)
	mode = DebugTools.arg("bot-trial", "fight")
	react = float(DebugTools.arg("bot-react", "0.25"))


func input(pos: Vector2, td: TrialDirector) -> Vector2:
	if Game.game_tick - _last < STEP_TICKS:
		return _dir
	_last = Game.game_tick
	var av: Avatar = td.avatar as Avatar
	var goal: Vector2 = _goal(pos, td, av)
	_collect_bullets(pos, av)
	var spd: float = 4.0 * K.UNIT_PX * Game.stat(&"stat_domu", 1.0)
	var best: Vector2 = Vector2.ZERO
	var bs: float = INF
	for k in DIRS + 1:
		var d: Vector2 = Vector2.ZERO if k == DIRS else Vector2.from_angle(TAU * float(k) / float(DIRS))
		var sc: float = _risk(pos, d * spd, td, av)
		sc -= 0.6 * d.dot(goal)
		if k == DIRS:
			sc += 0.6 * goal.length() - 0.05
		if sc < bs - 0.0001:
			bs = sc
			best = d
	_dir = best
	return best


# ─── 목표 ──────────────────────────────────────────────────────────────

func _goal(pos: Vector2, td: TrialDirector, av: Avatar) -> Vector2:
	var u: float = K.UNIT_PX
	var tk: Task = td.task as Task
	match mode:
		"task":
			if tk.kind == Task.Kind.GUTSANG:
				return _orbit(pos, tk.zone, 2.4)            # 굿상 둘레를 돌며 공물을 빠는 아귀를 잡는다
			return _to(pos, tk.guide_point(pos), (1.2 if tk.kind == Task.Kind.HOLD else 0.3) * u)
		"idle":
			# 신령에게서 멀고 할 일(자리·넋·별·깃발·문)에서도 먼 곳에 선다 — 막대가 저절로 차지 않는지 보는 봇
			var best: Vector2 = pos
			var bs: float = -INF
			for k in 36:
				var rr: float = IDLE_R[k % 3] * u
				var p: Vector2 = td.anchor + Vector2.from_angle(TAU * floorf(float(k) / 3.0) / 12.0) * rr
				var s: float = minf(p.distance_to(av.pos) / u, 9.0) - 0.15 * p.distance_to(pos) / u - 3.0 * _task_near(p, tk)
				if s > bs:
					bs = s
					best = p
			return _to(pos, best, 0.5 * u)
	return _orbit(pos, av.pos, REACH_U)


## p 가 할 일에 얼마나 닿는가(0 = 멀다). idle 봇이 피한다.
func _task_near(p: Vector2, tk: Task) -> float:
	var u: float = K.UNIT_PX
	var out: float = 0.0
	if tk.zone_r > 0.0 and p.distance_to(tk.zone) < tk.zone_r + 1.5 * u:
		out += 2.0
	var reach: float = (3.8 if tk.kind == Task.Kind.HERD else 2.2) * u    # 원혼 떼는 3u 안이면 달아난다(밀린다)
	for i in tk.o_count:
		if tk.ost[i] == 1 and p.distance_to(Vector2(tk.ox[i], tk.oy[i])) < reach:
			out += 1.0
	return out


func _to(pos: Vector2, p: Vector2, stop: float) -> Vector2:
	return (p - pos).normalized() if pos.distance_to(p) > stop else Vector2.ZERO


func _orbit(pos: Vector2, c: Vector2, r_u: float) -> Vector2:
	var rel: Vector2 = pos - c
	var dist: float = rel.length()
	if dist < 1.0:
		return Vector2.RIGHT
	var radial: Vector2 = rel / dist
	return (Vector2(-radial.y, radial.x) - radial * clampf((dist - r_u * K.UNIT_PX) / K.UNIT_PX * 1.4, -1.5, 3.0)).normalized()


# ─── 위험 ──────────────────────────────────────────────────────────────

func _collect_bullets(pos: Vector2, av: Avatar) -> void:
	_bn = 0
	if av.b_count <= 0:
		return
	var lim: float = 5.5 * K.UNIT_PX
	for i in Avatar.B_CAP:
		if av.b_on[i] == 0 or absf(av.bx[i] - pos.x) > lim or absf(av.by[i] - pos.y) > lim:
			continue
		_b[_bn] = i
		_bn += 1
		if _bn >= _b.size():
			return


func _risk(pos: Vector2, v: Vector2, td: TrialDirector, av: Avatar) -> float:
	var now: float = Game.time_sec()
	var out: float = 0.0
	var lim: float = td.arena_r - 0.4 * K.UNIT_PX
	for i in Avatar.TG_CAP:
		if av.tg_on[i] == 0 or now - av.tg_t0[i] < react:
			continue
		var f: int = av.tg_flags[i]
		var dash: bool = (f & Avatar.F_DASH) != 0
		if (f & Avatar.F_NO_DMG) != 0 and not dash and (f & Avatar.F_SLOW) == 0:
			continue
		var w: float = 1.0 if (f & Avatar.F_SLOW) != 0 and (f & Avatar.F_NO_DMG) != 0 else 4.0
		var to_fire: float = av.tg_t1[i] - now
		if av.tg_life[i] <= 0.0 and not dash:
			# 한 번 터지는 예고: 터지는 순간의 자리만 본다
			if to_fire < 0.0:
				continue
			if av._inside(i, _at(pos, v, minf(to_fire, 1.0), td, lim), PR + MARGIN, 0.0):
				out += w * (1.0 if to_fire < 1.0 else 0.5)
			continue
		if dash:
			if to_fire > 0.0 and av._inside(i, _at(pos, v, minf(to_fire, 1.0), td, lim), PR + MARGIN, 0.0):
				out += w
			continue
		for t: float in SAMPLES:
			if t < to_fire:
				continue
			if av._inside(i, _at(pos, v, t, td, lim), PR + MARGIN, t - to_fire):
				out += w * (1.2 - t)
	if av.state == Avatar.St.DASH and Avatar._seg_dist(_at(pos, v, 0.15, td, lim), av.pos, av.dash_to) < av.dash_w_px * 0.5 + PR + MARGIN:
		out += 3.0
	for k in _bn:
		var b: int = _b[k]
		for t2: float in SAMPLES:
			var p2: Vector2 = _at(pos, v, t2, td, lim)
			var dx: float = av.bx[b] + av.bvx[b] * t2 - p2.x
			var dy: float = av.by[b] + av.bvy[b] * t2 - p2.y
			var rr: float = av.brad[b] + PR + 4.0
			if dx * dx + dy * dy < rr * rr:
				out += 3.0 * (1.2 - t2)
				break
	var em: EnemyManager = Game.enemies as EnemyManager
	if em != null:
		var p3: Vector2 = _at(pos, v, 0.35, td, lim)
		for j in em.query_circle(p3, 1.5 * K.UNIT_PX, _q):
			out += 0.8 if p3.distance_to(em.pos_of(_q[j])) > 0.9 * K.UNIT_PX else 1.6
	if av.tether_until > now and _at(pos, v, 0.7, td, lim).distance_to(av.pos) > av.tether_max_px - 24.0:
		out += 1.0
	if mode == "idle":
		out += 0.5 * _task_near(_at(pos, v, 0.35, td, lim), td.task as Task)
	if _at(pos, v, 0.7, td, lim).distance_to(td.anchor) > lim - 0.6 * K.UNIT_PX:
		out += 0.15                              # 둘레에 몰리면 피할 곳이 준다
	return out


## t 초 뒤의 자리(둘레 밖으로는 못 나간다).
func _at(pos: Vector2, v: Vector2, t: float, td: TrialDirector, lim: float) -> Vector2:
	return td.anchor + (pos + v * t - td.anchor).limit_length(lim)
