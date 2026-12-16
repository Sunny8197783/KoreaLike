// 철질려진 진형 배치(진화, M7, 원샷 0.75초): 세 번 뿌릴 때마다 무당 둘레 반경 3u(96px)에 마름쇠 열두 개가 진(陣)을 친다.
// 원점 = 무당 발(진형 중심 = arch_trail.fire() 의 o). 마름쇠 열두 자리 = 동쪽(0°)부터 30° 간격 — 코드와 같은 자리.
//  f0     : 진형 원 전체(96px)가 번쩍 — 바깥 적 밝음 실선(먹 받침) + 안쪽 금 한 줄, 열두 자리에 황백 진 매듭(+자 빛살). 발밑 금 고리.
//           '여기 둘레에 가시가 깔린다'를 첫 프레임에 다 보여 준다.
//  f1~3   : 발밑에서 금 파동 고리가 진형 원까지 퍼지고, 열두 줄기 달군 불똥(던진 마름쇠 궤적)이 매듭으로 날아가 꽂힌다.
//  f3~7   : 열두 매듭에서 금 도화선이 세 겹 사각(12/4 별 — 세 네모가 엇갈린 진도)을 따라 타 들어가 진도가 선다.
//  f7~10  : 진도가 금 → 검은 금으로 식고, 안쪽 열두 교차점에 금 반짝임. 진형 원은 검붉은 점선으로 남는다.
//  f10~14 : 선이 마디마디 끊겨 사라지고, 매듭이 작은 별로 깜빡이며 꺼진다.
// 몸 상자(발 위 40px, 폭 28px)는 비운다 — 진도는 중심에서 68px 밖, 파동 고리는 발밑 납작 타원에서 시작.
// 6색: 먹 #1a1a1a · 검붉음 #8c1f22 · 적 밝음 #e4604f · 검은 금 #a97c1b · 금 #e8b931 · 황백 #fff1b8.
import { hex, clamp, TAU, rand, lerp, ease } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  O: hex("#1a1a1a"), J: hex("#8c1f22"), H: hex("#e4604f"),
  D: hex("#a97c1b"), G: hex("#e8b931"), Y: hex("#fff1b8"),
};
const FPS = 20, N = 15, END = N / FPS;
const R = 96, NODES = 12, PAD = 14;

export const meta = {
  name: "Cheoljillyeojin formation (evolution, M7)",
  desc: "Evolved caltrop formation: a 96px ring flashes red and gold with twelve gold-white knots where the twelve caltrops land, a gold shock ring spreads from the feet while twelve red-hot streaks fly out to the knots, gold fuses then burn along a twelve-point star of three interlocked squares, the diagram cools to dark gold with glints at its inner crossings and breaks into dashes.",
  tags: ["nk2", "weapon_red", "evolution", "ring", "one-shot"], size: [(R + PAD) * 2 + 1, (R + PAD) * 2 + 1], origin: [R + PAD, R + PAD],
  duration: END, loop: false, fps: FPS, bg: "dark",
  options: { seed: 7 },
};

const nodeAt = (k) => [Math.cos((k * TAU) / NODES) * R, Math.sin((k * TAU) / NODES) * R];
const inBody = (x, y) => Math.abs(x) <= 14 && y >= -42 && y <= 3;

/** 판정 원 테. style solid | dots | dash(긴 마디) | sparse. */
function bigRing(p, r, col, style, under = false, inner = 0, a0 = 0) {
  const B = r + 2;
  p.shade(-B, -B, B, B, (x, y) => {
    const d = Math.hypot(x, y), dd = d - r;
    if (dd > -0.5 && dd <= 0.5) {
      if (style === "solid") return col;
      const k = Math.floor((((Math.atan2(y, x) - a0 + 4 * TAU) % TAU) / TAU) * r * 2.0);
      if (style === "dots" && k % 3 !== 2) return col;
      if (style === "dash" && k % 8 < 5) return col;
      if (style === "sparse" && k % 6 === 0) return col;
      return;
    }
    if (inner && style === "solid" && dd > -1.5 && dd <= -0.5) return inner;
    if (under && dd > 0.5 && dd <= 1.5) return C.O;
  });
}

/** 진 매듭(5x5 마름모 + 먹 테). size 2 = 큰 매듭, 1 = 작은 매듭. */
function knot(p, x, y, col, core, size = 2, ink = true) {
  x = Math.round(x); y = Math.round(y);
  const s = size;
  if (ink) {
    for (let dy = -s - 1; dy <= s + 1; dy++) for (let dx = -s - 1; dx <= s + 1; dx++) {
      if (Math.abs(dx) + Math.abs(dy) === s + 1) p.px(x + dx, y + dy, C.O);
    }
  }
  for (let dy = -s; dy <= s; dy++) for (let dx = -s; dx <= s; dx++) {
    const m = Math.abs(dx) + Math.abs(dy);
    if (m <= s) p.px(x + dx, y + dy, m === 0 ? core : col);
  }
}

/** +자 빛살(팔 길이 arm, 끝 색 tip). */
function rays(p, x, y, arm, c, tip, gap = 0) {
  x = Math.round(x); y = Math.round(y);
  for (let k = 1 + gap; k <= arm + gap; k++) {
    const cc = k === arm + gap ? tip : c;
    p.px(x + k, y, cc); p.px(x - k, y, cc); p.px(x, y + k, cc); p.px(x, y - k, cc);
  }
}

/** 선분 위 u0..u1 구간만 1px 로(색 함수 colAt(u)). 몸 상자 안은 비운다. */
function seg(p, ax, ay, bx, by, u0, u1, colAt) {
  const len = Math.hypot(bx - ax, by - ay);
  const n = Math.ceil(len * 1.5);
  let lx = null, ly = null;
  for (let i = 0; i <= n; i++) {
    const u = i / n;
    if (u < u0 || u > u1) continue;
    const x = Math.round(lerp(ax, bx, u)), y = Math.round(lerp(ay, by, u));
    if (x === lx && y === ly) continue;
    lx = x; ly = y;
    if (inBody(x, y)) continue;
    const c = colAt(u);
    if (c) p.px(x, y, c);
  }
}

// 진도: 세 네모(12/4 별). 변 = 매듭 k → k+3.
const EDGES = [];
for (let k = 0; k < NODES; k++) EDGES.push([k, (k + 3) % NODES]);

// 안쪽 교차점(인접 네모의 변이 만나는 자리) — 반짝임용. 12/4 별의 안쪽 꼭짓점 반경 = R·cos45°/cos15°.
const R_IN = (R * Math.cos(Math.PI / 4)) / Math.cos(Math.PI / 12);
const innerAt = (k) => {
  const a = (k * TAU) / NODES;                       // 이웃 두 변(k-2→k+1, k-1→k+2)이 매듭 k 방향에서 만난다
  return [Math.cos(a) * R_IN, Math.sin(a) * R_IN];
};

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6);
  const seed = o.seed;

  // ── 진형 원(96px) ─────────────────────────
  if (f === 0) bigRing(p, R, C.H, "solid", true, C.G);
  else if (f === 1) bigRing(p, R, C.G, "solid", false, C.J);
  else if (f === 2) bigRing(p, R, C.J, "dots", false);
  else if (f === 3) bigRing(p, R, C.G, "solid", true, C.H);    // 파동이 닿고 열두 가시가 꽂히는 순간 — 원이 한 번 더 금으로
  else if (f <= 9) bigRing(p, R, C.J, "dash", false, 0, f * 0.012);
  else if (f <= 12) bigRing(p, R, C.J, "sparse", false, 0, 0.1);

  // ── 발밑 금 고리 → 파동(f0~3): 납작한 땅 고리가 진형 원까지 퍼진다 ──
  if (f <= 2) {
    const q = ease.outQuad(clamp((t + 0.02) / 0.16));
    const rr = lerp(12, R - 3, q);
    const sq = lerp(0.42, 1, clamp(q * 2.2));       // 발밑에선 납작, 퍼지며 곧 둥글게(진형 원과 같은 원)
    const B = Math.ceil(rr + 2);
    const head = f <= 1 ? C.Y : C.G;
    const tail = f <= 1 ? C.G : C.H;
    p.shade(-B, -B, B, B, (x, y) => {
      if (inBody(x, y)) return;
      const d = Math.hypot(x, y / sq), dd = d - rr;
      if (dd > -0.6 && dd <= 0.6) return head;
      if (f >= 1 && dd > -1.8 && dd <= -0.6) {
        const k = Math.floor(((Math.atan2(y, x) + Math.PI) / TAU) * rr * 1.6);
        if (k % 2 === 0) return tail;
      }
    });
  }

  // ── 던진 마름쇠 열두 줄기(f1~2): 발밑 → 매듭, 황백 머리 + 적 꼬리 ──
  if (f >= 1 && f <= 3) {
    for (let k = 0; k < NODES; k++) {
      const [nx, ny] = nodeAt(k);
      const q = clamp((t - 0.03 + rand(seed, k, 1) * 0.015) / 0.1);
      const hu = lerp(0.2, 1, ease.outCubic(q));
      const tl = f === 3 ? 0.08 : 0.3;
      seg(p, 0, -2, nx, ny, Math.max(0.2, hu - tl), hu, (u) => (u > hu - 0.035 ? C.Y : u > hu - tl * 0.45 ? C.H : C.J));
    }
  }

  // ── 진도(12/4 별, f3~13): 매듭 k 에서 k+3 으로 금 도화선이 타 들어간다 ──
  if (f >= 3) {
    const burn = clamp((t - 0.15) / 0.2);           // 0 → 1 (f3 ~ f7)
    for (let e = 0; e < EDGES.length; e++) {
      const [a, b] = EDGES[e];
      const [ax, ay] = nodeAt(a), [bx, by] = nodeAt(b);
      // 한 변을 양 끝 매듭에서 동시에 태워 가운데서 만난다(두 도화선)
      const hu = ease.outQuad(burn) * 0.5;
      if (f <= 7) {
        const col = (u) => {
          const m = Math.min(u, 1 - u);              // 가까운 끝에서 거리(0..0.5)
          if (m > hu) return null;
          if (m > hu - 0.03 && hu < 0.5) return C.Y;
          return f <= 5 ? C.G : (Math.floor(u * 60) % 2 === 0 ? C.G : C.D);
        };
        seg(p, ax, ay, bx, by, 0, 1, col);
      } else if (f <= 10) {
        const cool = f - 7;
        seg(p, ax, ay, bx, by, 0, 1, (u) => {
          const k = Math.floor(u * 34);
          if (cool >= 2 && k % 4 === 3) return null;
          return cool === 0 ? C.G : C.D;
        });
      } else if (f <= 13) {
        // 마디마디 끊겨 사라짐: 짧은 마디가 매듭 쪽부터 줄어든다
        const fade = (f - 10) / 4;
        seg(p, ax, ay, bx, by, 0, 1, (u) => {
          const k = Math.floor(u * 22);
          if (k % 3 !== 1) return null;
          const m = Math.min(u, 1 - u);
          if (m < fade * 0.5) return null;
          return f <= 11 ? C.D : C.J;
        });
      }
    }
    // 도화선이 변 가운데서 만나는 순간(f7): 열두 자리에 금 별
    if (f === 7 || f === 8) {
      for (let e = 0; e < EDGES.length; e++) {
        const [a, b] = EDGES[e];
        const [ax, ay] = nodeAt(a), [bx, by] = nodeAt(b);
        const mx = (ax + bx) / 2, my = (ay + by) / 2;
        if (inBody(mx, my)) continue;
        if (f === 7) { p.px(Math.round(mx), Math.round(my), C.Y); rays(p, mx, my, 2, C.G, C.D); }
        else p.px(Math.round(mx), Math.round(my), C.G);
      }
    }
    // 안쪽 교차점 반짝임(f7~11, 차례로)
    if (f >= 6 && f <= 11) {
      for (let k = 0; k < NODES; k++) {
        const ph = (f - 6 + k) % 4;
        const [ix, iy] = innerAt(k);
        if (inBody(ix, iy)) continue;
        if (ph === 0) { p.px(Math.round(ix), Math.round(iy), C.Y); rays(p, ix, iy, 1, C.G, C.G); }
        else if (ph === 1) p.px(Math.round(ix), Math.round(iy), C.G);
      }
    }
  }

  // ── 열두 매듭 ─────────────────────────────
  for (let k = 0; k < NODES; k++) {
    const [nx, ny] = nodeAt(k);
    if (f === 0) { knot(p, nx, ny, C.G, C.Y, 2); rays(p, nx, ny, 3, C.Y, C.G, 2); }
    else if (f === 1) { knot(p, nx, ny, C.G, C.Y, 2); }
    else if (f <= 3) { knot(p, nx, ny, C.H, C.Y, 2); }
    else if (f <= 7) { knot(p, nx, ny, C.G, f % 2 ? C.Y : C.G, 1); }
    else if (f <= 10) { knot(p, nx, ny, C.D, C.G, 1); }
    else if (f <= 13) {
      // 작은 별로 깜빡이며 꺼짐(매듭마다 엇갈려)
      const on = (k + f) % 3 !== 0;
      if (on) { p.px(Math.round(nx), Math.round(ny), f <= 11 ? C.G : C.D); if (f <= 12) rays(p, nx, ny, 1, f <= 11 ? C.D : C.J, f <= 11 ? C.D : C.J); }
    } else if (f === 14 && k % 2 === 0) p.px(Math.round(nx), Math.round(ny), C.J);
  }
}
