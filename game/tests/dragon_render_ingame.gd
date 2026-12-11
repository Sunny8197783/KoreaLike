extends Node
## 흑룡 렌더러 실제 판 확인(재설계 M4 묶음 M, 시험 전용). 소유: M.
## run.gd 를 고치지 않고, 통합 요청(m4_requests_M.txt 1번: World 의 마지막 자식으로 vfx/dragon_renderer.gd)과 같은 자리에
## 렌더러를 붙여 실제 L 시뮬(Bigs/Dragon)·N 연출과 함께 돌린다. 통합이 run.gd 에 넣은 뒤에는 이 장면이 필요 없다
## (이미 붙어 있으면 다시 붙이지 않는다 — 그룹 &"dragon_renderer" 확인).
## 실행(헤드리스 — 오류·성능 로그):
##   godot --headless --path game --fixed-fps 60 res://tests/dragon_render_ingame.tscn -- --autotest --seed=3 --bot-pick=pair
##     --speed=10 --start-sec=590 --waves-boss-resolve=haewon --waves-boss-resolve-after=40 --quit-at=660 --profile=m4_ingame
## 실행(창 — BgWindow 가 화면 밖·무포커스·무음으로 둔다): 위에서 --headless 를 빼고 --probe-shots=603,612,630,641,644 를 붙이면
##   그 판 시각(초)마다 captures/m4_render/ingame_<초>.png(640×360 ×2)를 남긴다.

const RENDERER := preload("res://vfx/dragon_renderer.gd")
const MAIN := preload("res://scenes/main.tscn")

var _attached: bool = false
var _shots: PackedFloat32Array = PackedFloat32Array()
var _shot_i: int = 0
var _busy: bool = false
var _out: String = ""
var _pf_next: float = -1.0
var _pf_last: Vector3 = Vector3.ZERO


func _ready() -> void:
	var a: String = DebugTools.arg("probe-shots")
	if a != "":
		for p: String in a.split(","):
			_shots.append(float(p))
	_out = ProjectSettings.globalize_path("res://captures/m4_render")
	DirAccess.make_dir_recursive_absolute(_out)
	add_child(MAIN.instantiate())


func _process(_delta: float) -> void:
	if not _attached:
		_try_attach()
	_perf_tick()
	if _busy or _shot_i >= _shots.size() or DisplayServer.get_name() == "headless":
		return
	if Game.enemies != null and is_instance_valid(Game.enemies) and Game.time_sec() >= _shots[_shot_i]:
		_shot(_shots[_shot_i])
		_shot_i += 1


## 렌더러 평균·최대 ms(용이 보인 프레임만)를 판 시각 10초마다 찍는다(반복 2) — 판이 다른 이유로 비정상 종료돼
## 렌더러의 "(end)" 줄이 안 나와도 수치가 남게. 용이 사라지면 렌더러가 누적을 비우므로 마지막 값을 한 번 더 찍는다.
func _perf_tick() -> void:
	if Game.enemies == null or not is_instance_valid(Game.enemies):
		return
	var t: float = Game.time_sec()
	if t < _pf_next:
		return
	_pf_next = t + 10.0
	var r: Node = get_tree().get_first_node_in_group(&"dragon_renderer")
	if r == null:
		return
	var st: Vector3 = r.call(&"perf_stats")
	if st.z > 0.0:
		print("[dragon_probe] t=%.0f render avg=%.3fms max=%.3fms frames=%d" % [t, st.x, st.y, int(st.z)])
	elif _pf_last.z > 0.0:
		print("[dragon_probe] t=%.0f render final avg=%.3fms max=%.3fms frames=%d" % [t, _pf_last.x, _pf_last.y, int(_pf_last.z)])
	_pf_last = st


func _try_attach() -> void:
	if Game.enemies == null or not is_instance_valid(Game.enemies) or not Game.enemies.is_inside_tree():
		return
	_attached = true
	if get_tree().get_first_node_in_group(&"dragon_renderer") != null:
		print("[dragon_probe] renderer already in run — not attaching")
		return
	var world: Node = Game.enemies.get_parent()
	var r: Node = RENDERER.new() as Node
	r.name = "DragonRenderer"
	world.add_child(r)
	print("[dragon_probe] renderer attached under %s" % world.get_path())


func _shot(sec: float) -> void:
	_busy = true
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var path: String = _out.path_join("ingame_%03d.png" % int(sec))
	img.save_png(path)
	var r: Node = get_tree().get_first_node_in_group(&"dragon_renderer")
	var ms: float = float(r.get(&"stat_last_ms")) if r != null else -1.0
	print("[dragon_probe] shot t=%.1f %s render=%.3fms" % [Game.time_sec(), path.get_file(), ms])
	_busy = false
