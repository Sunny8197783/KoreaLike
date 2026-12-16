// 칠성명경검 시전(결합 M7, fx_cast): 사인참사검 시전의 큰 형. 손에서 칼을 뽑아 긋는 순간 흰·황백 칼빛 반달이 번쩍하고(0f),
// 쏘는 세 갈래(검기 3, 20° 부채)로 금 길줄이 뻗어 어디로 가는지 보인다(0~1f). 이어 가운데 길을 따라 북두칠성이 한 별씩 켜지며 금 선으로
// 이어지고, 국자 안에 작은 명경이 떠올라 흰 빛으로 번쩍(3~4f) — 칼과 거울이 함께 나간다. 손 쪽부터 금 부스러기로 흩어진다.
// 기점 = 손(검기가 떠나는 곳), +x = 쏘는 방향. 16 방향 화면 격자 래스터. 6색: 적 어둠 · 적 · 놋쇠 · 금 · 황백 · 흰.
import { rand } from "../../vendor/pixelfx/src/core/index.js";
import { C, rot, star, DIPPER, DIPPER_LINKS } from "./union_chilseong_myeonggyeonggeom_lib.js";

const FPS = 20, N = 11, END = N / FPS;
const U = 84;                                              // 별자리 길이(px)
const BORN = [0, 1, 1, 2, 2, 3, 3];
const FAN = [-20, 0, 20].map((d) => (d * Math.PI) / 180);

export const meta = {
  name: "Chilseong myeonggyeong-geom cast (union M7)",
  desc: "White-hot sword-draw crescent at the hand, three gold path lines for the three sword-waves, then the Big Dipper unfolds along the centre line with a small mirror flashing white in its bowl, and scatters from the hilt end.",
  tags: ["nk2", "cast", "union", "one-shot"], size: [201, 201], origin: [100, 100], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { seed: 6 },
};

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const A = o.angle || 0, seed = o.seed;
  p.place(p.tx, p.ty, false, 0);
  const { toS, toL } = rot(A);
  const f = Math.floor(t * FPS + 1e-6);

  // ① 칼 뽑는 빛 반달(0~3f): 0f 흰·황백, 1f 황백·적 밝음 대신 금·적, 2f 적, 3f 적 어둠
  if (f <= 3) {
    const R0 = 20, cx = -9;
    const span = [1.2, 1.3, 1.15, 0.85][f];
    const W = [8, 6, 4, 2][f];
    p.shade(-32, -32, 32, 32, (x, y) => {
      const [lx0, ly] = toL(x, y);
      const lx = lx0 - cx;
      const d = Math.hypot(lx, ly), a = Math.atan2(ly, lx);
      if (Math.abs(a) > span || d > R0 || d < R0 - W * (1 - (Math.abs(a) / span) * 0.6)) return;
      const v = (R0 - d) / W;
      if (f === 0) return v < 0.3 ? C.W : v < 0.65 ? C.YH : C.Y;
      if (f === 1) return v < 0.3 ? C.YH : v < 0.6 ? C.Y : C.R;
      if (f === 2) return v < 0.5 ? C.R : C.RD;
      return C.RD;
    });
  }
  // ② 세 갈래 길줄(0~2f): 검기 세 줄기가 갈 방향. 0f 황백 실선, 1f 금 점선이 앞으로 흐름, 2f 끝만 남는다
  if (f <= 2) {
    for (const da of FAN) {
      const c = Math.cos(da), s = Math.sin(da);
      const a0 = f === 2 ? 70 : 12, a1 = f === 0 ? 62 : 96;
      const [ax, ay] = toS(c * a0, s * a0), [bx, by] = toS(c * a1, s * a1);
      p.line(ax, ay, bx, by, f === 0 ? C.YH : C.Y, (u) => (f >= 1 && Math.floor(u * 40 - f * 2) % 3 === 0 ? 0 : 1));
      if (f <= 1) { const [tx, ty] = toS(c * (a1 + 1), s * (a1 + 1)); star(p, tx, ty, f === 0 ? 2 : 1, C.W, C.YH, C.Y); }
    }
  }
  // ③ 별자리 선
  const S = DIPPER.map(([x, y]) => toS(14 + x * U, y * U).map(Math.round));
  const gone = (k) => 7 + Math.floor(k * 0.5);
  DIPPER_LINKS.forEach(([a, b], i) => {
    const on = Math.max(BORN[a], BORN[b]);
    if (f < on) return;
    const end = Math.min(gone(a), gone(b));
    if (f > end + 1) return;
    const fresh = f === on;
    const dots = f >= end ? (f === end ? 2 : 3) : 0;
    p.line(S[a][0], S[a][1], S[b][0], S[b][1], fresh ? C.YH : f <= 5 ? C.Y : C.GD,
      (u) => (dots && Math.floor(u * 40 + i) % dots !== 0 ? 0 : u < 0.08 || u > 0.92 ? 0 : 1));
  });
  // ④ 국자 안 명경(3~7f): 3f 흰 원 + 십자, 4f 금 테 거울, 5~6f 작아지며, 7f 점
  {
    const bx = (DIPPER[3][0] + DIPPER[4][0] + DIPPER[5][0] + DIPPER[6][0]) / 4, byy = (DIPPER[3][1] + DIPPER[4][1] + DIPPER[5][1] + DIPPER[6][1]) / 4;
    const [mx, my] = toS(14 + bx * U, byy * U).map(Math.round);
    const mr = [0, 0, 0, 4.5, 4.2, 3.6, 3, 0, 0, 0, 0][f];
    if (mr) {
      p.shade(mx - 8, my - 8, mx + 8, my + 8, (x0, y0) => {
        const x = x0 - 0.5 - mx, y = y0 - 0.5 - my, d = Math.hypot(x, y);
        if (d > mr) return;
        if (f === 3) return d < mr - 1.5 ? C.W : C.YH;
        if (d > mr - 1) return f >= 5 ? C.GD : C.Y;
        if (Math.abs(x + y) < 0.7) return C.W;
        return x + y < 0 ? C.YH : C.Y;
      });
      if (f === 3) star(p, mx, my, 7, C.W, C.W, C.YH, true);
      if (f === 4) star(p, mx, my, 0, C.W, C.W, C.W);
    } else if (f === 7) p.px(mx, my, C.YH);
  }
  // ⑤ 별
  for (let k = 0; k < 7; k++) {
    const age = f - BORN[k];
    if (age < 0) continue;
    const [X, Y] = S[k];
    const g = gone(k);
    if (f > g + 2) continue;
    if (f >= g) {
      const q = f - g;
      for (let j = 0; j < 3; j++) {
        const an = rand(seed, k, j) * Math.PI * 2, dd = 1.5 + q * 1.8;
        p.px(Math.round(X + Math.cos(an) * dd), Math.round(Y + Math.sin(an) * dd - q), q === 0 ? C.Y : C.GD);
      }
      if (q === 0) p.px(X, Y, C.YH);
      continue;
    }
    if (age === 0) star(p, X, Y, 3, C.W, C.W, C.YH, true);
    else if (age === 1) star(p, X, Y, 2, C.W, C.YH, C.Y, true);
    else star(p, X, Y, (f + k) % 2 === 0 ? 2 : 1, C.YH, C.Y, C.GD);
  }
  // ⑥ 칼끝 불티(1~3f)
  for (let i = 0; i < 6; i++) {
    const q = f - 1;
    if (q < 0 || q > 2) continue;
    const side = i % 2 ? 1 : -1, a = side * [1.0, 0.7, 0.45][Math.floor(i / 2)];
    const d0 = 21 + q * (5 + (i >> 1) * 2);
    const [ax, ay] = toS(-9 + Math.cos(a) * (d0 - 3), Math.sin(a) * (d0 - 3)), [bx, by] = toS(-9 + Math.cos(a) * d0, Math.sin(a) * d0);
    p.line(ax, ay, bx, by, q === 0 ? C.YH : q === 1 ? C.Y : C.R);
  }
}
