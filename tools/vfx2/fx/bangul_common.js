// 방울(M7) 공용 그리기: 판정 원 위 '방울 끈'(꼰 노끈 2px) · 금 방울 세 개 · 소리 무늬. bangul_beat / bangul_field 가 같이 쓴다.
// 원 중심 = 판정 중심(무당 발) = 캔버스 원점(픽셀 모서리). 픽셀 (ix, iy) 의 중심은 (ix + .5, iy + .5).
// 6색: 먹 외곽 #1a1a1a · 황 #6a4a12 #a97c1b #e8b931 #fff1b8 · 한지 #e9dcc0(흰 무구 소리 줄).
import { hex, TAU } from "../../vendor/pixelfx/src/core/index.js";

export const C = {
  OUT: hex("#1a1a1a"), YD: hex("#6a4a12"), YM: hex("#a97c1b"), Y: hex("#e8b931"), YH: hex("#fff1b8"), HJ: hex("#e9dcc0"),
};

// 방울 셋: 위(머리 위) · 오른쪽 아래 · 왼쪽 아래 — 판정 원을 셋으로 나눈다.
export const BELL_ANG = [-Math.PI / 2, Math.PI / 6, (5 * Math.PI) / 6];

/** 판정 반경(크기 사다리 칸)마다 방울 수: 원이 커질수록(레벨·도량) 방울이 늘어 '세졌다'가 개수로도 읽힌다.
 *  r076·r083 = 3 (Lv1) · r091 = 4 (Lv2~5) · r098·r107 = 5 (Lv6~8) · r117·r129 = 6 · 그 위 7. */
export function bellCount(r) {
  return r < 88 ? 3 : r < 95 ? 4 : r < 112 ? 5 : r < 135 ? 6 : 7;
}

/** 방울 각: 머리 위에서 시작해 원을 고르게 나눈다(3개면 예전 BELL_ANG 과 같다). */
export function bellAngs(r) {
  const n = bellCount(r), v = [];
  for (let i = 0; i < n; i++) v.push(-Math.PI / 2 + (i * TAU) / n);
  return v;
}

/** 캔버스 반폭: 끈 + 아래쪽에 매달린 방울(13px)·옆 소리 무늬(14px)까지 */
export const canvasR = (r) => Math.round(r) + 16;

const cache = new Map();

/** 판정 원 둘레의 띠 픽셀: 중심 거리 d 가 (r - w, r] 인 픽셀. [{x, y, a(각), s(호 길이 px), L(바깥 0 · 안쪽 1 …)}] */
export function band(r, w) {
  const key = r * 100 + w;
  let v = cache.get(key);
  if (v) return v;
  v = [];
  const R = Math.ceil(r) + 1;
  for (let iy = -R; iy < R; iy++)
    for (let ix = -R; ix < R; ix++) {
      const cx = ix + 0.5, cy = iy + 0.5, d = Math.hypot(cx, cy);
      if (d > r || d <= r - w) continue;
      const a = Math.atan2(cy, cx);
      v.push({ x: ix, y: iy, a, s: Math.floor(((a + Math.PI) / TAU) * TAU * r), L: Math.floor(r - d) });
    }
  cache.set(key, v);
  return v;
}

/** 1px 맑은 원(8-연결, 겹침 없음): 팔분원 대칭. [{x, y, a}] */
export function circle1(r) {
  const key = -(r * 100) - 7;
  let v = cache.get(key);
  if (v) return v;
  const seen = new Set();
  v = [];
  const add = (x, y) => {
    const k = (x + 4096) * 8192 + (y + 4096);
    if (seen.has(k)) return;
    seen.add(k);
    v.push({ x, y, a: Math.atan2(y + 0.5, x + 0.5) });
  };
  const lim = r / Math.SQRT2 + 0.5;
  for (let ix = 0; ix + 0.5 <= lim; ix++) {
    const iy = Math.round(Math.sqrt(Math.max(0, r * r - (ix + 0.5) ** 2)) - 0.5);
    for (const [x, y] of [[ix, iy], [iy, ix]]) {
      add(x, y); add(-1 - x, y); add(x, -1 - y); add(-1 - x, -1 - y);
    }
  }
  cache.set(key, v);
  return v;
}

/** 각도 차(−π..π) */
export const adiff = (a, b) => {
  let d = a - b;
  d -= Math.round(d / TAU) * TAU;
  return d;
};

/** 방울 끈이 지나는 점(방울이 매달리는 곳): 원 위 정수 픽셀 */
export function bellAnchor(r, i) {
  const a = bellAngs(r)[i];
  return [Math.round(Math.cos(a) * (r - 1) - 0.5), Math.round(Math.sin(a) * (r - 1) - 0.5)];
}

// 방울(구슬 방울, 11×13): 고리 3줄(끈이 구멍을 지난다) + 몸 10줄. o 외곽 · d 어둠 · m 중간 · y 금 · h 빛 · s 입(틈) · . 비움
const LOOP = [
  "....ooo....",
  "...oy.yo...",
  "....oyo....",
];
const BODY = [
  "...ooooo...",
  ".ooyhhyyoo.",
  "oyhhhyyyymo",
  "oyhhyyyyymo",
  "oyyyyyyymmo",
  "odddddddddo",
  "oymmmmmmmdo",
  ".omsssssmo.",
  "..ommmmmo..",
  "...ooooo...",
];
// 친 순간(밝게): 한 단씩 올린다
const MAP_REST = { o: "OUT", d: "YD", m: "YM", y: "Y", h: "YH", s: "OUT" };
const MAP_HOT = { o: "OUT", d: "YM", m: "Y", y: "YH", h: "YH", s: "YD" };

/**
 * 방울 하나. (ax, ay) = 끈이 지나는 고리 구멍 자리. sw = 흔들림(−2..2 px, 몸이 옆으로), lift = 친 순간 들림(px), hot = 밝게.
 * 고리(끈에 걸림, 고정) → 몸(11×10, 흔들림만큼 옆으로) → 한지 술(4px, 몸과 반대로 늦게 흔들림).
 */
export function drawBell(p, ax, ay, sw, lift, hot, tassel = 1) {
  const map = hot ? MAP_HOT : MAP_REST;
  const lx = ax - 5, ly = ay - 1 - lift;
  for (let r = 0; r < LOOP.length; r++)
    for (let q = 0; q < 11; q++) {
      const ch = LOOP[r][q];
      if (ch !== ".") p.px(lx + q, ly + r, C[map[ch]]);
    }
  const bx = lx + sw, by = ly + LOOP.length;
  for (let r = 0; r < BODY.length; r++)
    for (let q = 0; q < 11; q++) {
      const ch = BODY[r][q];
      if (ch !== ".") p.px(bx + q, by + r, C[map[ch]]);
    }
  if (tassel) {
    // 한지 술: 몸 아래 가운데에서 4px, 흔들림 반대로 늦게
    const sg = Math.sign(sw), tx = bx + 5, ty = by + BODY.length;
    const off = [0, Math.abs(sw) > 1 ? -sg : 0, -sg, -sg * (Math.abs(sw) > 0 ? 2 : 0)];
    for (let k = 0; k < 4; k++) p.px(tx + off[k], ty + k, k < 3 ? C.HJ : C.YM);
  }
}

/** 방울 가운데(소리 무늬 중심) */
export function bellCenter(ax, ay, sw, lift) {
  return [ax + sw + 0.5, ay + 2 - lift + 5];
}

/** 소리 무늬 ')': 방울 양옆으로 반지름 R 인 1px 호(±span). side ±1. */
export function soundArc(p, cx, cy, R, span, c, side) {
  const r2 = Math.ceil(R) + 1;
  for (let iy = -r2; iy <= r2; iy++)
    for (let ix = -r2; ix <= r2; ix++) {
      const x = ix + 0.5, y = iy + 0.5, d = Math.hypot(x, y);
      if (Math.abs(d - R) > 0.5) continue;
      const a = Math.atan2(y, side > 0 ? x : -x);
      if (Math.abs(a) > span) continue;
      p.px(Math.floor(cx + ix), Math.floor(cy + iy), c);
    }
}

/** 작은 반짝 십자(팔 k px) */
export function glint(p, x, y, k, c, tip) {
  p.px(x, y, c);
  for (let i = 1; i <= k; i++) {
    const cc = i === k ? tip : c;
    p.px(x + i, y, cc); p.px(x - i, y, cc); p.px(x, y + i, cc); p.px(x, y - i, cc);
  }
}

/**
 * 방울 끈(판정 원, 2px 꼰 노끈). col(L, s, a) → 색(0 = 비움). L 0 바깥 · 1 안쪽, s 호 길이 px, a 각.
 * outline 이면 바깥 1px 먹 테(회색 잡귀 위에서 금 줄이 묻히지 않게).
 */
export function cord(p, r, col, outline) {
  if (outline) for (const q of band(r + 1, 1)) if (q.L === 0) p.px(q.x, q.y, C.OUT);
  for (const q of band(r, 2)) {
    const c = col(q.L, q.s, q.a);
    if (c) p.px(q.x, q.y, c);
  }
}

/** 꼰 무늬: 바깥 c0 · 안쪽 c1 줄에 4px 마다 서로 바뀌는 매듭(바깥·안쪽이 2px 엇갈려 비스듬히 꼬인 끈으로 읽힌다). ph = 꼬임이 도는 위상 px */
export const twist = (L, s, ph, c0, c1) => {
  const k = (((s + ph) % 4) + 4) % 4;
  return L === 0 ? (k === 0 ? c1 : c0) : (k === 2 ? c0 : c1);
};
