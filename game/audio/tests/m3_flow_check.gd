extends Node
## M3 K 음악·분위기 흐름 검사(런 씬 없이 Game/Beat 틱을 직접 돌린다). 소유: audio.
##   godot --headless --path game --fixed-fps 60 res://audio/tests/m3_flow_check.tscn -- --audio-log
## 단계: 런 시작 → 막 경계마다 tier·스팅어 → 막 안 층 → 전조 사건(omen roar_far / omen_shadow_pass / scorch)
##   → 9:30 긴장(flee_all: 저역 통과·음악 감쇠·심장박) → 9:45 clear → 10:00 정적 → mus_boss 큐 → boss_phase 2·3 → 끝.
## 출력: [m3-flow] PASS/FAIL 줄과 마지막 요약. 시각은 waves_stage1(boss_time_sec·geori)에서 읽는다.

var _fails: int = 0
var _step: int = 0
var _wait: int = 0
var _boss_t: float = 600.0
var _hb0: int = 0


func _ready() -> void:
	Game.reset_run(&"char_mansin")
	Game.begin_run()
	_boss_t = Data.num("waves_stage1", "boss_time_sec", 600.0)
	_say("start boss_t=%.0f tiers=%d flow=%s" % [_boss_t, Audio.music.tier_count(), Audio.music._flow_ok])


func _physics_process(_dt: float) -> void:
	Game.advance_tick()
	if _wait > 0:
		_wait -= 1
		return
	var md: Node = Audio.music
	match _step:
		0:
			_check(Audio.music._tier_id != "", "run start tier=%s" % Audio.music._tier_id)
			_next(30)
		1:
			# 막 경계마다 다른 tier 로 넘어가는지(같은 tier 가 이어지면 건너뜀)
			var seen: PackedStringArray = PackedStringArray([Audio.music._tier_id])
			for g: Variant in Beat.geori_list:
				var st: Variant = (g as Dictionary).get("start_sec", null)
				if st == null or float(st) <= 0.0 or float(st) >= _boss_t:
					continue
				_jump_to(float(st) - 0.5)
				for k in 60:
					Game.advance_tick()
					Audio.music.update(Audio.now(), 1.0 / 60.0)
				var tid: String = Audio.music._tier_id
				if seen[seen.size() - 1] != tid:
					seen.append(tid)
			_check(seen.size() >= 3, "act tiers %s" % " -> ".join(seen))
			_next(10)
		2:
			# 막 안 층: 막 끝 무렵이면 최소 음량 층이 하나 이상
			var n: int = 0
			for i in Audio.music.NS:
				if Audio.music._act_floor[i] > -79.0:
					n += 1
			_check(n >= 1, "act layers at %s: %d stems floor" % [K.fmt_time(Game.time_sec()), n])
			_jump_to(_boss_t - 200.0)
			Events.wave_event.emit(&"omen", {"kind": &"roar_far"})
			_next(30)
		3:
			_check(Audio.music._duck_cur < -1.0, "roar_far duck now %.1fdB" % Audio.music._duck_cur)
			Events.wave_event.emit(&"omen_shadow_pass", {})
			Events.wave_event.emit(&"scorch", {})
			_next(20)
		4:
			_check(Audio.ambience._fire_t0 >= 0.0, "scorch -> fire bed started at %.1f" % Audio.ambience._fire_t0)
			_check(Audio.ambience.st_gusts >= 1, "shadow_pass -> gust %d" % Audio.ambience.st_gusts)
			Events.wave_event.emit(&"omen", {"kind": &"roar_far"})   # 바로 다시 → dedupe
			_jump_to(_boss_t - 30.0)
			Events.wave_event.emit(&"omen", {"kind": &"flee_all"})
			_hb0 = Audio.music._hb_count
			_next(60 * 4)
		5:
			_check(Audio.music.flow_state() == 1, "tension state=%d" % Audio.music.flow_state())
			_check(Audio.music._lpf_cur < 1000.0, "lpf swept to %.0fHz" % Audio.music._lpf_cur)
			_check(Audio.music._tension_db < -3.0, "music tension db %.1f" % Audio.music._tension_db)
			_check(Audio.music._hb_count - _hb0 >= 3, "heartbeats %d in 4s" % (Audio.music._hb_count - _hb0))
			var mu: int = AudioServer.get_bus_index(&"Music")
			var lpf_on: bool = Audio.music._lpf_idx >= 0 and AudioServer.is_bus_effect_enabled(mu, Audio.music._lpf_idx)
			_check(lpf_on, "music bus tension_lpf enabled idx=%d (effects=%d)" % [Audio.music._lpf_idx, AudioServer.get_bus_effect_count(mu)])
			_check(Audio.ambience._layer_tgt[0] > -20.0, "wind up %.1fdB" % Audio.ambience._layer_tgt[0])
			Events.wave_event.emit(&"screen_clear", {})
			_next(60 * 5)
		6:
			_check(Audio.music.flow_state() == 2, "clear -> stage 2 state=%d" % Audio.music.flow_state())
			_check(Audio.music._tension_db < -15.0, "music almost gone %.1fdB lpf=%.0fHz" % [Audio.music._tension_db, Audio.music._lpf_cur])
			_jump_to(_boss_t)
			Audio.stop_music()
			_next(30)
		7:
			_check(Audio.music.is_boss_silence(), "silence mode")
			var hb: int = Audio.music._hb_count
			for k in 120:
				Game.advance_tick()
			_check(Audio.music._hb_count == hb, "heartbeat stopped in silence")
			Events.music_cue.emit(&"mus_boss")
			_next(10)
		8:
			_check(Audio.music.is_boss_music(), "boss music tier=%s" % Audio.music._tier_id)
			_check(Audio.music._tier_id == String(Data.get_value("audio_jangdan", "stage_flow.boss_music.tier", "")), "boss tier from data")
			_check(Audio.music._lpf_cur >= 19999.0, "lpf open in boss %.0f" % Audio.music._lpf_cur)
			Audio.music.boss_phase(2)
			_next(5)
		9:
			Audio.music.boss_phase(3)
			_next(5)
		10:
			var all_on: bool = true
			for s: int in Audio.music.BAND:
				if Audio.music._act_floor[s] < -6.0:
					all_on = false
			_check(all_on, "boss_phase(3) all band layers >= -6dB")
			var bdb: float = Audio.ambience._flow_bed_db()
			_check(bdb <= -6.0, "boss fight insect bed lowered %.1fdB" % bdb)
			_say("done fails=%d" % _fails)
			print("[m3-flow] %s" % ("ALL PASS" if _fails == 0 else "FAILED %d" % _fails))
			Game.quit_game(0 if _fails == 0 else 1)
			_step = 99
	if md == null:
		pass


func _next(frames: int) -> void:
	_step += 1
	_wait = frames


func _jump_to(sec: float) -> void:
	var tk: int = int(sec * K.TICK_HZ)
	var d: int = tk - Game.game_tick
	Game.game_tick = tk
	Game.beat_tick += d


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("[m3-flow] %s %s %s" % [K.fmt_time(Game.time_sec()), "PASS" if ok else "FAIL", what])


func _say(s: String) -> void:
	print("[m3-flow] %s %s" % [K.fmt_time(Game.time_sec()), s])
