// 칠성명경검 검기(결합 M7, 투사체 몸통 fx): 사인참사검 곧은 붉은 검기의 큰 형 — 날 길이 = 판정 지름(o.r = 판정 반경, 크기 사다리).
// 앞날은 흰 거울빛 1px → 황백 → 금으로 달궈졌고(사인참사검은 금 → 적), 날 가운데에 둥근 명경(작은 놋쇠 거울)이 박혀 뒤로 볼록 나온다.
// 거울 양쪽 홈에 북두 여섯 별 — 반짝임이 별 → 거울 → 별로 흐르고, 거울 차례엔 거울이 흰 십자로 번쩍. 뒤엔 붉은 메아리 + 금 점선 빛 메아리.
// 16 방향: o.angle 로 방향마다 화면 격자에서 새로 그린다(회전 그리기 없음). 6색: 외곽 #1a1a1a · 적 2단 · 금 · 황백 · 흰.
import { clamp, rand } from "../../vendor/pixelfx/src/core/index.js";
import { C, rot, star } from "./union_chilseong_myeonggyeonggeom_lib.js";

const FPS = 14, N = 8;

export const meta = {
  name: "Chilseong myeonggyeong-geom blade (union M7)",
  desc: "Straight red sword-wave across the flight line at the true hit width, white-hot mirror edge, a round brass mirror set in its middle, six Dipper stars twinkling along it, red and gold echo arcs behind.",
  tags: ["nk2", "projectile", "union", "loop"], size: [90, 90], origin: [45, 45], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 19, seed: 11 },
};

const dims = (r) => {
  const T = clamp(Math.round(4 + r * 0.2), 7, 11);       // 날 두께(진행 방향)
  const B = clamp(Math.round(r * 0.08), 1, 3);           // 가운데가 조금 앞서는 휨
  const S = Math.round(clamp(r * 0.75, 8, 26));
  const MR = r < 22 ? 2.6 : r < 30 ? 3.1 : 3.6;          // 명경 반지름
  return { T, B, S, MR };
};

export function frame(o) {
  const { T, S } = dims(o.r);
  const E = Math.ceil(Math.max(o.r + 4, T + 1.4 * (9 + Math.round(S * 0.22)) + 4));
  return { size: [E * 2 + 1, E * 2 + 1], origin: [E, E] };
}

export function draw(p, t, o) {
  const r = o.r, seed = o.seed, A = o.angle || 0;
  p.place(p.tx, p.ty, false, 0);
  const { toS, toL } = rot(A);
  const f = Math.floor(t * FPS + 1e-6) % N;
  const { T, B, S, MR } = dims(r);
  const xf = (v) => B * (1 - v * v);                     // 앞날 x(local)
  const th = (v) => Math.max(1.5, T * Math.max(0, 1 - Math.pow(Math.abs(v), 2.4)));
  const fu = (v) => Math.max(3, Math.round(3 + (th(v) - 3) * 0.42));   // 홈(별 줄) 깊이
  const mc = [xf(0) - T * 0.62, 0];                      // 명경 가운데(local)

  // ① 메아리: 날 뒤를 따라 휜 두 겹 — 가까운 붉은 실선, 먼 금 점선(거울빛). 프레임마다 1px 떨림.
  const echo = (gap, span, col, dash, i) => {
    const pts = [];
    const n = Math.max(10, Math.round(r * span));
    for (let j = 0; j <= n; j++) {
      const v = -span + (2 * span * j) / n;
      pts.push(toS(xf(v) - th(v) - gap - (1 - (v * v) / (span * span)) * gap * 0.35, v * r));
    }
    for (let j = 1; j < pts.length; j++) {
      if (dash && (j + f + i) % 3 === 0) continue;
      p.line(pts[j - 1][0], pts[j - 1][1], pts[j][0], pts[j][1], col);
    }
  };
  const jit = (i) => Math.floor(rand(seed, i, 41 + f) * 2);
  echo(3 + jit(1), 0.82 - 0.06 * jit(2), C.R, false, 0);
  echo(7 + Math.round(S * 0.22) + jit(3), 0.6 - 0.06 * jit(4), C.Y, true, 1);

  // ② 날 몸 + 명경: 화면 픽셀마다 local 로 되돌려 깊이로 칠한다.
  const E = r + T + B + 6;
  p.shade(-E, -E, E, E, (x, y) => {
    const [lx, ly] = toL(x, y);
    const md = Math.hypot(lx - mc[0], ly - mc[1]);
    if (md <= MR + 1.05) {                               // 명경: 흰 면 · 황백 · 금 테 · 먹 받침
      if (md > MR) return C.OUT;
      if (md > MR - 1) return C.Y;
      const ux = lx - mc[0], uy = ly - mc[1];
      if (Math.abs(ux - uy * 0.8) < 0.7) return C.W;      // 거울면 비스듬한 흰 반사 한 줄
      return ux > -0.6 ? C.YH : C.Y;                      // 앞(+x) 쪽이 밝다
    }
    const v = ly / r;
    if (Math.abs(v) > 1 + 1.2 / r) return;
    const vc = clamp(v, -1, 1);
    const front = xf(vc), w = th(vc), back = front - w;
    const inBody = Math.abs(v) <= 1 && lx <= front && lx >= back;
    if (!inBody) {
      if (lx > front + 1.05 || lx < back - 1.05) return;
      return C.OUT;
    }
    const d = front - lx;
    if (Math.abs(v) > 0.93) return d < 1 ? C.YH : C.R;  // 날 끝은 가늘게
    if (d < 1) return C.W;
    if (d < 2) return C.YH;
    if (d < 3) return C.Y;
    const g = fu(vc) + 1;
    if (w >= 6 && Math.abs(v) < 0.88 && d >= g - 0.5 && d < g + 0.5) return C.RD;   // 홈
    if (back - lx > -1.01) return C.RD;
    return C.R;
  });

  // ③ 북두 여섯 별(홈 위) + 가운데 명경(k = 3). 반짝임이 한 칸씩 흐른다(8f: 7 자리 + 날 끝 반짝).
  const VS = [-0.76, -0.52, -0.28, 0, 0.28, 0.52, 0.76];
  for (let k = 0; k < 7; k++) {
    const v = VS[k];
    if (k === 3) {
      const [sx, sy] = toS(mc[0], 0);
      if (f === 3) star(p, sx, sy, 4, C.W, C.W, C.YH);
      else if (f === 4) star(p, sx, sy, 2, C.W, C.YH, C.Y);
      continue;
    }
    const lx = xf(v) - fu(v) - 1.5;
    const [sx, sy] = toS(lx, v * r);
    if (k === f) star(p, sx, sy, 2, C.W, C.YH, C.Y);
    else if (k === (f + 7) % 8) star(p, sx, sy, 1, C.YH, C.Y, C.Y);
    else p.px(Math.round(sx), Math.round(sy), C.YH);
  }
  // ④ 날 끝 반짝: 7f 에 양 끝 앞모서리에서 금 십자(어디까지 닿는지 — 판정 끝)
  if (f === 7 || f === 0) {
    for (const sgn of [-1, 1]) {
      const [sx, sy] = toS(xf(sgn) + 0.5, sgn * r);
      star(p, sx, sy, f === 7 ? 2 : 1, C.W, C.YH, C.Y);
    }
  }
}
