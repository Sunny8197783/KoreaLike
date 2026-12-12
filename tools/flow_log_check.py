#!/usr/bin/env python
"""스테이지 1 흐름 로그 검사(재설계 M5 반복 2 통합). tools/godot_check.sh 가 부른다(로그 = --autotest 판 하나).

사용: python tools/flow_log_check.py <로그> [--first=1|0] [--evos=N] [--first-evo=초] [--until=초]
  --first=1     첫 실전(콜드 오픈 뒤): 이야기 줄 전부("lines n=12 first=true"). 0 = 그 뒤 판: first_run_only 를 뺀 9줄 first=false. 없으면 줄 수는 안 본다.
  --evos=N      10:00 까지 진화(결합 포함) N 번 이상(성장 보장 G8). --first-evo=초: 첫 진화가 이 시각 안.
  --until=초    로그가 끝난 게임 시각(그 앞에 때가 된 줄만 요구, 기본 = 마지막 [autotest] t= 또는 900)
판정(어긋나면 "ERROR: flow …" — godot_check 오류 집계에 잡힌다):
  1) 글 칸(design 04 '글 칸'): [ui] slot 줄마다 y ≥ 60 · 아래 끝 ≤ 88 · 폭 ≤ 260 (흑룡 글 dragon_* 만 아래 자리 y 284~312 도 됨) · 2.65초 이하 · 잘림(CUT) 없음
  2) 한 번에 한 목소리: 이야기 줄([story] line)이 말하는 동안 순위 4 미만 글이 새로 뜨지 않는다(4·5 = 전환·위험은 끼어듦)
  3) 같은 말 한 번: 이야기 줄에 promise 가 있으면 글 칸 'goal'("10:00까지 버티세요")은 없다
  4) 첫 판 시각 줄(belly 3.6 · promise 12 · motive 25 · souls 45)이 제때(+4초 안) 나온다. 둘째 판은 promise 만
  5) 3막: 띠([waves] banner 3막)와 음악([music] act … -> jd_danmori)이 같은 초(±1), 6:20 안
  6) 진화 보장(옵션)
마지막에 한 줄 "[flow_check] …". 종료 코드 0 = 통과.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def secs(s):
    m, x = s.split(":")
    return int(m) * 60 + int(x)


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    opt = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    with open(sys.argv[1], encoding="utf-8", errors="replace") as f:
        L = [x.rstrip("\r\n") for x in f]
    with open(os.path.join(HERE, "..", "data", "waves_stage1.json"), encoding="utf-8") as f:
        W = json.load(f)
    durs = {l["id"]: float(l.get("sec", 3.0)) for l in W["story"]["lines"]}
    timed = [(l["id"], float(l["time_sec"]), bool(l.get("first_run_only", False))) for l in W["story"]["lines"] if "time_sec" in l]
    errs = []
    ts = [float(m.group(1)) for x in L for m in [re.match(r"^\[autotest\] t=([\d.]+)", x)] if m]
    until = float(opt.get("until", ts[-1] if ts else 900))
    slots = []
    for x in L:
        m = re.match(r"^\[ui\] slot t=([\d.]+) id=(\S+) prio=(\d) rect=(-?\d+),(-?\d+),(\d+),(\d+) sec=([\d.]+) (.*)$", x)
        if m:
            slots.append((float(m.group(1)), m.group(2), int(m.group(3)), int(m.group(5)), int(m.group(6)), int(m.group(7)), float(m.group(8)), m.group(9)))
    lines = [(float(m.group(1)), m.group(2)) for x in L for m in [re.match(r"^\[story\] line t=([\d.]+) id=(\S+)", x)] if m]
    yields = [(m.group(1), float(m.group(2)), float(m.group(3))) for x in L for m in [re.match(r"^\[story\] yield id=(\S+) left=([\d.]+) t=([\d.]+)", x)] if m]
    for t, i, p, y, w, h, s, txt in slots:
        low = i.startswith("dragon_") and y >= 284 and y + h <= 312     # 흑룡 글만: 용이 위 칸에 걸리면 이야기 줄 위 자리
        if (y < 60 or y + h > 88 or w > 260) and not (low and w <= 260):
            errs.append("slot %s at %.1f out of the one-slot box (y=%d h=%d w=%d)" % (i, t, y, h, w))
        if s > 2.65:
            errs.append("slot %s at %.1f stays %.1fs (> 2.6)" % (i, t, s))
        if txt.endswith(" CUT"):
            errs.append("slot %s at %.1f text was cut: %s" % (i, t, txt))
    for t0, i in lines:
        end = t0 + durs.get(i, 3.0)
        for yi, left, yt in yields:
            if yi == i and t0 <= yt <= end:
                end = yt                      # 그 뒤는 위급한 글이 먼저 — 이어 말하는 구간은 보지 않는다
        for s in slots:
            if t0 + 0.15 < s[0] < end - 0.15 and s[2] < 4:
                errs.append("two voices: slot %s (prio %d) started at %.1f while story line %s was speaking" % (s[1], s[2], s[0], i))
    ids = [i for _, i in lines]
    m = [re.match(r"^\[story\] lines n=(\d+) first=(\w+)", x) for x in L]
    m = [x for x in m if x]
    n, first = (int(m[0].group(1)), m[0].group(2) == "true") if m else (0, False)
    if not m:
        errs.append("no '[story] lines' line")
    if "first" in opt:
        all_n = len(W["story"]["lines"])
        few_n = len([1 for l in W["story"]["lines"] if not l.get("first_run_only", False)])
        want = (all_n, True) if opt["first"] == "1" else (few_n, False)
        if (n, first) != want:
            errs.append("story lines n=%d first=%s (want n=%d first=%s)" % (n, first, want[0], want[1]))
    for i, at, fr in timed:
        if fr and not first:
            if i in ids:
                errs.append("first-run-only story line '%s' spoke on a later run" % i)
            continue
        if at + 4.0 > until:
            continue
        got = [t for t, k in lines if k == i]
        if not got:
            errs.append("story line '%s' (%.0fs) never spoke" % (i, at))
        elif got[0] > at + 4.0:
            errs.append("story line '%s' spoke at %.1f (want %.1f..+4)" % (i, got[0], at))
    if m and any(s[1] == "goal" for s in slots):
        errs.append("goal slot repeats the story line 'promise'")
    ban = [secs(x.split()[1]) for x in L if re.match(r"^\[waves\] \d+:\d\d banner 3막", x)]
    act = [secs(x.split()[1]) for x in L if re.match(r"^\[music\] \d+:\d\d act \S+ -> jd_danmori", x)]
    if until >= 381:
        if not ban or not act:
            errs.append("act 3 banner/music missing (banner %s music %s)" % (ban, act))
        elif abs(ban[0] - act[0]) > 1 or ban[0] > 381:
            errs.append("act 3 banner at %ds, music at %ds (want same second, <= 6:20)" % (ban[0], act[0]))
    evo = [x for x in L if re.match(r"^\[build\] t=10:00 ", x)]
    ev_s = "-"
    if evo:
        k = re.search(r" evo=(\d+) first_evo=(\S+)", evo[0])
        if k:
            ev_s = "%s@%s" % (k.group(1), k.group(2))
            if int(k.group(1)) < int(opt.get("evos", "0")):
                errs.append("only %s evolutions by 10:00 (want >= %s, growth guard)" % (k.group(1), opt["evos"]))
            if "first-evo" in opt and (k.group(2) == "-" or secs(k.group(2)) > float(opt["first-evo"])):
                errs.append("first evolution %s (want <= %ss)" % (k.group(2), opt["first-evo"]))
    elif "evos" in opt:
        errs.append("no [build] t=10:00 line")
    print("[flow_check] %s slots=%d story=%d/%d first=%s yields=%d act3=%s/%s evo=%s" % ("OK" if not errs else "FAIL", len(slots), len(lines), n, first,
        len(yields), ban[0] if ban else "-", act[0] if act else "-", ev_s))
    for e in errs:
        print("ERROR: flow %s" % e)
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())
