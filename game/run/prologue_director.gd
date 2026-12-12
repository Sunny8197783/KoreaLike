extends RefCounted
## 프롤로그(콜드 오픈) 재생 규칙 + 런 화면 먹색 밝아짐. 소유: N(재설계 M5). 연출 전용 — 시뮬·저장 구조와 무관.
## 쓰는 곳: scenes/main.gd(첫 실전 앞), ui/title.gd(길잡이 › 이야기 다시 보기).
## 규칙(docs/redesign/03 §2 0:00–0:08, M5 N):
##   --no-cold-open 이면 안 함 · --cold-open-test 면 늘 함(자동 테스트여도) ·
##   자동 테스트(--autotest)·연습 굿판이면 안 함 · 그 밖에는 실전을 한 번도 안 한 프로필(Save.runs_done()==0)일 때만.
##   --cold-open-rule: 자동 테스트여도 위 규칙(runs_done==0)을 그대로 쓴다(첫 실전/다음 실전 검사용).
##   새 저장: 타이틀 → '굿판 열기' → 콜드 오픈 → 첫 실전(M5-88 이야기 먼저, 연습 굿판은 선택). 새 저장 키 없음(D11).
## class_name 을 쓰지 않는다(헤드리스 첫 실행에서 전역 이름이 아직 색인되지 않음) — preload 로 부른다.

const COLD_OPEN := preload("res://ui/intro/cold_open.gd")


## 콜드 오픈이 도는 동안 런이 쓸 그림을 미리 데운다(재설계 M5 반복 2 S — 끝난 뒤 먹색 화면 줄이기).
## 재 보니 런 생성 시간의 절반 넘게가 적 27종·영가 3체의 그림 읽기(600여 장)와 아틀라스 합치기였다.
## 주 스레드에서 프레임마다 BUDGET_USEC 만큼만 한다 — 스레드 읽기(load_threaded_request)는 헤드리스 렌더러에서
## 텍스처가 아직 안 선 채 get_image 가 불려 오류가 났다. 7초(420프레임)면 나눠 읽어도 넉넉하다.
## 캐시(AssetCache)만 채운다 — 건너뛰기로 중간에 끊겨도 남은 몫은 예전처럼 런이 만든다. 시뮬·난수와 무관.
class Warm extends Node:
	const ANIMS: PackedStringArray = ["move", "walk", "glide", "float", "idle"]      # enemy_manager._species 와 같은 목록(캐시 열쇠)
	const PLAYER_ANIMS: Array[PackedStringArray] = [["idle", "walk"], ["walk", "idle"], ["hurt"], ["death"]]
	const OTHER_ANIMS: PackedStringArray = ["idle", "walk", "hurt", "death", "cheondo", "daesin_matgi"]
	const DIRS4: PackedStringArray = ["south", "east", "north", "west"]
	const BUDGET_USEC: int = 3000          # 한 프레임에 쓰는 시간(넘으면 다음 프레임). 한 칸(그림 한 장·아틀라스 한 장)은 못 쪼갠다

	var _ids: Array[String] = []           # 차례(큰 시트 = 보스·정예 먼저: 첫 장면이 어두울 때)
	var _kind: PackedByteArray = PackedByteArray()      # 0 적 · 1 무당 · 2 영가(합치지 않고 읽기만)
	var _paths: Array[PackedStringArray] = []
	var _i: int = 0
	var _k: int = 0
	var _files: int = 0
	var _t0: int = 0
	var _busy_usec: int = 0
	var _worst_usec: int = 0
	var _worst_id: String = ""
	var _over16: int = 0                   # 한 칸이 16ms 를 넘은 수(검사 로그)
	var done: bool = false

	func _init() -> void:
		name = "PrologueWarm"
		process_mode = Node.PROCESS_MODE_ALWAYS

	## char_id: 이번 판 무당
	func start(char_id: StringName) -> void:
		_t0 = Time.get_ticks_usec()
		var seen: Dictionary = {}
		for k in range(EnemyManager.PRELOAD_SPECIES.size() - 1, -1, -1):
			var sid: String = String(EnemyManager.PRELOAD_SPECIES[k])
			_push(String(EnemyManager.SPRITE_ALIAS.get(sid, sid)), 0, seen)
		_push(String(char_id), 1, seen)
		for bid: String in YeonggaTrain.BODY_IDS:
			_push(bid, 2, seen)

	func _push(id: String, kind: int, seen: Dictionary) -> void:
		if seen.has(id):
			return
		seen[id] = true
		var ps: PackedStringArray = PackedStringArray()
		var ents: Dictionary = SpriteLib.manifest().get("entities", {})
		var en: Variant = ents.get(id, {})
		var table: Dictionary = (en as Dictionary).get("anims", {}) if en is Dictionary else {}
		for a: String in (ANIMS if kind == 0 else OTHER_ANIMS):
			var dt: Variant = table.get(a, null)
			if not dt is Dictionary:
				continue
			for d: String in DIRS4:
				for k in int((dt as Dictionary).get(d, 0)):
					ps.append("%s/%s/%s_%s_%d.png" % [SpriteLib.SPRITE_ROOT, id, a, d, k])
			if kind == 0 and not ps.is_empty():
				break                          # 적은 목록에서 프레임이 있는 첫 애니만 쓴다
		_ids.append(id)
		_kind.append(kind)
		_paths.append(ps)

	func _process(_delta: float) -> void:
		if done:
			return
		var t: int = Time.get_ticks_usec()
		var last: int = t
		while _i < _ids.size():
			var id: String = _ids[_i]
			if _k < _paths[_i].size():
				SpriteLib.tex(_paths[_i][_k])
				_k += 1
				_files += 1
			else:
				if _kind[_i] == 0:
					SpriteLib.anim_atlas(id, ANIMS, 48)
				elif _kind[_i] == 1:
					for pa: PackedStringArray in PLAYER_ANIMS:
						SpriteLib.anim_atlas(id, pa, 48)
				_i += 1
				_k = 0
			var now: int = Time.get_ticks_usec()
			if now - last > 16000:
				_over16 += 1
			if now - last > _worst_usec:
				_worst_usec = now - last
				_worst_id = id
			last = now
			if now - t >= BUDGET_USEC:
				break
		_busy_usec += last - t
		if _i >= _ids.size():
			done = true
			if Game.autotest or DebugTools.args.has("cold-open-log"):
				print("[cold_open] warm n=%d files=%d wall_ms=%.0f main_ms=%.0f worst_step_ms=%.1f(%s) over16=%d" % [_ids.size(), _files,
					float(last - _t0) * 0.001, float(_busy_usec) * 0.001, float(_worst_usec) * 0.001, _worst_id, _over16])

	func stop() -> void:
		if not done and (Game.autotest or DebugTools.args.has("cold-open-log")):
			print("[cold_open] warm cut %d/%d files=%d" % [_i, _ids.size(), _files])
		done = true


## 이번 실전 앞에 콜드 오픈을 틀까.
static func should_play() -> bool:
	var a: Dictionary = DebugTools.args
	if a.has("no-cold-open"):
		return false
	if a.has("cold-open-test"):
		return true
	if Game.tutorial_mode:
		return false
	if Game.autotest and not a.has("cold-open-rule"):
		return false
	return Save.runs_done() == 0


## 콜드 오픈 노드(Control, 화면 가득). finished(skipped) 신호. 부르는 쪽이 트리에 넣고 open() 한다.
static func make_cold_open() -> Control:
	return COLD_OPEN.new() as Control


## 콜드 오픈 동안 도는 데우기 노드(위 Warm). 부르는 쪽이 트리에 넣고 start() 한다.
static func make_warm() -> Node:
	return Warm.new()


## 런 화면을 먹색에서 밝힌다(콜드 오픈 바로 뒤 — 런 생성 끊김을 가린다). 입력은 막지 않는다.
static func fade_in(host: Node, sec: float) -> void:
	if host == null or sec <= 0.0:
		return
	var cl: CanvasLayer = CanvasLayer.new()
	cl.name = "PrologueFade"
	cl.layer = 120
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	var r: ColorRect = ColorRect.new()
	r.color = UiKit.MEOK
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(r)
	host.add_child(cl)
	var tw: Tween = cl.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(0.05)
	tw.tween_property(r, "color:a", 0.0, sec)
	tw.tween_callback(cl.queue_free)
