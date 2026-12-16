// 사슬창 다섯 갈래 찌르기(진화 · M7): 삼지창(vfx_samjichang_thrust)의 붉은 자루 · 금 ψ 가름대 · 붉은 창 줄기 · 금 잎 창날을 그대로 잇고
// 가름대가 ±30° 까지 넓은 금 부채 가름대로 커진다. 가운데 세 갈래(0°, ±15°)는 붉은 찌르기 줄기, 바깥 두 갈래(±30°)는 가름대 끝 고리에서
// 튀어나가는 금 사슬(앞면 고리 · 옆면 고리가 번갈아) — 그 끝에 미늘 창날. 다섯 날끝 = 판정 끝(o.len).
// 한 시트 = 한 세트(다섯 갈래가 시트 안에 정확한 각으로) · 방향 줄(dirs 8) = 세트의 가운데 방향 · 크기 사다리 key len(px, 피벗 → 날끝).
// 0f 하얗게 달군 다섯 갈래 전체가 판정 끝까지 번쩍 + 가름대 보석 섬광 → 1f 타격(홀드): 붉은 줄기 · 금 창날 · 사슬 앞쪽이 뜨겁고 날끝 큰 별
// → 2f 사슬을 따라 빛이 뿌리 쪽으로 되돌아오고 날끝 불꽃이 튐 → 3~5f 뿌리부터 식어 걷히고(사슬 고리는 하나씩 떨어져 나감) 창날이 물러난다.
// 6색: 외곽 #1a1a1a · 적 2단(#8c1f22 #c8322d) · 황 3단(#a97c1b #e8b931 #fff1b8) — 삼지창과 같은 집안 색.
import { clamp, rand, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { Grid, COL as C } from "./samjichang_px.js";

const FPS = 20, N = 6, STEP = (15 * Math.PI) / 180, M = 10;

export const meta = {
  name: "Saseulchang five-prong chain thrust (M7 evolution)",
  desc: "Evolution of the Samjichang trident: a wide gold fan-guard, three red thrust jets (0°, ±15°) and two gold chains (±30°) to the true hit length, barbed gold blades with big star glints, a white-hot first frame, light running back along the chains, then cooling from the root while chain links drop away.",
  tags: ["nk2", "melee", "weapon_red", "thrust", "one-shot", "dirs", "evolution"], size: [220, 220], origin: [110, 110],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { len: 201, seed: 23 },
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
  const L = Math.round(o.len), R = L + M, seed = o.seed ?? 23;
  const a = o.angle ?? 0;
  const g = new Grid(R);
  const hot = f === 0;
  const Lb = Math.round(clamp(L * 0.12, 15, 30));              // 창날 길이(삼지창보다 조금 크게)
  const Wb = clamp(Math.round(L * 0.02 + 2.6), 5, 7);           // 창날 반폭
  const cb = Math.round(clamp(L * 0.27, 46, 70));               // 가름대 거리: 무당 몸 구멍(body+16) 밖
  const wMax = clamp(2.8 + L * 0.006, 3.6, 5.2);                 // 창 줄기 최대 반폭(판정 폭 19px 의 절반쯤까지)
  const pull = [0, 0, 0, 2, 5, 8][f];
  const cut = [0, 0, 0, 0.45, 0.8, 1][f];

  const P5 = [-2, -1, 0, 1, 2].map((k) => {
    const aa = a + k * STEP, dx = Math.cos(aa), dy = Math.sin(aa);
    // 갈래 뿌리(자기 선 위 거리): 가름대가 앞으로 휜 초승달이 되게 — 가운데 cb, ±15° 는 u = cb+3, ±30° 는 u = cb+12
    const s0 = k === 0 ? cb + 1 : Math.round((cb + (Math.abs(k) === 1 ? 3 : 12)) / Math.cos(Math.abs(k) * STEP));
    return { k, dx, dy, s0, chain: Math.abs(k) === 2 };
  });
  const D = P5[2];

  // 가름대 곡선: 가운데 방향 기준 (u, v). 뿌리 세 점(0, ±15°, ±30°)을 지나는 u = cb + A|v| + B v².
  const r1 = P5[3], r2 = P5[4];
  const u1 = r1.s0 * Math.cos(STEP), v1 = r1.s0 * Math.sin(STEP);
  const u2 = r2.s0 * Math.cos(2 * STEP), v2 = r2.s0 * Math.sin(2 * STEP);
  // cb + A v1 + B v1² = u1 ; cb + A v2 + B v2² = u2
  const det = v1 * v2 * v2 - v2 * v1 * v1;
  const A = ((u1 - cb) * v2 * v2 - (u2 - cb) * v1 * v1) / det;
  const B = ((u2 - cb) * v1 - (u1 - cb) * v2) / det;
  const ucv = (av) => cb + A * av + B * av * av;
  const vEnd = v2 + 1.5;

  // ① 자루: 피벗 → 가름대. 붉은 옻칠 + 금 고리 셋(삼지창은 둘).
  if (f <= 2) {
    g.field(0, 0, D.dx, D.dy, 3, cb, 2, (u, v) => {
      const av = Math.abs(v);
      if (av > 1.05) return 0;
      if ([3, 7, 11].some((q) => Math.abs(u - (cb - q)) < 0.9)) return hot ? C.YH : lit(v, D.dx, D.dy) || av < 0.5 ? C.YH : C.Y;
      if (hot) return av < 0.5 ? C.YH : C.Y;
      return av < 0.5 || lit(v, D.dx, D.dy) ? C.R : C.RD;
    });
  }

  // ② 부채 가름대: 앞으로 휜 굵은 금 활(3px), ±30° 끝까지. 2f 까지.
  if (f <= 2) {
    g.field(0, 0, D.dx, D.dy, cb - 3, u2 + 4, vEnd + 2, (u, v) => {
      const av = Math.abs(v);
      if (av > vEnd) return 0;
      const d = u - ucv(av);
      const th = lerp(1.0, 0.45, clamp(av / vEnd));                  // 가운데 굵고(4px) 끝으로 갈수록 가늘게
      if (d < -1.6 - th || d > 1.2 + th * 0.6) return 0;
      if (hot) return C.YH;
      return d > 0.4 ? C.YH : d > -0.9 ? C.Y : C.YD;
    });
    // 가운데 보석(붉은 마름모 3x3 + 금 테)
    g.field(0, 0, D.dx, D.dy, cb - 2.2, cb + 2.2, 2.2, (u, v) => {
      const m = Math.abs(u - cb) + Math.abs(v);
      if (m > 2.2) return 0;
      if (hot) return C.YH;
      return m < 1.2 ? (lit(v, D.dx, D.dy) ? C.YH : C.R) : C.Y;
    });
  }

  // ②' 사슬 고리 받침: 가름대 양 끝(±30° 뿌리)에 금 고리(지름 5)
  const eyes = [r2, P5[0]].map((T) => ({ T, x: T.dx * (T.s0 - 1), y: T.dy * (T.s0 - 1) }));
  if (f <= 3) {
    for (const E of eyes) {
      g.field(E.x, E.y, E.T.dx, E.T.dy, -2.6, 2.6, 2.6, (u, v) => {
        const rr = Math.hypot(u, v);
        if (rr > 2.6 || rr < 1.1) return 0;
        if (hot) return C.YH;
        if (f === 3) return C.YD;
        return lit(v, E.T.dx, E.T.dy) || u < -0.5 ? C.YH : C.Y;
      });
    }
  }

  for (const T of P5) {
    const tip = L - pull, bs = tip - Lb;
    const sCut = lerp(T.s0, bs, cut);
    if (!T.chain) {
      // ③ 창 줄기(붉은 찌르기 띠): 앞으로 갈수록 굵어진다. 뿌리부터 걷힌다.
      if (bs - sCut > 1 && f <= 4) {
        g.field(0, 0, T.dx, T.dy, sCut, bs + 1, 5, (u, v) => {
          const q = clamp((u - T.s0) / Math.max(1, bs - T.s0));
          const w = lerp(1.3, T.k === 0 ? wMax : wMax - 0.4, Math.pow(q, 1.4));
          const av = Math.abs(v);
          if (av > w + 0.15) return 0;
          if (hot) return av < w - 0.9 ? C.YH : C.Y;
          if (f === 4) return av < 0.6 && (Math.round(u) % 3) !== 0 ? C.RD : 0;
          if (f === 3) return av < w - 1 ? C.R : C.RD;
          return av < w - 0.9 ? C.R : C.RD;
        });
        if (f <= 3) {
          const u0 = sCut + 1, ue = bs - 1;
          g.line(T.dx * u0, T.dy * u0, T.dx * ue, T.dy * ue, (i, n) => {
            const q = (u0 + (ue - u0) * (n ? i / n : 0) - T.s0) / Math.max(1, bs - T.s0);
            if (hot) return C.YH;
            if (f === 3) return C.R;
            if (f === 2) return q > 0.5 ? C.Y : 0;
            return q > 0.4 ? C.YH : q > 0.12 ? C.Y : 0;
          });
        }
      }
    } else if (f <= 4) {
      // ③' 사슬: 앞면 고리(속이 빈 타원 7x5)와 옆면 고리(1px 막대)가 번갈아. 아래 깔린 가는 붉은 줄기 = 판정 선.
      const c0 = T.s0 + 2, P = 11;
      if (f <= 2 && bs - c0 > 2) {
        g.field(0, 0, T.dx, T.dy, c0, bs, 2, (u, v) => (Math.abs(v) < 1.3 ? (hot ? C.Y : C.R) : 0));
      }
      const nL = Math.max(1, Math.floor((bs - c0 - 2) / P));
      const hotq = [1, 0.85, 0.35, -1, -1][f];                      // 사슬을 따라 움직이는 빛(1f 앞 → 2f 뿌리 쪽)
      for (let j = 0; j < nL; j++) {
        const cf = c0 + 5 + j * P;                                    // 앞면 고리 가운데
        const q = (cf - c0) / Math.max(1, bs - c0);
        if (q < cut) continue;                                         // 뿌리부터 떨어져 나감
        const hj = Math.abs(q - hotq) < 0.22;
        const dropped = f >= 3 && q < cut + 0.25;                      // 막 떨어지는 고리는 어두운 금
        const cx = T.dx * cf, cy = T.dy * cf;
        g.field(cx, cy, T.dx, T.dy, -5.5, 5.5, 4, (u, v) => {
          const e = (u / 5.0) ** 2 + (v / 3.1) ** 2;
          if (e > 1.0 || e < 0.36) return 0;
          if (hot) return C.YH;
          if (f === 4) return C.YD;
          if (dropped) return C.YD;
          if (hj) return e < 0.62 || lit(v, T.dx, T.dy) ? C.YH : C.Y;
          return lit(v, T.dx, T.dy) ? (e < 0.62 ? C.YH : C.Y) : (e < 0.62 ? C.Y : C.YD);
        });
        // 옆면 고리: 앞면 고리 사이를 잇는 막대(길이 7, 양쪽 고리 속으로 겹친다)
        const ce = cf + P / 2;
        if (ce + 3 < bs + 1 && f <= 3) {
          g.field(0, 0, T.dx, T.dy, ce - 4.4, ce + 4.4, 1.5, (u, v) => {
            if (Math.abs(v) > 0.95) return 0;
            if (hot) return C.YH;
            if (f === 3) return C.YD;
            return hj ? C.YH : C.Y;
          });
        }
      }
    }
    // ④ 창날: 잎 모양 + 등날. 날끝 = 판정 끝(tip).
    const ox = T.dx * bs, oy = T.dy * bs;
    g.field(ox, oy, T.dx, T.dy, -1, Lb + 1, Wb + 1, (u, v) => {
      const x = u / Lb;
      if (x < 0 || x > 1.0) return 0;
      const prof = x < 0.28 ? 0.5 + 0.5 * Math.sin((x / 0.28) * Math.PI * 0.5) : Math.pow(1 - (x - 0.28) / 0.72, 1.1);
      const hw = Wb * prof * (T.chain ? 0.86 : 1), av = Math.abs(v);
      if (av > hw + 0.3) return 0;
      if (f === 5) return av > hw - 0.7 || x > 0.85 ? C.RD : 0;
      if (f === 4) return av < 0.6 ? C.R : C.RD;
      if (hot) return av < 0.6 || av < hw - 1.4 ? C.YH : C.Y;
      if (f === 3) return av < 0.6 ? C.Y : C.R;
      if (av < 0.6) return C.YH;
      const up = lit(v, T.dx, T.dy);
      if (av > hw - 0.8) return up ? C.Y : C.YD;
      return up ? (x > 0.2 && x < 0.75 ? C.YH : C.Y) : C.Y;
    });
    if (f <= 3) g.field(ox, oy, T.dx, T.dy, -2.2, -0.6, Wb * 0.6 + 0.6, (u, v) => (hot ? C.YH : f === 3 ? C.RD : lit(v, T.dx, T.dy) ? C.Y : C.YD));
    // 미늘: 옆 네 갈래 창날 뿌리 바깥쪽에서 뒤로 젖힌 갈고리(사슬 갈래는 양쪽)
    if (T.k !== 0 && f <= 3) {
      const sides = T.chain ? [-1, 1] : [Math.sign(T.k)];
      for (const sg of sides) {
        const nx = -T.dy * sg, ny = T.dx * sg, len = T.chain && sg !== Math.sign(T.k) ? 4 : 6;
        const bx = ox + nx * (Wb * 0.55), by = oy + ny * (Wb * 0.55);
        const c = hot ? C.YH : f === 3 ? C.RD : C.Y;
        for (const w of [0, 1]) g.line(bx - T.dx * w, by - T.dy * w, bx - T.dx * (len + w) + nx * 3, by - T.dy * (len + w) + ny * 3, c);
      }
    }
  }

  // ⑤ 날끝 별빛(타격): 0f +(3), 1f 큰 +(6) 와 x(3), 2f x(3)
  if (f <= 2) {
    for (const T of P5) {
      const tx = Math.round(T.dx * L), ty = Math.round(T.dy * L);
      const arm = [3, 6, 3][f], darm = [1, 3, 0][f];
      for (let i = -arm; i <= arm; i++) {
        const c = Math.abs(i) <= 1 || f === 0 || (f === 1 && Math.abs(i) <= 3) ? C.YH : C.Y;
        if (f < 2) { g.set(tx + i, ty, c); g.set(tx, ty + i, c); }
        else if (Math.abs(i) <= 2) { g.set(tx + i, ty + i, c); g.set(tx + i, ty - i, c); }
      }
      for (let i = 1; i <= darm; i++) for (const [sx, sy] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) g.set(tx + sx * i, ty + sy * i, i === 1 ? C.YH : C.Y);
    }
  }

  g.outline(C.OUT);

  // ⑤' 0f 가름대 보석 섬광: 가운데에서 네 갈래 금 빛살(외곽선 없이)
  if (f <= 1) {
    const jx = D.dx * cb, jy = D.dy * cb, ar = f === 0 ? 7 : 4;
    for (let i = 3; i <= ar; i++) {
      const c = i < 5 ? C.YH : C.Y;
      g.set(jx - D.dy * i, jy + D.dx * i, c, true); g.set(jx + D.dy * i, jy - D.dx * i, c, true);
    }
  }

  // ⑤'' 바람 가름 줄: 0~1f 부채 바깥 두 갈래(±30°) 바깥쪽 · 0f 는 모든 갈래 양옆 — 찌르는 속도와 판정 폭
  if (f <= 1) {
    for (const T of P5) for (const sg of [-1, 1]) {
      const outer = Math.abs(T.k) === 2 && Math.sign(T.k) === sg;
      if (f === 1 && !outer) continue;
      if (f === 0 && !outer && Math.abs(T.k) === 2) continue;      // 사슬 안쪽은 비워 둔다(사슬과 겹치지 않게)
      const off = sg * (Wb + 3), nx = -T.dy * off, ny = T.dx * off;
      const u0 = Math.round(L * (f === 0 ? 0.55 : 0.45)), ue = L - Lb - 3;
      for (let u = u0; u < ue; u += 9) {
        const a0 = u + f * 4, a1 = Math.min(ue, a0 + (f === 0 ? 6 : 4));
        if (a1 - a0 < 2) continue;
        g.line(T.dx * a0 + nx, T.dy * a0 + ny, T.dx * a1 + nx, T.dy * a1 + ny, f === 0 ? C.Y : C.R, true);
      }
    }
  }

  // ⑥ 불꽃: 날끝에서 앞·바깥으로 튀는 짧은 금 획
  if (f >= 1) {
    for (const T of P5) {
      for (let i = 0; i < 5; i++) {
        const r1 = rand(seed, T.k * 7 + i + 20, 1), t0 = 1 + r1 * 1.2, age = f - t0;
        if (age < 0 || age > 2.8) continue;
        const sa = Math.atan2(T.dy, T.dx) + lerp(-1.3, 1.3, rand(seed, T.k * 7 + i + 20, 2));
        const sp = lerp(2.4, 4.0, rand(seed, T.k * 7 + i + 20, 3));
        const d0 = 3 + age * sp, d1 = d0 + (age < 1.4 ? 2 : 1);
        const bx = T.dx * (L - 3), by = T.dy * (L - 3);
        const c = age < 1 ? C.YH : age < 2 ? C.Y : C.R;
        g.line(bx + Math.cos(sa) * d0, by + Math.sin(sa) * d0, bx + Math.cos(sa) * d1, by + Math.sin(sa) * d1, c, true);
      }
    }
  }
  // ⑦ 떨어져 나가는 사슬 고리: 3~4f 뿌리 쪽에서 고리 몇 개가 옆으로 튕겨 나가며 식는다(외곽선 없이 2px 획)
  if (f >= 3 && f <= 4) {
    for (const T of [P5[0], P5[4]]) for (let i = 0; i < 3; i++) {
      const q = 0.1 + i * 0.12 + (f - 3) * 0.1, u = lerp(T.s0, L - Lb, q);
      const sg = Math.sign(T.k), nx = -T.dy * sg, ny = T.dx * sg;
      const off = 3 + (f - 2) * (1.5 + i * 0.6);
      const bx = Math.round(T.dx * u + nx * off), by = Math.round(T.dy * u + ny * off + (f - 3) * 2);
      const c = f === 3 ? C.Y : C.YD;
      for (const [ddx, ddy] of [[-1, 0], [1, 0], [0, -1], [0, 1]]) g.set(bx + ddx, by + ddy, c, true);   // 3x3 빈 고리
    }
  }
  g.emit(p);
}
