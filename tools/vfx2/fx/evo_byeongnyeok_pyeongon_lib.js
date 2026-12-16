// 벽력편곤(evo_byeongnyeok_pyeongon) 공용 — 색 6개 · 번개 줄기 · 막대(외곽 포함) · 몸 상자 가림.
// 편곤(pyeongon_swing.js)의 붉은 칠·쇠 도리깨 집안 모양을 그대로 잇고, 진화의 표지는 '금빛 벼락'(hw 금 + 금백 심)이다.
// 6색: 외곽 #1a1a1a · 적 2단(#8c1f22 #c8322d) · 금 #e8b931 · 금백 #fff1b8(뜨거운 심) · 쇠 #544a6b.
import { hex, clamp, Rng, bolt, forks } from "../../vendor/pixelfx/src/core/index.js";

export const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), GD: hex("#e8b931"), HT: hex("#fff1b8"), FE: hex("#544a6b"),
};

export const rad = (d) => (d * Math.PI) / 180;
export const pol = (a, d) => [Math.cos(a) * d, Math.sin(a) * d];

// 무당 몸 상자(화면 기준, 발 = 0,0). 16 방향 회전각을 setAngle 로 넣으면 지역 좌표 → 화면 좌표로 바꿔 검사한다.
let CA = 1, SA = 0, BOX = null;
export function setAngle(a) { CA = Math.cos(a || 0); SA = Math.sin(a || 0); }
/** 몸 상자: {ox, oy} = 발 위치(지역 좌표 원점 기준 화면 오프셋). null 이면 가리지 않는다. */
export function setBody(box) { BOX = box; }
export const toScreen = (x, y) => [x * CA - y * SA, x * SA + y * CA];
export const fromScreen = (sx, sy) => [sx * CA + sy * SA, -sx * SA + sy * CA];
export const inBody = (x, y) => {
  if (!BOX) return false;
  const [sx, sy] = toScreen(x, y);
  const dx = sx - BOX.ox, dy = sy - BOX.oy;
  return Math.abs(dx) <= 8 && dy > -46 && dy < 3;
};

/** 두께 w 의 막대(외곽 1px 포함). colFn(u 0..1 길이, s -1..1 가로) → 색. 몸 상자 안은 비운다. */
export function bar(p, ax, ay, bx, by, w, colFn, outline = true) {
  const dx = bx - ax, dy = by - ay, L = Math.hypot(dx, dy) || 1, ux = dx / L, uy = dy / L, nx = -uy, ny = ux;
  const hw = w / 2 + (outline ? 1 : 0);
  p.shade(Math.min(ax, bx) - hw - 1, Math.min(ay, by) - hw - 1, Math.max(ax, bx) + hw + 1, Math.max(ay, by) + hw + 1, (x, y) => {
    const rx = x - ax, ry = y - ay, along = rx * ux + ry * uy, side = rx * nx + ry * ny;
    if (along < -0.5 || along > L + 0.5 || Math.abs(side) > hw || inBody(x, y)) return;
    if (outline && (Math.abs(side) > w / 2 || along < 0 || along > L)) return C.OUT;
    return colFn(clamp(along / L), side / (w / 2 || 1));
  });
}

/** 점열 경로에서 가장 가까운 선분까지 거리(지역 좌표 — 회전해도 거리는 같다 → 1배 격자에서 고르게 찍힌다). */
function distPath(pts, x, y) {
  let best = 1e9, bu = 0;
  for (let i = 1; i < pts.length; i++) {
    const [ax, ay] = pts[i - 1], [bx, by] = pts[i], dx = bx - ax, dy = by - ay, L2 = dx * dx + dy * dy || 1e-9;
    const u = clamp(((x - ax) * dx + (y - ay) * dy) / L2), px = ax + dx * u - x, py = ay + dy * u - y, d = px * px + py * py;
    if (d < best) { best = d; bu = (i - 1 + u) / (pts.length - 1); }
  }
  return [Math.sqrt(best), bu];
}

/**
 * 번개 줄기 한 가닥. 굵기 w(심 포함 금 폭) — w 3: 금 3px + 금백 심 1px(+먹 외곽), w 1: 금 1px(+먹 외곽).
 * col(u) 로 끝쪽 식힘을 줄 수 있다(u 0 시작 → 1 끝). outline=false 면 먹 외곽 없이(붉은 띠 위).
 */
export function drawBolt(p, pts, w, { outline = true, core = C.HT, mid = C.GD, tail = null, coreHalf = 0.55, taper = 0 } = {}) {
  let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
  for (const [x, y] of pts) { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y); }
  const hw = w / 2, ho = hw + (outline ? 1 : 0);
  p.shade(x0 - ho - 1, y0 - ho - 1, x1 + ho + 1, y1 + ho + 1, (x, y) => {
    if (inBody(x, y)) return;
    const [d, u] = distPath(pts, x, y);
    // taper: 시작 쪽(u < taper)은 가늘게 — 하늘에서 들어오는 끝이 칼로 자른 듯 끊기지 않게
    const tw = taper > 0 && u < taper ? (u < taper * 0.5 ? 0.5 : Math.min(hw, 1.5)) : hw;
    if (d > tw + (outline ? 1 : 0) + 0.05) return;
    if (d > tw + 0.05) return C.OUT;
    if (w >= 2.5 && d <= Math.min(coreHalf, tw - 0.45)) return tail && u > 0.7 ? mid : core;
    return tail && u > 0.75 ? tail : mid;
  });
}

/** 작은 픽셀 글리프(점 목록 [[x,y],...])를 먹 외곽(8 이웃)과 함께 찍는다. col(x, y) 또는 색. */
export function glyph(p, pts, x, y, col) {
  const X = Math.round(x), Y = Math.round(y);
  for (const [gx, gy] of pts) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) p.px(X + gx + dx, Y + gy + dy, C.OUT);
  for (const [gx, gy] of pts) p.px(X + gx, Y + gy, typeof col === "function" ? col(gx, gy) : col);
}
/** 벼락 글리프 5×8(경직 표식). */
export const ZAP = (() => {
  const rows = ["...##", "..##.", ".##..", "#####", "..##.", ".##..", "##...", "#...."];
  const out = [];
  rows.forEach((row, y) => [...row].forEach((ch, x) => { if (ch === "#") out.push([x, y]); }));
  return out;
})();

/** 벼락 경로(정수 좌표로 반올림) + 곁가지. */
export function boltPath(seed, x0, y0, x1, y1, jag = 0.24, depth = 4) {
  const r = new Rng(seed);
  return bolt(r, x0, y0, x1, y1, { jag, depth });
}
export function boltForks(seed, path, count, len, spread = 0.9) {
  const r = new Rng(seed * 7 + 3);
  return forks(r, path, { count, len, jag: 0.3, spread });
}
