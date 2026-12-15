// 삼지창 세 갈래 찌르기(M7 재제작): 붉은 자루 끝 금 ψ 가름대에서 세 창날이 판정 갈래(±15°)를 따라 판정 길이 o.len 까지 뻗는다.
// 한 시트 = 한 세트(세 갈래가 시트 안에 정확한 각으로) · 방향 줄(dirs) = 세트의 가운데 방향 · 크기 사다리 key len(px, 피벗 → 날끝).
// 0f 금빛으로 달군 삼지창 전체가 판정 끝까지 번쩍(+ 날끝 별) → 1f 붉은 창 줄기 + 금 창날, 날끝 큰 별빛(타격, 홀드)
// → 2f 날끝 불꽃이 앞으로 튐 → 3~5f 뿌리부터 식어 걷히고 창날이 물러나며 꺼진다.
// 6색: 외곽 #1a1a1a · 적 2단(#8c1f22 #c8322d) · 황 3단(#a97c1b #e8b931 #fff1b8).
import { clamp, rand, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { Grid, COL as C } from "./samjichang_px.js";

const FPS = 20, N = 6, FAN = (15 * Math.PI) / 180, M = 9;

export const meta = {
  name: "Samjichang trident thrust (M7)",
  desc: "Three-pronged spirit trident: red shaft, gold psi crossbar, three red thrust jets along the true hit lines (±15°) to the true hit length, gold leaf blades with star glints at the tips, then cooling from the root and pulling back.",
  tags: ["nk2", "melee", "weapon_red", "thrust", "one-shot", "dirs"], size: [200, 200], origin: [100, 100],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { len: 152, seed: 11 },
};

export function frame(o) {
  const R = Math.round(o.len) + M;
  return { size: [R * 2 + 1, R * 2 + 1], origin: [R, R] };
}

/** v 쪽(방향 (dx,dy) 의 옆)이 화면 위·왼쪽이면 true — 빛은 왼쪽 위에서. */
const lit = (v, dx, dy) => { const sy = v * dx, sx = -v * dy; return sy < -0.3 || (Math.abs(sy) <= 0.3 && sx < 0); };

export function draw(p, t, o) {
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const L = Math.round(o.len), R = L + M, seed = o.seed ?? 11;
  const a = o.angle ?? 0;
  const g = new Grid(R);
  const Lb = Math.round(clamp(L * 0.12, 13, 26));              // 창날 길이
  const Wb = clamp(Math.round(L * 0.02 + 2.2), 4, 6);           // 창날 반폭
  const cb = Math.round(clamp(L * 0.27, 44, 66));               // 가름대 거리(자루 끝): 무당 몸 구멍(body+16, 손에서 30~42px) 밖에 ψ 가 보이게
  const wMax = clamp(2.3 + L * 0.0045, 2.75, 3.7);                // 창 줄기 최대 반폭(길수록 조금 굵게)
  const side0 = cb + 4;                                          // 옆 갈래가 시작하는 거리(자기 선 위)
  const pull = [0, 0, 0, 2, 5, 8][f];                            // 창날 물러남
  const cut = [0, 0, 0, 0.5, 0.82, 1][f];                        // 뿌리부터 걷힘

  const T3 = [-1, 0, 1].map((k) => { const aa = a + k * FAN; return { k, dx: Math.cos(aa), dy: Math.sin(aa) }; });
  const D = T3[1];
  const hot = f === 0;

  // ① 자루: 피벗(손) → 가름대. 붉은 옻칠 + 금 고리 둘.
  if (f <= 2) {
    g.field(0, 0, D.dx, D.dy, 3, cb, 2, (u, v) => {
      const av = Math.abs(v);
      if (av > 1.05) return 0;
      if (Math.abs(u - (cb - 3)) < 0.9 || Math.abs(u - (cb - 7)) < 0.9) return hot ? C.YH : lit(v, D.dx, D.dy) || av < 0.5 ? C.YH : C.Y;
      if (hot) return av < 0.5 ? C.YH : C.Y;
      return av < 0.5 || lit(v, D.dx, D.dy) ? C.R : C.RD;
    });
  }

  // ② 가름대 ψ: 자루 끝에서 양 갈래 뿌리까지 앞으로 휘는 굵은 금 활(3px) + 가운데 붉은 구슬. 줄기가 걷히는 3f 부터는 함께 사라진다.
  if (f <= 2) {
    const vc = side0 * Math.sin(FAN);
    const ucv = (v) => cb + (side0 * Math.cos(FAN) - cb) * Math.pow(Math.abs(v) / vc, 1.6);
    g.field(0, 0, D.dx, D.dy, cb - 3, side0 + 3, vc + 2, (u, v) => {
      if (Math.abs(v) > vc + 0.7) return 0;
      const d = u - ucv(v);
      if (d < -1.6 || d > 1.2) return 0;
      if (f === 3) return d > 0 ? C.R : C.RD;
      if (hot) return C.YH;
      return d > 0.4 ? C.YH : d > -0.7 ? C.Y : C.YD;
    });
    if (f <= 2) g.field(0, 0, D.dx, D.dy, cb - 1.2, cb + 1.2, 1.2, (u, v) => (hot ? C.YH : Math.abs(v) < 0.5 && u > cb - 0.5 ? C.Y : C.R));
  }

  for (const T of T3) {
    const s0 = T.k === 0 ? cb + 1 : side0;
    const tip = L - pull, bs = tip - Lb;                         // 창날 뿌리
    // ③ 창 줄기(붉은 찌르기 띠): 앞으로 갈수록 굵어진다(반폭 1.25 → wMax). 뿌리부터 걷힌다.
    const sCut = lerp(s0, bs, cut);
    if (bs - sCut > 1 && f <= 4) {
      g.field(0, 0, T.dx, T.dy, sCut, bs + 1, 4, (u, v) => {
        const q = clamp((u - s0) / Math.max(1, bs - s0));
        const w = lerp(1.25, wMax, Math.pow(q, 1.5));
        const av = Math.abs(v);
        if (av > w + 0.15) return 0;
        if (hot) return av < w - 0.9 ? C.YH : C.Y;
        if (f === 4) return av < 0.6 && (Math.round(u) % 3) !== 0 ? C.RD : 0;
        if (f === 3) return av < w - 1 ? C.R : C.RD;
        return av < w - 0.9 ? C.R : C.RD;
      });
      // 등줄(속 빛): 비스듬해도 끊기지 않게 1px 브레젠햄으로 — 앞쪽일수록 뜨겁다
      if (f <= 3) {
        const u0 = sCut + 1, u1 = bs - 1;
        g.line(T.dx * u0, T.dy * u0, T.dx * u1, T.dy * u1, (i, n) => {
          const q = (u0 + (u1 - u0) * (n ? i / n : 0) - s0) / Math.max(1, bs - s0);
          if (hot) return C.YH;
          if (f === 3) return C.R;
          if (f === 2) return q > 0.55 ? C.Y : 0;
          return q > 0.45 ? C.YH : q > 0.15 ? C.Y : 0;
        });
      }
    }
    // ④ 창날: 잎 모양(뿌리 반폭 0.5 → 0.28 지점 최대 → 뾰족한 끝) + 등날. 날끝 = 판정 끝(tip).
    if (f <= 5) {
      const ox = T.dx * bs, oy = T.dy * bs;
      g.field(ox, oy, T.dx, T.dy, -1, Lb + 1, Wb + 1, (u, v) => {
        const x = u / Lb;
        if (x < 0 || x > 1.0) return 0;
        const prof = x < 0.28 ? 0.5 + 0.5 * Math.sin((x / 0.28) * Math.PI * 0.5) : Math.pow(1 - (x - 0.28) / 0.72, 1.1);
        const hw = Wb * prof, av = Math.abs(v);
        if (av > hw + 0.3) return 0;
        if (f === 5) return av > hw - 0.7 || x > 0.85 ? C.RD : 0;   // 꺼지는 창날 테두리만
        if (f === 4) return av < 0.6 ? C.R : C.RD;
        if (hot) return av < 0.6 || av < hw - 1.4 ? C.YH : C.Y;
        if (f === 3) return av < 0.6 ? C.Y : C.R;
        if (av < 0.6) return C.YH;                                 // 등날
        const up = lit(v, T.dx, T.dy);
        if (av > hw - 0.8) return up ? C.Y : C.YD;                 // 날 가장자리
        return up ? (x > 0.2 && x < 0.75 ? C.YH : C.Y) : C.Y;
      });
      // 날 뿌리 코등이(가로 금 막대)
      if (f <= 3) g.field(ox, oy, T.dx, T.dy, -2.2, -0.6, Wb * 0.6 + 0.6, (u, v) => (hot ? C.YH : f === 3 ? C.RD : lit(v, T.dx, T.dy) ? C.Y : C.YD));
      // 옆 갈래 미늘: 창날 뿌리 바깥쪽에서 뒤로 젖힌 갈고리 2px
      if (T.k !== 0 && f <= 3) {
        const sg = T.k, nx = -T.dy * sg, ny = T.dx * sg;
        const bx = ox + nx * (Wb * 0.6), by = oy + ny * (Wb * 0.6);
        const c = hot ? C.YH : f === 3 ? C.RD : C.Y;
        for (const w of [0, 1]) g.line(bx - T.dx * w, by - T.dy * w, bx - T.dx * (5 + w) + nx * 3, by - T.dy * (5 + w) + ny * 3, c);
      }
    }
  }

  // ⑤ 날끝 별빛(타격): 0f 작은 +, 1f 큰 + 와 짧은 x, 2f x
  if (f <= 2) {
    for (const T of T3) {
      const tx = Math.round(T.dx * L), ty = Math.round(T.dy * L);
      const arm = [3, 5, 3][f], darm = [0, 2, 0][f];
      for (let i = -arm; i <= arm; i++) {
        const c = Math.abs(i) <= 1 || f === 0 ? C.YH : C.Y;
        if (f < 2) { g.set(tx + i, ty, c); g.set(tx, ty + i, c); }
        else if (Math.abs(i) <= 2) { g.set(tx + i, ty + i, c); g.set(tx + i, ty - i, c); }
      }
      for (let i = 1; i <= darm; i++) for (const [sx, sy] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) g.set(tx + sx * i, ty + sy * i, C.Y);
    }
  }

  g.outline(C.OUT);

  // ⑤' 바람 가름 줄: 0~1f 각 갈래 양옆(판정 폭 가장자리 쪽)으로 앞으로 흐르는 짧은 1px 대시 — 찌르는 속도와 폭
  if (f <= 1) {
    for (const T of T3) for (const sg of [-1, 1]) {
      if (f === 1 && T.k !== sg) continue;                     // 1f 는 부채 바깥 두 줄만(판정 부채의 가장자리)
      const off = sg * (Wb + 2.5), nx = -T.dy * off, ny = T.dx * off;
      const u0 = Math.round(L * (f === 0 ? 0.6 : 0.5)), u1 = L - Lb - 3;
      for (let u = u0; u < u1; u += 9) {
        const a0 = u + f * 4, a1 = Math.min(u1, a0 + (f === 0 ? 6 : 4));
        if (a1 - a0 < 2) continue;
        g.line(T.dx * a0 + nx, T.dy * a0 + ny, T.dx * a1 + nx, T.dy * a1 + ny, f === 0 ? C.Y : C.R, true);
      }
    }
  }

  // ⑥ 불꽃: 날끝에서 앞·바깥으로 튀는 짧은 금 획(외곽선 없이, 판정 끝 밖으로 몇 px 만)
  if (f >= 1) {
    for (const T of T3) {
      for (let i = 0; i < 5; i++) {
        const r1 = rand(seed, T.k * 7 + i, 1), t0 = 1 + r1 * 1.2, age = f - t0;
        if (age < 0 || age > 2.8) continue;
        const sa = Math.atan2(T.dy, T.dx) + lerp(-1.3, 1.3, rand(seed, T.k * 7 + i, 2));
        const sp = lerp(2.2, 3.6, rand(seed, T.k * 7 + i, 3));
        const d0 = 3 + age * sp, d1 = d0 + (age < 1.4 ? 2 : 1);
        const bx = T.dx * (L - 3), by = T.dy * (L - 3);
        const c = age < 1 ? C.YH : age < 2 ? C.Y : C.R;
        g.line(bx + Math.cos(sa) * d0, by + Math.sin(sa) * d0, bx + Math.cos(sa) * d1, by + Math.sin(sa) * d1, c, true);
      }
    }
  }
  g.emit(p);
}
