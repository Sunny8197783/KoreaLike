// 소금 결계(M7) 공용: 판정 원 둘레에 서는 소금 결정 울타리의 결정 배치·그리기.
// 설치 시트(sogeum_ring)와 지속 루프 시트(sogeum_barrier)가 같은 씨앗으로 같은 자리에 결정을 세운다 → 넘어갈 때 튀지 않는다.
// 결정 = 굵은 소금: 뾰족한 각기둥(울타리 말뚝)과 작은 정육면체 알갱이가 번갈아 선다. 빛은 왼쪽 위.
// 6색: 먹 테 #1a1a1a · 그늘 면 #544a6b(mk) · 흩은 소금 #b29d76(hj) · 옆면 #d6cfc1(bk) · 윗면 #f2ece0(bk) · 반짝 #fff1b8(hw).
import { hex, clamp, rand, TAU } from "../../vendor/pixelfx/src/core/index.js";

export const C = {
  OUT: hex("#1a1a1a"), SH: hex("#544a6b"), MD: hex("#b29d76"),
  LT: hex("#d6cfc1"), WH: hex("#f2ece0"), GL: hex("#fff1b8"),
};
export const A0 = -Math.PI / 2;

/** 결정 여백(캔버스): 위로 선 결정 키 + 반짝임. */
export const pad = (r) => Math.round(clamp(r * 0.06, 0, 4)) + 13;

/** 반경 r 둘레의 결정 목록(y 순: 먼 것부터). */
export function crystals(r, seed) {
  const small = r < 40;
  const gap = small ? 6.5 : r < 90 ? 7.5 : 8.5;
  const n = Math.max(8, Math.round((TAU * r) / gap));
  const out = [];
  for (let i = 0; i < n; i++) {
    const a = A0 + (TAU * (i + (rand(seed, i, 1) - 0.5) * 0.35)) / n;
    const x = Math.round(Math.cos(a) * r), y = Math.round(Math.sin(a) * r);
    const big = i % 2 === 0;
    const cr = { i, a, x, y, kind: big ? "prism" : "cube" };
    if (big) {
      const tall = rand(seed, i, 2) < 0.3;
      cr.hw = small ? 1 : rand(seed, i, 3) < 0.65 ? 2 : 1;
      cr.h = (small ? 4 : 6) + Math.floor(rand(seed, i, 4) * (small ? 2 : 3)) + (tall && !small ? 2 : 0) + (r >= 140 ? 2 : r >= 100 ? 1 : 0);
      // 바깥으로 벌어진 말뚝: 좌우 둘레의 결정은 바깥쪽으로 기운다(밀어내는 울타리)
      cr.lean = Math.round(Math.cos(a) * (small ? 1.2 : 2.4) + (rand(seed, i, 5) - 0.5) * 1.2);
      cr.twin = !small && rand(seed, i, 6) < 0.45;      // 곁에 작은 결정 하나
    } else {
      cr.s = small ? 2 : rand(seed, i, 7) < 0.5 ? 3 : 2;
    }
    out.push(cr);
  }
  return out.sort((p, q) => p.y - q.y || p.x - q.x);
}

// 결정 한 개의 픽셀 지도: key "x,y" → 'W'|'L'|'S'|'T'(꼭대기)
function prismMap(hw, h, lean, grow) {
  const m = new Map();
  const H = Math.max(1, Math.round(h * grow));
  for (let x = -hw; x <= hw; x++) {
    const top = -H + Math.min(H - 1, Math.round(Math.abs(x) * (hw === 1 ? 2 : 1.6)));
    for (let y = top; y <= 0; y++) {
      const sx = x + Math.round((lean * -y) / Math.max(H, 1));
      let k;
      if (y === top && x === 0) k = "T";
      else if (x < 0) k = y === 0 ? "L" : "W";
      else if (x === 0) k = y < top + 2 ? "W" : y === 0 ? "S" : "L";
      else k = x === hw && hw > 1 ? "S" : y === 0 ? "S" : "L";
      if (hw === 1 && x === 1 && y > top + 1) k = y >= -1 ? "S" : "L";
      m.set(sx + "," + y, k);
    }
  }
  return m;
}
function cubeMap(s, grow) {
  const m = new Map();
  const S = Math.max(1, Math.round(s * grow));
  const w = S + 1;
  const topH = Math.max(1, Math.round(S * 0.67));
  for (let x = 0; x < w; x++) {
    for (let y = -(S + topH) + 1; y <= 0; y++) {
      let k;
      if (y <= -S) k = "W";                         // 윗면
      else k = x === w - 1 ? "S" : "L";             // 앞면 / 오른 그늘
      if (y === 0 && x === w - 1) k = "S";
      m.set(x - Math.floor(w / 2) + "," + y, k);
    }
  }
  return m;
}

/**
 * 결정 그리기. mode 0 평소 · 1 빛을 받음(빛 물결) · 2 달아오름(첫 착지 프레임).
 * grow 0..1.2 = 솟는 정도(1 = 다 선 키).
 */
export function drawCrystal(p, cr, mode = 0, grow = 1) {
  if (grow <= 0.05) return;
  const maps = [];
  if (cr.kind === "prism") {
    if (cr.twin) maps.push([cubeMap(2, grow), cr.x + (cr.lean >= 0 ? -cr.hw - 2 : cr.hw + 2), cr.y + 1]);
    maps.push([prismMap(cr.hw, cr.h, cr.lean, grow), cr.x, cr.y]);
  } else maps.push([cubeMap(cr.s, grow), cr.x, cr.y]);
  for (const [m, ox, oy] of maps) {
    // 먹 테(4방향) 먼저
    for (const key of m.keys()) {
      const [x, y] = key.split(",").map(Number);
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        if (!m.has(x + dx + "," + (y + dy))) p.px(ox + x + dx, oy + y + dy, C.OUT);
      }
    }
    for (const [key, k] of m) {
      const [x, y] = key.split(",").map(Number);
      let c;
      if (mode === 2) c = k === "S" ? C.LT : k === "L" ? C.WH : C.GL;
      else if (mode === 1) c = k === "S" ? C.LT : k === "L" ? C.WH : k === "T" ? C.GL : C.WH;
      else c = k === "S" ? C.SH : k === "L" ? C.LT : C.WH;
      p.px(ox + x, oy + y, c);
    }
  }
}

/** 결정 꼭대기. */
export function tipOf(cr) {
  if (cr.kind === "prism") return [cr.x + cr.lean, cr.y - cr.h];
  return [cr.x, cr.y - Math.round(cr.s * 1.67)];
}
/** 반짝임 자리: 결정 밝은 면 위쪽(몸 위에 얹혀 꼭대기 십자 = 묘비 십자로 읽히지 않게). */
export function glintOf(cr) {
  if (cr.kind === "prism") {
    const y = -Math.max(2, Math.round(cr.h * 0.6));
    return [cr.x - 1 + Math.round((cr.lean * -y) / cr.h), cr.y + y];
  }
  return [cr.x - 1, cr.y - cr.s];
}
/** 대각 반짝임(×): 가운데 c0, 대각 c1, arm 2면 십자 끝 한 칸씩 더. */
export function xglint(p, x, y, arm, c0 = C.GL, c1 = C.WH) {
  x = Math.round(x); y = Math.round(y);
  p.px(x + 1, y + 1, c1); p.px(x - 1, y - 1, c1); p.px(x + 1, y - 1, c1); p.px(x - 1, y + 1, c1);
  if (arm >= 2) { p.px(x + 2, y, c1); p.px(x - 2, y, c1); p.px(x, y + 2, c1); p.px(x, y - 2, c1); }
  p.px(x, y, c0);
}

/** 십자 반짝임. */
export function star(p, x, y, arm, c1 = C.GL, c2 = C.WH, core = C.GL) {
  x = Math.round(x); y = Math.round(y);
  for (let k = 1; k <= arm; k++) {
    const c = k === 1 ? c1 : c2;
    p.px(x + k, y, c); p.px(x - k, y, c); p.px(x, y + k, c); p.px(x, y - k, c);
  }
  p.px(x, y, core);
}

/**
 * 둘레의 흩은 소금 줄(판정 경계 1px + 바깥 먹 받침). lit(a) → 0 평소 · 1 밝게 · 2 가장 밝게.
 * keep(a) false 인 각은 건너뛴다(아직 안 내려앉은 곳).
 */
export function saltLine(p, r, seed, lit = () => 0, keep = () => true) {
  const n = Math.ceil(TAU * r * 1.6);
  const done = new Set();
  const pts = [];
  for (let k = 0; k < n; k++) {
    const a = A0 + (TAU * k) / n;
    const x = Math.round(Math.cos(a) * r), y = Math.round(Math.sin(a) * r);
    const key = x + "," + y;
    if (done.has(key)) continue;
    done.add(key);
    pts.push([x, y, a]);
  }
  // 마디(3~6px)마다 색이 바뀌고, 가끔 한 칸 빈다 → 알갱이 줄
  const arcLen = (a) => ((a - A0 + TAU) % TAU) * r;
  const segOf = (a) => Math.floor(arcLen(a) / 4.5);
  for (const [x, y, a] of pts) {
    if (!keep(a)) continue;
    const s = segOf(a);
    const inSeg = arcLen(a) - s * 4.5;
    if (inSeg < 1 && rand(seed, s, 31) < 0.4) continue;      // 마디 사이 틈
    // 바깥 먹 받침(밖으로 1px)
    const ox = Math.round(Math.cos(a) * (r + 1)), oy = Math.round(Math.sin(a) * (r + 1));
    if (ox + "," + oy !== x + "," + y && !done.has(ox + "," + oy)) p.px(ox, oy, C.OUT);
  }
  for (const [x, y, a] of pts) {
    if (!keep(a)) continue;
    const s = segOf(a);
    const inSeg = arcLen(a) - s * 4.5;
    if (inSeg < 1 && rand(seed, s, 31) < 0.4) continue;
    const L = lit(a);
    let c = rand(seed, s, 32) < 0.45 ? C.MD : C.LT;
    if (L === 1) c = C.WH;
    else if (L >= 2) c = C.GL;
    p.px(x, y, c);
  }
}
