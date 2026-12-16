// 칠성명경검 반사 검기(결합 M7, 반사 탄 TAG_REFLECT 몸통): 붉은 검기가 명경에 부딪혀 꺾여 나온 '빛의 검기'.
// 같은 곧은 날 꼴(날 길이 = 판정 지름, o.r 사다리)이지만 적이 하나도 없다 — 흰 거울빛 앞날, 황백·밝은 금 몸, 놋쇠 뒷날.
// 가운데 흰 네 갈래 반짝(반사 빛), 홈의 일곱 별은 흰 점. 뒤엔 빛 물결 세 겹(황백 실선 · 금 점선 · 놋쇠 점선 — 빛이 날아간다).
// 16 방향 화면 격자 래스터. 6색: 외곽 #1a1a1a · 놋쇠 #a97c1b · 금 #e8b931 · 밝은 금 #f5d66b · 황백 #fff1b8 · 흰 #f2ece0.
import { clamp, rand } from "../../vendor/pixelfx/src/core/index.js";
import { C, rot, star } from "./union_chilseong_myeonggyeonggeom_lib.js";

const FPS = 14, N = 8;

export const meta = {
  name: "Chilseong myeonggyeong-geom reflected light blade (union M7)",
  desc: "The mirrored sword-wave: same straight blade at the hit width but made of light (white edge, pale gold body, brass back), a four-point glint at its middle, seven white stars, three light ripples behind.",
  tags: ["nk2", "projectile", "union", "light", "loop"], size: [90, 90], origin: [45, 45], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 19, seed: 13 },
};

const dims = (r) => {
  const T = clamp(Math.round(3 + r * 0.16), 5, 9);
  const B = clamp(Math.round(r * 0.09), 1, 3);
  const S = Math.round(clamp(r * 0.75, 8, 26));
  return { T, B, S };
};

export function frame(o) {
  const { T, S } = dims(o.r);
  const E = Math.ceil(Math.max(o.r + 4, T + 1.4 * (9 + Math.round(S * 0.22)) + 6));
  return { size: [E * 2 + 1, E * 2 + 1], origin: [E, E] };
}

export function draw(p, t, o) {
  const r = o.r, seed = o.seed, A = o.angle || 0;
  p.place(p.tx, p.ty, false, 0);
  const { toS, toL } = rot(A);
  const f = Math.floor(t * FPS + 1e-6) % N;
  const { T, B, S } = dims(r);
  const xf = (v) => B * (1 - v * v);
  const th = (v) => Math.max(1.5, T * Math.max(0, 1 - Math.pow(Math.abs(v), 2.4)));

  // ① 메아리 + 빛줄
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
  echo(3 + jit(1), 0.84 - 0.06 * jit(2), C.YH, false, 0);
  echo(6 + Math.round(S * 0.15) + jit(3), 0.66 - 0.06 * jit(4), C.Y, true, 1);
  echo(9 + Math.round(S * 0.3) + jit(5), 0.46 - 0.06 * jit(6), C.GD, true, 2);
  // ② 날 몸
  const E = r + T + B + 6;
  p.shade(-E, -E, E, E, (x, y) => {
    const [lx, ly] = toL(x, y);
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
    if (Math.abs(v) > 0.93) return d < 1 ? C.W : C.Y;
    if (d < 1.5) return C.W;
    if (d < 2.5) return C.YH;
    if (back - lx > -1.01) return C.GD;
    if (w >= 5 && back - lx > -2.01) return C.Y;
    return C.YL;
  });

  // ③ 일곱 별(흰 점) — 반짝임이 바깥 끝에서 가운데로 모였다 퍼진다(빛이 맥박 친다)
  const VS = [-0.76, -0.52, -0.28, 0, 0.28, 0.52, 0.76];
  const pulse = [3, 2, 1, 0, 1, 2, 3, -1][f];
  for (let k = 0; k < 7; k++) {
    const v = VS[k];
    const lx = xf(v) - Math.max(2, th(v) * 0.55);
    const [sx, sy] = toS(lx, v * r);
    if (k === 3) continue;
    if (Math.abs(k - 3) === pulse) star(p, sx, sy, 1, C.W, C.W, C.W);
    else p.px(Math.round(sx), Math.round(sy), C.W);
  }
  // ④ 가운데 네 갈래 반사 빛: 늘 1~3 팔, 3f 에 가장 크다(대각 포함)
  {
    const [sx, sy] = toS(xf(0) - th(0) * 0.5, 0);
    const arm = [2, 2, 3, 4, 3, 2, 2, 3][f];
    star(p, sx, sy, arm, C.W, C.W, C.YH, arm >= 4);
  }
}
