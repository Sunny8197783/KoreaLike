extends Node
## --lesson-shots=<폴더>: 수업마다 화면을 그림으로 남긴다(자동 시험 전용, 숨은 바탕화면에서). 소유: L.
##   멈춤 동안은 싸움 시계가 서 있어 tests/vis_probe.gd 의 시각 지정으로는 찍을 수 없다.

var dir: String = ""
var _n: int = 0
var _id: String = ""
var _do_left: int = 0
var _t: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(dir)
	Events.lesson_changed.connect(_on_lesson)


func _on_lesson(id: StringName, st: StringName) -> void:
	match st:
		&"start":
			_n += 1
			_id = "%02d_%s" % [_n, id]
			_later("0lead", 0.2)
		&"show":
			_later("1show", 0.75)
		&"do":
			_do_left = 8
			_t = 0.6
		&"end":
			_do_left = 0
			_later("3end", 0.5)


func _later(tag: String, sec: float) -> void:
	var name_s: String = _id + "_" + tag
	await get_tree().create_timer(sec, true, false, true).timeout
	_save(name_s)


func _process(delta: float) -> void:
	if _do_left <= 0:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 1.0
		_save("%s_2do%d" % [_id, 9 - _do_left])
		_do_left -= 1


func _save(name_s: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
		img.save_png(dir.path_join(name_s + ".png"))
