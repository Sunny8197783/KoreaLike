#!/usr/bin/env bash
# 웹 빌드(GitHub Pages 용): 본 묶음 index.pck + 소리 묶음 index.audio.pck.
# GitHub 은 파일 하나에 100MB 까지만 받는다 → 소리(assets/music·assets/sfx 의 *.ogg — 색인 json 은 본 묶음에 남는다)는 Web 프리셋에서 빼고(export_presets exclude_filter)
# tests/web_audio_pack.gd 로 따로 묶는다. index.html 은 두 묶음을 함께 받은 뒤 엔진을 시작하도록 고치고,
# 게임 쪽 autoload/web_packs.gd 가 맨 먼저 소리 묶음을 붙인다.
# 사용: bash tools/build_web.sh [출력 폴더, 기본 build/web]   (환경: GODOT)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-/c/Users/김태양/Desktop/Godot_v4.7.2-stable_win64_console.exe}"
OUT="${1:-$ROOT/build/web}"
mkdir -p "$OUT"
rm -f "$OUT"/index.*

echo "== 1/3 본 묶음 내보내기 → $OUT"
"$GODOT" --headless --path "$ROOT/game" --export-release "Web" "$OUT/index.html" > "$OUT/../web_export.log" 2>&1 || { tail -20 "$OUT/../web_export.log"; exit 1; }

echo "== 2/3 소리 묶음"
"$GODOT" --headless --path "$ROOT/game" --script res://tests/web_audio_pack.gd -- --out="$OUT/index.audio.pck" 2>&1 | grep -E "web_audio_pack|ERROR" || true
[ -s "$OUT/index.audio.pck" ] || { echo "ERROR: 소리 묶음이 없다"; exit 1; }

echo "== 3/3 index.html 고치기(두 묶음을 받은 뒤 시작)"
python - "$OUT" <<'EOF'
import os, re, sys, json
out = sys.argv[1]
p = os.path.join(out, "index.html")
s = open(p, encoding="utf-8").read()
# 1) 받을 크기(진행 막대) 에 소리 묶음을 더한다
m = re.search(r"const GODOT_CONFIG = (\{.*?\});\n", s)
cfg = json.loads(m.group(1))
cfg["fileSizes"]["index.audio.pck"] = os.path.getsize(os.path.join(out, "index.audio.pck"))
s = s[:m.start(1)] + json.dumps(cfg, separators=(",", ":")) + s[m.end(1):]
# 2) engine.startGame({...}) → 본 묶음·소리 묶음을 함께 받은 뒤 engine.start
start = s.index("engine.startGame({")
body_open = start + len("engine.startGame(")
end = s.index("}).then(() => {", body_open)
opts = s[body_open:end + 1]                      # { 'onProgress': ... }
new = ("engine.config.update(" + opts + ");\n"
       "\t\tconst exe = GODOT_CONFIG['executable'];\n"
       "\t\tPromise.all([\n"
       "\t\t\tengine.init(exe),\n"
       "\t\t\tengine.preloadFile(exe + '.pck', exe + '.pck'),\n"
       "\t\t\tengine.preloadFile(exe + '.audio.pck', exe + '.audio.pck'),\n"
       "\t\t]).then(() => engine.start({ 'args': ['--main-pack', exe + '.pck'] })")
s = s[:start] + new + s[end + 1:]
assert "engine.startGame(" not in s
open(p, "w", encoding="utf-8", newline="\n").write(s)
print("index.html: 소리 묶음 %.1f MB 추가" % (cfg["fileSizes"]["index.audio.pck"] / 1048576))
EOF
touch "$OUT/.nojekyll"
ls -l "$OUT" | awk 'NR>1 {printf "%10.1f MB  %s\n", $5/1048576, $9}'
big=$(find "$OUT" -type f -size +95M | head -1)
[ -z "$big" ] || { echo "ERROR: 95MB 가 넘는 파일: $big"; exit 1; }
echo "build_web OK"
