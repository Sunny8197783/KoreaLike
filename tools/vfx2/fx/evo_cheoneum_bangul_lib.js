// 천음방울(진화, M7) 공용 그리기: 방울(bangul_common)의 금 꼰 노끈 + 방울 가족을 '더 크게·더 밝게·한 겹 더'.
//   · 끈: 먹 테 + 2px 밝은 금 꼬임(Y/YM — 방울은 YM/YD) + 안쪽 4px 에 구슬 줄(YD 실 + 금 구슬) = 두 겹 결계
//   · 큰 방울(15×12 몸 + 보주 꼭지 + 흰 두 가닥 술) 사이사이 작은 방울(7×7) = 방울 꾸러미
//   · 흰 백(#f2ece0, 흰 무구 예약 백) = 하늘 소리(천음)의 뜨거운 심 — 소리 줄 앞머리·방울 빛·달리는 불 머리만
// 원 중심 = 판정 중심(무당 발) = 캔버스 원점. 픽셀 (ix, iy) 중심은 (ix + .5, iy + .5).
// 6색: 먹 #1a1a1a · 황 #6a4a12 #a97c1b #e8b931 #fff1b8 · 백 #f2ece0
import { hex, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { band, circle1, adiff, twist, glint, soundArc } from "./bangul_common.js";

export { band, circle1, adiff, twist, glint, soundArc };

export const C = {
  OUT: hex("#1a1a1a"), YD: hex("#6a4a12"), YM: hex("#a97c1b"), Y: hex("#e8b931"), YH: hex("#fff1b8"), W: hex("#f2ece0"),
};

/** 큰 방울 수: 판정 원이 클수록 늘어난다(진화 r116~214 → 5~8). 방울(3~7)보다 언제나 하나 이상 많다. */
export function bigCount(r) {
  return r < 124 ? 5 : r < 152 ? 6 : r < 185 ? 7 : 8;
}

/** 큰 방울 각: 머리 위에서 시작해 고르게. */
export function bigAngs(r) {
  const n = bigCount(r), v = [];
  for (let i = 0; i < n; i++) v.push(-Math.PI / 2 + (i * TAU) / n);
  return v;
}

/** 작은 방울 각: 큰 방울 사이 가운데. */
export function smallAngs(r) {
  const n = bigCount(r);
  return bigAngs(r).map((a) => a + Math.PI / n);
}

/** 캔버스 반폭: 끈 + 아래쪽 큰 방울(몸 12 + 술 7)·옆 소리 무늬(18px)까지 */
export const canvasR = (r) => Math.round(r) + 24;

/** 원 위 정수 픽셀(끈 가운데 줄) */
export function onRing(r, a) {
  return [Math.round(Math.cos(a) * (r - 1) - 0.5), Math.round(Math.sin(a) * (r - 1) - 0.5)];
}

// 큰 방울(천음 방울, 17 폭): 보주 꼭지 5줄 + 고리 2줄(끈이 지난다) + 몸 13줄(가운데 구슬 띠).
// o 외곽 · d 어둠 · m 중간 · y 금 · h 빛 · w 백 · s 입(틈) · . 비움
const B_TOP = [
  "........o........",
  ".......owo.......",
  "......owhwo......",
  "......ohyho......",
  ".......oyo.......",
  "......oy.yo......",
  ".......ooo.......",
];
const B_TOP_Y = 5;   // 고리 구멍(끈 자리) 줄
const B_BODY = [
  "......ooooo......",
  "....ooyhhhyoo....",
  "...oyhwwhyyyymo..",
  "..oyhwwhyyyyymo..",
  ".oyhwhhyyyyyyymo.",
  ".oyhhhyyyyyyymmo.",
  ".oyyyyyyyyyymmmo.",
  ".odhddhddhddhddo.",
  ".oyhyyyyyyyyymdo.",
  "..omyyyyyyyyymo..",
  "...omsssssssmo...",
  "....ommmmmmmo....",
  ".....ooooooo.....",
];
const MAP_REST = { o: "OUT", d: "YD", m: "YM", y: "Y", h: "YH", w: "YH", s: "OUT" };
const MAP_HOT = { o: "OUT", d: "YM", m: "Y", y: "YH", h: "W", w: "W", s: "YD" };
const MAP_GLOW = { o: "OUT", d: "YD", m: "YM", y: "Y", h: "YH", w: "W", s: "OUT" };

function stamp(p, rows, x0, y0, map) {
  for (let r = 0; r < rows.length; r++)
    for (let q = 0; q < rows[r].length; q++) {
      const ch = rows[r][q];
      if (ch !== ".") p.px(x0 + q, y0 + r, C[map[ch]]);
    }
}

/**
 * 큰 방울. (ax, ay) = 끈이 지나는 고리 구멍 자리. sw = 흔들림(px, 몸이 옆으로), lift = 친 순간 들림, heat 0 평시 · 1 빛 · 2 뜨거움.
 * 꼭지·고리(끈에 걸림, 고정) → 몸(흔들림만큼) → 흰 두 가닥 술(7px, 몸과 반대로 늦게).
 */
export function drawBig(p, ax, ay, sw, lift, heat) {
  const map = heat >= 2 ? MAP_HOT : heat === 1 ? MAP_GLOW : MAP_REST;
  const lx = ax - 8, ly = ay - B_TOP_Y - lift;
  stamp(p, B_TOP, lx, ly, map);
  const bx = lx + sw, by = ly + B_TOP.length;
  stamp(p, B_BODY, bx, by, map);
  // 술 두 가닥: 몸 아래 가운데 양옆(±1)에서 7px, 흔들림 반대로 늦게 · 끝은 금
  const sg = Math.sign(sw), tx = bx + 8, ty = by + B_BODY.length;
  const off = [0, 0, Math.abs(sw) > 1 ? -sg : 0, -sg, -sg, -sg * (Math.abs(sw) > 0 ? 2 : 1), -sg * (Math.abs(sw) > 0 ? 2 : 1)];
  const col = heat >= 2 ? [C.W, C.W, C.W, C.YH, C.YH, C.Y, C.YM] : [C.W, C.YH, C.YH, C.YH, C.Y, C.Y, C.YM];
  for (let k = 0; k < 7; k++) {
    p.px(tx - 1 + off[k], ty + k, col[k]);
    if (k < 5) p.px(tx + 1 + off[k], ty + k, k < 4 ? col[k] : C.Y);
  }
}

/** 큰 방울 몸 가운데(소리 무늬 중심) */
export function bigCenter(ax, ay, sw, lift) {
  return [ax + sw + 0.5, ay - B_TOP_Y - lift + B_TOP.length + 6];
}

// 작은 방울(9×7) + 고리 1줄
const S_ROWS = [
  "...o.o...",
  "..ooooo..",
  ".ohwyymo.",
  "ohwhyyymo",
  "oyyyyyymo",
  "odhddhddo",
  ".omsssmo.",
  "..ooooo..",
];
export function drawSmall(p, ax, ay, sw, heat) {
  const map = heat >= 2 ? MAP_HOT : heat === 1 ? MAP_GLOW : MAP_REST;
  // 고리 줄(첫 줄)은 끈에 고정, 몸은 흔들림만큼
  stamp(p, [S_ROWS[0]], ax - 4, ay - 1, map);
  stamp(p, S_ROWS.slice(1), ax - 4 + sw, ay, map);
}

/**
 * 천음 끈(판정 원): 바깥 먹 테(outline) + 2px 꼰 금(col(L, s, a) → 색) + 안쪽 구슬 꽃줄(garland).
 * 꽃줄 = 방울과 방울 사이를 안쪽으로 dip px 늘어진 구슬 줄(bead(s, a) → 색 | 0) — 판정 원 안에서 '두 겹 결계'·'방울 꾸러미'로 읽힌다(방울은 한 겹).
 * hang = 꽃줄이 매달리는 각(방울 자리, 오름차순 아니어도 됨).
 */
export function cord2(p, r, col, outline, bead, hang, dip = 5) {
  if (outline) for (const q of band(r + 1, 1)) if (q.L === 0) p.px(q.x, q.y, C.OUT);
  for (const q of band(r, 2)) {
    const c = col(q.L, q.s, q.a);
    if (c) p.px(q.x, q.y, c);
  }
  if (bead && hang) for (const q of garland(r, hang, dip)) {
    const c = bead(q.s, q.a);
    if (c) p.px(q.x, q.y, c);
  }
}

const gcache = new Map();
/** 꽃줄 픽셀(1px, 8-연결, L자 모서리 없음): [{x, y, a, s}] — s = 꽃줄 따라 센 픽셀 번호 */
export function garland(r, hang, dip) {
  const key = r + ":" + dip + ":" + hang.map((a) => a.toFixed(4)).join(",");
  let v = gcache.get(key);
  if (v) return v;
  const hs = hang.map((a) => ((a % TAU) + TAU) % TAU).sort((x, y) => x - y);
  const raw = [];
  for (let i = 0; i < hs.length; i++) {
    const a0 = hs[i], a1 = i + 1 < hs.length ? hs[i + 1] : hs[0] + TAU;
    const steps = Math.ceil((a1 - a0) * r * 6);
    for (let k = 0; k < steps; k++) {
      const u = k / steps, a = a0 + (a1 - a0) * u, rr = r - 3.5 - dip * Math.sin(Math.PI * u);
      const x = Math.floor(Math.cos(a) * rr), y = Math.floor(Math.sin(a) * rr);
      const last = raw[raw.length - 1];
      if (!last || last.x !== x || last.y !== y) raw.push({ x, y, a });
    }
  }
  // 픽셀 퍼펙트: 앞뒤가 대각으로 이어지는 L자 가운데 점을 뺀다
  v = [];
  for (let i = 0; i < raw.length; i++) {
    const a = v[v.length - 1], b = raw[i], c = raw[(i + 1) % raw.length];
    if (a && Math.abs(a.x - c.x) === 1 && Math.abs(a.y - c.y) === 1 && (b.x === a.x || b.y === a.y)) continue;
    v.push(b);
  }
  v.forEach((q, i) => (q.s = i));
  gcache.set(key, v);
  return v;
}

/** 구슬 줄 기본 무늬(5px 한 마디): 금 구슬 · 중간 · 어둠 실 · 어둠 실 · 중간 */
export const beadRest = (s) => {
  const k = ((s % 5) + 5) % 5;
  return k === 0 ? C.Y : k === 1 || k === 4 ? C.YM : C.YD;
};

/** 1px 선(브레젠험) */
export function line(p, x0, y0, x1, y1, c) {
  x0 = Math.round(x0); y0 = Math.round(y0); x1 = Math.round(x1); y1 = Math.round(y1);
  const dx = Math.abs(x1 - x0), dy = -Math.abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1;
  let e = dx + dy;
  for (;;) {
    p.px(x0, y0, c);
    if (x0 === x1 && y0 === y1) break;
    const e2 = 2 * e;
    if (e2 >= dy) { e += dy; x0 += sx; }
    if (e2 <= dx) { e += dx; y0 += sy; }
  }
}

/** 점선 1px 원: keep(k) 가 참인 호 길이 k 만 */
export function dotted(p, rr, c, keep) {
  for (const q of circle1(rr)) {
    const k = Math.floor(((q.a + Math.PI) / TAU) * rr * TAU);
    if (keep(k)) p.px(q.x, q.y, c);
  }
}
