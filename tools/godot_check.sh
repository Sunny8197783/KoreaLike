#!/usr/bin/env bash
# 헤드리스 검증: 임포트 → 파싱/런타임 오류 0 확인 → (선택) 화면 캡처.
# 사용:
#   bash tools/godot_check.sh                 # 기본: 임포트 + 메인 씬 600프레임 + 봇 60초(고정 60fps)
#   bash tools/godot_check.sh --movie         # + non-headless --write-movie 캡처(captures/frame*.png)
#   bash tools/godot_check.sh --full          # + 봇 완주(보스·정산·결과 화면까지, ×10 배속, 점지 정책 pair)
#   bash tools/godot_check.sh --geodum        # + 보스 해결 뒤 정산 중 사망 → '굿판 거둠'(클리어 유지) 경로(옛 보스 역려 --boss-id=boss_yeokryeo)
#   bash tools/godot_check.sh --dragon        # + 흑룡 완주(헤드리스, 시드 2 pair ×10, 처음부터): 페이즈 1→2→3, 예고 0.8–1.2초, 동시 ≤2,
#                                             #   등장 용 피해 0, 처치 → 연출 → stage_finished victory(10초 안) — tools/dragon_log_check.py
#   (기본 단계에 흑룡 짧은 판 포함: 9:50 시작 → 등장 → P1 40초 → 강제 처치 → 연출 → 결과, 같은 검사기로 페이즈 1까지)
#                                             #   + 흐름 검사 tools/flow_log_check.py(글 칸·이야기 줄·3막 음악) + 무작위 봇 성장 보장(진화 2번)
#   bash tools/godot_check.sh --builds        # + 빌드 다양성 행렬(시드 3 × 무당 2, 병렬) — [autotest] build 한 줄 요약
#   bash tools/godot_check.sh --m6            # + 재설계 M6: 첫 판 수업 · 신령의 시험(규칙 · 무대 · 화면) · 시험 문 열기 검사기 다섯(tools/check_*.sh)
#   (기본 단계에 사망 경로 포함: --autotest-die=20 → 정산(R_DEATH) → 신당)
#   (기본 단계에 튜토리얼 포함: 이야기 다시 보기(콜드 오픈 → 카드 6) · 굿 안내서 8쪽 · 연습 굿판(스테이지 1 = 8단계, 시련·원한 단계는
#    waves_stage1 trials_enabled·wongwi_return_enabled 가 켜지면 10단계) · 새 프로필 첫 실전 직행 · 첫 실행 흐름 — design/17)
#   (기본 단계에 콜드 오픈 포함(재설계 M5): 실시간 재생 · 길게 눌러 건너뛰기 · 첫 실전만(runs_done==0) · 첫 흰 무기 안내 줄 · 새 프로필 타이틀 = 창 없음 → 이야기 → 첫 실전 · 진 뒤에만 연습 권유 한 번(M5-88))
#   GODOT=/path/to/godot bash tools/godot_check.sh
#   LOG_TAG=combat bash tools/godot_check.sh   # 동시 실행용: 로그 captures/godot_check_<tag>.log, 캡처 captures/<tag>/frame*.png
#   OUT_DIR=/abs/dir bash tools/godot_check.sh # 로그·캡처 출력 폴더 직접 지정(LOG_TAG 보다 우선)
#   MOVIE_AT=74 MOVIE_ARGS="--start-sec=600" bash tools/godot_check.sh --movie  # 캡처 종료 게임 시각·추가 인자
# 종료 코드: 0 = 오류 없음, 1 = 오류 발견(로그: captures/godot_check[_<tag>].log)
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-/c/Users/김태양/Desktop/Godot_v4.7.2-stable_win64_console.exe}"
PROJ="$ROOT/game"
CAP="$ROOT/game/captures"
mkdir -p "$CAP"
touch "$CAP/.gdignore"   # 캡처 PNG 가 리소스로 임포트되지 않게
TAG="${LOG_TAG:-}"
if [ -n "${OUT_DIR:-}" ]; then OUT="$OUT_DIR"; LOG="$OUT/godot_check.log"
elif [ -n "$TAG" ]; then OUT="$CAP/$TAG"; LOG="$CAP/godot_check_$TAG.log"
else OUT="$CAP"; LOG="$CAP/godot_check.log"; fi
mkdir -p "$OUT"
MOVIE_AT="${MOVIE_AT:-74}"
MOVIE_ARGS="${MOVIE_ARGS:-}"
# 판 시각은 데이터에서(재설계 M3: 10:00 판 + 용). 보스 시각 BT, 강제 사자 FS(없으면 BT+210).
# 완주 안전망 = FS + 90(강제 사자 뒤 정산 시간 초과 13:30 → 결과 ~13:36 에도 넉넉), 거둠 검사 = BT − 10 에서 시작.
read -r BT FS < <(python -c "import json,sys;d=json.load(open(sys.argv[1],encoding='utf-8'));b=float(d.get('boss_time_sec',1200));print(int(b),int(float(d.get('forced_saja_sec',b+210))))" "$ROOT/data/waves_stage1.json" 2>/dev/null | tr -d '\r' || echo "1200 1410")
BT="${BT:-1200}"; FS="${FS:-1410}"
FULL_QUIT=$((FS + 90))
PY0="$(command -v python || command -v python3 || echo python)"
# 연습 굿판 단계 수(재설계 M5 통합 R-2): 10단계에서 스테이지 1 에 없는 시련(trials_enabled)·원한(wongwi_return_enabled) 단계를 뺀다
TUT_N=$("$PY0" -c "import json,sys;d=json.load(open(sys.argv[1],encoding='utf-8'));print(6-(0 if d.get('trials_enabled',True) else 1)-(0 if d.get('wongwi_return_enabled',True) else 1))" "$ROOT/data/waves_stage1.json" 2>/dev/null | tr -d '\r')
TUT_N="${TUT_N:-6}"
: > "$LOG"

run() { echo "+ $*" | tee -a "$LOG"; "$@" 2>&1 | tee -a "$LOG" | tail -n 25; }
# 실행마다 따로 쓰는 프로필(재설계 M5 통합: 기본 프로필 = 사람의 세이브를 건드리지 않게). 이름 끝 = LOG_TAG.
UDG="${APPDATA:-$HOME/AppData/Roaming}/Godot/app_userdata/넋길- 해원굿"
PTG="${TAG:+_$TAG}"; PTG="${PTG//[^A-Za-z0-9_]/_}"
fresh() { rm -f "$UDG/save_profile_$1$PTG.json" "$UDG/save_profile_$1$PTG.json.bak"; echo "--profile=$1$PTG"; }

echo "== 1) import" | tee -a "$LOG"
run "$GODOT" --headless --path "$PROJ" --import
echo "== 2) main scene, 600 frames (title)" | tee -a "$LOG"
run "$GODOT" --headless --path "$PROJ" --quit-after 600 -- "$(fresh gc_title)"
echo "== 3) autotest bot, 60s game time at fixed 60fps" | tee -a "$LOG"
run "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 4000 -- --autotest --seed=1 --quit-at=60 "$(fresh gc_bot60)"
echo "== 3d) death path: die at 20s -> result (R_DEATH) -> lobby" | tee -a "$LOG"
run "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 3000 -- --autotest --seed=3 --autotest-die=20 --quit-at=60 --result-hold=1.0 --autotest-lobby "$(fresh gc_die)"
grep -q "^\[autotest\] run_finished victory=false" "$LOG" || echo "ERROR: death path did not reach run_finished" | tee -a "$LOG"
# 튜토리얼(design/17 §7.6·§9): 각 단계는 자기 로그($SL)에서 판정한다. 판정 실패는 "ERROR:" 줄로 남겨 아래 오류 집계에 잡힌다.
SL="$OUT/godot_check_stage.log"
runs() { : > "$SL"; echo "+ $*" | tee -a "$LOG"; "$@" 2>&1 | tee -a "$LOG" "$SL" | grep -E "^\[(intro|guidebook|tutorial|title|cold_open)\] (card|page|done|end|offer|choice|open|title_back|step=.* done|finished|save_same|route|real_run|quit_mid|steps|decide|start|caption|swallow|test_hold|skip|run_start)|^\[ui\] lane .*white_grant" ; }
need() { local n; n=$(grep -cE "$1" "$SL"); [ "$n" -ge "$2" ] || echo "ERROR: $3 (pattern '$1' x$n < $2)" | tee -a "$LOG"; }
echo "== 3t) story replay (--intro-test = title '이야기 다시 보기': cold open skipped by long press -> 3 cards)" | tee -a "$LOG"
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 900 -- --intro-test "$(fresh gc_story)"
need "^\[cold_open\] start t=0.00 mode=replay" 1 "story replay did not start with the cold open"
need "^\[cold_open\] skip t=[0-9.]+ hold=0\.6" 1 "story replay cold open was not skipped by a long press"
need "^\[cold_open\] end t=[0-9.]+ skipped=true" 1 "story replay cold open did not end skipped"
need "^\[intro\] card=[1-3]/3 " 3 "intro did not show 3 cards"
need "^\[intro\] done " 1 "intro did not finish"
# 콜드 오픈(재설계 M5 N · 통합): 첫 실전 앞 실시간 재생 → 런. 판정은 시각 순서 그대로.
UD0="${APPDATA:-$HOME/AppData/Roaming}/Godot/app_userdata/넋길- 해원굿"
PT0="${TAG:+_$TAG}"; PT0="${PT0//[^A-Za-z0-9_]/_}"
echo "== 3o) cold open: full play -> run, long-press skip -> run, first real run only (runs_done==0)" | tee -a "$LOG"
rm -f "$UD0/save_profile_cocheck$PT0.json" "$UD0/save_profile_cocheck$PT0.json.bak"
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 3000 -- --autotest --cold-open-test --seed=1 --bot-pick=pair --speed=10 --quit-at=3 --profile=cocheck$PT0
need "^\[cold_open\] start t=0.00 mode=run" 1 "cold open did not start before the run"
need "^\[cold_open\] caption 1 " 1 "cold open caption 1 missing"
need "^\[cold_open\] swallow " 1 "cold open swallow beat missing"
need "^\[cold_open\] caption 2 " 1 "cold open caption 2 missing"
need "^\[cold_open\] caption 3 " 1 "cold open caption 3 (mother's plea) missing"
need "^\[cold_open\] warm n=[0-9]+ " 1 "cold open did not preload the run art"
need "^\[cold_open\] end t=[0-9.]+ skipped=false" 1 "cold open did not play to the end"
need "^\[cold_open\] run_start " 1 "run did not start after the cold open"
grep -E "^\[cold_open\] (end|run_start)" "$SL" | tr '\n' ' ' | sed 's/^/   /'; echo
rm -f "$UD0/save_profile_cocheck$PT0.json" "$UD0/save_profile_cocheck$PT0.json.bak"
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 3000 -- --autotest --cold-open-test --cold-open-skip-at=1.5 --seed=1 --bot-pick=pair --speed=10 --quit-at=3 --profile=cocheck$PT0
need "^\[cold_open\] test_hold t=1\.5" 1 "cold open test long press did not start at 1.5 s"
need "^\[cold_open\] skip t=2\.[0-9]+ hold=0\.6" 1 "cold open was not skipped after a 0.6 s hold"
need "^\[cold_open\] end t=[0-9.]+ skipped=true" 1 "skipped cold open did not end as skipped"
need "^\[cold_open\] run_start " 1 "run did not start after a skipped cold open"
# 길게 눌러 건너뛰기의 셈(Ctrl 조합 · F 키 · 패드 방아쇠 · 스틱, M5 반복 2 S-k)
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 600 res://tests/cold_open_preview.tscn -- --input-test --profile=cocheck$PT0
need "^\[co_preview\] input ok=([0-9]+)/\1$" 1 "cold open skip input test failed"
# 첫 실전 / 다음 실전(같은 새 프로필 두 번): 첫 판만 콜드 오픈. 첫 판은 0:30 시작 흰 무기 안내 줄까지(R-N3).
rm -f "$UD0/save_profile_corule$PT0.json" "$UD0/save_profile_corule$PT0.json.bak"
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 6000 -- --autotest --cold-open-rule --seed=1 --bot-pick=pair --speed=10 --quit-at=40 --profile=corule$PT0
need "^\[cold_open\] decide play=true runs_done=0" 1 "first real run did not decide to play the cold open"
need "^\[cold_open\] end t=[0-9.]+ skipped=false" 1 "first real run cold open did not play"
# (해원 제거: 첫 흰 무기 안내 줄 검사 삭제)
# 이야기 줄·글 칸 규칙(M5 반복 2): 첫 실전 = 12줄, 다음 실전 = 9줄(0:12 + 전조 + 흑룡 + 늦은 도움), 한 번에 한 목소리, 같은 말 한 번 — tools/flow_log_check.py
"$PY0" "$ROOT/tools/flow_log_check.py" "$SL" --first=1 --until=40 2>&1 | tee -a "$LOG"
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 4000 -- --autotest --cold-open-rule --seed=1 --bot-pick=pair --speed=10 --quit-at=17 --profile=corule$PT0
"$PY0" "$ROOT/tools/flow_log_check.py" "$SL" --first=0 --until=17 2>&1 | tee -a "$LOG"
need "^\[cold_open\] decide play=false runs_done=1" 1 "second real run did not skip the cold open"
n_co=$(grep -c "^\[cold_open\] start " "$SL"); [ "$n_co" -eq 0 ] || echo "ERROR: cold open played on the second real run" | tee -a "$LOG"
# 구슬 안내(M5-88, 0:17): 글 칸의 시간은 실제 초라서 배속이면 앞 글이 자리를 오래 차지한다 → 사람과 같은 1배속으로 본다
rm -f "$UD0/save_profile_coorbs$PT0.json" "$UD0/save_profile_coorbs$PT0.json.bak"
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 3000 -- --autotest --seed=1 --bot-pick=pair --speed=1 --quit-at=24 --profile=coorbs$PT0
need "^\[ui\] slot t=(1[7-9]|2[0-2])\.[0-9]+ id=hint_orbs" 1 "first run did not teach picking up orbs"
# 사람 첫 실행(자동 테스트 아님, 재설계 M5-88 "이야기 먼저"): 창 없이 타이틀 → '굿판 열기' → 콜드 오픈 → 판. 연습 굿판을 거치지 않는다.
rm -f "$UD0/save_profile_cofresh$PT0.json" "$UD0/save_profile_cofresh$PT0.json.bak"
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 900 -- --title-start --cold-open-log --profile=cofresh$PT0
need "^\[title\] open intro_seen=false offered=false practice_done=false first_run_pending=true auto=none" 1 "fresh launch opened a window over the title menu"
need "^\[cold_open\] decide play=true runs_done=0 autotest=false" 1 "fresh launch '굿판 열기' did not go to the story first"
need "^\[cold_open\] end t=[0-9.]+ skipped=false" 1 "fresh launch cold open did not play to the end"
need "^\[cold_open\] run_start char=char_mansin" 1 "fresh launch did not start the first real run after the story"
n_tu=$(grep -c "^\[tutorial\]" "$SL"); [ "$n_tu" -eq 0 ] || echo "ERROR: fresh launch went through the practice gutpan" | tee -a "$LOG"
# 실전을 해 봤지만 아직 용을 못 푼 프로필(위 corule, 2판): 다음 타이틀에서 연습을 한 번 권한다
runs "$GODOT" --headless --path "$PROJ" --quit-after 300 -- --profile=corule$PT0
need "^\[title\] open .*offered=false practice_done=false first_run_pending=false auto=offer" 1 "practice was not offered after a lost first run"
# 권유 창의 '바로 굿판 열기' = 신당을 거치지 않고 바로 판(콜드 오픈 없음)
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 2400 -- --intro-test --intro-choice=play --ui-save=1 --cold-open-log --profile=corule$PT0
need "^\[cold_open\] decide play=false runs_done=[1-9]" 1 "the offer's play button did not start a run"
# 한 번 답했으면 다시 묻지 않는다
runs "$GODOT" --headless --path "$PROJ" --quit-after 300 -- --profile=corule$PT0
need "^\[title\] open .*offered=true practice_done=false first_run_pending=false auto=none" 1 "practice was offered again after it was answered"
echo "== 3g) guidebook pages (--guidebook-test=all)" | tee -a "$LOG"
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 900 -- --guidebook-test=all "$(fresh gc_guide)"
need "^\[guidebook\] page=[1-8]/8 " 8 "guidebook did not show 8 pages"
need "^\[guidebook\] done" 1 "guidebook did not finish"
echo "== 3p) practice gutpan autotest ($TUT_N steps, x4)" | tee -a "$LOG"
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 12000 -- --autotest --tutorial-autotest --seed=1 --speed=4 "$(fresh gc_tut)"
need "^\[tutorial\] step=[a-z]+ done " "$TUT_N" "practice gutpan did not complete $TUT_N steps"
need "^\[tutorial\] finished .* done=$TUT_N/$TUT_N" 1 "practice gutpan did not finish $TUT_N/$TUT_N"
need "^\[tutorial\] save_same=true" 1 "practice gutpan changed real-run records"
# 새 프로필: 연습 중간에 그만두기 → 다시 연습 → 완주 → '굿판 열기(실전)' = 만신 직행 + 첫 굿판 완화(§9-3·4)
echo "== 3q) practice on fresh profile: quit mid -> again -> real run (first-run assist kept)" | tee -a "$LOG"
UD="${APPDATA:-$HOME/AppData/Roaming}/Godot/app_userdata/넋길- 해원굿"
# 동시 실행 시 서로 프로필을 지우지 않게 LOG_TAG 를 프로필 이름에 붙인다(예: tutcheck_vis).
PT="${TAG:+_$TAG}"; PT="${PT//[^A-Za-z0-9_]/_}"
rm -f "$UD/save_profile_tutcheck$PT.json" "$UD/save_profile_tutcheck$PT.json.bak"
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 20000 -- --autotest --profile=tutcheck$PT --tutorial-autotest --tutorial-exit-at=beat --tutorial-exit=real --seed=2 --speed=4
need "^\[tutorial\] quit_mid step=beat" 1 "mid-practice quit did not happen"
need "^\[tutorial\] finished .* done=$TUT_N/$TUT_N" 1 "practice after restart did not finish $TUT_N/$TUT_N"
need "^\[tutorial\] save_same=true" 1 "practice changed real-run records (fresh profile)"
need "^\[tutorial\] route=real first_run_pending=true runs_done=0" 1 "first real run is not first_run_pending after practice"
need "^\[tutorial\] real_run char=char_mansin assist=true" 1 "first real run lost mansin direct start / first-run assist"
# 이야기 다시 보기 흐름(§3.1): 새 프로필 ftcheck → 타이틀 인트로 6장 → 권유 창 '연습하기' → 연습 굿판 완주 → '타이틀로'
# → 두 번째 실행은 인트로·권유 없이 타이틀 메뉴(첫 실전 직행·완화는 그대로 남아 있어야 한다)
echo "== 3f) story replay flow on fresh profile: story(--intro-test) -> offer(practice) -> practice -> title; second launch -> menu" | tee -a "$LOG"
# (사람의 실제 첫 실행은 3o 끝: 타이틀 → 콜드 오픈 → 판. 여기서는 --intro-test 로 이야기 다시 보기 → 권유 창 → 연습을 잇달아 본다)
rm -f "$UD/save_profile_ftcheck$PT.json" "$UD/save_profile_ftcheck$PT.json.bak"
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 20000 -- --autotest --profile=ftcheck$PT --intro-test --intro-choice=practice --ui-save=1 --tutorial-autotest --tutorial-exit=title --seed=1 --speed=4
need "^\[title\] open intro_seen=false offered=false" 1 "fresh profile did not start at intro"
need "^\[intro\] card=[1-3]/3 " 3 "first launch did not show 3 intro cards"
need "^\[intro\] choice=practice" 1 "offer did not lead to practice"
need "^\[tutorial\] finished .* done=$TUT_N/$TUT_N" 1 "practice from offer did not finish $TUT_N/$TUT_N"
need "^\[tutorial\] save_same=true" 1 "practice from offer changed real-run records"
need "^\[tutorial\] title_back" 1 "practice end did not return to title"
runs "$GODOT" --headless --path "$PROJ" --quit-after 300 -- --profile=ftcheck$PT
need "^\[title\] open intro_seen=true offered=true practice_done=true first_run_pending=true auto=none" 1 "second launch did not open title menu directly (or first run assist lost)"
# 연습을 마친 프로필의 첫 실전: 이미 배운 구슬 안내는 나오지 않는다(1배속)
runs "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 3000 -- --autotest --seed=1 --bot-pick=pair --speed=1 --quit-at=24 --profile=ftcheck$PT
need "^\[ui\] slot t=[0-9.]+ id=hint_move" 1 "run after practice did not show the move hint"
n_or=$(grep -c "id=hint_orbs" "$SL"); [ "$n_or" -eq 0 ] || echo "ERROR: orb hint shown to a player who finished the practice" | tee -a "$LOG"
# 흑룡 짧은 판(재설계 M4 통합): 9:50 시작(약한 빌드) → 10:02 등장 → 싸움 40초(P1) → 강제 처치(debug_kill = 실제 처치 흐름) → 연출 → 결과.
# 렌더러(run.gd 가 World 에 붙임)·연출·소리까지 같이 돈다. 판정은 tools/dragon_log_check.py(페이즈 1까지, 처치 필수).
echo "== 3r) dragon short run: 9:50 -> entrance -> P1 40s -> forced kill -> sequence -> result" | tee -a "$LOG"
DL="$OUT/godot_check_dragon_short.log"
rm -f "$UD/save_profile_dragoncheck$PT.json" "$UD/save_profile_dragoncheck$PT.json.bak"
echo "+ dragon short (log $DL)" | tee -a "$LOG"
"$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 20000 -- --autotest --seed=3 --bot-pick=pair --speed=10 --start-sec=$((BT - 10)) --boss-id=boss_heukryong --waves-boss-resolve=haewon --waves-boss-resolve-after=40 --quit-at=$((BT + 90)) --result-hold=1.0 --profile=dragoncheck$PT > "$DL" 2>&1
cat "$DL" >> "$LOG"
"$PY0" "$ROOT/tools/dragon_log_check.py" "$DL" --phases=1 2>&1 | tee -a "$LOG"
# 기획 2026-12 3단계: 10:00 보스 = 검은 청룡(하늘 무대). 위 3r 은 옛 흑룡 싸움(--boss-id=boss_heukryong)을 그대로 지키고, 여기서 새 보스를 본다.
echo "== 3s) sky boss short run: 9:50 -> sky stage -> one cycle -> forced kill -> story -> result (soul)" | tee -a "$LOG"
SL="$OUT/godot_check_sky_short.log"
rm -f "$UD/save_profile_skycheck$PT.json" "$UD/save_profile_skycheck$PT.json.bak"
"$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 20000 -- --autotest --seed=3 --bot-pick=pair --speed=10 --start-sec=$((BT - 10)) --waves-boss-resolve=toechi --waves-boss-resolve-after=30 --quit-at=$((BT + 90)) --result-hold=1.0 --profile=skycheck$PT > "$SL" 2>&1
cat "$SL" >> "$LOG"
grep -q "sky boss boss_cheongryong" "$SL" || echo "ERROR: sky boss did not start" | tee -a "$LOG"
grep -q "^\[sky\] .* pattern thunder" "$SL" || echo "ERROR: sky boss thunder pattern never ran" | tee -a "$LOG"
grep -q "^\[sky\] .* pattern fire" "$SL" || echo "ERROR: sky boss fire pattern never ran" | tee -a "$LOG"
grep -q "^\[sky\] .* sequence done" "$SL" || echo "ERROR: sky boss death sequence did not finish" | tee -a "$LOG"
grep -q "soul +1 cheongryong" "$SL" || echo "ERROR: cheongryong soul was not granted" | tee -a "$LOG"
grep -q "run_finished victory=true .* ending=cheongryong" "$SL" || echo "ERROR: sky boss run did not end as victory/cheongryong" | tee -a "$LOG"
if [ "${1:-}" = "--geodum" ]; then
  # 보스 강제 해원 → 사자 정산 단계에서 정기 0 → '굿판 거둠'(victory=true, ending=gutpan_geodum)
  echo "== 3e) settle death -> gutpan_geodum" | tee -a "$LOG"
  # 흑룡(M4)은 정산을 건너뛰므로(boss.dragon.skip_settlement) 정산이 있는 옛 보스 역려로 잰다
  run "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 20000 -- --autotest --seed=4 --start-sec=$((BT - 10)) --speed=10 --boss-id=boss_yeokryeo --waves-boss-resolve=haewon --waves-boss-resolve-after=3 --autotest-die=settle --quit-at=$((BT + 500)) --result-hold=1.0 "$(fresh gc_geodum)"
  grep -q "ending=gutpan_geodum" "$LOG" || echo "ERROR: settle death did not end as gutpan_geodum" | tee -a "$LOG"
fi
if [ "${1:-}" = "--builds" ]; then
  # 빌드 다양성: 시드 3 × 무당 2, 점지 정책 pair, 병렬 실행 → 한 줄 요약([autotest] build ...)
  echo "== 3c) build matrix (pair policy, seeds 2/7/11 x mansin/second char, parallel)" | tee -a "$LOG"
  C2="${BUILD_CHAR2:-char_myeongdu}"
  pids=()
  for ch in char_mansin "$C2"; do for sd in 2 7 11; do
    "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 30000 -- --autotest --seed=$sd --char=$ch --bot-pick=pair --quit-at=$FULL_QUIT --speed=10 > "$OUT/build_${ch}_${sd}.log" 2>&1 &
    pids+=($!)
  done; done
  for p in "${pids[@]}"; do wait "$p"; done
  for f in "$OUT"/build_*.log; do cat "$f" >> "$LOG"; grep -E "^\[autotest\] build " "$f"; done
fi
if [ "${1:-}" = "--dragon" ]; then
  # 흑룡 완주(재설계 M4 통합): 시드 2 pair, 처음부터 ×10(헤드리스). 새 프로필(첫 판 보조 켬). 판정 = tools/dragon_log_check.py --phases=123
  echo "== 3x) dragon full run: seed 2 pair from 0:00 -> phases 1/2/3 -> kill -> sequence -> result" | tee -a "$LOG"
  DF="$OUT/godot_check_dragon_full.log"
  rm -f "$UD/save_profile_dragonfull$PT.json" "$UD/save_profile_dragonfull$PT.json.bak"
  echo "+ dragon full (log $DF)" | tee -a "$LOG"
  "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 100000 -- --autotest --seed=2 --bot-pick=pair --speed=10 --quit-at=$FULL_QUIT --result-hold=1.0 --profile=dragonfull$PT > "$DF" 2>&1
  cat "$DF" >> "$LOG"
  "$PY0" "$ROOT/tools/dragon_log_check.py" "$DF" --phases=123 --quiet-max=3.5 2>&1 | tee -a "$LOG"
  # 같은 판으로 흐름 전체: 글 칸·이야기 줄·3막 띠 = 음악·진화 2번(M5 반복 2)
  "$PY0" "$ROOT/tools/flow_log_check.py" "$DF" --first=1 --evos=2 --first-evo=390 2>&1 | tee -a "$LOG"
  # 성장 보장(G8): 무작위로 고르는 봇(시드 2 — M5 반복 1 에서 진화 0번)도 10:00 까지 진화 2번, 첫 진화 6:30 안
  echo "== 3y) growth guarantee: seed 2 random from 0:00 to 10:05" | tee -a "$LOG"
  DG="$OUT/godot_check_growth_random.log"
  "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 100000 -- --autotest --seed=2 --bot-pick=random --speed=10 --quit-at=$((BT + 5)) "$(fresh gc_growth)" > "$DG" 2>&1
  cat "$DG" >> "$LOG"
  "$PY0" "$ROOT/tools/flow_log_check.py" "$DG" --first=1 --evos=2 --first-evo=390 2>&1 | tee -a "$LOG"
fi
if [ "${1:-}" = "--full" ]; then
  # 보스(BT, 스테이지 1 = 10:00) → 저승사자 정산 → Events.stage_finished → 정산 화면까지(강제 사자 FS = 13:30 + 살 거둠). quit-at 은 안전망.
  echo "== 3b) autotest bot, full run to stage_finished at x10 (boss ${BT}s, forced ${FS}s, quit-at ${FULL_QUIT})" | tee -a "$LOG"
  # CHECK_PROFILE=<이름> 이면 그 새 프로필로(같은 프로필 재사용 시 시뮬이 갈린다)
  # shellcheck disable=SC2086
  run "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 30000 -- --autotest --seed=2 --bot-pick=pair --quit-at=$FULL_QUIT --speed=10 ${CHECK_PROFILE:+--profile=$CHECK_PROFILE}
  grep -E "^\[autotest\] build " "$LOG" | tail -1
  # 흑룡 판(M4): 처치(dragon_ascend) 또는 810초 시간 초과(timeout) 둘 다 통과
  grep -qE "^\[autotest\] run_finished .*ending=(dragon_ascend|timeout)" "$LOG" || echo "ERROR: full run did not end as dragon_ascend or timeout" | tee -a "$LOG"
fi
if [ "${1:-}" = "--m6" ]; then
  # 재설계 M6(docs/redesign/09): 첫 판 수업 · 신령의 시험(규칙·무대·화면) · 시험 문 열기. 검사기마다 "ERROR: ..." 를 남기고 끝에 "<이름>_check OK".
  # 모두 헤드리스, 각자 자기 프로필만 만들고 지운다. 합쳐 약 15–20분(시험 규칙 검사가 가장 길다).
  for ck in trial arena trial_hud lessons shrine; do
    echo "== 3m) M6 check_$ck" | tee -a "$LOG"
    CL="$OUT/godot_check_m6_$ck.log"
    GODOT="$GODOT" PROJ="$PROJ" OUT="$OUT" TAG="${TAG:-gc}" bash "$ROOT/tools/check_$ck.sh" > "$CL" 2>&1
    grep -E "^ERROR|_check OK" "$CL" | tail -12 | tee -a "$LOG"
    grep -qE "^${ck}_check OK" "$CL" || echo "ERROR: check_$ck did not end with ${ck}_check OK (log $CL)" | tee -a "$LOG"
  done
fi
if [ "${1:-}" = "--movie" ]; then
  echo "== 4) movie capture (non-headless)" | tee -a "$LOG"
  rm -f "$OUT"/frame*.png
  # 1280x720(×2), 시뮬레이션 ×10, 게임 74초에 quit_game 으로 종료(--quit-after 로 끊으면 오디오 누수 오류). 50프레임마다 1장만 남긴다.
  # shellcheck disable=SC2086
  run "$GODOT" --path "$PROJ" --write-movie "$OUT/frame.png" --fixed-fps 60 --quit-after 100000 -- --autotest --seed=1 --speed=10 --quit-at="$MOVIE_AT" $MOVIE_ARGS
  for f in "$OUT"/frame*.png; do n=$(basename "$f" .png); n=${n#frame}; n=$((10#$n)); [ $((n % 50)) -eq 0 ] || rm -f "$f"; done
  ls "$OUT"/frame*.png 2>/dev/null | tee -a "$LOG"
fi

# 화면 글 검사(design/19 §4.1): 8px 한글·격자 밖 크기·한자 노출·금지어('손님' 등). 경고만 — 실패로 치지 않는다(로그 오류 집계에도 넣지 않는다).
echo "== 5) text lint (warnings only)"
PY="$(command -v python || command -v python3 || true)"
if [ -n "$PY" ]; then
  "$PY" "$ROOT/tools/text_lint.py" "$PROJ" > "$OUT/text_lint.txt" 2>&1 || true
  grep -E "^\[text_lint\] 경고" "$OUT/text_lint.txt" | head -12
  grep -E "^\[text_lint\] 요약" "$OUT/text_lint.txt" || true
else
  echo "[text_lint] python 없음 — 건너뜀"
fi

ERRS=$(grep -E "SCRIPT ERROR|Parse Error|ERROR:|Failed to load|Invalid call|Cannot call|Attempt to call|Nonexistent function|Identifier .* not declared" "$LOG" | grep -v "^+ " | sort | uniq -c | sort -rn)
if [ -n "$ERRS" ]; then
  echo "== FAIL: errors found"
  echo "$ERRS" | head -40
  exit 1
fi
echo "== OK: no errors"
grep -E "^\[autotest\]" "$LOG" | tail -3
exit 0
