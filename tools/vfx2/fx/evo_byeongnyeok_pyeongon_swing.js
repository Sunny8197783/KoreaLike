// 벽력편곤 후려치기(진화, M7): 편곤 집안 모양(붉은 칠 자루 · 사슬 · 쇠 도리깨 · 테 쪽 줄무늬 채찍 띠 · 밀침 꺾쇠)을 잇되
// 판정 반원(180°)을 금빛 벼락으로 쓴다. 띠 머리는 금백으로 달아오르고, 띠 위로 벼락 줄기가 기어가며 안쪽으로 곁가지를 튄다.
// 도리깨 머리는 금테·금 가시에 불꽃을 두르고, 끝 가장자리에서 벼락을 땅에 꽂는다.
// 반경 o.r = 실제 판정 반경(크기 사다리), o.deg = 부채꼴 전체각(180). 꼭짓점(0,0) = 무당 발(판정 중심), +x = 치는 방향.
// 0f: 판정 반원 테 4px(금백·금·적·먹) + 양 가장자리 2px 실선 = 어디까지 닿는지 한눈에.
import { clamp, rand, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, rad, pol, setAngle, setBody, inBody, bar, drawBolt, boltPath, boltForks, fromScreen } from "./evo_byeongnyeok_pyeongon_lib.js";

const FPS = 20, N = 7;
const SWEEP = 0.12;          // 쓸기 시간(초) — 0f 에 이미 절반 넘게 쓸려 있다
const LEAD = 0.035;

export const meta = {
  name: "Byeongnyeok pyeongon sweep (evolution, M7)",
  desc: "Gilded thunder flail: the pyeongon red staff, chain and iron flail sweep the true 180 degree hit half-disk; a gold-hot whip band with a lightning bolt crawling along it, inward forks, gold knockback chevrons, a gold-ringed spiked head crackling with sparks, and a thunder slam at the far edge.",
  tags: ["nk2", "melee", "weapon_red", "cone", "evolution", "one-shot"], size: [340, 340], origin: [170, 170], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 160, deg: 180, seed: 11 },
};

export function frame(o) {
  const R = Math.round(o.r) + 8;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const sweepAt = (t) => ease.outCubic(clamp((t + LEAD) / (SWEEP + LEAD)));

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  setAngle(o.angle || 0);
  setBody({ ox: 0, oy: 0 });
  const r = o.r, seed = o.seed, H = rad(o.deg) / 2;
  const a0 = -H, a1 = H;
  const f = Math.floor(t * FPS + 1e-6);
  const k = Math.sqrt(r / 90);
  const s = sweepAt(t);
  const over = rad(5) * Math.sin(Math.PI * clamp((t - SWEEP + 0.02) / 0.12)) * (t > SWEEP - 0.02 ? 1 : 0);
  const head = lerp(a0, a1, s) + over;
  const fade = clamp((t - SWEEP) / (N / FPS - SWEEP - 0.02));

  // ① 판정 반원: 0f 테 4px(금백 · 금 · 적 · 먹 받침) + 가장자리 2px 실선 / 1f 테 2px 금 / 2~3f 점선
  if (f <= 3) {
    const dash = (ang, step) => (Math.floor(((ang - a0) * r) / 2.2) % step === 0 ? 1 : 0);
    if (f === 0) p.arc(0, 0, r + 1, 4, a0, a1, (u, v) => (v > 0.74 ? C.HT : v > 0.49 ? C.GD : v > 0.24 ? C.R : C.OUT));
    else if (f === 1) p.arc(0, 0, r + 1, 3, a0, a1, (u, v) => (v > 0.6 ? C.GD : v > 0.3 ? C.R : C.OUT));
    else p.arc(0, 0, r + 1, 1, a0, a1, f === 2 ? C.GD : C.R, (u) => dash(lerp(a0, a1, u), f === 2 ? 2 : 3));
    const r0 = Math.max(14, r * 0.2);
    for (const ea of [a0, a1]) {
      if (f <= 1) {
        const [ax, ay] = pol(ea, r0), [bx, by] = pol(ea, r - 1);
        bar(p, ax, ay, bx, by, f === 0 ? 2 : 1, (u) => (f === 0 ? (u > 0.8 ? C.HT : C.GD) : u > 0.8 ? C.GD : C.R));
        continue;
      }
      const n = Math.floor(r - r0);
      for (let i = 0; i <= n; i++) {
        const d = r0 + i, on = f === 2 ? i % 3 === 0 : i % 4 === 0 && d > r * 0.6;
        if (!on) continue;
        const [x, y] = pol(ea, d);
        if (inBody(x, y)) continue;
        p.px(x, y, f === 2 ? C.GD : C.R);
      }
    }
  }

  // ② 채찍 띠(편곤보다 굵고 뜨겁다): 테에서 안쪽으로 다섯 줄. 바깥 줄 머리는 금백, 그 다음 금 → 적 → 짙은 적.
  const q = Math.max(1, Math.round(r / 60));
  const W = clamp(Math.round(r * 0.17), 8, 32);
  const STR = [
    [0, 2 * q, 1.0, (u, hot) => (u > 0.62 && hot > 0.5 ? C.HT : u > 0.18 ? C.GD : C.R)],
    [2 * q + 1, 2 * q, 0.9, (u, hot) => (u > 0.78 && hot > 0.5 ? C.GD : u > 0.25 ? C.R : C.RD)],
    [4 * q + 2, 2 * q, 0.76, (u, hot) => (u > 0.8 && hot > 0.4 ? C.GD : u > 0.3 ? C.R : C.RD)],
    [6 * q + 3, q + 1, 0.6, (u, hot) => (u > 0.7 && hot > 0.4 ? C.R : C.RD)],
    [7 * q + 5, q, 0.44, () => C.RD],
  ];
  for (let i = 0; i < STR.length; i++) {
    const [off, w, len, cf] = STR[i];
    if (off + w > W + 3) continue;
    const swept = head - a0;
    const tl0 = head - swept * len;
    const tl = lerp(tl0, head, ease.inQuad(clamp(fade * (1 + i * 0.25))));
    if (head - tl < 0.03) continue;
    const ww = (u) => Math.max(1, Math.round(w * Math.min(1, u * 4 + 0.25) * (1 - fade * 0.4)));
    p.arc(0, 0, r - off - 0.01, (u) => ww(u) + 1, tl, head, (u, v) => (v < 1 / (ww(u) + 1) + 0.01 ? C.OUT : cf(u, 1 - fade)),
      (u) => (u < 0.12 ? (Math.floor(u * 100) % 2 ? 1 : 0) : 1));
  }

  // ③ 띠 위를 기어가는 벼락: 꼬리 → 머리, 프레임마다 다른 길(깜박임). 띠 가운데(테 안쪽 W/2)를 따라 반경으로 흔들린다.
  if (f <= 3) {
    const bh = head, bt = lerp(head - (head - a0) * (f === 0 ? 0.55 : 0.8), head, f >= 2 ? 0.45 : 0);
    const span = bh - bt;
    if (span > 0.08) {
      const NP = Math.max(6, Math.round((span * r) / 9));
      const pts = [];
      for (let i = 0; i <= NP; i++) {
        const u = i / NP, ang = lerp(bt, bh, u);
        const jit = i === 0 || i === NP ? 0 : (rand(seed, f, i, 41) - 0.5) * W * 0.9;
        const rr = r - W * 0.45 + jit;
        const [x, y] = pol(ang, rr);
        pts.push([Math.round(x), Math.round(y)]);
      }
      const wB = f <= 1 ? 3 : 1;
      // 0~1f 굵은 금(금백 심, 먹 외곽) · 2f 가는 금 · 3f 가는 적 — 식은 줄은 먹 외곽 없이(띠 위 검은 낙서가 되지 않게)
      drawBolt(p, pts, wB, { outline: f <= 1, core: C.HT, mid: f <= 2 ? C.GD : C.R });
      // 안쪽으로 튀는 곁가지(판정 안 — 맞은 귀신 쪽으로 번개가 뻗는 느낌)
      if (f <= 2) {
        const NF = Math.round(clamp(span * r / 70, 2, 6));
        for (let j = 0; j < NF; j++) {
          const u = (j + 0.5 + (rand(seed, f, j, 51) - 0.5) * 0.6) / NF, ang = lerp(bt, bh, u);
          const L = (14 + rand(seed, f, j, 52) * 16) * k * (f === 2 ? 0.6 : 1);
          const d0 = r - W * 0.5, d1 = d0 - L;
          const [x0, y0] = pol(ang, d0), [x1, y1] = pol(ang + (rand(seed, f, j, 53) - 0.5) * 0.12, d1);
          const fp = boltPath(seed * 31 + f * 7 + j, Math.round(x0), Math.round(y0), Math.round(x1), Math.round(y1), 0.3, 3);
          drawBolt(p, fp.map(([x, y]) => [Math.round(x), Math.round(y)]), 1, { outline: true, mid: f === 0 ? C.HT : C.GD });
        }
      }
    }
  }

  // 안쪽 속도선 3줄(금 → 적)
  const LINES = [[0.78, 0.8, 2], [0.62, 0.62, 1], [0.46, 0.44, 1]];
  for (let i = 0; i < LINES.length; i++) {
    const [rr, len, w] = LINES[i];
    const hd = lerp(a0, a1, clamp(s * (1 - i * 0.04))) + over * 0.5;
    const tl = lerp(hd - (hd - a0) * len, hd, ease.inQuad(clamp(fade * 1.4 + i * 0.12)));
    if (hd - tl < 0.05 || r * rr < 14) continue;
    p.arc(0, 0, Math.round(r * rr), w, tl, hd, (u) => (u > 0.8 && f <= 1 ? C.GD : u > 0.35 ? C.R : C.RD),
      (u) => (u < 0.3 ? (Math.floor(u * 60) % 2 ? 1 : 0) : 1));
  }

  // ④ 밀침 세겹 꺾쇠 '»»'(금): 머리가 지나간 뒤 바깥으로 밀려나며 식는다(넉백)
  const sz = Math.round(clamp(3 * k, 3, 6));
  {
    const rr0 = 0.58, span = rad(o.deg) - 0.3, NC = Math.max(2, Math.round((span * r * rr0) / (22 + 8 * k)));
    for (let i = 0; i < NC; i++) {
      const ang = lerp(a0 + 0.15, a1 - 0.15, (i + 0.5) / NC);
      if (ang > head - 0.04 || r * rr0 < 22) continue;
      let tp = SWEEP;
      for (let qq = 0; qq <= 26; qq++) { const tq = (qq / 26) * (SWEEP + LEAD) - LEAD; if (lerp(a0, a1, sweepAt(tq)) >= ang) { tp = tq; break; } }
      const age = t - tp;
      if (age > 0.22) continue;
      const push = ease.outQuad(clamp(age / 0.2)) * 7 * k;
      const ux = Math.cos(ang), uy = Math.sin(ang), nx = -uy, ny = ux;
      for (const [j, off] of [[0, 0], [1, -sz - 1], [2, -2 * sz - 2]]) {
        if (j >= 1 && age > 0.16 - j * 0.03) continue;
        const [cx, cy] = pol(ang, r * rr0 + push + off);
        const col = age < 0.06 ? (j ? C.GD : C.HT) : age < 0.13 ? (j === 2 ? C.R : C.GD) : C.R;
        for (const sg of [-1, 1]) {
          const bx = cx - ux * sz + nx * sz * sg, by = cy - uy * sz + ny * sz * sg;
          if (inBody(cx, cy)) continue;
          p.line(bx - ux, by - uy, cx - ux, cy - uy, C.OUT);
          p.line(bx, by, cx, cy, col);
        }
      }
    }
  }

  // ⑤ 도리깨: 붉은 칠 자루(금 고리 두 개) → 사슬 → 금테 두른 쇠 도리깨 + 금 가시 쇠 혹(테까지), 머리에 불꽃.
  if (t < SWEEP + 0.06) {
    const late = t > SWEEP + 0.01;
    const stA = lerp(a0, a1, s) + rad(9) * (1 - s) - over * 0.4;
    const rS0 = Math.max(16, r * 0.17), rH = r * 0.58;
    const [hx, hy] = pol(stA, rH);
    const [sx0, sy0] = pol(stA, rS0);
    const Lr = clamp(r * 0.27, 16, 62), bw = clamp(Math.round(7.5 * k), 8, 13);
    const [tx, ty] = pol(head, r - bw * 0.5 - 1);
    const gx = hx - tx, gy = hy - ty, gl = Math.hypot(gx, gy) || 1;
    const bxp = tx + (gx / gl) * Lr, byp = ty + (gy / gl) * Lr;
    // 자루: 3px 칠(앞쪽 가장자리 밝게) + 금 고리 2개 + 먹 외곽
    bar(p, sx0, sy0, hx, hy, 3, (u, sd) => (Math.abs(u - 0.3) < 0.02 || Math.abs(u - 0.92) < 0.025 ? (late ? C.RD : C.GD) : late ? C.RD : sd > 0.3 ? C.R : C.RD));
    // 사슬
    {
      const cl = Math.hypot(bxp - hx, byp - hy), ux = (bxp - hx) / (cl || 1), uy = (byp - hy) / (cl || 1);
      bar(p, hx, hy, bxp, byp, 1, () => C.FE);
      const nl = Math.max(2, Math.round(cl / 4));
      for (let i = 0; i <= nl; i++) {
        const u = i / nl, cx = lerp(hx, bxp, u), cy = lerp(hy, byp, u);
        if (i % 2 === 0) bar(p, cx - ux * 1.5, cy - uy * 1.5, cx + ux * 1.5, cy + uy * 1.5, 2, (uu, sd) => (sd > 0 && !late ? C.GD : C.FE));
      }
    }
    // 쇠도리깨 몸: 쇠 + 앞쪽 금백 날빛 + 금테 3개
    bar(p, bxp, byp, tx, ty, bw, (u, sd) => {
      if ([0.15, 0.45, 0.75].some((b) => Math.abs(u - b) * Lr < 1.2)) return late ? C.RD : C.GD;
      if (sd > 0.45) return late ? C.FE : C.HT;
      if (sd < -0.55) return C.OUT;
      return C.FE;
    });
    // 끝 쇠 혹 + 금 가시 6개
    const [kx, ky] = pol(head, r - bw * 0.5 - 1);
    const kr = bw * 0.9;
    for (let i = 0; i < 6; i++) {
      const sa = head + (i / 6) * Math.PI * 2 + Math.PI / 6;
      const ex = kx + Math.cos(sa) * (kr + 4), ey = ky + Math.sin(sa) * (kr + 4);
      bar(p, kx, ky, ex, ey, 1, (u) => (u > 0.75 && !late ? C.HT : C.GD));
    }
    p.circle(kx, ky, kr + 1, C.OUT);
    // 쇠 혹: 쇠 몸 + 금테(식으면 적) + 화면 왼쪽 위 빛 쪽 작은 금백 반달(회전해도 늘 같은 쪽)
    const [lx, ly] = fromScreen(-0.71, -0.71), la = Math.atan2(ly, lx);
    p.circle(kx, ky, kr, (d, ang) => (d > 0.74 ? (late ? C.R : C.GD) : !late && d > 0.3 && d < 0.66 && Math.cos(ang - la) > 0.55 ? C.HT : C.FE));
    // 머리 불꽃: 짧은 지그재그 4가닥(프레임마다 다른 자리)
    if (!late) {
      for (let j = 0; j < 4; j++) {
        const sa = rand(seed, f, j, 61) * Math.PI * 2, L = (6 + rand(seed, f, j, 62) * 6) * k;
        const x0 = kx + Math.cos(sa) * (kr + 2), y0 = ky + Math.sin(sa) * (kr + 2);
        const x1 = kx + Math.cos(sa) * (kr + 2 + L), y1 = ky + Math.sin(sa) * (kr + 2 + L);
        if (Math.hypot(x1, y1) > r + 6) continue;
        const sp = boltPath(seed * 13 + f * 5 + j, Math.round(x0), Math.round(y0), Math.round(x1), Math.round(y1), 0.35, 2);
        drawBolt(p, sp.map(([x, y]) => [Math.round(x), Math.round(y)]), 1, { outline: false, mid: j % 2 ? C.HT : C.GD });
      }
    }
  }

  // ⑥ 끝 내리침: 마지막 가장자리 0.84r 에 벼락 꽂힘 — 금백 별 → 금 충격 고리 → 붉은 금 · 먼지 · 불꽃
  const T_HIT = SWEEP - 0.03;
  const ti = t - T_HIT;
  if (ti >= 0) {
    const kk = Math.pow(r / 90, 0.75);
    const [ix, iy] = pol(a1 - rad(4), r * 0.84);
    if (ti < 0.1) {
      const L = (ti < 0.05 ? 18 : 10) * kk;
      for (let i = 0; i < 8; i++) {
        const ang = (i / 8) * Math.PI * 2 + 0.2, ll = i % 2 ? L * 0.55 : L;
        const [ex, ey] = [ix + Math.cos(ang) * ll, iy + Math.sin(ang) * ll];
        p.line(ix, iy, ex, ey, (u) => (u < 0.5 ? (ti < 0.05 ? C.HT : C.GD) : ti < 0.05 ? C.GD : C.R));
      }
      if (ti < 0.05) { p.circle(ix, iy, 5.5 * kk + 1, C.OUT); p.circle(ix, iy, 5.5 * kk, C.GD); p.circle(ix, iy, 3.8 * kk, C.HT); }
      else p.circle(ix, iy, 2 * kk, C.GD);
    }
    if (ti > 0.02 && ti < 0.2) {
      const u = clamp((ti - 0.02) / 0.18), rr = lerp(6, 20, ease.outQuad(u)) * kk;
      p.ring(ix, iy, rr, u < 0.4 ? 2 : 1, (v) => (u < 0.3 ? (v > 0.5 ? C.HT : C.GD) : u < 0.6 ? C.GD : C.R),
        (v, ang) => (u < 0.45 ? 1 : Math.floor(((ang + Math.PI) / (Math.PI * 2)) * rr * 3) % (u < 0.75 ? 2 : 3) === 0 ? 1 : 0));
    }
    if (ti < 0.26) {
      for (let i = 0; i < 5; i++) {
        let ang = rand(seed, i, 11) * Math.PI * 2, x = ix, y = iy;
        const segs = 3, len = (5 + rand(seed, i, 12) * 5) * kk * (ti < 0.04 ? 0.6 : 1);
        for (let qq = 0; qq < segs; qq++) {
          ang += (rand(seed, i, 13 + qq) - 0.5) * 1.1;
          const nx2 = x + Math.cos(ang) * len / segs * 1.6, ny2 = y + Math.sin(ang) * len / segs * 1.6;
          p.line(x + 1, y + 1, nx2 + 1, ny2 + 1, C.OUT);
          p.line(x, y, nx2, ny2, ti < 0.1 ? C.GD : ti < 0.18 ? C.R : C.RD);
          x = nx2; y = ny2;
        }
      }
    }
    // 먼지: 쇠빛 몸 + 화면 왼쪽 위(빛)에 금백 테
    const ND = Math.round(clamp(5 * kk, 5, 10));
    const [LX, LY] = fromScreen(-0.8, -0.8);
    const [UX, UY] = fromScreen(0, -1);
    for (let i = 0; i < ND; i++) {
      const t0 = rand(seed, i, 21) * 0.05, u = (ti - t0) / (0.17 + rand(seed, i, 22) * 0.06);
      if (u < 0 || u > 1) continue;
      const side = i % 2 ? 1 : -1;
      const ang = a1 + Math.PI / 2 * side * (0.6 + rand(seed, i, 23) * 0.5) + (rand(seed, i, 26) - 0.5) * 0.8;
      const dist = (2 + ease.outQuad(u) * (7 + rand(seed, i, 24) * 9)) * kk;
      const rise = u * 4;
      const cx = ix + Math.cos(ang) * dist + UX * rise, cy = iy + Math.sin(ang) * dist + UY * rise;
      if (Math.hypot(cx, cy) > r + 4) continue;
      const rr = (1.8 + rand(seed, i, 25) * 1.6) * kk * (u < 0.4 ? lerp(0.7, 1.25, u / 0.4) : lerp(1.25, 0.8, (u - 0.4) / 0.6));
      const lobes = [[0, 0, 1], [Math.cos(ang + 1.6) * rr * 0.9, Math.sin(ang + 1.6) * rr * 0.9, 0.7], [Math.cos(ang - 1.4) * rr * 0.8, Math.sin(ang - 1.4) * rr * 0.8, 0.6]];
      const shrink = u < 0.55 ? 1 : lerp(1, 0.45, (u - 0.55) / 0.45);
      if (u < 0.45) for (const [ox, oy, sc] of lobes) { const R = rr * sc; if (R >= 1.2) p.circle(cx + ox + LX, cy + oy + LY, R, C.HT); }
      for (const [ox, oy, sc] of lobes) { const R = rr * sc * shrink; if (R >= 0.9) p.circle(cx + ox, cy + oy, R, C.FE); }
    }
    // 불꽃: 금 획이 튀어 느려지며 적으로 식는다
    const NS = Math.round(clamp(8 * kk, 7, 16));
    for (let i = 0; i < NS; i++) {
      const life = 0.1 + rand(seed, i, 31) * 0.12, u = ti / life;
      if (u > 1) continue;
      const ang = a1 - 0.3 + (rand(seed, i, 32) - 0.5) * 2.6, sp = (11 + rand(seed, i, 33) * 15) * kk;
      const d0 = 2 + ease.outQuad(u) * sp, d1 = d0 - lerp(4, 1.5, u) * kk;
      const x0 = ix + Math.cos(ang) * d0, y0 = iy + Math.sin(ang) * d0, x1 = ix + Math.cos(ang) * d1, y1 = iy + Math.sin(ang) * d1;
      if (Math.hypot(x0, y0) > r + 6) continue;
      p.line(x1, y1, x0, y0, u < 0.4 ? C.GD : C.R);
      p.px(x0, y0, u < 0.6 ? C.HT : C.GD);
    }
  }
}
