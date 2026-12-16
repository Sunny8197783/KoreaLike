// 벽력 충격 고리(진화 벽력편곤, M7): 도리깨가 떨어진 자리(무당 앞 2u)에 하늘에서 금빛 벼락이 꽂히고,
// 판정 원(반경 o.r = 실제 판정 반경) 끝까지 땅이 갈라지며 금 충격파가 번진다. 원 둘레엔 경직 벼락 표식이 반짝인다.
// 피벗(0,0) = 고리 중심(판정 중심, 땅). 위쪽(−y)으로 벼락이 들어올 자리를 캔버스에 둔다.
// 0f: 판정 원 3px(금백·금·적 + 먹 받침) 전체 + 벼락 = 어디까지 닿는지와 '벼락'을 한 장에.
import { clamp, rand, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, pol, drawBolt, boltPath, boltForks, glyph, ZAP, setAngle, setBody } from "./evo_byeongnyeok_pyeongon_lib.js";

const FPS = 20, N = 10;

export const meta = {
  name: "Byeongnyeok thunder ring (evolution, M7)",
  desc: "A gold lightning bolt drops from the sky onto the flail's landing point; the true hit circle flashes gold-hot, the ground cracks out to the rim, a gold shock band runs to the edge, rock chips fly, and gold stun-zap marks twinkle round the rim while the cracks cool.",
  tags: ["nk2", "weapon_red", "ring", "evolution", "one-shot"], size: [172, 212], origin: [86, 126], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 80, seed: 5 },
};

const TOP = (r) => Math.round(r) + 6 + 44;
export function frame(o) {
  const R = Math.round(o.r) + 6, T = TOP(o.r);
  return { size: [R * 2, R + T], origin: [R, T] };
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  setAngle(0); setBody(null);             // 공용 상태(휘두르기 시트가 남긴 회전·몸 상자)를 비운다 — 고리는 한 방향
  const r = o.r, seed = o.seed, f = Math.floor(t * FPS + 1e-6);
  const k = Math.sqrt(r / 80);
  const T = TOP(r);

  // ── 땅 갈라짐: 7~9줄, 중심에서 0.72~0.95r 까지. 0f 짧고 뜨겁다 → 2f 끝까지 → 식으며 바깥부터 걷힌다.
  const NCr = Math.round(clamp(7 * k, 7, 9));
  const grow = [0.45, 0.8, 1, 1, 1, 1, 1, 1, 1, 1][f];
  const recede = f >= 6 ? (f - 5) / 4.5 : 0;              // 바깥 끝부터 걷힘(비율)
  for (let i = 0; i < NCr; i++) {
    const base = (i / NCr) * Math.PI * 2 + (rand(seed, i, 1) - 0.5) * 0.5;
    const end = r * (0.72 + rand(seed, i, 2) * 0.22);
    const segs = 5 + Math.floor(rand(seed, i, 3) * 3);
    const pts = [[0, 0]];
    let ang = base;
    for (let s = 1; s <= segs; s++) {
      ang = base + (rand(seed, i, 10 + s) - 0.5) * 0.5;
      const d = 7 + (end - 7) * (s / segs);
      const [x, y] = pol(ang, d);
      pts.push([Math.round(x), Math.round(y)]);
    }
    const L = end * grow, Lc = end * (1 - recede);
    for (let s = 1; s < pts.length; s++) {
      const [ax, ay] = pts[s - 1], [bx, by] = pts[s];
      const da = Math.hypot(ax, ay), db = Math.hypot(bx, by);
      if (da < 6 && s === 1) continue;
      if (da > L || da > Lc) break;
      const uu = Math.min(1, (Math.min(L, Lc) - da) / Math.max(1, db - da));
      const ex = lerp(ax, bx, uu), ey = lerp(ay, by, uu);
      const hot = f <= 1 ? (da < r * 0.4 ? C.HT : C.GD) : f <= 3 ? (da < r * 0.5 ? C.GD : C.R) : f <= 5 ? (da < r * 0.25 ? C.GD : C.R) : da < r * 0.3 ? C.R : C.RD;
      // 먹 받침(아래·오른쪽 1px) → 금 줄. 중심 쪽 마디는 2px.
      p.line(ax + 1, ay + 1, ex + 1, ey + 1, C.OUT);
      p.line(ax, ay, ex, ey, hot);
      if (da < r * 0.35 && f <= 4) { p.line(ax, ay + 1, ex, ey + 1, C.OUT); p.line(ax - 1, ay, ex - 1, ey, hot); }
      // 갈래 작은 가지(한 줄에 하나)
      if (s === 3 && f >= 1) {
        const ba = Math.atan2(by - ay, bx - ax) + (rand(seed, i, 30) < 0.5 ? -0.7 : 0.7), bl = (6 + rand(seed, i, 31) * 6) * k;
        const fx2 = ax + Math.cos(ba) * bl, fy2 = ay + Math.sin(ba) * bl;
        if (Math.hypot(fx2, fy2) < Lc) { p.line(ax + 1, ay + 1, fx2 + 1, fy2 + 1, C.OUT); p.line(ax, ay, fx2, fy2, f <= 3 ? C.R : C.RD); }
      }
    }
  }

  // ── 그을린 중심: 먹 타원 + 적 테(식으며 작아짐)
  if (f >= 1 && f <= 8) {
    const sc = f <= 4 ? 1 : lerp(1, 0.5, (f - 4) / 4);
    p.ellipse(0, 0, 8 * k * sc, 4.5 * k * sc, (d) => (d > 0.72 ? (f <= 3 ? C.GD : f <= 6 ? C.R : C.RD) : C.OUT));
  }

  // ── 판정 원 테: 0f 3px 금백·금·적(+먹 받침) / 1f 2px 금·적 / 2f 1px 금 점선 / 3f 충격파 도착 2px 다시 / 4~7f 점선으로 식음
  {
    const dash = (ang, step) => (Math.floor(((ang + Math.PI) * r) / 2.2) % step === 0 ? 1 : 0);
    if (f === 0) p.ring(0, 0, r + 1, 4, (v) => (v > 0.74 ? C.HT : v > 0.49 ? C.GD : v > 0.24 ? C.R : C.OUT));
    else if (f === 1) p.ring(0, 0, r + 1, 3, (v) => (v > 0.6 ? C.GD : v > 0.3 ? C.R : C.OUT));
    else if (f === 2) p.ring(0, 0, r + 1, 1, C.GD, (v, ang) => dash(ang, 2));
    else if (f === 3) p.ring(0, 0, r + 1, 3, (v) => (v > 0.6 ? C.HT : v > 0.3 ? C.GD : C.OUT));
    else if (f === 4) p.ring(0, 0, r + 1, 2, (v) => (v > 0.5 ? C.GD : C.R));
    else if (f <= 7) p.ring(0, 0, r + 1, 1, f === 5 ? C.R : C.RD, (v, ang) => dash(ang, f === 5 ? 2 : 3));
  }

  // ── 충격파 띠: 중심 → 테(0f 0.22r, 1f 0.48r, 2f 0.76r, 3f 1.0r). 앞이 금백, 뒤로 금 · 적, 안쪽 먹 받침.
  if (f <= 2) {
    const rr = r * [0.24, 0.5, 0.77][f], w = [5, 4, 3][f];
    p.ring(0, 0, rr, w, (v) => (v > 0.75 ? (f === 2 ? C.GD : C.HT) : v > 0.45 ? C.GD : v > 0.2 ? C.R : C.OUT),
      (v, ang) => (f === 2 ? (Math.floor(((ang + Math.PI) * rr) / 3) % 4 === 3 ? 0 : 1) : 1));
  }

  // ── 튀는 돌 조각: 중심에서 바깥으로, 화면 위로 튀었다 떨어진다(1~6f)
  const NB = Math.round(clamp(7 * k, 7, 10));
  for (let i = 0; i < NB; i++) {
    const t0 = 0.03 + rand(seed, i, 40) * 0.04, life = 0.2 + rand(seed, i, 41) * 0.08, u = (t - t0) / life;
    if (u < 0 || u > 1) continue;
    const ang = (i / NB) * Math.PI * 2 + rand(seed, i, 42) * 0.6, dist = (10 + ease.outQuad(u) * (r * 0.45 + rand(seed, i, 43) * r * 0.2));
    const hop = Math.sin(Math.PI * u) * (10 + rand(seed, i, 44) * 10) * k;
    const [x, y] = pol(ang, dist);
    const cx = Math.round(x), cy = Math.round(y - hop);
    const sw = rand(seed, i, 45) < 0.5 ? 3 : 4, sh = sw === 3 ? 2 : 3;
    p.rect(cx - 1, cy - 1, sw + 2, sh + 2, C.OUT);
    p.rect(cx, cy, sw, sh, C.FE);
    p.rect(cx, cy, sw - 1, 1, u < 0.55 ? C.HT : C.GD);
  }

  // ── 먼지: 충격파가 테에 닿을 때(3f~) 둘레에서 피어오른다 — 쇠빛 몸 + 빛 쪽 금백 테
  const ND = Math.round(clamp(9 * k, 9, 13));
  for (let i = 0; i < ND; i++) {
    const t0 = 0.14 + rand(seed, i, 50) * 0.05, u = (t - t0) / (0.22 + rand(seed, i, 51) * 0.08);
    if (u < 0 || u > 1) continue;
    const ang = (i / ND) * Math.PI * 2 + rand(seed, i, 52) * 0.4;
    const dist = r * (0.9 + rand(seed, i, 53) * 0.06) + ease.outQuad(u) * 3;
    const [x0, y0] = pol(ang, dist);
    const cx = x0, cy = y0 - u * 5;
    const rr = (2 + rand(seed, i, 54) * 1.4) * k * (u < 0.4 ? lerp(0.7, 1.2, u / 0.4) : lerp(1.2, 0.7, (u - 0.4) / 0.6));
    const lobes = [[0, 0, 1], [rr * 0.95, 0.4, 0.7], [-rr * 0.9, 0.5, 0.65]];
    const shrink = u < 0.55 ? 1 : lerp(1, 0.45, (u - 0.55) / 0.45);
    if (u < 0.5) for (const [ox, oy, sc] of lobes) { const R = rr * sc; if (R >= 1.2) p.circle(cx + ox - 0.8, cy + oy - 0.8, R, C.HT); }
    for (const [ox, oy, sc] of lobes) { const R = rr * sc * shrink; if (R >= 0.9) p.circle(cx + ox, cy + oy, R, C.FE); }
  }

  // ── 경직 표식: 둘레 위 벼락 글리프(4~10f, 자리 둘씩 번갈아 깜박)
  if (f >= 3) {
    const NZ = Math.round(clamp(6 * k, 6, 8));
    for (let i = 0; i < NZ; i++) {
      const on = (i + f) % 2 === 0 || f === 3;
      if (!on) continue;
      const ang = (i / NZ) * Math.PI * 2 + 0.3;
      const [x, y] = pol(ang, r * 0.86);
      const yy = y - 3 - (f - 3) * 0.6;
      glyph(p, ZAP, x - 2, yy - 4, f <= 5 ? (gx, gy) => (gy <= 3 ? C.HT : C.GD) : (gx, gy) => (gy <= 3 ? C.GD : C.R));
    }
  }

  // ── 하늘에서 꽂히는 벼락(0~2f): 위에서 (0,0) 으로. 0f 굵은 금(금백 심 3px) + 곁가지, 1f 다른 길 중간 굵기, 2f 가는 잔상.
  if (f <= 2) {
    const sx = Math.round((rand(seed, 70) - 0.5) * 16);
    const top = -T + 2;
    const pathSeed = seed * 101 + (f === 1 ? 7 : 0);
    const path = boltPath(pathSeed, sx, top, 0, -3, 0.2, 5).map(([x, y]) => [Math.round(x), Math.round(y)]);
    if (f === 0) {
      drawBolt(p, path, 5, { coreHalf: 1.05, taper: 0.3 });
      for (const fk of boltForks(pathSeed, path, 4, 26 * k, 0.8)) drawBolt(p, fk.map(([x, y]) => [Math.round(x), Math.round(y)]), 1, { mid: C.GD });
    } else if (f === 1) {
      drawBolt(p, path, 3, { taper: 0.3 });
      for (const fk of boltForks(pathSeed, path, 2, 18 * k, 0.8)) drawBolt(p, fk.map(([x, y]) => [Math.round(x), Math.round(y)]), 1, { mid: C.R });
    } else {
      drawBolt(p, path.filter(([, y]) => y > top * 0.55), 1, { mid: C.R });
    }
  }

  // ── 꽂힌 자리 번쩍(0~1f): 금백 원 + 금 테 + 짧은 8줄기
  if (f <= 1) {
    const L = (f === 0 ? 16 : 10) * k;
    for (let i = 0; i < 8; i++) {
      const ang = (i / 8) * Math.PI * 2 + Math.PI / 8, ll = i % 2 ? L * 0.6 : L;
      const ex = Math.cos(ang) * ll, ey = Math.sin(ang) * ll * 0.75;
      p.line(0, 0, ex, ey, (u) => (u < 0.5 ? C.HT : f === 0 ? C.GD : C.R));
    }
    const R0 = (f === 0 ? 7 : 4.5) * k;
    p.ellipse(0, 0, R0 + 1, (R0 + 1) * 0.75, C.OUT);
    p.ellipse(0, 0, R0, R0 * 0.75, (d) => (d > 0.65 ? C.GD : C.HT));
  }
}
