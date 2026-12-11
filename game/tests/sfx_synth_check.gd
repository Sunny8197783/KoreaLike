extends Node
## 재설계 M2/M4 합성 SFX(tools/synth_sfx.py) 등록 검사 — 헤드리스. 소유: audio(재설계 M2 H).
## 실행: godot --headless --path game res://tests/sfx_synth_check.tscn   (오토로드 Audio·Data 가 필요해 씬으로 실행)
## 검사: 각 id 가 SfxBank 에서 대체(fallback) 없이 자기 파일로 풀리는가 · 테이크 수 · 길이(초) · 디코드 피크(dBFS) ·
##       버스·동시 상한·보이스 서열. 실패가 있으면 종료 코드 1.

const SfxBankScript = preload("res://audio/sfx_bank.gd")

## id → [최소 길이, 최대 길이, 테이크 수]
const EXPECT: Dictionary = {
	&"sfx_kill_tick": [0.04, 0.07, 3],
	&"sfx_mass_kill": [0.45, 0.55, 2],
	&"sfx_levelup_burst": [0.55, 0.65, 1],
	&"sfx_evolve_burst": [1.1, 1.3, 1],
	&"sfx_talisman_blast": [0.75, 0.85, 1],
	&"sfx_vacuum": [0.95, 1.05, 1],
	&"sfx_heartbeat": [0.85, 0.95, 1],
	&"sfx_dragon_roar_far": [2.4, 2.6, 1],
	&"sfx_dragon_roar": [2.1, 2.3, 2],
	&"sfx_dragon_breath_charge": [0.95, 1.05, 1],
	&"sfx_dragon_breath": [1.1, 1.3, 2],
	&"sfx_dragon_thunder": [1.4, 1.6, 2],
	&"sfx_dragon_death": [2.9, 3.1, 1],
	&"sfx_ascend": [2.9, 3.1, 1],
	# 재설계 M4 N(흑룡 연출, canon redesign_m4_dragon): 비늘 스침·깊은 쿵·마디 팡·돌진·여의주·꼬리 내려침
	&"sfx_dragon_scales": [0.9, 1.0, 2],
	&"sfx_dragon_thud": [1.35, 1.45, 1],
	&"sfx_dragon_seg_pop": [0.45, 0.55, 3],
	&"sfx_dragon_dash": [0.85, 0.95, 2],
	&"sfx_dragon_orb": [0.75, 0.85, 1],
	&"sfx_dragon_slam": [0.85, 0.95, 2],
}

var _fails: int = 0


func _check(name: String, ok: bool, detail: String = "") -> void:
	if not ok:
		_fails += 1
	print("[sfx_check] %s %s %s" % ["PASS" if ok else "FAIL", name, detail])


func _ready() -> void:
	await get_tree().process_frame
	var bank: SfxBankScript = Audio.bank
	_check("bank loaded", bank != null)
	if bank == null:
		get_tree().quit(1)
		return
	for id: StringName in EXPECT:
		var want: Array = EXPECT[id]
		var d: int = bank.resolve(id)
		var own: bool = d >= 0 and bank.names[d] == id
		if not own:
			_check(String(id), false, "resolve=%d (fallback or missing)" % d)
			continue
		var tk: Array = bank.takes[d]
		var lens: PackedStringArray = PackedStringArray()
		var peaks: PackedStringArray = PackedStringArray()
		var ok: bool = tk.size() == int(want[2])
		for s: Variant in tk:
			var st: AudioStream = s as AudioStream
			var l: float = st.get_length()
			ok = ok and l >= float(want[0]) and l <= float(want[1])
			lens.append("%.3f" % l)
			var pk: float = _peak_db(st)
			ok = ok and pk <= -1.0 and pk >= -14.0
			peaks.append("%.1f" % pk)
		_check(String(id), ok, "takes=%d len=[%s]s peak=[%s]dBFS bus=%s cap=%d prio=%d gap=%.3f" % [
			tk.size(), ", ".join(lens), ", ".join(peaks), bank.bus[d], bank.cap[d], bank.prio[d], bank.min_gap[d]])
	print("[sfx_check] %s (%d fail)" % ["ALL PASS" if _fails == 0 else "FAILED", _fails])
	get_tree().quit(1 if _fails > 0 else 0)


## 스트림을 직접 디코드해 샘플 피크(dBFS). 재생 없이 playback.mix_audio 로 읽는다(헤드리스 Dummy 드라이버에서도 동작).
func _peak_db(s: AudioStream) -> float:
	var pb: AudioStreamPlayback = s.instantiate_playback()
	if pb == null:
		return 0.0
	pb.start(0.0)
	var rate: float = AudioServer.get_mix_rate()
	var buf: PackedVector2Array = pb.mix_audio(1.0, int(ceilf(s.get_length() * rate)) + 64)
	var m: float = 0.0
	for v: Vector2 in buf:
		m = maxf(m, maxf(absf(v.x), absf(v.y)))
	return linear_to_db(maxf(m, 1e-6))
