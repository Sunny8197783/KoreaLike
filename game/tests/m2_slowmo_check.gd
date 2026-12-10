extends Node
## 재설계 M2 통합 검사 — 슬로모션이 멈춰 버리지 않는가 + 히트스톱 예산 규칙(헤드리스). 소유: 통합.
## 실행: godot --headless --path game --fixed-fps 60 res://tests/m2_slowmo_check.tscn -- --autotest --bot-pick=pair --seed=4 --profile=m2_slowmo --m2-talisman-at=20,40
## A) Game 단위: 같은 틱 레벨업 10번·티어 1+2 겹침·슬로 중 히트스톱·일시정지·판 끝 → 늘 유한 박 틱 안에 끝나고
##    beat_tick = game_tick + hitstop_ticks_total 이 유지되며, 티어 1 예산(10초 창 1.6초)·히트스톱 예산(T2 200ms·전체 400ms)이 지켜진다.
## B) 실제 판: 20초 부적 + 같은 순간 5레벨 몰아받기, 40초 7레벨 직후 부적, 60초 8레벨 + 히트스톱 연타 → 슬로모션이 끝나고
##    카드가 레벨 수만큼 열리며(봇이 고름) 판이 80초까지 흐른다.

var _fails: int = 0
var _run: Node = null
var _phase: int = 0
var _sm_run: int = 0
var _sm_run_max: int = 0
var _offers: int = 0
var _offers_want: int = 0
var _inv_bad: int = 0
var _hs_ticks: PackedInt32Array = PackedInt32Array()
var _hs_ms: PackedInt32Array = PackedInt32Array()
var _hs_over: int = 0
var _frames: int = 0
var _last_tick: int = -1
var _still: int = 0
var _still_max: int = 0


func _check(name: String, ok: bool, detail: String = "") -> void:
	if not ok:
		_fails += 1
	print("[slowmo_check] %s %s %s" % ["PASS" if ok else "FAIL", name, detail])


func _ready() -> void:
	await get_tree().process_frame
	_unit()
	# --- B) 실제 판 ---
	Game.tutorial_mode = false
	Events.levelup_offer.connect(func(_c: Array) -> void: _offers += 1)
	Events.hitstop_started.connect(_on_hs)
	var rs: PackedScene = load("res://run/run.tscn") as PackedScene
	_run = rs.instantiate()
	_run.call("setup", &"char_mansin")
	add_child(_run)


## 단위: 시뮬 틱 루프 대신 advance_tick 만 돌린다.
func _unit() -> void:
	Game.reset_run(&"char_mansin")
	Game.run_active = true
	# 1) 같은 틱 레벨업 10번 → 한 번으로 합쳐지고 1초 상한 안에 끝난다
	for i in 10:
		Game.request_slowmo(0.25, 0.35, 1)
	var n1: int = _drain(400)
	_check("burst x10 same tick ends", n1 >= 0 and n1 <= 60, "beat_ticks=%d" % n1)
	_check("invariant after burst", Game.beat_tick == Game.game_tick + Game.hitstop_ticks_total)
	# 2) 티어 2(진화) + 티어 1 겹침 → 더 강한 배율, 긴 쪽 길이
	Game.request_slowmo(0.2, 0.6, 2)
	Game.request_slowmo(0.25, 0.35, 1)
	_check("merge keeps slowest scale", is_equal_approx(Game.slowmo_scale, 0.2), "scale=%.2f" % Game.slowmo_scale)
	var n2: int = _drain(400)
	_check("evolve+level ends <= 60", n2 >= 0 and n2 <= 60, "beat_ticks=%d" % n2)
	# 3) 슬로 중 히트스톱: 슬로 시간은 히트스톱 중에도 흐른다
	Game.beat_tick += 700
	var off: int = Game.beat_tick - Game.game_tick - Game.hitstop_ticks_total   # 위에서 손으로 민 박 틱(검사용)
	Game.request_slowmo(0.25, 0.35, 1)
	var n3: int = 0
	var hs_sum: int = 0
	for k in 400:
		if k % 3 == 0:
			hs_sum += Game.request_hitstop(40, 2)
		Game.advance_tick()
		n3 += 1
		if not Game.is_slowmo():
			break
	_check("slowmo + hitstop spam ends", not Game.is_slowmo() and n3 <= 30, "beat_ticks=%d hs_ms=%d" % [n3, hs_sum])
	_check("T2 hitstop budget <= 200ms under slowmo", hs_sum <= 200, "hs_ms=%d" % hs_sum)
	_drain(400)
	_check("invariant after hitstop", Game.beat_tick - off == Game.game_tick + Game.hitstop_ticks_total,
		"beat=%d(-%d) game=%d hs=%d" % [Game.beat_tick, off, Game.game_tick, Game.hitstop_ticks_total])
	# 4) 티어 1 예산: 600 박 틱 창 안 슬로 박 틱 합 ≤ 96(1.6초) — 30틱마다 레벨업 요청
	Game.beat_tick += 700
	var slow_ticks: int = 0
	for k in 600:
		if k % 30 == 0:
			Game.request_slowmo(0.25, 0.35, 1)
		if Game.is_slowmo():
			slow_ticks += 1
		Game.advance_tick()
	_check("tier1 budget <= 96 ticks / 10s", slow_ticks <= 96, "slow=%d denied=%d" % [slow_ticks, Game.stat_slowmo_denied])
	_drain(400)
	# 5) 일시정지 중엔 줄지 않고(카드), 풀리면 끝난다
	Game.beat_tick += 700
	Game.request_slowmo(0.25, 0.35, 1)
	Game.push_pause(&"slowmo_test")
	var left0: int = Game.slowmo_left
	for k in 50:
		Game.advance_tick()
	_check("paused: slowmo held", Game.slowmo_left == left0, "left=%d" % Game.slowmo_left)
	Game.pop_pause(&"slowmo_test")
	_check("unpaused: slowmo ends", _drain(400) <= 60)
	# 6) 렌더 보간: 슬로 중 히트스톱이면 누산기 자리에 멈춘다(앞뒤 떨림 없음)
	Game.request_slowmo(0.25, 0.35, 1)
	Game.advance_tick()
	Game.advance_tick()
	Game.anim_tick_prev = Game.game_tick - 1
	Game.anim_tick_cur = Game.game_tick
	Game.request_hitstop(100, 3)
	Game.update_anim_clock()
	_check("render alpha frozen in hitstop", is_equal_approx(Game.render_alpha, Game.slowmo_acc),
		"alpha=%.3f acc=%.3f" % [Game.render_alpha, Game.slowmo_acc])
	# 7) 판 끝 → 슬로 남지 않음
	Game.end_run(false)
	_check("end_run clears slowmo", not Game.is_slowmo())
	Game.reset_run(&"char_mansin")


## 슬로모션이 끝날 때까지 advance_tick. 반환: 걸린 박 틱(상한 넘으면 -1).
func _drain(cap: int) -> int:
	var n: int = 0
	while Game.is_slowmo():
		if n >= cap:
			return -1
		Game.advance_tick()
		n += 1
	return n


func _on_hs(ms: int) -> void:
	if _phase == 0:
		return
	_hs_ticks.append(Game.beat_tick)
	_hs_ms.append(ms)
	var sum: int = 0
	for i in _hs_ticks.size():
		if Game.beat_tick - _hs_ticks[i] < 600:
			sum += _hs_ms[i]
	if sum > 400:
		_hs_over += 1


func _xp_levels(n: int) -> float:
	var need: float = Game.xp_next - Game.xp
	var lv: int = Game.level
	for i in n - 1:
		need += Game.xp_required(lv + 1 + i)
	return need + 0.5


func _physics_process(_d: float) -> void:
	if _run == null:
		return
	if not Game.run_active:
		if _phase >= 1 and _phase < 5:
			_phase = 5
			print("[slowmo_check] run ended early (death?) t=%.1f" % Game.time_sec())
			_finish()
		return
	if _phase == 0:
		_phase = 1
	_frames += 1
	if Game.beat_tick != Game.game_tick + Game.hitstop_ticks_total:
		_inv_bad += 1
	if Game.is_slowmo():
		_sm_run += 1
		_sm_run_max = maxi(_sm_run_max, _sm_run)
	else:
		_sm_run = 0
	# 시뮬 정지 감시(카드 열림 = 일시정지는 빼고): 일시정지 아닌데 게임 틱이 오래 안 늘면 '멈춤'
	if Game.game_tick == _last_tick and not Game.is_sim_paused():
		_still += 1
		_still_max = maxi(_still_max, _still)
	else:
		_still = 0
	_last_tick = Game.game_tick
	var t: float = Game.time_sec()
	if _phase == 1 and t >= 20.05:
		_phase = 2
		_offers_want += 5
		Game.add_xp(_xp_levels(5))      # 부적(20.0초) 충격파 도중 5레벨 몰아받기
		print("[slowmo_check] inject t=%.2f +5 levels (talisman blast on=%s)" % [t, str(Game.pickups.get("blast_on"))])
	elif _phase == 2 and t >= 39.9:
		_phase = 3
		_offers_want += 7
		Game.add_xp(_xp_levels(7))      # 7레벨 직후 부적(40.0초)이 슬로모션 중에 터진다
		print("[slowmo_check] inject t=%.2f +7 levels" % t)
	elif _phase == 3 and t >= 60.0:
		_phase = 4
		_offers_want += 8
		Game.add_xp(_xp_levels(8))
		for k in 6:
			Juice.hitstop(40, 2)
		print("[slowmo_check] inject t=%.2f +8 levels + hitstop spam" % t)
	elif _phase == 4 and t >= 80.0:
		_phase = 5
		_finish()


func _finish() -> void:
	var pm: Object = Game.pickups as Object
	_check("run reached 80s", Game.time_sec() >= 80.0, "t=%.1f frames=%d" % [Game.time_sec(), _frames])
	_check("no continuous slowmo > 96 frames", _sm_run_max <= 96, "max=%d" % _sm_run_max)
	_check("sim never stalled unpaused > 70 frames", _still_max <= 70, "max=%d" % _still_max)
	_check("cards opened >= injected levels", _offers >= _offers_want, "offers=%d want>=%d" % [_offers, _offers_want])
	_check("beat invariant held", _inv_bad == 0, "bad=%d" % _inv_bad)
	_check("hitstop 10s budget <= 400ms", _hs_over == 0, "over=%d" % _hs_over)
	_check("talisman blasts fired", pm != null and int(pm.get("stat_blasts")) >= 2, "blasts=%s" % str(pm.get("stat_blasts") if pm != null else -1))
	print("[slowmo_check] slowmo n=%d denied=%d level=%d" % [Game.stat_slowmo_n, Game.stat_slowmo_denied, Game.level])
	print("[slowmo_check] done, fails=%d" % _fails)
	Game.quit_game(1 if _fails > 0 else 0)
