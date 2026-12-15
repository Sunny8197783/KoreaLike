#!/usr/bin/env bash
# 신령의 시험 문(재설계 M6, docs/redesign/09 §4) 검사 — 헤드리스, 약 1분.
#   GODOT=<exe> PROJ=<game 폴더> OUT=<로그 폴더> TAG=<이름> bash tools/check_shrine.sh   (모두 생략 가능)
# 0) 시험 상은 정산표(meta_economy.income) 한 곳에만 있고 중간 보스 크기인가 · 값표 4,200 → 42,000
# 1) meta_selftest: 저장·값 순서·거절·되돌리기·누가 내려오나·정산 기록·목표
# 2) 새 프로필로 봇이 4:00 에 지는 한 판 → 번 공덕만으로 → 신당에서 키로 용왕의 시험 문 열기 → 다음 판 2:20 에 용왕이 내려온다
# 3) 시험에 지는 판: 정산 화면이 졌다고 말하고, 이긴 기록·상이 없고, 다음 목표가 신령의 시험
# 실패는 "ERROR: ..." 줄, 통과하면 끝줄 "shrine_check OK". 쓰는 프로필은 shrinecheck_<TAG>_* 뿐이고 끝나면 지운다.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-/c/Users/김태양/Desktop/Godot_v4.7.2-stable_win64_console.exe}"
PROJ="${PROJ:-$ROOT/game}"
OUT="${OUT:-$ROOT/game/captures}"
TAG="${TAG:-shrine}"; TAG="${TAG//[^A-Za-z0-9_]/_}"
PY="$(command -v python || command -v python3 || echo python)"
export PYTHONUTF8=1
mkdir -p "$OUT"
UD="${APPDATA:-$HOME/AppData/Roaming}/Godot/app_userdata/넋길- 해원굿"
PA="shrinecheck_${TAG}_self"; PB="shrinecheck_${TAG}_run"; PC="shrinecheck_${TAG}_lose"
bad=0
err() { echo "ERROR: $*"; bad=1; }
wipe() { local p; for p in "$PA" "$PB" "$PC"; do rm -f "$UD/save_profile_$p.json" "$UD/save_profile_$p.json.bak"; done; }
# need <로그> <정규식> <설명>
need() { grep -qE "$2" "$1" || err "$3 (log $1)"; }
game() { local log="$1"; shift; "$GODOT" --headless --path "$PROJ" --fixed-fps 60 "$@" > "$log" 2>&1
  if grep -qE "SCRIPT ERROR|Parse Error|^ERROR" "$log"; then err "script errors in $log"; grep -E "SCRIPT ERROR|Parse Error|^ERROR" "$log" | head -3; fi; }

wipe
echo "== shrine 0) data"
"$PY" - "$PROJ/data" <<'PY' || bad=1
import json, sys
d = sys.argv[1]
e = json.load(open(d + '/meta_economy.json', encoding='utf-8')); w = json.load(open(d + '/waves_stage1.json', encoding='utf-8'))
inc = e['income']; ok = True
def need(c, m):
    global ok
    if not c: ok = False; print('ERROR: ' + m)
# 시험 상의 정본은 정산표 income 하나뿐(판 안 안내판·결과 화면·정산이 모두 여기서 읽는다). 판 데이터에 두 번째 값을 두지 않는다.
need('reward' not in w['stage_trial'], 'stage_trial.reward is back: the trial pay must live only in meta_economy income')
need(inc['yeopjeon_sources']['trial_wieom'] >= 500 and inc['neok_sources']['trial_gaho'] >= 150, 'trial pay is not at mid-boss scale: %s / %s' % (inc['yeopjeon_sources']['trial_wieom'], inc['neok_sources']['trial_gaho']))
c = e['shrines']['trial_unlock']['costs']
need(len(c) == len(e['shrines']['deities']) - len(e['shrines']['free_at_start']) and c == sorted(c), 'trial_unlock.costs does not match the number of locked deities')
need(set(e['shrines']['trial_unlock']['place_ko']) == set(e['shrines']['deities']), 'trial_unlock.place_ko misses a deity')
sys.exit(0 if ok else 1)
PY

echo "== shrine 1) meta_selftest"
L1="$OUT/shrine_self_$TAG.log"
"$GODOT" --headless --path "$PROJ" res://meta/tests/meta_selftest.tscn -- --profile=$PA > "$L1" 2>&1
grep -E "^\[meta-test\] (FAIL|done)" "$L1"
need "$L1" "^\[meta-test\] done pass=[0-9]+ fail=0" "meta_selftest failed"

echo "== shrine 2) lose a run at 4:00 -> open Yongwang's door with that money -> he comes down next run"
L2="$OUT/shrine_run1_$TAG.log"; L3="$OUT/shrine_unlock_$TAG.log"; L4="$OUT/shrine_run2_$TAG.log"
game "$L2" --quit-after 60000 -- --autotest --seed=2 --bot-pick=pair --speed=10 --autotest-die=240 --quit-at=400 --result-hold=1.0 --profile=$PB
need "$L2" "^\[meta\] run_started .* trial=deity_sansin " "first run was not the free deity"
need "$L2" "stage_trial omen deity=deity_sansin" "first run trial was not Sansin"
need "$L2" "^\[result\] .* trial=산신의 시험" "result screen has no trial line"
grep -E "^\[meta\] settled|^\[result\]" "$L2" | cut -c1-220
game "$L3" --quit-after 3000 res://meta/tests/lobby_demo.tscn -- --profile=$PB --unlock=deity_yongwang
need "$L3" "^\[lobby-demo\] unlock OK deity=deity_yongwang" "could not open Yongwang's door in the shrine"
grep -E "^\[meta\] 시험|^\[lobby-demo\] unlock" "$L3"
game "$L4" --quit-after 30000 -- --autotest --seed=3 --bot-pick=pair --speed=10 --quit-at=150 --result-hold=0.5 --profile=$PB
need "$L4" "^\[trial\] stage_trial omen deity=deity_yongwang" "Yongwang did not come down after his door was opened"
grep -E "stage_trial omen" "$L4"

echo "== shrine 3) lose the trial (4 s limit) -> result says so, no win recorded, goal = trial"
L5="$OUT/shrine_lose_$TAG.log"
game "$L5" --quit-after 60000 -- --autotest --seed=5 --bot-pick=pair --speed=10 --trial-at=30 --q-set=waves_stage1:stage_trial.duration_sec=4 --autotest-die=80 --quit-at=200 --result-hold=1.0 --profile=$PC
need "$L5" "stage_trial fail .*why=timeout" "the 4 s trial was not lost"
need "$L5" "^\[result\] .*next_goal=.*신령의 시험 이기기.* trial=산신의 시험에 졌다 / 시간이 다 되었다" "result screen did not report the lost trial"
grep -q '"bingui"' "$UD/save_profile_$PC.json" 2>/dev/null && err "a lost trial was recorded as a win"
grep -E "stage_trial fail|^\[result\]" "$L5" | cut -c1-220
wipe
[ "$bad" -eq 0 ] && echo "shrine_check OK"
exit $bad
