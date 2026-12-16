// 부정가심 결계 세움(M7, 제안 feel.fx_cast = vfx_bujeong_gasim_cast): 진화한 순간 한 번 — 무당이 굵은 소금을 사방으로 뿌리면
// 판정 원(o.r = 실제 결계 반경, 크기 사다리) 위에 큰 결정 울타리가 솟고, 위에서 두 갈래 금빛 불티가 둘레를 양쪽으로 달리며 금줄을 건다.
// 두 불티가 아래에서 만나면 금줄 전체가 하얗게 번쩍 → 한지 오리가 내려앉는다. 끝 프레임 = 지속 루프(vfx_bujeong_gasim_barrier)와 같은 울타리.
//  f0    : 판정 원 전체 3겹 고리(흰·금빛·금, 안팎 먹) + 손 높이에서 큰 금빛 결정 별 — 어디까지 닿는지 첫 프레임에 보인다.
//  f1~2  : 소금·금 알갱이가 사방으로 곧게 날아가 둘레에 내려앉는다. 고리는 점선으로 남아 길을 잡는다.
//  f2~4  : 결정이 위에서부터 양쪽으로 톡톡 솟는다(조금 넘쳤다 자리 잡음, 솟는 순간 하얗게 달고 십자 반짝).
//  f5~9  : 금빛 불티 둘이 말뚝을 따라 둘레를 양쪽으로 달리며 금줄을 건다.
//  f10~13: 만남 — 금줄 전체 번쩍(흰 → 금빛 → 금) · 오리가 내려와 살랑 · 큰 말뚝 꼭대기 반짝.
import { clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, A0, PAD, angDist, drawFence, tipOf, star, xstar, saltLine } from "./evo_bujeong_gasim_lib.js";

const FPS = 16, N = 14, END = N / FPS;
const FLY = 0.11;            // 알갱이 비행
const POP = 0.085, POPS = 0.11; // 결정 솟기 시작 · 위 → 아래 퍼짐
const RT0 = 0.30, RDUR = 0.30; // 금줄 걸기 시작 · 반 바퀴 시간
const TM = RT0 + RDUR;       // 두 불티가 만나는 시각

export const meta = {
  name: "Bujeong-gasim barrier rising (M7 evolution)",
  desc: "The evolved salt barrier goes up once: a hot triple ring on the true radius and a big gold crystal star, salt and gold grains streak out and land, a tall crystal fence pops up from the top down both sides, then two gold sparks race around the posts stringing the sacred gold rope; when they meet the whole rope flashes white and the hanji strips drop in.",
  tags: ["nk2", "weapon_white", "evolution", "barrier", "cast", "one-shot"], size: [280, 280], origin: [140, 140], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { r: 115, seed: 23 },
};

export function frame(o) {
  const R = Math.round(o.r) + PAD;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const fromTop = (a) => Math.abs(angDist(a, A0)) / Math.PI;   // 0 위 · 1 아래

function ring(r, fn) {
  const n = Math.ceil(TAU * r * 1.6);
  const done = new Set();
  for (let k = 0; k < n; k++) {
    const a = A0 + (TAU * k) / n;
    const x = Math.round(Math.cos(a) * r), y = Math.round(Math.sin(a) * r);
    const key = x + "," + y;
    if (done.has(key)) continue;
    done.add(key);
    fn(x, y, a, k / n);
  }
}

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);

  // ── 판정 원 번쩍(f0~2) ──
  if (f === 0) {
    ring(r + 1, (x, y) => p.px(x, y, C.OUT));
    ring(r - 3, (x, y) => p.px(x, y, C.OUT));
    ring(r - 2, (x, y, a, u) => p.px(x, y, Math.floor(u * r * 2) % 6 === 0 ? C.GL : C.Y));
    ring(r - 1, (x, y) => p.px(x, y, C.GL));
    ring(r, (x, y) => p.px(x, y, C.WH));
  } else if (f === 1) {
    ring(r + 1, (x, y, a, u) => { if (Math.floor(u * r * 2.2) % 3 !== 2) p.px(x, y, C.OUT); });
    ring(r, (x, y, a, u) => { const s = Math.floor(u * r * 2.2) % 3; if (s !== 2) p.px(x, y, s === 0 ? C.WH : C.GL); });
  } else if (f === 2) {
    ring(r, (x, y, a, u) => { if (Math.floor(u * r * 2.2) % 4 === 0) p.px(x, y, C.LT); });
  }

  // ── 판정 원 안쪽 테두리로 모이는 금빛 빛살(f0): 원 안 전체가 결계라는 것을 첫 프레임에 ──
  if (f === 0) {
    const NR = Math.round(clamp(r / 5, 20, 40));
    for (let k = 0; k < NR; k++) {
      const a = A0 + (TAU * (k + 0.5)) / NR;
      const ca = Math.cos(a), sa = Math.sin(a);
      const d0 = r * (k % 2 ? 0.7 : 0.55), d1 = r - 6;
      for (let d = d0; d <= d1; d += 1) {
        const seg = Math.floor((d - d0) / 5);
        if ((d - d0) % 7 >= 5) continue;
        const near = d > d1 - 8;
        p.px(Math.round(ca * d), Math.round(sa * d), near ? C.GL : C.Y);
      }
    }
  }

  // ── 손 높이 금빛 결정 별(f0~2) ──
  if (f === 0) {
    star(p, 0, -14, 6, C.GL, C.WH, C.GL);
    for (let k = 1; k <= 3; k++) { p.px(k, -14 - k, C.WH); p.px(-k, -14 - k, C.WH); p.px(k, -14 + k, C.WH); p.px(-k, -14 + k, C.WH); }
    for (let k = 0; k < 12; k++) {
      const a = (TAU * k) / 12 + 0.13;
      p.px(Math.round(Math.cos(a) * 9), Math.round(-14 + Math.sin(a) * 9), k % 2 ? C.Y : C.WH);
    }
  } else if (f === 1) star(p, 0, -14, 3, C.WH, C.LT, C.GL);
  else if (f === 2) xstar(p, 0, -14, 1, C.GL, C.WH);

  // ── 내려앉은 소금 줄 ──
  const lit = (a) => {
    if (t >= TM && t < TM + 1 / FPS) return 2;
    if (t >= TM + 1 / FPS && t < TM + 3 / FPS) return 1;
    return f >= 2 && f <= 3 ? 1 : 0;
  };
  if (f >= 2) {
    const land = clamp((t - 0.05) / FLY);
    saltLine(p, r, seed, lit, (a) => rand(seed, Math.floor(((a - A0 + TAU) % TAU) * r / 3), 71) < land * 1.6);
  }

  // ── 날아가는 알갱이(소금 + 금) ──
  const NG = Math.round(clamp(r * 0.6, 30, 120));
  for (let i = 0; i < NG; i++) {
    const a = A0 + (TAU * (i + rand(seed, i, 81) * 0.8)) / NG;
    const dl = rand(seed, i, 82) * 0.03;
    const q = (t - dl) / FLY;
    if (q <= 0 || q >= 1) continue;
    const e = ease.outCubic(clamp(q));
    const d = lerp(9, r - 1, e);
    const lift = -14 * (1 - e);
    const ca = Math.cos(a), sa = Math.sin(a);
    const x = ca * d, y = sa * d + lift;
    const tail = clamp((1 - e) * r * 0.25, 2, 20);
    const e2 = ease.outCubic(clamp((t - dl - 0.025) / FLY));
    const xb = ca * (d - tail), yb = sa * (d - tail) - 14 * (1 - e2);
    const gold = i % 4 === 0;
    p.line(xb, yb, x, y, gold ? C.Y : C.LT);
    p.px(Math.round(x), Math.round(y), gold ? C.GL : C.WH);
  }

  // ── 울타리: 결정이 솟고, 금줄이 걸리고, 오리가 내려앉는다 ──
  const popAt = (cr) => POP + fromTop(cr.a) * POPS + rand(seed, cr.i, 61) * 0.02;
  const ropeAt = (a) => RT0 + fromTop(a) * RDUR;
  const posts = [];
  const { list, ps } = drawFence(p, r, seed, {
    lit,
    grow: (cr) => {
      const t0 = popAt(cr);
      if (t < t0) return null;
      const q = (t - t0) / 0.1;
      return q >= 1 ? 1 : q < 0.5 ? lerp(0.35, 1.25, q / 0.5) : lerp(1.25, 1, (q - 0.5) / 0.5);
    },
    hot: (cr) => t - popAt(cr) >= 0 && t - popAt(cr) < 1 / FPS,
    rope: (i) => {
      const a0 = posts[i] ? posts[i] : 0;
      return a0;
    },
    strips: (i) => clamp((t - TM - 0.02 - (i % 3) * 0.02) / 0.1),
    talisman: (cr) => t >= ropeAt(cr.a),   // 부적은 금줄 불티가 그 말뚝을 지날 때 붙는다
    sway: (i) => (t < TM + 0.12 ? 0 : [0, 1, 0, -1][(f + i) % 4]),
    prepass: true,
  }, (psList) => {
    // drawFence 가 말뚝 목록을 넘겨주면 마디마다 깔린 정도를 정한다(두 불티: 위에서 양쪽으로)
    for (let i = 0; i < psList.length; i++) {
      const p0 = psList[i], p1 = psList[(i + 1) % psList.length];
      const am = p0.a + angDist(p1.a, p0.a) / 2;
      posts[i] = clamp((t - ropeAt(am)) / (1.5 / FPS) + 0.5);
    }
  });

  // ── 금빛 불티 둘: 금줄 머리(f5~9) ──
  if (t >= RT0 && t < TM) {
    const q = (t - RT0) / RDUR;
    for (const sgn of [1, -1]) {
      const a = A0 + sgn * Math.PI * q;
      const x = Math.cos(a) * r, y = Math.sin(a) * r - 6;
      star(p, x, y, 3, C.GL, C.WH, C.WH);
      xstar(p, x, y, 1, C.WH, C.GL);
      // 꼬리 불똥
      for (let k = 1; k <= 3; k++) {
        const ak = a - sgn * k * 0.05;
        const kx = Math.round(Math.cos(ak) * r + (rand(seed, f, k) - 0.5) * 3), ky = Math.round(Math.sin(ak) * r - 6 - k);
        p.px(kx, ky, k === 1 ? C.GL : C.Y);
      }
    }
  }

  // ── 반짝임 ──
  for (const cr of list) {
    if (cr.kind !== "prism") continue;
    const [tx, ty] = tipOf(cr);
    const dt = t - popAt(cr);
    if (dt >= 0 && dt < 1 / FPS) star(p, tx + 2, ty - 2, 2, C.WH, C.LT, C.GL);
    else if (cr.great && t >= TM && t < TM + 3 / FPS) star(p, tx + 2, ty - 2, t < TM + 1 / FPS ? 3 : 2, C.WH, C.LT, C.GL);
    else if (f >= 12 && rand(seed, cr.i, 91) < 0.3 && (f + cr.i) % 2 === 0) star(p, tx + 2, ty - 1, 1, C.WH, C.LT, C.GL);
  }

  // ── 튄 알갱이: 결정이 솟을 때 바깥으로 ──
  for (const cr of list) {
    const dt = t - popAt(cr);
    if (dt < 0 || dt > 0.22 || rand(seed, cr.i, 95) < 0.5) continue;
    const q = dt / 0.22;
    const ca = Math.cos(cr.a), sa = Math.sin(cr.a);
    const d = r + 2 + q * lerp(2, 6, rand(seed, cr.i, 96));
    const hop = -Math.round(4 * q * (1 - q) * 4);
    p.px(Math.round(ca * d), Math.round(sa * d) + hop, q < 0.4 ? C.GL : q < 0.75 ? C.WH : C.LT);
  }
}
