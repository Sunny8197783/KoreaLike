class_name PlayerHit
extends Node
## 플레이어 피격 파이프라인. 소유: combat.
## 순서(combat_core.player.hit_order): iframe → dodge(접촉만) → substitute(영가 대신 맞기) → hosinbu_shield → armor
## 현재 구현: iframe + substitute(영가) + armor(신복) + 사망. dodge·호신부는 TODO(combat).

## 하트 1칸 = 정기 20점(기본 정기 100 = 하트 5칸). 화면의 하트 수 = ceil(hp / HEART).
const HEART: float = 20.0

## 하트는 늘 5칸(기획 2026-12 "플레이어의 hp는 다섯 개"). 신당 강화·점지로 정기 최대값이 100 을 넘어도 하트는 늘지 않는다.
const HEARTS_MAX: int = 5

static func hearts() -> int:
	return clampi(int(ceilf(Game.hp / HEART - 0.001)), 0, HEARTS_MAX)

static func hearts_max() -> int:
	return HEARTS_MAX

var iframe_left: float = 0.0
var _iframe_hit: float = 0.4
var _blink_period: float = 0.067
var _t: float = 0.0
## 쓰러질 피해를 가로채는 곳(신령의 시험, 재설계 M6): (source) -> 남길 체력. 0 이하면 가로채지 않는다. 시험 무대가 열려 있는 동안만 걸린다.
var down_guard: Callable = Callable()


func _ready() -> void:
	_iframe_hit = Data.num("combat_core", "player.iframe_hit", 0.4)
	_blink_period = Data.num("combat_core", "player.blink_period", 0.067)


func sim_step(dt: float) -> void:
	_t += dt
	if iframe_left > 0.0:
		iframe_left -= dt


func take_hit(amount: float, source: StringName) -> void:
	if Game.debug_invuln or iframe_left > 0.0 or not Game.run_active:
		return
	# 하트 규칙(기획 2026-12): 무엇에 맞든 한 번에 하트 1칸(HEART 점). 피해량·방어(신복)는 보지 않는다.
	if amount <= 0.0:
		return
	var dmg: float = HEART
	var left: float = maxf(0.0, minf(Game.hp, HEART * float(HEARTS_MAX)) - dmg)
	iframe_left = _iframe_hit
	if left <= 0.0 and down_guard.is_valid():
		left = maxf(0.0, float(down_guard.call(source)))   # 시험에서 쓰러짐 = 그 시험만 진다(무적 시간도 받는 쪽이 늘린다)
	Game.hp = left
	Events.player_damaged.emit(dmg, source, Game.hp, Game.hp_max)
	if Game.hp <= 0.0:
		Events.player_died.emit()


func heal(amount: float) -> void:
	Game.hp = minf(Game.hp_max, Game.hp + amount)
	Events.player_healed.emit(amount, Game.hp, Game.hp_max)


func blink_alpha() -> float:
	if iframe_left <= 0.0:
		return 1.0
	return 1.0 if fmod(_t, _blink_period * 2.0) < _blink_period else 0.45
