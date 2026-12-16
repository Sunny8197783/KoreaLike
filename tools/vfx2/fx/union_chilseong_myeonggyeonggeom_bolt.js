// 칠성명경검 칠성 낙뢰(결합 M7, fx_bolt): 반사 검기가 노린 귀신 위로 하늘에서 흰 거울빛 벼락이 꽂히고, 판정 원(o.r = 낙뢰 반경 px, 사다리)
// 둘레에 북두 일곱 별이 한꺼번에 켜진다. 0f(피해 순간) = 벼락 + 흰 불꽃 + 판정 원 전체 금 고리 + 일곱 별 큰 십자 — 어디까지 맞는지 한눈에.
// 1~2f 벼락이 금·붉은 갈래로 식고 고리가 끊기며 바닥에 붉은 금(균열)이 방사로 갈라진다. 3~8f 일곱 별만 남아 차례로 반짝이며 1px 씩 떠올라 꺼진다.
// 피벗 = 맞은 자리(바닥, 판정 원 가운데). 6색: 적 어둠 · 적 · 놋쇠 · 금 · 황백 · 흰.
import { rand, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, star, sevenAngles, DIPPER, DIPPER_LINKS } from "./union_chilseong_myeonggyeonggeom_lib.js";

const FPS = 16, N = 9, END = N / FPS;
const SKY = 96;                                           // 벼락 시작 높이(px)

export const meta = {
  name: "Chilseong bolt (union M7)",
  desc: "A white mirror-light lightning bolt drops on the target; a gold ring at the exact strike radius lights with the seven Dipper stars on it, red cracks split the ground, then the seven stars twinkle out one by one, rising.",
  tags: ["nk2", "impact", "union", "lightning", "one-shot"], size: [101, 156], origin: [50, 102], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { r: 42, seed: 21 },
};

export function frame(o) {
  const E = Math.ceil(o.r + 6);
  return { size: [E * 2 + 1, SKY + 6 + E + 1], origin: [E, SKY + 6] };
}

// 벼락 꺾임점(바닥 → 하늘): 씨앗 고정, 아래로 갈수록 가운데로 모인다
function boltPts(seed) {
  const pts = [[0, 0]];
  const n = 7;
  for (let i = 1; i <= n; i++) {
    const u = i / n;
    const sway = (rand(seed, i, 3) - 0.5) * 14 * Math.min(1, u * 1.6);
    pts.push([Math.round(sway), -Math.round(u * SKY)]);
  }
  return pts;
}

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const S7 = sevenAngles(0).map((a) => [Math.round(Math.cos(a) * r), Math.round(Math.sin(a) * r)]);
  const B = boltPts(seed);

  // ① 바닥 붉은 균열(1~5f): 가운데에서 방사로 갈라진 금, 갈수록 식는다
  if (f >= 1 && f <= 5) {
    const reach = [0, 0.45, 0.6, 0.6, 0.6, 0.55][f] * Math.min(r, 40);   // 큰 원에서도 균열은 맞은 자리 둘레만(벌레처럼 길지 않게)
    for (let i = 0; i < 7; i++) {
      const a0 = (i / 7) * TAU + rand(seed, i, 7) * 0.5;
      let x = 0, y = 0, a = a0;
      const steps = Math.round(reach / 3);
      for (let s = 0; s < steps; s++) {
        a += (rand(seed, i, 20 + s) - 0.5) * 0.65;
        const nx = x + Math.cos(a) * 3, ny = y + Math.sin(a) * 3;
        const col = f <= 2 ? (s < steps * 0.5 ? C.Y : C.R) : f <= 4 ? C.R : C.RD;
        if (!(f === 5 && s % 2)) p.line(x, y, nx, ny, col);
        x = nx; y = ny;
      }
    }
  }

  // ② 판정 원 고리(0~2f): 0f 금 2px(바깥 금 · 안쪽 황백), 1f 금 1px + 바깥으로 1px, 2f 놋쇠 점선
  if (f <= 2) {
    const R0 = r + [0, 1, 2][f];
    p.shade(-R0 - 2, -R0 - 2, R0 + 2, R0 + 2, (x0, y0) => {
      const x = x0 - 0.5, y = y0 - 0.5, d = Math.hypot(x, y);
      const g = Math.floor(((Math.atan2(y, x) / TAU) * 56 + 56 + f * 1.5)) % 4;
      if (f === 0) {
        if (d <= R0 + 0.5 && d > R0 - 0.5) return C.Y;
        if (d <= R0 - 0.5 && d > R0 - 1.5) return C.YH;
        if (d <= R0 - 1.5 && d > R0 - 2.5 && g === 0) return C.GD;     // 안쪽 빛 티끌
        return;
      }
      if (f === 1) {
        if (d <= R0 + 0.5 && d > R0 - 0.5) return C.Y;
        if (d <= R0 - 0.5 && d > R0 - 1.5 && g < 2) return C.GD;
        return;
      }
      if (d <= R0 + 0.5 && d > R0 - 0.5 && g < 2) return C.GD;
    });
  }

  // ③ 벼락(0~2f): 0f 흰 3px 심 + 황백 테 + 가지 둘, 1f 황백 2px + 금, 2f 금 1px 토막
  if (f <= 2) {
    const fork = (i0, len, side) => {
      const [x0, y0] = B[i0];
      let x = x0, y = y0;
      for (let s = 0; s < len; s++) {
        const nx = x + side * (2 + rand(seed, i0, s) * 2), ny = y + 3 + rand(seed, i0, s + 9) * 2;
        p.line(x, y, nx, ny, f === 0 ? C.YH : C.Y);
        x = nx; y = ny;
      }
    };
    for (let i = 1; i < B.length; i++) {
      const [x0, y0] = B[i - 1], [x1, y1] = B[i];
      const top = i >= B.length - 2;                     // 하늘 쪽 두 마디는 가늘게(위에서 내려온다)
      if (f === 0) {
        if (!top) for (const dx of [-2, 2]) p.line(x0 + dx, y0, x1 + dx, y1, C.Y);
        for (const dx of top ? [1] : [-1, 1]) p.line(x0 + dx, y0, x1 + dx, y1, top ? C.Y : C.YH);
        p.line(x0, y0, x1, y1, C.W);
      } else if (f === 1) {
        p.line(x0 - 1, y0, x1 - 1, y1, C.Y);
        p.line(x0 + 1, y0, x1 + 1, y1, C.R);
        p.line(x0, y0, x1, y1, C.YH);
      } else if (i % 2 === 1) {
        p.line(x0, y0, x1, y1, C.GD);
      }
    }
    if (f <= 1) { fork(3, 3, -1); fork(5, 3, 1); }
  }

  // ③' 하늘의 북두(0~3f): 벼락이 시작하는 곳에 작은 국자 — 칠성에서 떨어진 벼락. 0f 흰 별 + 황백 선, 1~2f 금, 3f 점
  if (f <= 3) {
    const [tx, ty] = B[B.length - 1], U = 30;
    const P = DIPPER.map(([x, y]) => [Math.round(tx - 12 + x * U), Math.round(ty + 4 + y * U)]);
    if (f <= 2) for (const [a, b] of DIPPER_LINKS) p.line(P[a][0], P[a][1], P[b][0], P[b][1], f === 0 ? C.YH : C.GD, (u) => (u < 0.15 || u > 0.85 ? 0 : f === 2 && Math.floor(u * 12) % 2 ? 0 : 1));
    P.forEach(([x, y], k) => {
      if (f === 0) star(p, x, y, k === 3 ? 2 : 1, C.W, C.W, C.YH);
      else if (f === 1) star(p, x, y, 1, C.YH, C.Y, C.Y);
      else p.px(x, y, f === 2 ? C.YH : C.GD);
    });
  }

  // ④ 맞은 자리 불꽃(0~2f): 0f 흰 원 + 여덟 갈래, 1f 황백 원, 2f 금 점 고리
  if (f <= 2) {
    const cr = [6, 4, 0][f];
    p.shade(-14, -14, 14, 14, (x0, y0) => {
      const x = x0 - 0.5, y = y0 - 0.5, d = Math.hypot(x, y);
      if (cr && d < cr) return d < cr - 2 ? C.W : f === 0 ? C.YH : C.Y;
      if (f === 0 && d < 13 && (Math.abs(x) < 0.6 || Math.abs(y) < 0.6)) return d < 9 ? C.W : C.YH;
      if (f === 0 && d < 9 && Math.abs(Math.abs(x) - Math.abs(y)) < 0.6) return C.YH;
      if (f === 2 && Math.abs(d - 5) < 0.6 && Math.floor(Math.atan2(y, x) * 3 + 20) % 2 === 0) return C.Y;
    });
  }

  // ⑤ 칠성: 0f 큰 십자(대각 포함), 1~2f 중간, 3f 부터 차례로 반짝이며 떠올라 꺼진다(k 번째 별은 3 + k*0.7 f 에 마지막 반짝)
  for (let k = 0; k < 7; k++) {
    const [sx, sy0] = S7[k];
    const rise = Math.max(0, f - 2);
    const sy = sy0 - rise;
    const last = 3 + Math.floor(k * 0.75);
    if (f === 0) { star(p, sx, sy, 3, C.W, C.W, C.YH, true); continue; }
    if (f <= 2) { star(p, sx, sy, 2, C.W, C.YH, C.Y, f === 1); continue; }
    if (f < last) { p.px(sx, sy, C.YH); continue; }
    if (f === last) { star(p, sx, sy, 2, C.W, C.YH, C.Y); continue; }
    if (f === last + 1) { star(p, sx, sy, 1, C.YH, C.Y, C.Y); continue; }
    if (f === last + 2) p.px(sx, sy, C.GD);
  }

  // ⑥ 튀는 불티(1~4f): 맞은 자리에서 위로 튀었다 떨어지는 금·붉은 점
  if (f >= 1 && f <= 4) {
    for (let i = 0; i < 8; i++) {
      const a = -Math.PI / 2 + (rand(seed, i, 51) - 0.5) * 2.6, sp = 10 + rand(seed, i, 52) * 9;
      const q = f - 1 + 0.5;
      const x = Math.cos(a) * sp * q * 0.9, y = Math.sin(a) * sp * q * 0.9 + 3.2 * q * q;
      p.px(Math.round(x), Math.round(y), f <= 2 ? C.YH : f === 3 ? C.Y : C.R);
    }
  }
}
