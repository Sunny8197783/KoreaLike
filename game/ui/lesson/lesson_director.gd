extends Node
## 첫 판 수업 감독(재설계 M6, docs/redesign/09 §2). 소유: L.
## 새로운 것이 처음 나오면 짧은 슬로모션 → 멈춤 → 한 가지를 알려 준다. 글·차례·때는 waves_stage1.lessons(데이터)가 정본이다.
##   run.gd 가 만들고(create), 틱 고리 맨 위에서 step(), 시뮬 틱마다 sim_step() 을 부른다 → 같은 시드면 배속과 무관하게 같은 판.
##   신호 처리 함수는 줄만 세운다(_arm) — 시뮬 상태는 step()/sim_step() 에서만 바꾼다.
## 화면은 lesson_view.gd(어둠·빛·글·입력)와 lesson_marks.gd(땅 위 금빛 표지)가 그린다.
## 누가 보는가: plan() — 길잡이 켬 · 처음 세 판 · 아직 안 본 것 · 연습 굿판에서 배운 것은 뺌.
##   수업이 하나도 없으면 create() 가 null 을 돌려준다 → 그 판은 예전과 한 틱도 다르지 않다.
## 자동 테스트: --lessons 로만 켠다(0.5초 뒤 스스로 넘김, --ui-save=1 일 때만 '본 것' 저장). --lesson-log 기록 · --lesson-only=a,b 골라 보기 ·
##   --lesson-hold=초 넘기기까지 · --lesson-bot=naive|lost 처음 하는 사람 봇 · --lesson-shots=폴더 그림 남기기.

const VIEW := preload("res://ui/lesson/lesson_view.gd")
const MARKS := preload("res://ui/lesson/lesson_marks.gd")
const HZ := preload("res://enemies/enemy_hazards.gd")

enum St { IDLE, PREP, LEAD, SHOW, DO, CHEER }
enum Q { WAIT, PENDING, DONE, GONE }

const U: float = 32.0
# 가르칠 것이 화면 안에 있다고 보는 범위(무당 기준 px). 카메라를 읽지 않고 고정값을 쓴다(결정론)
const VIEW_X: float = 7.6 * U
const VIEW_UP: float = 3.5 * U
const VIEW_DN: float = 4.2 * U
const POLL_TICKS: int = 12                       # 바닥에 놓인 것·체력은 0.2초마다 본다
const THREAT_SEC: float = 1.1                    # 이 안에 무당에게 떨어질 공격이 있으면 열지 않는다
const HP_LOW: float = 0.35
const STEPS: int = 12                            # 한 바퀴를 나눈 칸(흰 길 해 보기에서 걸은 자리 표시)

## 수업을 본 사람에게 다음 판에 다시 내지 않을 예전 힌트(ui.hints_seen.<id>)
const OLD_HINTS: Dictionary = {
	"move": ["move"], "orb": ["orbs"], "white": ["pullil", "white_grant"], "soul": ["first_haewon"],
	"ring": ["ring", "ring_ready", "ring_done"], "card": ["jeomji"], "trial": ["trial_warn"],
}
## 수업이 대신 말하는 글 칸(위 가운데) 글 id
const DROP_SLOT: Dictionary = {
	"chest": "chest_ghost", "elite": "elite", "midboss": "midboss", "swarm": "evt_ttemolli", "siege": "evt_ewossagi",
	"white": "evt_pullil_demo", "ring": "ring_guide",
}


class Lesson extends RefCounted:
	var id: StringName
	var title: String
	var text: String
	var alt: String
	var keys: String
	var keys_touch: String
	var act: StringName          # 해 보기(&"walk" | &"ring" | &"")
	var prio: int
	var delay: float
	var max_wait: float
	var gap: float
	var at: float
	var until: float
	var after: StringName
	var move_lock: float
	var state: int = Q.WAIT
	var t0: float = 0.0          # 이 싸움 시각부터 열 수 있다
	var t1: float = 0.0          # 이 시각이 지나면 거둔다
	var handle: int = -1
	var armed: int = -1          # 줄에 선 시뮬 틱(같은 틱에 선 것은 한 멈춤에 쪽을 넘겨 함께 — _merge_next)


var run: Run = null
var view: CanvasLayer = null
var marks: Node2D = null

var _all: Array[Lesson] = []
var _by: Dictionary = {}                         # id → Lesson
var _pending: int = 0
var _st: int = St.IDLE
var _cur: Lesson = null
var _eval_tick: int = -1
var _last_end: float = -100.0
var _lead_bt: int = 0                            # 슬로모션이 끝나는 박 틱
var _log: bool = false
var _save_ok: bool = false
# 데이터
var _min_gap: float = 4.0
var _lead_scale: float = 0.15
var _lead_sec: float = 0.35
var _out_scale: float = 0.4
var _out_sec: float = 0.3
var _lock: float = 0.6
var _invuln: float = 0.75
var _cfg_ring: Dictionary = {}
var _walk_u: float = 2.0
var _walk_max: float = 8.0
# 어머니 말(이야기 줄)이 들리는 동안. 줄 자체는 프레임으로 돌아 읽을 수 없다(결정론) — 같은 데이터로 때를 센다
var _v_at: PackedFloat32Array = PackedFloat32Array()
var _v_sec: PackedFloat32Array = PackedFloat32Array()
var _v_delay: PackedFloat32Array = PackedFloat32Array()
var _v_omen: Array[StringName] = []
var _v_n: PackedInt32Array = PackedInt32Array()
var _v_ph: PackedInt32Array = PackedInt32Array()
var _v_cnt: Dictionary = {}
var _v_until: float = -1.0
var _v_margin: float = 0.8
# 위험이 지나갈 때까지(귀신 떼·포위 예고부터 닥친 뒤까지)
var _hot_until: float = -1.0
var _warn: Dictionary = {}                       # 떼·포위 예고의 모양(wave_warn)
var _cine: bool = false                          # 흑룡 등장 연출
var _tg_left: float = 0.0                        # 흑룡 공격이 떨어지기까지(열 때 잰 값)
# 가르칠 것(열 때마다 채운다)
var _pos: Vector2 = Vector2.ZERO
var _r: float = 30.0
var _lean: bool = true                           # 카메라가 그쪽으로 기우나
var _q: PackedInt32Array = PackedInt32Array()
# 해 보기
var practice: StringName = &""                   # 지금 해 보는 것(&"walk" | &"ring" | &"") — 봇·길잡이가 읽는다
var ring_c: Vector2 = Vector2.ZERO
var ring_r: float = 2.2 * U
var _do_t: float = 0.0
var _do_from: Vector2 = Vector2.ZERO
var _hold_on: bool = false
var _ghosts: PackedInt32Array = PackedInt32Array()
var _ghost_contact: PackedFloat32Array = PackedFloat32Array()
var _norec: PackedInt32Array = PackedInt32Array()      # 잠시 재배치를 끈 귀신(끝나면 되돌린다)
var _ring_on: bool = false
var _ring_hit: int = 0
var _ring_helped: bool = false
var _saved_knot: bool = false
var _saved_trail: float = 4.0
var _set_trail: float = 0.0
var _steps_on: int = 0                           # 걸은 칸(비트)
var _cheer_t: float = 0.0
var _card_open: bool = false


# ─── 누가 보는가 ─────────────────────────────────────────────────────────

## 이번 판에 나올 수업 id(없으면 빈 사전). run_no = 이번 판 번호(1부터).
static func plan(run_no: int) -> Dictionary:
	var out: Dictionary = {}
	if Game.tutorial_mode or not UiSettings.guide_on() or not bool(Data.get_value("waves_stage1", "lessons.enabled", false)):
		return out
	if Game.autotest and not DebugTools.args.has("lessons"):
		return out
	var raw: Variant = Data.get_value("waves_stage1", "lessons.list", [])
	if not raw is Array:
		return out
	var seen: Dictionary = {}
	var hs: Variant = Save.get_value("ui.hints_seen", {})
	if hs is Dictionary and not (Game.autotest and DebugTools.arg("ui-save") != "1"):
		seen = hs
	var early: bool = run_no <= int(Data.num("waves_stage1", "lessons.runs_lt", 3))
	var grad: bool = Save.flag("practice_done")
	var only: String = DebugTools.arg("lesson-only")
	for e: Variant in raw:
		if not e is Dictionary:
			continue
		var d: Dictionary = e
		var id: String = String(d.get("id", ""))
		if id == "" or seen.has("lesson_" + id) or (grad and bool(d.get("practice", false))):
			continue
		if not early and not bool(d.get("any_run", false)):
			continue
		if only != "" and not only.split(",").has(id):
			continue
		out[id] = d
	return out


## run.gd 가 _ready 끝에서 부른다(RunLedger 가 ui.runs 를 올린 뒤). 가르칠 것이 없으면 null.
static func create(p_run: Run) -> Node:
	var todo: Dictionary = plan(maxi(1, int(Save.get_value("ui.runs", 1))))
	if todo.is_empty():
		return null
	var d: Node = (load("res://ui/lesson/lesson_director.gd") as GDScript).new() as Node
	d.name = "Lessons"
	p_run.add_child(d)
	d.call(&"_setup", p_run, todo)
	return d


func _setup(p_run: Run, todo: Dictionary) -> void:
	run = p_run
	_q.resize(256)
	_log = DebugTools.args.has("lesson-log")
	_save_ok = not Game.autotest or DebugTools.arg("ui-save") == "1"
	_min_gap = _cf("min_gap_sec", 4.0)
	_lead_scale = _cf("lead_in.scale", 0.15)
	_lead_sec = _cf("lead_in.sec", 0.35)
	_out_scale = _cf("ease_out.scale", 0.4)
	_out_sec = _cf("ease_out.sec", 0.3)
	_lock = _cf("input_lock_sec", 0.6)
	_invuln = _cf("invuln_sec", 0.75)
	_v_margin = _cf("voice_margin_sec", 0.8)
	_walk_u = _cf("walk.need_u", 2.0)
	_walk_max = _cf("walk.max_sec", 8.0)
	var rc: Variant = Data.get_value("waves_stage1", "lessons.ring", {})
	_cfg_ring = (rc as Dictionary) if rc is Dictionary else {}
	var move_lock: float = _cf("move_key_lock_sec", 1.5)
	for id: String in todo:
		var d: Dictionary = todo[id]
		var l: Lesson = Lesson.new()
		l.id = StringName(id)
		l.title = String(d.get("title_ko", ""))
		l.text = String(d.get("text_ko", ""))
		l.alt = String(d.get("text_alt_ko", ""))
		l.keys = String(d.get("keys_ko", ""))
		l.keys_touch = String(d.get("keys_touch_ko", ""))
		l.act = StringName(String(d.get("do", "")))
		l.prio = int(d.get("prio", 1))
		l.delay = float(d.get("delay_sec", 0.3))
		l.max_wait = float(d.get("max_wait_sec", 30.0))
		l.gap = float(d.get("gap_sec", _min_gap))
		l.at = float(d.get("at_sec", -1.0))
		l.until = float(d.get("until_sec", 1e9))
		l.after = StringName(String(d.get("after", "")))
		l.move_lock = float(d.get("move_key_lock_sec", move_lock))
		# 중간 시작(--start-sec): 때가 지난 수업은 나오지 않는다
		if l.at >= 0.0 and Game.stage_sec() > l.until:
			l.state = Q.GONE
		_all.append(l)
		_by[l.id] = l
	_read_voice()
	view = VIEW.new() as CanvasLayer
	view.name = "LessonView"
	add_child(view)
	marks = MARKS.new() as Node2D
	marks.name = "LessonMarks"
	run.world.add_child(marks)
	Events.enemy_killed.connect(_on_killed)
	Events.pullil_entered.connect(_on_pullil)
	Events.ring_closed.connect(_on_ring_closed)
	Events.wave_event.connect(_on_wave_event)
	Events.wave_warn.connect(_on_wave_warn)
	Events.sinmyeong_oreum.connect(_on_oreum)
	Events.weapon_evolved.connect(_on_evolved)
	Events.trial_start.connect(_on_trial_start)
	Events.dragon_entrance.connect(_on_dragon_entrance)
	Events.dragon_pattern.connect(_on_dragon_pattern)
	Events.dragon_phase_changed.connect(_on_dragon_phase)
	Events.omen.connect(_on_omen)
	if Game.autotest:
		var bot: String = DebugTools.arg("lesson-bot", "pair")
		var b: RefCounted = (load("res://ui/lesson/lesson_bot.gd") as GDScript).new() as RefCounted
		b.set(&"director", self)
		b.set(&"kind", bot)
		run.player.set_bot(b as PlayerBot)
		var shots: String = DebugTools.arg("lesson-shots")
		if shots != "":
			var sh: Node = (load("res://ui/lesson/lesson_shots.gd") as GDScript).new() as Node
			sh.set(&"dir", shots)
			add_child(sh)
	if _log:
		print("[lesson] plan n=%d ids=%s" % [_all.size(), ",".join(PackedStringArray(todo.keys()))])


func _cf(path: String, def: float) -> float:
	return Data.num("waves_stage1", "lessons." + path, def)


func _rf(key: String, def: float) -> float:
	return float(_cfg_ring.get(key, def))


func _rs(key: String) -> String:
	return String(_cfg_ring.get(key, ""))


## 판을 떠나거나 고장이 나도 멈춤·시계 세움·흰 길 도움이 남지 않게.
func _exit_tree() -> void:
	_release_all()


func _release_all() -> void:
	Game.pop_pause(&"lesson")
	_stage_hold(false)
	if _ring_on:
		_ring_restore()
	if run != null and is_instance_valid(run) and run.camera != null and is_instance_valid(run.camera):
		_camera(false)


# ─── 밖에서 묻는 것 ───────────────────────────────────────────────────────

## 이 일을 이번 판에는 수업이 말하는가(길잡이의 예전 글을 쉬게 할지). 끝내 못 나온 수업은 예전 글에게 돌려준다.
func covers(id: StringName) -> bool:
	var l: Lesson = _by.get(id, null)
	return l != null and l.state != Q.GONE


## 레벨업 카드를 잠시 붙들어 둔다(수업이 열리는 중·해 보는 중·축하 중). run._jeomji_flush 가 묻는다.
func holds_cards() -> bool:
	return _st != St.IDLE


func is_busy() -> bool:
	return _st != St.IDLE


## 점지 화면이 열릴 때(levelup.gd): 카드 수업을 할 차례면 [제목, 글], 아니면 빈 배열. 이미 멈춘 화면이라 따로 멈추지 않는다.
func take_card() -> PackedStringArray:
	var l: Lesson = _by.get(&"card", null)
	if l == null or l.state == Q.DONE:
		return PackedStringArray()
	l.state = Q.DONE
	_card_open = true
	_note(l, &"start")
	_note(l, &"show")
	_mark_seen(l)
	return PackedStringArray([l.title, l.text])


func card_closed() -> void:
	if not _card_open:
		return
	_card_open = false
	_last_end = Game.time_sec()          # 카드도 한 번 멈춘 것 — 바로 이어 또 멈추지 않는다
	_note(_by[&"card"], &"end")


# ─── 틱 고리 맨 위(run._physics_process) ─────────────────────────────────

## 반환 true = 멈췄다 → 이 물리 프레임의 남은 틱을 돌지 않는다.
func step() -> bool:
	match _st:
		St.IDLE:
			_step_idle()
			return false
		St.LEAD:
			if _blocked_hard():
				_abort("blocked")
				return false
			if Game.is_sim_paused():
				return false
			if Game.beat_tick >= _lead_bt:
				_open()
				return true
			return false
		St.SHOW:
			if bool(view.get(&"skip_req")) or bool(view.get(&"next_req")):
				_resume(bool(view.get(&"skip_req")))
				return false
			return true
		St.DO:
			if bool(view.get(&"skip_req")) and not Game.is_sim_paused():
				_do_end(false, true)
	return false


func _step_idle() -> void:
	if Game.game_tick == _eval_tick:
		return                            # 히트스톱·쉼 중에는 다시 볼 것이 없다
	_eval_tick = Game.game_tick
	if _pending <= 0 or not _calm():
		return
	var now: float = Game.time_sec()
	var best: Lesson = null
	for l: Lesson in _all:
		if l.state != Q.PENDING or now < l.t0:
			continue
		if best != null and l.prio <= best.prio:
			continue
		if now - _last_end < l.gap or not _fits(l, now):
			continue
		if not _aim(l):
			continue                      # 가르칠 것이 지금 화면에 없다 — 기다린다
		best = l
	if best != null:
		_aim(best)                        # 뒤에 본 다른 후보가 자리(_pos·_r)를 바꿨을 수 있다 — 고른 것으로 다시
		_begin(best)


## 지금 열어도 되는가(누구에게나 같은 조건).
func _calm() -> bool:
	if _blocked_hard() or _card_open:
		return false
	if Game.is_sim_paused() or Game.is_hitstop() or Game.is_slowmo():
		return false
	var lv: Control = run.levelup
	if lv != null and (lv.visible or int(lv.get(&"_defer_tick")) >= 0):
		return false
	if run.jeomji_gate and run._lv_hold > 0 and not run._jeomji_busy():
		return false                      # 곧 카드가 열린다
	var sp: int = run.spawn.phase
	if sp != SpawnDirector.Phase.RUN and sp != SpawnDirector.Phase.BOSS:
		return false
	return not _cine and Game.time_sec() >= _v_until


func _blocked_hard() -> bool:
	return not Game.run_active or Game.player_dead or run._dying or run._ended


## 수업마다 다른 조건: 시험·흑룡·떼 예고 중에는 그 일의 수업만. 곧 맞을 공격이 있으면 아무것도 열지 않는다.
func _fits(l: Lesson, now: float) -> bool:
	var tp: int = run.trials.ph
	# 무대가 걷히는 여운(AFTERGLOW)까지 시험 시간 — 시험 결과 글 위에 다른 수업이 뜨지 않게
	var in_trial: bool = run.trials.st_live or (tp >= TrialDirector.Ph.OMEN and tp <= TrialDirector.Ph.AFTERGLOW)
	if l.id == &"trial":
		if tp != TrialDirector.Ph.TRIAL:
			return false
		# 신령의 공격은 적 예고판(hazards)이 아니라 화신이 따로 가진다 — 곧 떨어질 공격 중이면 멈추지 않는다
		var av: Object = run.trials.avatar as Object
		if av != null and av.has_method(&"threat_soon") and bool(av.call(&"threat_soon", run.player.global_position, THREAT_SEC, 0.8 * U)):
			return false
	elif in_trial or tp >= TrialDirector.Ph.HAPIL_OMEN:
		return false
	var boss: bool = run.spawn.phase == SpawnDirector.Phase.BOSS
	if l.id == &"dragon":
		var dr: DragonBoss = DragonBoss.active()
		if not boss or dr == null or dr.in_transition() or dr.is_dying():
			return false
		return true                       # 떨어질 공격이 곧 배울 것이다 — 남은 시간·무적은 _aim/_resume 이 본다
	if boss:
		return false
	if now < _hot_until and l.id != &"swarm" and l.id != &"siege":
		return false
	if l.after != &"":
		var a: Lesson = _by.get(l.after, null)
		if a != null and a.state != Q.DONE and a.state != Q.GONE and now < l.t0 + 8.0:
			return false                  # 앞 수업을 먼저(오래 안 나오면 기다리지 않는다)
	if l.act == &"ring" and not _ring_room():
		return false
	return not _hit_soon(run.player.global_position)


## 점 p 가 지금 켜진 적의 예고(자홍) 안인가.
func _in_danger(p: Vector2) -> bool:
	var hz: HZ = run.enemies.hazards as HZ
	if hz == null:
		return false
	for i in hz._tg_n:
		if hz.tg_active(i) and hz.tg_ally[i] != 1 and hz.point_in_tg(i, p):
			return true
	return false


## THREAT_SEC 안에 점 p 를 덮을 예고 공격이 있는가.
func _hit_soon(p: Vector2) -> bool:
	var hz: HZ = run.enemies.hazards as HZ
	if hz == null:
		return false
	for i in hz._tg_n:
		if not hz.tg_active(i) or hz.tg_ally[i] == 1:
			continue
		if hz.tg_dur[i] - hz.tg_t[i] <= THREAT_SEC and hz.tg_dist(i, p) <= 0.8 * U:
			return true
	return hz.su_count > 0 and hz.threat_dist(p) <= 0.8 * U


# ─── 한 수업의 흐름 ───────────────────────────────────────────────────────

func _begin(l: Lesson) -> void:
	_cur = l
	_pending -= 1
	l.state = Q.DONE
	_drop_slot(l.id)
	if l.act == &"ring":
		_st = St.PREP
		_do_t = 0.0
		_ring_begin()
		_note(l, &"start")
		return
	_lead()
	_note(l, &"start")


## 짧은 슬로모션: 시뮬은 거의 안 흐르고 화면만 그것 쪽으로 좁아든다.
func _lead() -> void:
	_st = St.LEAD
	var bt: int = Game.request_slowmo(_lead_scale, _lead_sec, Game.SLOWMO_TIER_LESSON)
	_lead_bt = Game.beat_tick + maxi(1, bt)
	_light()
	_camera(true)
	view.call(&"lead", _lead_sec)


func _open() -> void:
	Game.end_slowmo(Game.SLOWMO_TIER_LESSON)
	if _cur.act != &"ring" and _aim(_cur):
		_light()                          # 슬로모션 동안 조금 움직였다 — 빛을 다시 맞춘다
	_st = St.SHOW
	Game.push_pause(&"lesson")
	if _cur.act != &"ring":
		_mark_seen(_cur)                  # 흰 길은 해냈거나 스스로 넘겼을 때만 본 것으로 친다
	var text: String = _text_of(_cur)
	var keys: String = TouchUi.pick(_cur.keys, _cur.keys_touch)
	view.call(&"open", _cur.id, _cur.title, text, keys, _cur.act != &"", _lock, _cur.move_lock)
	_note(_cur, &"show")


func _resume(skip: bool) -> void:
	if not skip:
		var m: Lesson = _merge_next()
		if m != null:
			_page(m)
			return
	view.call(&"close")
	Game.pop_pause(&"lesson")
	_camera(false)
	var keep: float = _invuln
	if _cur.id == &"dragon":
		keep = maxf(keep, _tg_left + 0.6)       # 배우는 동안 떨어지던 그 공격에는 맞지 않는다
	var hit: Object = run.player.hit
	hit.set(&"iframe_left", maxf(float(hit.get(&"iframe_left")), keep))
	if _cur.act == &"":
		Game.request_slowmo(_out_scale, _out_sec, Game.SLOWMO_TIER_LESSON)
		_finish()
		return
	if skip:
		if _cur.act == &"ring":
			_mark_seen(_cur)
			_ring_restore()
		_stage_hold(false)
		_finish()
		return
	_st = St.DO
	_do_t = 0.0
	_do_from = run.player.global_position
	practice = _cur.act
	_stage_hold(true)
	if practice == &"walk":
		marks.call(&"walk_on")
	else:
		marks.call(&"ring_go")
		view.call(&"prompt", _cur.title, _cur.text, true)
	_note(_cur, &"do")


## 지금 수업과 같은 틱에 줄에 선 다른 수업(해 보기·카드 아님): 멈춘 채로 다음 쪽에 보인다 — 멈춤 한 번.
func _merge_next() -> Lesson:
	if _cur.act != &"" or _cur.armed < 0:
		return null
	var now: float = Game.time_sec()
	var best: Lesson = null
	for l: Lesson in _all:
		if l == _cur or l.state != Q.PENDING or l.act != &"" or l.armed != _cur.armed:
			continue
		if best != null and l.prio <= best.prio:
			continue
		if not _fits(l, now) or not _aim(l):
			continue
		best = l
	if best != null:
		_aim(best)
	return best


func _page(m: Lesson) -> void:
	_note(_cur, &"end")
	_cur = m
	_pending -= 1
	m.state = Q.DONE
	_drop_slot(m.id)
	_note(m, &"start")
	_light()
	if _cam_mine and _lean:
		run.camera.focus_pt = _pos        # 렌더 전용 끌림만 옮긴다
	elif _cam_mine:
		_camera(false)
	else:
		_camera(true)
	_mark_seen(m)
	UiSettings.ui_sfx(&"sfx_ui_confirm")
	view.call(&"open", m.id, m.title, _text_of(m), TouchUi.pick(m.keys, m.keys_touch), false, _lock, m.move_lock)
	_note(m, &"show")
	if _log:
		print("[lesson] page id=%s tick=%d" % [m.id, Game.game_tick])


func _finish() -> void:
	var l: Lesson = _cur
	_st = St.IDLE
	_cur = null
	practice = &""
	_last_end = Game.time_sec()
	view.call(&"prompt_off")
	marks.call(&"off")
	_note(l, &"end")


## 슬로모션 도중 판이 끝났다(쓰러짐 등): 아무것도 남기지 않고 물러난다.
func _abort(why: String) -> void:
	Game.end_slowmo(Game.SLOWMO_TIER_LESSON)
	view.call(&"close")
	_release_all()
	if _log:
		print("[lesson] abort id=%s why=%s" % [_cur.id if _cur != null else &"", why])
	if _cur != null:
		_finish()


# ─── 시뮬 틱마다(run._sim_step / _sim_step_timed) ────────────────────────

func sim_step(dt: float) -> void:
	_voice_step()
	match _st:
		St.IDLE:
			if Game.game_tick % POLL_TICKS == 0:
				_poll()
		St.PREP:
			_do_t += dt
			_ring_keep()
			if _do_t >= _rf("prep_sec", 0.8) and not Game.is_hitstop() and not Game.is_slowmo():
				_lead()
		St.LEAD:
			if _ring_on:
				_ring_keep()
		St.DO:
			_do_t += dt
			if _blocked_hard():
				_do_end(false, false)
			elif practice == &"walk":
				if run.player.global_position.distance_to(_do_from) >= _walk_u * U:
					_do_end(true, false)
				elif _do_t >= _walk_max:
					_do_end(false, false)
			else:
				_ring_step()
		St.CHEER:
			_cheer_t -= dt
			if _cheer_t <= 0.0 or _blocked_hard():
				_finish()


func _do_end(ok: bool, skip: bool) -> void:
	_stage_hold(false)
	if practice == &"walk":
		if ok:
			view.call(&"good")
		_finish()
		return
	_ring_restore()
	marks.call(&"ring_done", ok)
	view.call(&"prompt_off")
	var l: Lesson = _cur
	if ok:
		_mark_seen(l)
		Game.request_slowmo(_rf("cheer_slow", 0.35), _rf("cheer_sec", 0.9), Game.SLOWMO_TIER_LESSON)
		# 구슬이 한데 모이는 것은 한 번에 bulk_bonus_min_haewon(3) 마리 넘게 풀었을 때뿐 — 적게 풀었으면 참인 말로
		var bulk: bool = _ring_hit >= int(Data.num("combat_core", "ring.bulk_bonus_min_haewon", 3))
		view.call(&"toast", _by_text(&"ring", "done_title_ko" if bulk else "done_title_small_ko"), _by_text(&"ring", "done_text_ko" if bulk else "done_text_small_ko"), _rf("toast_sec", 3.0), true)
		practice = &""
		_st = St.CHEER                    # 잠깐 카드를 붙들어 축하를 볼 틈을 준다
		_cheer_t = _rf("cheer_hold_sec", 1.6)
		if _log:
			print("[lesson] ring ok freed=%d t=%.1f" % [_ring_hit, _do_t])
		return
	if skip:
		_mark_seen(l)
	else:
		l.state = Q.GONE                  # 이번 판은 예전 흰 길 안내(1:30~)가 이어받고, 수업은 다음 판에 다시
		if not _blocked_hard():
			view.call(&"toast", _rs("fail_title_ko"), _rs("fail_text_ko"), _rf("toast_sec", 3.0), false)
		if _log:
			print("[lesson] ring gave_up t=%.1f" % _do_t)
	_finish()


func _by_text(id: StringName, key: String) -> String:
	var raw: Variant = Data.get_value("waves_stage1", "lessons.list", [])
	for e: Variant in (raw as Array):
		if StringName(String((e as Dictionary).get("id", ""))) == id:
			return String((e as Dictionary).get(key, ""))
	return ""


func _stage_hold(on: bool) -> void:
	if on == _hold_on:
		return
	_hold_on = on
	if on:
		Game.stage_hold_begin(&"lesson")
	else:
		Game.stage_hold_end(&"lesson")


# ─── 줄 세우기(신호 처리 = 표시만) ────────────────────────────────────────

func _arm(id: StringName, handle: int = -1) -> void:
	var l: Lesson = _by.get(id, null)
	if l == null or l.state == Q.DONE or l.state == Q.GONE:
		return
	var now: float = Game.time_sec()
	if l.state != Q.PENDING:
		_pending += 1
		l.state = Q.PENDING
		l.t0 = now + l.delay
		l.armed = Game.game_tick
	elif id == &"dragon" or id == &"swarm" or id == &"siege":
		l.t0 = now + l.delay               # 새 예고가 왔다 — 그것에 맞춘다
	l.t1 = now + l.delay + l.max_wait
	l.handle = handle


func _on_killed(_h: int, _sp: StringName, _p: Vector2, kind: StringName, _c: StringName, _t: StringName) -> void:
	_arm(&"orb")
	if kind == K.KIND_HAEWON:
		_arm(&"soul")


func _on_pullil(_h: int, _sp: StringName, _p: Vector2) -> void:
	if not _ring_on:
		_arm(&"white")


func _on_ring_closed(_a: int, n: int, _c: Vector2) -> void:
	if _st == St.DO and practice == &"ring":
		_ring_hit = maxi(_ring_hit, n)


func _on_wave_event(id: StringName, p: Dictionary) -> void:
	match id:
		&"chest_ghost", &"elite":
			var hs: Variant = p.get("handles", null)
			var h: int = -1
			if hs is PackedInt32Array and (hs as PackedInt32Array).size() > 0:
				h = (hs as PackedInt32Array)[0]
			elif hs is Array and (hs as Array).size() > 0:
				h = int((hs as Array)[0])
			_arm(&"chest" if id == &"chest_ghost" else &"elite", h)
		&"midboss":
			_arm(&"midboss", int(p.get("handle", -1)))
		&"evt_pullil_demo":
			if covers(&"white"):
				_drop_slot.call_deferred(&"white")
		&"ring_guide_dotted_circle":
			if covers(&"ring"):
				_drop_slot.call_deferred(&"ring")
		&"evt_ttemolli", &"evt_ewossagi":
			_hot_until = maxf(_hot_until, Game.time_sec() + 2.5)


func _on_wave_warn(id: StringName, in_sec: float, p: Dictionary) -> void:
	match id:
		&"evt_ttemolli":
			_hot_until = maxf(_hot_until, Game.time_sec() + in_sec + 2.5)
			_warn = p
			_arm(&"swarm")
		&"evt_ewossagi":
			_hot_until = maxf(_hot_until, Game.time_sec() + in_sec + 2.5)
			_warn = p
			_arm(&"siege")
		&"chest_ghost", &"elite", &"midboss":
			# 같은 말을 하는 예고 글은 수업이 대신한다(나타난 그것을 비추며 말하는 편이 낫다)
			for k: StringName in [&"chest", &"elite", &"midboss"]:
				if String(DROP_SLOT[k]) == String(id) and covers(k) and (_by[k] as Lesson).state != Q.DONE:
					_drop_slot.call_deferred(k)


func _on_oreum(on: bool) -> void:
	if on:
		_arm(&"spirit")


func _on_evolved(_f: StringName, to_id: StringName) -> void:
	if not String(to_id).begins_with("union_"):
		_arm(&"evolve")


func _on_trial_start(_s: int, _d: StringName) -> void:
	_arm(&"trial")


func _on_dragon_entrance(stage: int, _p: Dictionary) -> void:
	_cine = stage < 4


func _on_dragon_pattern(_pt: StringName, _tele: float, _p: Dictionary) -> void:
	_arm(&"dragon")


## 바닥에 놓인 것·체력·시각은 신호 대신 0.2초마다 본다.
func _poll() -> void:
	var st: float = Game.stage_sec()
	var now: float = Game.time_sec()
	for l: Lesson in _all:
		if l.state == Q.PENDING and now > l.t1:
			l.state = Q.WAIT               # 말할 틈이 없었다 — 다음 기회에 다시
			_pending -= 1
			if _log:
				print("[lesson] late id=%s stage=%.1f" % [l.id, st])
		if l.at >= 0.0 and (l.state == Q.WAIT or l.state == Q.PENDING):
			if st > l.until:
				if l.state == Q.PENDING:
					_pending -= 1
				l.state = Q.GONE           # 때가 지났다 — 예전 글이 맡는다
			elif l.state == Q.WAIT and st >= l.at:
				l.state = Q.PENDING
				_pending += 1
				l.t0 = now + l.delay if l.delay > 0.3 else now
				l.t1 = 1e9
				l.armed = Game.game_tick
	if Game.hp > 0.0 and Game.hp <= Game.hp_max * HP_LOW:
		_arm(&"danger")
	_poll_pickup(&"box", PickupManager.Pk.BOX_GIL, PickupManager.Pk.BOX_NEOK)
	_poll_pickup(&"heal", PickupManager.Pk.GONGMUL, -1)
	_poll_pickup(&"talisman", PickupManager.Pk.BYEOKSA, -1)
	_poll_pickup(&"magnet", PickupManager.Pk.CHOHON, -1)
	_poll_pickup(&"money", PickupManager.Pk.YEOPJEON, PickupManager.Pk.NEOK)


func _poll_pickup(id: StringName, a: int, b: int) -> void:
	var l: Lesson = _by.get(id, null)
	if l == null or l.state != Q.WAIT:
		return
	if _find_pickup(a, b) >= 0:
		_arm(id)


## 화면 안 가장 가까운 놓인 픽업(없으면 −1). 깜박이며 사라지는 중인 것은 뺀다.
func _find_pickup(a: int, b: int) -> int:
	var pk: PickupManager = run.pickups
	var pp: Vector2 = run.player.global_position
	var best: int = -1
	var bd: float = INF
	for kind: int in [a, b]:
		if kind < 0:
			continue
		var i: int = pk.find_special(PickupManager.KIND_IDS[kind], pp, 9.0 * U)
		if i < 0:
			continue
		var p: Vector2 = Vector2(pk.s_x[i], pk.s_y[i])
		var d: float = p.distance_to(pp)
		if d < bd and _seen_at(p):
			bd = d
			best = i
	return best


# ─── 어머니 말의 때 ───────────────────────────────────────────────────────

## 이야기 줄(story_lane)과 같은 데이터·같은 규칙(첫 판 줄)으로 읽는다.
func _read_voice() -> void:
	var s: Variant = Data.get_value("waves_stage1", "story", {})
	if not s is Dictionary or not bool((s as Dictionary).get("enabled", true)):
		return
	var first: bool = Save.runs_done() == 0 or bool(run.get_meta(&"after_prologue", false))
	_v_margin += float((s as Dictionary).get("gap_sec", 0.6))
	for e: Variant in ((s as Dictionary).get("lines", []) as Array):
		var l: Dictionary = e
		if String(l.get("text_ko", "")) == "" or (bool(l.get("first_run_only", false)) and not first):
			continue
		var at: float = float(l.get("time_sec", -1.0))
		if at >= 0.0 and at < Game.stage_sec() - 0.5:
			continue
		_v_at.append(at)
		_v_sec.append(maxf(1.0, float(l.get("sec", 3.0))))
		_v_delay.append(maxf(0.0, float(l.get("delay_sec", 0.0))))
		_v_omen.append(StringName(String(l.get("omen", ""))))
		_v_n.append(maxi(1, int(l.get("n", 1))))
		_v_ph.append(int(l.get("dragon_phase", 0)))


func _voice_step() -> void:
	var st: float = Game.stage_sec()
	var now: float = Game.time_sec()
	for i in _v_at.size():
		if _v_at[i] >= 0.0 and st >= _v_at[i] - 0.25:      # 곧 시작할 말도 끊지 않는다
			_v_until = maxf(_v_until, now) + _v_sec[i] + _v_margin
			_v_at[i] = -2.0


func _on_omen(kind: StringName, _p: Dictionary) -> void:
	var n: int = int(_v_cnt.get(kind, 0)) + 1
	_v_cnt[kind] = n
	for i in _v_at.size():
		if _v_at[i] == -1.0 and _v_omen[i] == kind and _v_n[i] == n:
			_v_at[i] = Game.stage_sec() + _v_delay[i]


func _on_dragon_phase(ph: int, _r2: float) -> void:
	for i in _v_at.size():
		if _v_at[i] == -1.0 and _v_ph[i] > 0 and _v_ph[i] == ph:
			_v_at[i] = Game.stage_sec() + _v_delay[i]


# ─── 가르칠 것 찾기 ───────────────────────────────────────────────────────

func _seen_at(p: Vector2) -> bool:
	var d: Vector2 = p - run.player.global_position
	return absf(d.x) <= VIEW_X and d.y >= -VIEW_UP and d.y <= VIEW_DN


## 가르칠 것의 자리를 찾아 _pos/_r 에 둔다. 없거나 화면 밖이면 false(기다린다).
func _aim(l: Lesson) -> bool:
	var pp: Vector2 = run.player.global_position
	_lean = true
	_r = 30.0
	match l.id:
		&"move":
			_pos = pp + Vector2(0, -18)
			_r = 46.0
			_lean = false
			return true
		&"orb":
			return _aim_orb(pp)
		&"white":
			if not _has_white():
				return false
			return _aim_pullil(pp)
		&"soul":
			return _aim_soul()
		&"ring":
			_pos = ring_c
			_r = ring_r + 26.0
			return true
		&"chest", &"elite", &"midboss":
			return _aim_enemy(l.handle)
		&"box":
			return _aim_pickup(PickupManager.Pk.BOX_GIL, PickupManager.Pk.BOX_NEOK)
		&"money":
			return _aim_pickup(PickupManager.Pk.YEOPJEON, PickupManager.Pk.NEOK)
		&"heal":
			return _aim_pickup(PickupManager.Pk.GONGMUL, -1)
		&"talisman":
			return _aim_pickup(PickupManager.Pk.BYEOKSA, -1)
		&"magnet":
			return _aim_pickup(PickupManager.Pk.CHOHON, -1)
		&"swarm", &"siege":
			_pos = pp + Vector2(0, -12)
			_r = 62.0
			_lean = false
			if l.id == &"swarm" and not _warn.is_empty():
				_pos = _lane_pt(pp)               # 로그·끌림용: 길 위에서 무당과 가장 가까운 점
			return not _warn.is_empty()
		&"spirit", &"danger", &"evolve":
			_pos = pp + Vector2(0, -16)
			_r = 46.0
			_lean = false
			return true
		&"trial":
			var av: RefCounted = run.trials.avatar
			if av == null:
				return false
			_pos = (av.get(&"pos") as Vector2) + Vector2(0, -34)
			_r = 58.0
			return _seen_at(_pos)
		&"dragon":
			return _aim_dragon(pp)
	return false


const ORB_SETTLE_TICKS: int = 36             # 0.6초: 구슬 튀어 오름(0.25초)·처치 연출이 끝난 뒤


func _aim_orb(pp: Vector2) -> bool:
	var pk: PickupManager = run.pickups
	var em: EnemyManager = run.enemies
	var best: float = INF
	for i in pk.alive.size():
		if pk.alive[i] == 0:
			continue
		if Game.game_tick - pk._born[i] < ORB_SETTLE_TICKS:
			continue                          # 막 떨어진 구슬은 튀어 오르는 중이고 쓰러지는 귀신에 가린다
		var p: Vector2 = Vector2(pk.px[i], pk.py[i])
		var d: float = p.distance_squared_to(pp)
		if d < best and d > 0.9 * U * 0.9 * U and _seen_at(p) and not _in_danger(p):      # 막 빨려 드는 것은 금세 사라진다
			if em.query_circle(p, 0.8 * U, _q) > 0:
				d += 16.0 * U * U             # 귀신이 겹친 구슬은 뒤로(빛 안에서 구슬이 보이게)
			if d < best:
				best = d
				_pos = p
	_r = 22.0
	return best < INF


func _aim_pullil(pp: Vector2) -> bool:
	var em: EnemyManager = run.enemies
	var n: int = em.query_circle(pp, 8.0 * U, _q)
	var best: float = INF
	for k in n:
		var i: int = _q[k]
		if (em.flags[i] & EnemyManager.F_PULLIL) == 0 or (em.flags[i] & EnemyManager.F_ELITE_PLUS) != 0:
			continue
		var p: Vector2 = em.pos_of(i)
		var d: float = p.distance_squared_to(pp)
		if d < best and _seen_at(p):
			best = d
			_pos = p + Vector2(0, -14)
	return best < INF


func _aim_soul() -> bool:
	var yt: YeonggaTrain = run.yeongga
	for k in yt.count:
		var p: Vector2 = yt.member_pos(k)
		if _seen_at(p):
			_pos = p + Vector2(0, -10)
			_r = 28.0
			return true
	return false


func _aim_enemy(h: int) -> bool:
	var em: EnemyManager = run.enemies
	var s: int = em.slot_of(h) if h >= 0 else -1
	if s < 0 or not em.is_alive(s):
		return false
	var p: Vector2 = em.pos_of(s)
	if not _seen_at(p):
		return false
	_pos = p + Vector2(0, -20)
	_r = 40.0 if _cur_is_small(em, s) else 54.0
	return true


func _cur_is_small(em: EnemyManager, s: int) -> bool:
	return em.radius[s] < 0.7 * U


func _aim_pickup(a: int, b: int) -> bool:
	var i: int = _find_pickup(a, b)
	if i < 0:
		return false
	if _in_danger(Vector2(run.pickups.s_x[i], run.pickups.s_y[i])):
		return false                      # 자홍 예고 안에 놓인 것을 '주우세요' 라고 하지 않는다 — 지나가면 다시
	_pos = Vector2(run.pickups.s_x[i], run.pickups.s_y[i]) + Vector2(0, -6)
	_r = 28.0
	return true


## 흑룡의 예고 가운데 무당에게 가장 가까운 것: 그 안의 점들 가운데를 비춘다.
func _aim_dragon(pp: Vector2) -> bool:
	var hz: HZ = run.enemies.hazards as HZ
	if hz == null:
		return false
	var best: int = -1
	var bd: float = 5.0 * U
	for i in hz._tg_n:
		if not hz.tg_active(i) or hz.tg_ally[i] == 1:
			continue
		var d: float = hz.tg_dist(i, pp)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		return false
	_tg_left = hz.tg_dur[best] - hz.tg_t[best]
	if _tg_left < 0.7:
		return false                      # 이미 떨어지는 중 — 다음 공격에서
	var sum: Vector2 = Vector2.ZERO
	var n: int = 0
	for gy in range(-3, 4):
		for gx in range(-5, 6):
			var p: Vector2 = pp + Vector2(gx, gy) * U
			if hz.point_in_tg(best, p):
				sum += p
				n += 1
	if n == 0:
		return false
	_pos = sum / float(n)
	_r = 84.0
	_lean = false
	return true


func _has_white() -> bool:
	for i in run.weapons.slot_count():
		var w: WeaponBase = run.weapons.weapon_at(i)
		if w != null and w.is_white():
			return true
	return false


func _text_of(l: Lesson) -> String:
	if l.alt == "":
		return l.text
	match l.id:
		&"white":
			for i in run.weapons.slot_count():
				var w: WeaponBase = run.weapons.weapon_at(i)
				if w != null and w.is_white():
					return l.text if String(w.id).begins_with("wpn_bangul") else l.alt
			return l.alt
		&"midboss":
			# 강철이 상자가 이번에 정말 진화로 이어질 때만 그렇게 말한다(hud.box_evolves 와 같은 규칙)
			return l.text if run.hud.has_method(&"box_evolves") and bool(run.hud.call(&"box_evolves", 2)) else l.alt
	return l.text


# ─── 화면 맞추기(렌더 쪽 — 시뮬은 읽지 않는다) ────────────────────────────

func _light() -> void:
	view.call(&"light_world", 0, _pos, _r)
	view.call(&"light_off", 1)
	view.call(&"arrows_off")
	var pp: Vector2 = run.player.global_position
	match _cur.id:
		&"orb":
			view.call(&"light_screen", 1, &"xp")          # 채울 막대(맨 위)
		&"swarm":
			# 떼의 길: 무당 앞(starts = 무당 기준 출발점)을 dirs 쪽으로 가로지른다. 길을 비추고, 무당에게서 길 반대쪽으로 화살표
			var ds: PackedVector2Array = _warn.get("dirs", PackedVector2Array())
			var ws: PackedFloat32Array = _warn.get("widths", PackedFloat32Array())
			var d: Vector2 = ds[0].normalized() if ds.size() > 0 else Vector2.RIGHT
			var w: float = ws[0] if ws.size() > 0 else 4.0 * U
			var q: Vector2 = _lane_pt(pp)
			view.call(&"light_band", 0, q, d, w * 0.5)
			var away: Vector2 = pp - q
			if away.length() < w * 0.5 + 8.0:
				view.call(&"arrow_from", pp, Vector2(-d.y, d.x), 40.0)
				view.call(&"arrow_from", pp, Vector2(d.y, -d.x), 40.0)
			else:
				view.call(&"arrow_from", pp, away.normalized(), 40.0)
		&"siege":
			var rad: float = float(_warn.get("radius_px", 288.0))
			for a: float in (_warn.get("gaps", PackedFloat32Array()) as PackedFloat32Array):
				view.call(&"arrow_from", pp, Vector2.from_angle(a), 46.0)
			view.call(&"light_gap", pp, _warn.get("gaps", PackedFloat32Array()), rad)
		&"danger":
			view.call(&"arrow_from", pp, _open_dir(pp), 46.0)
		&"evolve":
			view.call(&"light_screen", 1, &"slots")
		&"trial":
			var hud: Node = run.trials.get(&"_hud") as Node
			if hud != null and hud.has_method(&"panel_rect"):
				var rc: Rect2 = hud.call(&"panel_rect")
				if rc.size.x > 8.0 and rc.size.y > 8.0:
					view.call(&"light_rect", 1, rc)


## 귀신이 가장 적은 쪽(여덟 방향).
func _open_dir(pp: Vector2) -> Vector2:
	var em: EnemyManager = run.enemies
	var n: int = em.query_circle(pp, 7.0 * U, _q)
	var best: Vector2 = Vector2.RIGHT
	var bc: float = INF
	for k in 8:
		var d: Vector2 = Vector2.from_angle(TAU * float(k) / 8.0)
		var c: float = 0.0
		for j in n:
			var v: Vector2 = em.pos_of(_q[j]) - pp
			var dot: float = v.normalized().dot(d)
			if dot > 0.5:
				c += dot
		if c < bc:
			bc = c
			best = d
	return best


func _camera(on: bool) -> void:
	var cam: GameCamera = run.camera
	if on:
		if not _lean or cam.focus_w > 0.0:
			return                        # 흑룡 연출이 쓰는 중이면 건드리지 않는다
		cam.focus_pt = _pos
		cam.focus_k = 0.35
		cam.focus_rate = 7.0
		cam.focus_w = 1.0
		_cam_mine = true
	elif _cam_mine:
		_cam_mine = false
		cam.focus_w = 0.0
		cam.focus_k = GameCamera.FOCUS_K
		cam.focus_cap = Vector2.ZERO
		cam.focus_margin = GameCamera.FOCUS_MARGIN_PX
		cam.focus_rate = GameCamera.FOCUS_RATE


var _cam_mine: bool = false


func _presenter() -> Node:
	return run.spawn.get("presenter") as Node if run.spawn != null else null


## 수업이 대신 말할 위 글 칸의 글을 거둔다(화면 글만 — 시뮬과 무관).
func _drop_slot(id: StringName) -> void:
	var key: String = String(DROP_SLOT.get(id, ""))
	var pr: Node = _presenter()
	if key == "" or pr == null or not is_inside_tree():
		return
	if pr.has_method(&"drop_msg"):
		pr.call(&"drop_msg", key)
	if id == &"ring" and pr.get(&"_guide") is Dictionary:
		pr.set(&"_guide", {})              # 0:46 점선 원: 수업의 금빛 원과 둘이 되지 않게


# ─── 흰 길 해 보기 ────────────────────────────────────────────────────────

## 강한 귀신·강철이가 없고 둘레를 비울 수 있을 때만.
func _ring_room() -> bool:
	var em: EnemyManager = run.enemies
	if em.free_count < 8:
		return false
	for k in em.active_count:
		var i: int = em.active[k]
		if (em.flags[i] & EnemyManager.F_ELITE_PLUS) != 0 and (em.flags[i] & EnemyManager.F_DYING) == 0:
			return false
	return true


func _ring_begin() -> void:
	var em: EnemyManager = run.enemies
	_stage_hold(true)
	_ring_on = true
	_ring_hit = 0
	_ring_helped = false
	_steps_on = 0
	# 다른 귀신은 무대 밖으로(끝나면 다시 온다)
	_norec.clear()
	for k in em.active_count:
		var i: int = em.active[k]
		if (em.flags[i] & (EnemyManager.F_NO_RECYCLE | EnemyManager.F_DYING | EnemyManager.F_NONHOSTILE)) == 0:
			_norec.append(em.handle_of(i))
	var sec: float = _rf("give_up_sec", 45.0) + 4.0
	em.flee_all(sec, _rf("clear_speed_u", 6.0) * U, _rf("clear_r_u", 9.0) * U)
	# 무당이 보던 쪽(좌우)으로 — 원이 화면 위아래로 잘리지 않게 가로로만 둔다
	var pp: Vector2 = run.player.global_position
	var side: float = -1.0 if run.player.last_move_dir.x < 0.0 else 1.0
	ring_r = _rf("guide_r_u", 2.2) * U
	ring_c = pp + Vector2(side * _rf("dist_u", 3.6) * U, 0.0)
	_ghosts.clear()
	_ghost_contact.clear()
	var n: int = int(_rf("count", 4.0))
	for k in n:
		var a: float = TAU * float(k) / float(n) + 0.4
		var p: Vector2 = ring_c + Vector2.from_angle(a) * _rf("cluster_r_u", 0.62) * U
		var h: int = em.spawn(StringName(_rs("species")), p, {"no_variant": true, "no_recycle": true, "intro_s": 0.35})
		var s: int = em.slot_of(h) if h >= 0 else -1
		if s < 0:
			continue
		_ghosts.append(h)
		_ghost_contact.append(em.contact[s])
		em.enter_pullil_now(s)
		# 가만히 서서 기다린다: 닿아도 아프지 않고, 무기에는 풀리지 않고(감싸야만 풀린다), 자동 조준도 끌지 않는다
		em.set_stat(s, &"smult", 0.0)
		em.set_stat(s, &"contact", 0.0)
		em.set_flag(s, EnemyManager.F_INVULN | EnemyManager.F_AUTO_TARGET_EXEMPT, true)
	# 처음이라 넉넉하게: 흰 길이 오래 남고 매듭이 넓게 잡힌다
	_saved_knot = run.ring.auto_knot
	run.ring.auto_knot = true
	_saved_trail = Game.stat(&"stat_gilbe", 4.0)
	_set_trail = maxf(_saved_trail, _rf("trail_sec", 6.5))
	Game.stats[&"stat_gilbe"] = _set_trail
	_pos = ring_c
	_r = ring_r + 26.0
	_lean = true
	marks.call(&"ring_on", ring_c, ring_r)


## 흰 테두리가 풀려 사라지지 않게 시간을 채우고, 어쩌다 가까이 온 귀신은 다시 물린다.
func _ring_keep() -> void:
	var em: EnemyManager = run.enemies
	for h: int in _ghosts:
		var s: int = em.slot_of(h)
		if s >= 0 and em.is_alive(s):
			em.set_stat(s, &"pullil_t", 6.0)


func _ring_step() -> void:
	_ring_keep()
	var v: Vector2 = run.player.global_position - ring_c
	var d: float = v.length()
	if d > 0.8 * U and d < 5.0 * U:
		_steps_on |= 1 << (int(floorf(fposmod(v.angle(), TAU) / TAU * float(STEPS))) % STEPS)
	marks.set(&"steps", _steps_on)
	if _ring_hit > 0:
		_do_end(true, false)
		return
	var left: int = 0
	for h: int in _ghosts:
		var s: int = run.enemies.slot_of(h)
		if s >= 0 and run.enemies.is_alive(s):
			left += 1
	if left == 0:
		_do_end(false, false)             # 둘러쌀 귀신이 사라졌다(있을 수 없는 일이지만 갇히지 않게)
		return
	if not _ring_helped and _do_t >= _rf("hint_sec", 25.0):
		_ring_helped = true
		_steps_on = 0
		marks.call(&"ring_strong")
		view.call(&"prompt", _rs("help_title_ko"), _rs("help_text_ko"), true)
		if _log:
			print("[lesson] ring hint t=%.1f" % _do_t)
	elif _do_t >= _rf("give_up_sec", 45.0):
		_do_end(false, false)


func _ring_restore() -> void:
	if not _ring_on:
		return
	_ring_on = false
	if run == null or not is_instance_valid(run):
		return
	run.ring.auto_knot = _saved_knot
	if is_equal_approx(Game.stat(&"stat_gilbe", 4.0), _set_trail):
		Game.stats[&"stat_gilbe"] = _saved_trail
	var em: EnemyManager = run.enemies
	if em == null or not is_instance_valid(em):
		return
	for k in _ghosts.size():
		var s: int = em.slot_of(_ghosts[k])
		if s < 0 or not em.is_alive(s):
			continue
		# 남은 귀신은 보통 귀신으로(흰 테두리는 몇 초 더 — 흰 무기로도 풀 수 있게)
		em.set_stat(s, &"smult", 1.0)
		em.set_stat(s, &"contact", _ghost_contact[k])
		em.set_flag(s, EnemyManager.F_INVULN | EnemyManager.F_AUTO_TARGET_EXEMPT | EnemyManager.F_NO_RECYCLE, false)
	_ghosts.clear()
	# 물러나 있던 귀신의 '달아남'을 끝낸다. flee_all 은 모두에게 재배치 끔을 거므로, 원래 끔이 아니던 것(그사이 나온 귀신 포함)은 되돌린다
	for k in em.active_count:
		var i: int = em.active[k]
		if (em.flags[i] & EnemyManager.F_NO_RECYCLE) == 0:
			_norec.append(em.handle_of(i))
	em.flee_all(0.1, 1.0, 1.0)
	for h: int in _norec:
		var s2: int = em.slot_of(h)
		if s2 >= 0:
			em.set_flag(s2, EnemyManager.F_NO_RECYCLE, false)
	_norec.clear()


# ─── 본 것 · 기록 ─────────────────────────────────────────────────────────

func _mark_seen(l: Lesson) -> void:
	if not _save_ok:
		return
	Save.set_value("ui.hints_seen.lesson_" + String(l.id), true)
	for old: String in (OLD_HINTS.get(String(l.id), []) as Array):
		Save.set_value("ui.hints_seen." + old, true)
	UiSettings.persist()


## 귀신 떼 길(경고 starts = 무당 기준 출발점, dirs = 나아가는 쪽)에서 p 와 가장 가까운 점
func _lane_pt(p: Vector2) -> Vector2:
	var ds: PackedVector2Array = _warn.get("dirs", PackedVector2Array())
	var ss: PackedVector2Array = _warn.get("starts", PackedVector2Array())
	var d: Vector2 = ds[0].normalized() if ds.size() > 0 else Vector2.RIGHT
	var s0: Vector2 = run.player.global_position + (ss[0] if ss.size() > 0 else Vector2.ZERO)    # 떼는 나올 때의 무당 기준
	return s0 + d * (p - s0).dot(d)


func _note(l: Lesson, state: StringName) -> void:
	Events.lesson_changed.emit(l.id, state)
	if not _log:
		return
	var lane: Node = run.hud.get_parent().get_node_or_null(^"StoryLane")
	var talk: int = 1 if lane != null and float(lane.call(&"speaking_left")) > 0.0 and bool(lane.call(&"is_showing")) else 0
	var pp: Vector2 = run.player.global_position
	var card: bool = l.id == &"card"
	print("[lesson] id=%s state=%s stage=%.2f fight=%.2f tick=%d at=(%.1f,%.1f)u hold=%d lane=%d cards=%d trial=%d dragon=%d" % [l.id, state,
		Game.stage_sec(), Game.time_sec(), Game.game_tick, 0.0 if card else (_pos.x - pp.x) / U, 0.0 if card else (_pos.y - pp.y) / U,
		1 if Game.has_stage_hold(&"lesson") else 0, talk, 1 if run.levelup.visible else 0, run.trials.ph, 1 if _cine else 0])
