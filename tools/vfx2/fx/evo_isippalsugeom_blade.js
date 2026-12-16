// 이십팔수검 검기(M7, 투사체 몸통 — 새 id vfx_isippalsu_blade, feel.fx 로 연결): 사인참사검 검기(sainsageom_blade.js)의 진화형.
// 같은 집안: 진행 방향에 수직으로 선 곧은 붉은 칼날 바람 + 금 앞날 + 날 위 북두 일곱 별. 진화라서
//   · 날이 더 두껍고 앞날이 2px 로 달아오른다(가운데 황백 심),
//   · 뒤에 두 번째 칼날(적 밝음 쌍날)이 한 겹 더 따라오고, 그 뒤로 메아리 호 두 겹,
//   · 날 두 끝에 금 별꽃이 반짝이고, 지나간 자리에 별 부스러기가 떨어진다(3u 마다 별 표식 → 낙뢰가 내리는 길).
// 날 길이 = 판정 지름(o.r = 판정 반경 px, 크기 사다리). 16 방향: o.angle 마다 화면 격자에서 새로 그린다(회전 그리기 없음).
// 6색: 외곽 #1a1a1a · 적 3단 · 황 · 황백.
import { clamp, rand } from "../../vendor/pixelfx/src/core/index.js";
import { C, star } from "./evo_isippalsugeom_lib.js";

const FPS = 16, N = 8;

export const meta = {
  name: "Isippalsu blade wave (M7)",
  desc: "Evolved Sainsageom sword-wind: thicker straight red blade at the true hit width with a 2px gold-hot edge, a twin blade riding behind, star flares on both tips, the Big Dipper running along it and star dust falling in its wake.",
  tags: ["nk2", "projectile", "weapon_red", "evolution", "loop"], size: [100, 100], origin: [50, 50], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 29, seed: 28 },
};

const dims = (r) => {
  const T = clamp(Math.round(4 + r * 0.17), 8, 11);      // 날 두께(진행 방향)
  const B = clamp(Math.round(r * 0.09), 2, 4);           // 가운데가 조금 앞서는 휨
  const G = clamp(Math.round(r * 0.12), 3, 5);           // 쌍날 간격
  return { T, B, G };
};

export function frame(o) {
  const { T, B, G } = dims(o.r);
  const E = Math.ceil(Math.max(o.r + 5, T + B + G + 4 + 16 + 4));
  return { size: [E * 2 + 1, E * 2 + 1], origin: [E, E] };
}

export function draw(p, t, o) {
  const r = o.r, seed = o.seed, A = o.angle || 0;
  const cs = Math.cos(A), sn = Math.sin(A);
  p.place(p.tx, p.ty, false, 0);                         // 회전은 직접(화면 격자) — 별 십자는 늘 바로 선다
  const toS = (x, y) => [x * cs - y * sn, x * sn + y * cs];
  const f = Math.floor(t * FPS + 1e-6) % N;
  const { T, B, G } = dims(r);
  const xf = (v) => B * (1 - v * v);                     // 앞날 x(local, +x = 진행)
  const th = (v) => Math.max(1.2, T * Math.max(0, 1 - Math.pow(Math.abs(v), 2.4)));
  const fuller = (v) => Math.max(3, Math.round(2.5 + (th(v) - 2) * 0.42));

  // ① 메아리 호 두 겹(쌍날 뒤): 가까운 것 적 실선, 먼 것 짙은 적 점선 — 프레임마다 1px 씩 떨린다
  const jit = (i) => Math.floor(rand(seed, i, 41 + f) * 2);
  const echo = (gap, span, col, dash, i) => {
    const n = Math.max(10, Math.round(r * span * 1.2));
    let prev = null;
    for (let j = 0; j <= n; j++) {
      const v = -span + (2 * span * j) / n;
      const pt = toS(xf(v) - th(v) - G - 5 - gap - (1 - (v * v) / (span * span)) * gap * 0.4, v * r);
      if (prev && !(dash && (j + f + i) % 3 === 0)) p.line(prev[0], prev[1], pt[0], pt[1], col);
      prev = pt;
    }
  };
  echo(4 + jit(1), 0.62 - 0.05 * jit(2), C.R, false, 0);
  echo(9 + jit(3), 0.42 - 0.05 * jit(4), C.RD, true, 1);

  // ② 별 부스러기: 날 뒤로 떨어지며 식는 금 점·작은 별(고리 모양으로 돌아 이음매 없음)
  for (let i = 0; i < 4; i++) {
    const ph = ((f / N) + i / 4) % 1;                    // 0 = 날에서 막 떨어짐 → 1 = 멀리
    const v = (rand(seed, i, 51) - 0.5) * 1.5;
    const back = xf(v) - th(v) - 2 - ph * 18;
    const [sx, sy] = toS(back, v * r + Math.sin(ph * 3 + i) * 1.5);
    const X = Math.round(sx), Y = Math.round(sy);
    if (ph < 0.26) star(p, X, Y, 1, C.YH, C.Y);
    else if (ph < 0.6) { p.px(X, Y, C.Y); p.px(X, Y + 1, C.RH); }
  }

  // ③ 쌍날(뒤 칼날): 본 날 뒤 G px, 70% 길이, 3~4px 두께 — 적 밝음 앞면 + 적 몸 + 먹 테
  const v2 = 0.64;
  const E = r + T + B + G + 6;
  p.shade(-E, -E, E, E, (x, y) => {
    const lx = x * cs + y * sn, ly = -x * sn + y * cs;
    const v = ly / r;
    if (Math.abs(v) > v2 + 1.2 / r) return;
    const vc = clamp(v / v2, -1, 1);
    const front = xf(v) - th(v) - G - 2;
    const w = Math.max(1, 3 * (1 - Math.pow(Math.abs(vc), 2.4)));
    const back = front - w;
    const inside = Math.abs(v) <= v2 && lx <= front && lx >= back;
    if (!inside) return;
    const d = front - lx;
    if (d < 1) return Math.abs(vc) > 0.8 ? C.R : C.RH;
    return C.R;
  });

  // ④ 본 날: 외곽 먹 → 앞날 황백 2px(가운데) → 황 → 적 밝음 → 혈조(짙은 적) → 적 → 등 짙은 적
  p.shade(-E, -E, E, E, (x, y) => {
    const lx = x * cs + y * sn, ly = -x * sn + y * cs;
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
    const av = Math.abs(v);
    if (av > 0.94) return d < 1 ? C.Y : C.R;
    if (d < 1) return C.YH;
    if (d < 2) return av < 0.62 ? C.YH : C.Y;
    if (d < 3) return av < 0.62 ? C.Y : C.RH;
    const fu = fuller(vc);
    if (w >= 6 && av < 0.86 && d >= fu + 0.5 && d < fu + 1.5) return C.RD;
    if (d < fu + 0.5) return C.RH;
    if (back - lx > -1.01) return C.RD;
    return C.R;
  });

  // ⑤ 북두 일곱 별(혈조 위): 반짝임이 한 프레임에 한 별씩 날을 따라 흐른다(8 프레임: 7 별 + 쉼 한 칸)
  for (let k = 0; k < 7; k++) {
    const v = -0.7 + (1.4 * k) / 6;
    const lx = xf(v) - fuller(v) - 1;
    const [sx, sy] = toS(lx, v * r);
    const X = Math.round(sx), Y = Math.round(sy);
    if (k === f) star(p, X, Y, 2, C.YH, C.Y, 1, C.Y);
    else if (k === (f + 7) % 8) star(p, X, Y, 1, C.YH, C.Y);
    else p.px(X, Y, C.YH);
  }

  // ⑥ 날 두 끝 금 별꽃: 번갈아 크게(팔 3 + 대각) · 작게 — 판정 지름의 두 끝이 어디인지
  for (let s = -1; s <= 1; s += 2) {
    const [sx, sy] = toS(xf(1) + 0.5, s * (r + 0.5));
    const big = (f + (s > 0 ? 0 : 4)) % 8 < 2;
    star(p, sx, sy, big ? 3 : 2, C.YH, big ? C.Y : C.RH, big ? 1 : 0, C.Y);
  }
}
