// 사슬창 판결(사슬세우기 · 진화 M7, 원샷): 표식 걸린 정예가 쓰러진 자리(= 길흉 상자가 떨어지는 자리)에
// 하늘에서 금빛 한 줄이 내려 꽂히고 → 다섯 갈래 사슬창이 떨어져 땅에 '똑바로 선다'(사슬세우기: 창이 혼자 서면 신이 받았다는 뜻)
// → 땅에 금 고리 충격파 · 가름대 끝 사슬이 출렁 · 창끝 위에 吉 빛별 → 창이 땅속으로 가라앉고 금 티끌이 오르며 꺼진다.
// 피벗(0,0) = 땅(쓰러진 자리). 무당과 떨어진 곳에서만 나온다.
// 6색: 외곽 #1a1a1a · 적 2단(#8c1f22 #c8322d) · 황 3단(#a97c1b #e8b931 #fff1b8) — 사슬창 찌르기와 같은 색.
import { clamp, rand, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { Grid, COL as C } from "./samjichang_px.js";

const FPS = 15, N = 13, W = 81, H = 109, OX = 40, OY = 96, GR = 100;
const STEP = (15 * Math.PI) / 180;

export const meta = {
  name: "Saseulchang verdict — the chain spear stands (M7 evolution)",
  desc: "One-shot at a marked elite's death spot when the verdict box drops: a gold beam marks the spot, the five-prong chain spear drops and stands upright, a gold ground shockwave, chains swing from the fan-guard, a lucky star blooms above the prongs, then the spear sinks into the ground in rising gold motes.",
  tags: ["nk2", "weapon_red", "evolution", "verdict", "one-shot"], size: [W, H], origin: [OX, OY],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark", options: { seed: 31 },
};

/** v 쪽이 화면 왼쪽이면 빛(위를 향한 창: v = x). */
const litX = (v) => v < -0.3;

/** 땅 위 타원 고리(가운데 0,0 · 반지름 rx, ry). half: 'back'(위 반) | 'front'(아래 반). dash: n 칸 중 하나 비움. */
function ellipse(g, rx, ry, c, half, dash = 0, c2 = 0) {
  const n = Math.max(24, Math.round((rx + ry) * 5));
  const seen = new Set();
  let k = 0;
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2, s = Math.sin(a);
    if (half === "back" && s > 0) continue;
    if (half === "front" && s <= 0) continue;
    const x = Math.round(Math.cos(a) * rx), y = Math.round(s * ry);
    const key = x * 1000 + y;
    if (seen.has(key)) continue;
    seen.add(key);
    k++;
    if (dash && k % dash === 0) continue;
    g.set(x, y, c);
    if (c2) g.set(x, y + 1, c2, true);                     // 아래 1px 그림자 줄(두께)
  }
}

/** 똑바로 선 사슬창(아래 끝 = (0, b)). hot: 하얗게 달군 색. sw: 사슬 흔들림(-1..1). */
function spear(g, b, hot, sw, f) {
  const up = { dx: 0, dy: -1 };
  const hs = 44, cb = b - hs;                               // 자루 길이 · 가름대 높이(y)
  // 자루: 붉은 옻칠 2px + 금 고리 셋 + 아래 뾰족한 물미(금)
  g.field(0, b, up.dx, up.dy, -3, hs, 1.6, (u, v) => {
    const av = Math.abs(v);
    if (u < 0) return av <= (u + 3) * 0.4 ? (hot ? C.YH : C.Y) : 0;            // 물미
    if (av > 1.05) return 0;
    if ([4, 8, 12].some((q) => Math.abs(u - (hs - q)) < 0.9)) return hot ? C.YH : litX(v) ? C.YH : C.Y;
    if (Math.abs(u - 2) < 0.9) return hot ? C.YH : C.Y;
    if (hot) return av < 0.5 ? C.YH : C.Y;
    return litX(v) ? C.R : C.RD;
  });
  // 가름대: 위로 휜 U 자 금 초승달(3px) — 뿌리 다섯이 가로로 8.5px 간격
  const cy = (x) => cb - 0.028 * x * x;
  for (let x = -18; x <= 18; x++) {
    const y = Math.round(cy(x));
    g.set(x, y - 1, hot ? C.YH : C.YH); g.set(x, y, hot ? C.YH : C.Y); g.set(x, y + 1, hot ? C.Y : C.YD);
  }
  const P5 = [-2, -1, 0, 1, 2].map((k) => {
    const a = -Math.PI / 2 + k * (9 * Math.PI / 180);
    const rx = k * 8.5;
    return { k, dx: Math.cos(a), dy: Math.sin(a), ox: rx, oy: cy(rx) - 1, len: k === 0 ? 25 : Math.abs(k) === 1 ? 21 : 16 };
  });
  const roots = P5.map((T) => [Math.round(T.ox), Math.round(T.oy + 1)]);
  g.field(0, cb, 1, 0, -2.2, 2.2, 2.2, (u, v) => {           // 가운데 붉은 보석
    const m = Math.abs(u) + Math.abs(v);
    if (m > 2.2) return 0;
    if (hot) return C.YH;
    return m < 1.2 ? (u < 0 && v < 0 ? C.YH : C.R) : C.Y;
  });
  for (const T of P5) {
    const ox = T.ox, oy = T.oy;
    const chain = Math.abs(T.k) === 2;
    const Lb = chain ? 8 : 9, Wb = 3;
    const bs = T.len - Lb;
    if (chain) {
      // 사슬 갈래: 앞면 고리(5x7) + 옆면 막대
      g.field(ox + T.dx * 3, oy + T.dy * 3, T.dx, T.dy, -4, 4, 3, (u, v) => {
        const e = (u / 3.3) ** 2 + (v / 2.3) ** 2;
        if (e > 1.0 || e < 0.3) return 0;
        return hot ? C.YH : (v * T.k < 0 ? C.YH : C.Y);
      });
      g.line(ox + T.dx * 5.5, oy + T.dy * 5.5, ox + T.dx * (bs + 0.5), oy + T.dy * (bs + 0.5), hot ? C.YH : C.Y);
    } else {
      g.field(ox, oy, T.dx, T.dy, 0, bs, 2, (u, v) => {
        const av = Math.abs(v), w = lerp(0.7, 1.25, u / bs);
        if (av > w) return 0;
        if (hot) return C.YH;
        return v < -0.2 ? C.R : av < 0.5 ? C.R : C.RD;
      });
    }
    // 창날(잎) + 코등이
    const bx = ox + T.dx * bs, by = oy + T.dy * bs;
    g.field(bx, by, T.dx, T.dy, -1, Lb + 1, Wb + 1, (u, v) => {
      const x = u / Lb;
      if (x < 0 || x > 1) return 0;
      const prof = x < 0.3 ? 0.55 + 0.45 * Math.sin((x / 0.3) * Math.PI * 0.5) : Math.pow(1 - (x - 0.3) / 0.7, 1.1);
      const hw = Wb * prof, av = Math.abs(v);
      if (av > hw + 0.3) return 0;
      if (hot) return av < hw - 1.2 || av < 0.6 ? C.YH : C.Y;
      if (av < 0.6) return C.YH;
      return v < 0 ? (av > hw - 0.8 ? C.Y : C.YH) : (av > hw - 0.8 ? C.YD : C.Y);
    });
    g.field(bx, by, T.dx, T.dy, -2, -0.6, 2.4, () => (hot ? C.YH : C.YD));
  }
  // 가름대 끝에 매달려 출렁이는 사슬(고리 4개씩) — 끝에 작은 방울
  if (f >= 3) {
    for (const sg of [-1, 1]) {
      const [ex, ey] = roots[sg < 0 ? 0 : 4];
      const ang = Math.PI / 2 + sg * (0.18 + 0.5 * sw);       // 아래로 · 바깥/안쪽으로 출렁
      const dx = Math.cos(ang), dy = Math.sin(ang);
      for (let j = 0; j < 4; j++) {
        const cu = 2 + j * 4;
        const cx = ex + dx * cu, cy = ey + dy * cu;
        if (j % 2 === 0) {
          g.field(cx, cy, dx, dy, -3, 3, 2.5, (u, v) => {
            const e = (u / 2.6) ** 2 + (v / 1.9) ** 2;
            return e > 1.0 || e < 0.28 ? 0 : (v < 0 ? C.Y : C.YD);
          });
        } else g.line(cx - dx * 2, cy - dy * 2, cx + dx * 2, cy + dy * 2, C.Y);
      }
      const bx2 = ex + dx * 18, by2 = ey + dy * 18;              // 방울
      g.field(bx2, by2, 1, 0, -2.5, 2.5, 2.5, (u, v) => {
        const rr = Math.hypot(u, v - 0.3);
        if (rr > 2.4) return 0;
        if (v > 1.2) return C.YD;
        return u < 0 && v < 0 ? C.YH : C.Y;
      });
    }
  }
  return cb - 26;                                            // 가운데 창끝 위 높이
}

/** 4갈래 빛별(외곽선 없이). */
function star(g, x, y, arm, darm, c1, c2) {
  for (let i = -arm; i <= arm; i++) {
    const c = Math.abs(i) <= Math.max(1, arm >> 1) ? c1 : c2;
    g.set(x + i, y, c); g.set(x, y + i, c);
  }
  for (let i = 1; i <= darm; i++) for (const [sx, sy] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) g.set(x + sx * i, y + sy * i, i === 1 ? c1 : c2);
}

export function draw(p, t, o) {
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const seed = o.seed ?? 31;
  const g = new Grid(GR);

  // ① 땅 고리(뒤 반): 0f 표적 · 2~6f 충격파
  const ringR = [8, 6, 12, 19, 25, 29, 32][f] ?? 0;
  const ringC = [C.Y, C.Y, C.YH, C.Y, C.R, C.RD, C.RD][f] ?? 0;
  if (ringR && f !== 1) ellipse(g, ringR, Math.max(3, Math.round(ringR * 0.32)), ringC, "back", f >= 5 ? 3 : 0, f >= 2 && f <= 3 ? C.YD : 0);

  // ② 창(따로 그려 외곽선 · 땅 아래는 자른다)
  const sg = new Grid(GR);
  let topY = -70;
  if (f === 1) {
    topY = spear(sg, -20, true, 0, f);                        // 떨어지는 중(하얗게)
  } else if (f >= 2 && f <= 11) {
    const sink = [0, 0, 0, 0, 0, 0, 7, 18, 34, 56][f - 2];    // 8f 부터 땅속으로(머리까지 다 잠긴다)
    const sw = [0, 0, 0.9, -0.6, 0.35, -0.15, 0, 0, 0, 0][f - 2];
    topY = spear(sg, sink, f === 2, sw, f);
  }
  sg.outline(C.OUT);
  for (let y = -GR; y <= 0; y++) for (let x = -GR; x <= GR; x++) {
    const c = sg.get(x, y);
    if (c) g.set(x, y, c);
  }

  // ③ 0f 하늘에서 내리는 금 줄(표적) · 1f 떨어지는 창 위 속도선
  if (f === 0) {
    for (let y = -OY + 2; y <= -2; y++) if ((y + 200) % 6 < 4) g.set(0, y, y > -30 ? C.YH : C.Y);
    star(g, 0, -1, 2, 0, C.YH, C.Y);
  }
  if (f === 1) {                                             // 떨어지는 창 양옆 위로 끌리는 속도선
    for (const [x, y0, y1] of [[-22, -90, -76], [22, -88, -74], [-6, -40, -26], [6, -42, -28], [-13, -60, -48], [13, -58, -46]])
      for (let y = y0; y <= y1; y++) g.set(x, y, y > (y0 + y1) / 2 ? C.YH : C.Y);
  }

  // ④ 2f 땅 섬광: 갈라지는 금 빛살(땅 위 비스듬한 6갈래) + 튀는 흙·불꽃
  if (f === 2 || f === 3) {
    const n = 6, len = f === 2 ? 12 : 16, inner = f === 2 ? 3 : 8;
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2 + 0.3;
      g.line(Math.cos(a) * inner, Math.sin(a) * inner * 0.34, Math.cos(a) * len, Math.sin(a) * len * 0.34, f === 2 ? C.YH : C.Y, true);
    }
  }
  if (f >= 2 && f <= 6) {
    for (let i = 0; i < 9; i++) {
      const r1 = rand(seed, i, 1), age = f - 2 - r1 * 0.8;
      if (age < 0 || age > 3.4) continue;
      const sa = -Math.PI / 2 + lerp(-1.25, 1.25, rand(seed, i, 2));
      const sp = lerp(5, 8, rand(seed, i, 3));
      const x = Math.cos(sa) * sp * age * 1.3, y = Math.sin(sa) * sp * age + 1.6 * age * age;
      const c = age < 1 ? C.YH : age < 2 ? C.Y : C.YD;
      const vx = Math.cos(sa), vy = Math.sin(sa) + 0.4 * age;
      const l = age < 1.5 ? 2 : 1;
      g.line(x, y, x - vx * l, y - vy * l, c, true);
    }
  }

  // ⑤ 4~7f 吉 빛별: 가운데 창끝 위에서 피었다 반짝이며 진다
  if (f >= 4 && f <= 8) {
    const sy = topY - 6;
    const arm = [4, 7, 5, 6, 3][f - 4], darm = [1, 3, 2, 2, 1][f - 4];
    star(g, 0, sy, arm, darm, f === 8 ? C.Y : C.YH, f === 8 ? C.YD : C.Y);
    if (f === 5 || f === 7) for (const [dx, dy] of [[-9, 5], [9, 4], [-6, -6], [7, -7]]) g.set(dx, sy + dy, C.Y);
  }

  // ⑥ 8~12f 가라앉는 창 둘레로 오르는 금 티끌(2px 세로 획)
  if (f >= 8) {
    for (let i = 0; i < 10; i++) {
      const t0 = 7.5 + rand(seed, i, 5) * 2.5, age = f - t0;
      if (age < 0 || age > 3.2) continue;
      const x = Math.round(lerp(-16, 16, rand(seed, i, 6)));
      const y = Math.round(-2 - age * lerp(6, 10, rand(seed, i, 7)) - rand(seed, i, 8) * 8);
      const c = age < 1.2 ? C.YH : age < 2.2 ? C.Y : C.YD;
      g.set(x, y, c); if (age < 2.2) g.set(x, y + 1, c);
    }
    // 땅 위 꽂힌 자리 금 빛(가라앉는 동안)
    if (f <= 11) for (let x = -3; x <= 3; x++) g.set(x, 0, Math.abs(x) < 2 ? C.YH : C.Y, true);
  }

  // ⑦ 땅 고리(앞 반)
  if (ringR && f !== 1) ellipse(g, ringR, Math.max(3, Math.round(ringR * 0.32)), ringC, "front", f >= 5 ? 3 : 0, f >= 2 && f <= 3 ? C.YD : 0);

  g.emit(p);
}
