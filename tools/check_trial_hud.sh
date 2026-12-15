#!/usr/bin/env bash
# 신령의 시험 화면 글(재설계 M6, docs/redesign/09 §3 · 시험 HUD) 검사 — 헤드리스, 판 넷.
#   GODOT=<exe> PROJ=<game 폴더> OUT=<로그 폴더> TAG=<이름> bash tools/check_trial_hud.sh   (모두 생략 가능)
# 판마다 [trialhud] 로그(deities/trial_hud.gd · ui/hud.gd · deities/bingui_jeomji.gd)와 글 칸 로그([ui] slot)를 읽는다:
#   · 차례: 예고("산신이 내려온다", 조사 맞음) → 안내판 → 규칙 한 줄 → 끝 → 통과(얻은 것) 또는 실패(이어진다) → 꺼짐
#   · 예고부터 꺼질 때까지 글 칸에는 시험 글(st_*)만 · 안내판과 겹친 글 0 · 글끼리 겹친 프레임 0 · 옛 안내판 0
#   · 옛 두 원 시험 글('왼쪽·오른쪽 원' '원 안으로' '신령 4분 중' '흰 줄 밖이면 절반만' '18:00')은 어디에도 없다
#   · 카드 화면이 화면 안에 들어간다(잘린 줄 0) · 이긴 뒤 '…과 함께' 표 · 진행 바 '다음 · 신령의 시험 0:N0'
# 1) 일정대로(굿판 1:50 에서 시작 → 2:20 산신) 2) 산신(--trial-at) 3) 용왕 + 큰 글자·터치 4) 칠성 12초 → 시간 실패 + 체력 경고
# 실패는 "ERROR: ..." 줄, 통과하면 끝줄 "trial_hud_check OK". 쓰는 프로필은 trialhudcheck_<TAG>_* 뿐이고 끝나면 지운다.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-/c/Users/김태양/Desktop/Godot_v4.7.2-stable_win64_console.exe}"
PROJ="${PROJ:-$ROOT/game}"
OUT="${OUT:-$ROOT/game/captures}"
TAG="${TAG:-trialhud}"; TAG="${TAG//[^A-Za-z0-9_]/_}"
PY="$(command -v python || command -v python3 || echo python)"
export PYTHONUTF8=1 PYTHONIOENCODING=utf-8
mkdir -p "$OUT"
UD="${APPDATA:-$HOME/AppData/Roaming}/Godot/app_userdata/넋길- 해원굿"
NAMES="sched san yong chil"
bad=0
err() { echo "ERROR: $*"; bad=1; }
wipe() { local n; for n in $NAMES; do rm -f "$UD/save_profile_trialhudcheck_${TAG}_$n.json" "$UD/save_profile_trialhudcheck_${TAG}_$n.json.bak"; done; }
# play <이름> <추가 인자...> → $OUT/trialhud_<이름>_<TAG>.log
play() { local n="$1"; shift; local log="$OUT/trialhud_${n}_$TAG.log"; [ -n "${JUDGE_ONLY:-}" ] && return 0   # JUDGE_ONLY=1: 지난 로그만 다시 판정
  "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 30000 -- --autotest --bot-pick=pair --speed=10 --result-hold=0.5 \
    --profile=trialhudcheck_${TAG}_$n "$@" > "$log" 2>&1
  if grep -qE "SCRIPT ERROR|Parse Error|^ERROR" "$log"; then err "script errors in $log"; grep -E "SCRIPT ERROR|Parse Error|^ERROR" "$log" | head -3; fi; }
# judge <이름> <신령 id> <기대: pass|fail|any> [옵션: large] — 로그 판정(파이썬)
judge() { "$PY" - "$OUT/trialhud_${1}_$TAG.log" "$2" "$3" "${4:-}" "$PROJ/data" <<'PY'
import json, re, sys
log, deity, want, opt, data = sys.argv[1:6]
L = open(log, encoding='utf-8', errors='replace').read().splitlines()
bad = []
def need(c, m):
    if not c: bad.append(m)
names = {d['id']: d.get('name_ko', '') for d in json.load(open(data + '/deities.json', encoding='utf-8'))['deities']}
nm = names.get(deity, '').split('·')[0]
c = ord(nm[-1]) if nm else 0
iga = nm + ('이' if 0xAC00 <= c <= 0xD7A3 and (c - 0xAC00) % 28 else '가')
def first(pat, after=-1):
    for i, l in enumerate(L):
        if i > after and re.search(pat, l): return i
    return -1
i_omen = first(r"^\[trialhud\] say id=st_omen .*'%s 내려온다'" % re.escape(iga))
need(i_omen >= 0, "no omen line '%s 내려온다'" % iga)
i_panel = first(r"^\[trialhud\] panel .*name=%s " % re.escape(nm), i_omen)
need(i_panel > i_omen, 'no trial panel after the omen')
i_rule = first(r"^\[trialhud\] say id=st_rule ", i_panel)
i_les = first(r"^\[lesson\] .*trial", i_omen)
need(i_rule > i_panel or i_les >= 0, 'no rule line after the panel')
i_end = first(r"^\[trialhud\] end .*deity=%s " % re.escape(deity), i_panel)
need(i_end > i_panel, 'no trial end')
win = i_end >= 0 and 'winner=none' not in L[i_end]
if want != 'any':
    need(win == (want == 'pass'), 'trial was expected to %s' % want)
if win:
    i_res = first(r"^\[trialhud\] say id=st_pass t=\S+ '%s 끝까지 함께해요' / '(판이 끝나면 (넋|엽전) \+[0-9,]+|이번 판 내내 도와줘요)'" % re.escape(iga), i_end)
    need(i_res > i_end, "no pass line '%s 끝까지 함께해요'" % iga)
    if i_res > 0:
        need(('엽전' in L[i_res]) == ('winner=wieom' in L[i_end]), 'pass reward kind does not match the way it was won (fight = 엽전, serve = 넋)')
    need(first(r"^\[trialhud\] with '%s(과|와) 함께'" % re.escape(nm)) >= 0, "no '%s과/와 함께' sign in the HUD" % nm)
    i_cards = first(r"^\[trialhud\] cards ", i_end)
    need(i_cards > i_end, 'no card screen after the win')
    if i_cards >= 0:
        need('fit=true cut=0' in L[i_cards], 'card screen does not fit: ' + L[i_cards][:160])
        need('절반' not in L[i_cards], 'card screen still talks about half success')
        need(i_res < 0 or i_cards < i_res, 'pass line came before the card screen closed')
else:
    i_res = first(r"^\[trialhud\] say id=st_fail t=\S+ '시험 실패' / '(시간이 다 됐어요|괜찮아요) · 굿판은 이어져요'", i_end - 1)
    need(i_res >= 0, "no fail line '시험 실패'")
    need(first(r"^\[trialhud\] (say id=st_pass|with |cards )", i_end) < 0, 'a lost trial still showed a win (pass line, sign or cards)')
i_off = first(r"^\[trialhud\] off ", max(i_end, i_res))
need(i_off > i_end, 'trial screen never switched off')
if i_off >= 0:
    m = re.search(r'panel_frames=(\d+) overlap_frames=(\d+) old_frames=(\d+) clash_frames=(\d+)', L[i_off])
    need(m is not None and int(m.group(1)) > 0, 'trial panel was never shown')
    if m:
        need(m.group(2) == '0', 'texts overlapped the trial panel for %s frames' % m.group(2))
        need(m.group(3) == '0', 'old two-circle trial panel drawn for %s frames' % m.group(3))
        need(m.group(4) == '0', 'two texts shared a spot for %s frames' % m.group(4))
    # 예고 ~ 꺼짐: 글 칸에는 시험 글만, 한 번에 하나(같은 id 가 다시 떠도 되지만 다른 글은 없다)
    ids = []
    for l in L[i_omen:i_off + 1]:
        m2 = re.match(r"^\[ui\] slot t=\S+ id=(\S+) ", l)
        if m2: ids.append(m2.group(1))
    need(all(x.startswith('st_') for x in ids), 'non-trial text in the slot during the trial: %s' % [x for x in ids if not x.startswith('st_')])
    order = [x for x in ids if x in ('st_omen', 'st_rule', 'st_pass', 'st_fail')]
    need(order == sorted(order, key=['st_omen', 'st_rule', 'st_fail', 'st_pass'].index), 'trial texts out of order: %s' % order)
    need('st_omen' in ids, 'omen never reached the slot')
for l in L:
    if l.startswith('[ui] slot') or l.startswith('[trialhud]') or l.startswith('[ui] banner'):
        for w in ('왼쪽·오른쪽 원', '원 안으로', '분 중', '절반만', '18:00'):
            if w in l: bad.append("old trial text '%s': %s" % (w, l[:140]))
if opt == 'large':
    need(first(r"^\[trialhud\] panel .*rect=\d+,28,444,31 .*large=true") >= 0, 'large text panel is not 444x31 at y 28')
if opt == 'low':
    i_low = first(r"^\[trialhud\] say id=st_low t=\S+ '위험!' / '물러나세요 · 쓰러지면 시험에 져요'", i_panel)
    need(i_low > i_panel and (i_end < 0 or i_low < i_end), 'no low-health warning during the trial')
for b in bad: print('ERROR: ' + b)
print('%s: omen=%d panel=%d rule=%d end=%d result=%d off=%d %s' % (log.split('/')[-1], i_omen, i_panel, i_rule, i_end, i_res, i_off, 'win' if win else 'lose'))
sys.exit(1 if bad else 0)
PY
[ $? -eq 0 ] || bad=1; }

wipe
echo "== trialhud 1) on schedule: start 1:50, Sansin comes down at 2:20 (or a little later while a strong ghost lives)"
play sched --seed=1 --start-sec=110 --st-deity=deity_sansin --quit-at=215
judge sched deity_sansin any
grep -qE "^\[trialhud\] next .*'다음 · 신령의 시험 0:[0-9]0'" "$OUT/trialhud_sched_$TAG.log" || err "progress line never said '다음 · 신령의 시험 0:N0'"
grep -E "^\[trialhud\] next |stage_trial omen" "$OUT/trialhud_sched_$TAG.log" | head -4
echo "== trialhud 2) Sansin (debug start at 1:00)"
play san --seed=1 --start-sec=50 --trial-at=60 --st-deity=deity_sansin --quit-at=130
judge san deity_sansin any
echo "== trialhud 3) Yongwang, large text + touch"
play yong --seed=1 --start-sec=50 --trial-at=60 --st-deity=deity_yongwang --quit-at=130 --trial-hud-test=large,touch
judge yong deity_yongwang any large
echo "== trialhud 4) Chilseong, 12 s limit -> lost on time, low-health warning"
play chil --seed=1 --start-sec=50 --trial-at=60 --st-deity=deity_chilseong --quit-at=110 --trial-hud-test=low "--q-set=waves_stage1:stage_trial.duration_sec=12"
judge chil deity_chilseong fail low
wipe
[ "$bad" -eq 0 ] && echo "trial_hud_check OK"
exit $bad
