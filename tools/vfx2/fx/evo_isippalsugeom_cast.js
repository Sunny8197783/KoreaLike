// 이십팔수검 시전(M7, 새 id vfx_isippalsu_wave, feel.fx_cast 로 연결): 사인참사검 시전(sainsageom_cast.js)의 진화형.
// 손에서 칼을 뽑아 긋는 순간 두 겹 칼빛(금 바깥 + 적 안쪽)이 번쩍하고, 세 검기가 나갈 세 갈래 길(−20°·0°·+20°)에 금줄이 그어진다.
// 가운데 길에는 북두칠성이, 양쪽 길에는 별 셋씩(28수 별자리)이 한 별씩 켜지며 이어졌다가 손 쪽부터 흩어진다 —
// 이 길 위 3u 마다 별 표식 → 낙뢰가 떨어진다는 것을 미리 보여 준다.
// 기점 = 손(검기가 떠나는 곳), +x = 쏘는 방향(가운데 검기). 16 방향을 화면 격자에서 따로 그린다. 6색: 먹 · 적 3단 · 황 · 황백.
import { rand } from "../../vendor/pixelfx/src/core/index.js";
import { C, star } from "./evo_isippalsugeom_lib.js";

const FPS = 20, N = 11;
const SPREAD = (20 * Math.PI) / 180;
// 가운데 북두칠성(손 → 앞, local px): 자루 셋 · 꺾임 · 국자 셋
const DIPPER = [[14, -3], [25, -5], [37, -5], [49, -2], [51, 9], [68, 10], [67, -3]];
const DLINK = [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6], [6, 3]];
const DBORN = [0, 1, 1, 2, 2, 3, 3];
// 양쪽 길: 별 셋(28수의 작은 별자리) — 길 위 거리 · 길에서 비킴
const SIDE = [[26, 0], [42, -3], [58, 1]];
const SBORN = [1, 2, 3];
const R = 86;

export const meta = {
  name: "Isippalsu cast (M7)",
  desc: "Evolved sword-draw: a double crescent flash at the hand, three gold path lines for the three blades, the Big Dipper unfolding on the centre path and small mansion constellations on both side paths, then they scatter from the hilt end.",
  tags: ["nk2", "cast", "weapon_red", "evolution", "one-shot"], size: [R * 2 + 1, R * 2 + 1], origin: [R, R], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 28 },
};

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const A = o.angle || 0, seed = o.seed;
  p.place(p.tx, p.ty, false, 0);
  const f = Math.floor(t * FPS + 1e-6);
  const rot = (ang) => { const cs = Math.cos(ang), sn = Math.sin(ang); return (x, y) => [x * cs - y * sn, x * sn + y * cs]; };
  const toS = rot(A);

  // ① 두 겹 칼빛(0~4f): 바깥 금 반달(R 22) + 안쪽 적 반달(R 15). 첫 프레임 황백, 식으며 적으로.
  if (f <= 4) {
    const cs = Math.cos(A), sn = Math.sin(A);
    p.shade(-30, -30, 30, 30, (x, y) => {
      const lx = x * cs + y * sn + 9, ly = -x * sn + y * cs;
      const d = Math.hypot(lx, ly), a = Math.atan2(ly, lx);
      const span = [1.25, 1.3, 1.15, 0.9, 0.6][f];
      if (Math.abs(a) > span) return;
      const taper = 1 - (Math.abs(a) / span) * 0.6;
      const W1 = [7, 6, 4, 2, 1][f] * taper, W2 = [4, 4, 3, 2, 1][f] * taper;
      if (d <= 22 && d > 22 - W1) {
        const v = (22 - d) / W1;
        if (f === 0) return v < 0.5 ? C.YH : C.Y;
        if (f === 1) return v < 0.35 ? C.YH : v < 0.7 ? C.Y : C.RH;
        if (f === 2) return v < 0.5 ? C.Y : C.RH;
        if (f === 3) return C.R;
        return C.RD;
      }
      if (f <= 3 && d <= 15 && d > 15 - W2) {
        const v = (15 - d) / W2;
        if (f === 0) return v < 0.5 ? C.YH : C.RH;
        if (f === 1) return v < 0.5 ? C.RH : C.R;
        return f === 2 ? C.R : C.RD;
      }
    });
    if (f <= 1) {                                       // 손 섬광
      const [hx, hy] = toS(-2, 0);
      star(p, hx, hy, f === 0 ? 5 : 3, C.YH, C.Y, f === 0 ? 2 : 1);
    }
  }

  // ② 세 갈래 길 금줄(0~2f): 손에서 앞으로 — 세 검기가 어디로 가는지
  if (f <= 2) {
    for (let s = -1; s <= 1; s++) {
      const tr = rot(A + s * SPREAD);
      const [ax, ay] = tr(6, 0), [bx, by] = tr(f === 0 ? 50 : 76, 0);
      const c = f === 0 ? (s === 0 ? C.YH : C.Y) : f === 1 ? C.Y : C.RH;
      p.line(ax, ay, bx, by, c, (u) => (f >= 1 && Math.floor(u * 60) % (f === 1 ? 2 : 3) ? 0 : 1));
    }
  }

  // ③ 별자리: 가운데 북두칠성 + 양쪽 별 셋씩. 켜지는 프레임 큰 별 → 작은 별 → 반짝 교대 → 흩어짐(손 쪽 먼저)
  const groups = [];
  groups.push({ S: DIPPER.map(([x, y]) => toS(x, y).map(Math.round)), born: DBORN, links: DLINK, k0: 0 });
  for (const s of [-1, 1]) {
    const tr = rot(A + s * SPREAD);
    groups.push({ S: SIDE.map(([x, y]) => tr(x, y * s).map(Math.round)), born: SBORN, links: [[0, 1], [1, 2]], k0: s > 0 ? 10 : 20 });
  }
  const gone = (i) => 6 + Math.floor(i * 0.45);
  for (const g of groups) {
    for (let li = 0; li < g.links.length; li++) {
      const [a, b] = g.links[li];
      const on = Math.max(g.born[a], g.born[b]);
      if (f < on) continue;
      const end = Math.min(gone(a), gone(b));
      if (f > end + 1) continue;
      const fresh = f === on, dots = f >= end ? (f === end ? 2 : 3) : 0;
      p.line(g.S[a][0], g.S[a][1], g.S[b][0], g.S[b][1], fresh ? C.Y : C.R,
        (u) => (dots && (Math.floor(u * 40 + li) % dots) !== 0 ? 0 : u < 0.1 || u > 0.9 ? 0 : 1));
    }
    for (let i = 0; i < g.S.length; i++) {
      const age = f - g.born[i];
      if (age < 0) continue;
      const [X, Y] = g.S[i];
      const gg = gone(i);
      if (f > gg + 1) continue;
      if (f >= gg) {
        const q = f - gg;
        for (let j = 0; j < 2; j++) {
          const an = rand(seed, g.k0 + i, j) * Math.PI * 2, dd = 2 + q * 1.7;
          p.px(Math.round(X + Math.cos(an) * dd), Math.round(Y + Math.sin(an) * dd), q === 0 ? C.Y : C.RH);
        }
        if (q === 0) p.px(X, Y, C.Y);
        continue;
      }
      const arm = age <= 1 ? 3 : (f + i) % 2 === 0 ? 2 : 1;
      star(p, X, Y, arm, C.YH, age <= 1 ? C.Y : (f + i) % 2 ? C.RH : C.Y, age <= 1 ? 1 : 0);
    }
  }
}
