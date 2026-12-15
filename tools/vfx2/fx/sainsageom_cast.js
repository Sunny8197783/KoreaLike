// 사인참사검 시전(M7 재제작, fx_cast): 손에서 칼을 뽑아 긋는 순간 붉은 칼빛이 번쩍하고, 앞으로 북두칠성(자루 셋 + 국자 넷)이
// 한 별씩 켜지며 금 선으로 이어졌다가 손 쪽부터 흩어진다. 기점 = 손(검기가 떠나는 곳), +x = 쏘는 방향. 16 방향을 화면 격자에서 따로 그린다.
// 6색: 적 3단 · 황 어둠(별자리 선) · 황 · 황백.
import { hex, clamp, lerp, rand } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"), YD: hex("#a97c1b"), Y: hex("#e8b931"), YH: hex("#fff1b8"),
};
const FPS = 20, N = 10;
// 북두칠성(손 → 앞): 요광·개양·옥형(자루) · 천권(꺾임) · 천기·천선·천추(국자). local px, +x 앞.
const STARS = [[12, -4], [23, -6], [35, -6], [47, -3], [49, 8], [66, 9], [65, -4]];
const BORN = [0, 1, 1, 2, 2, 3, 3];                        // 켜지는 프레임
const LINKS = [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6], [6, 3]];

export const meta = {
  name: "Sainsageom cast (M7)", desc: "Sword-draw flash at the hand, then the Big Dipper unfolds star by star along the firing line, linked in gold, and scatters from the hilt end.",
  tags: ["nk2", "cast", "weapon_red", "one-shot"], size: [149, 149], origin: [74, 74], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 4 },
};

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const A = o.angle || 0, cs = Math.cos(A), sn = Math.sin(A), seed = o.seed;
  p.place(p.tx, p.ty, false, 0);
  const toS = (x, y) => [x * cs - y * sn, x * sn + y * cs];
  const f = Math.floor(t * FPS + 1e-6);

  // ① 칼 뽑는 빛: 손 앞 반달 칼빛(0~3f) — 첫 프레임 황백, 식으며 적으로
  if (f <= 3) {
    const R0 = 16, cx = -8;
    const span = [0.0, 1.25, 1.1, 0.8][f];
    const W = [6, 5, 3, 2][f];
    p.shade(-26, -26, 26, 26, (x, y) => {
      const lx = x * cs + y * sn - cx, ly = -x * sn + y * cs;
      const d = Math.hypot(lx, ly), a = Math.atan2(ly, lx);
      const sp = f === 0 ? 1.15 : span;
      if (Math.abs(a) > sp || d > R0 || d < R0 - W * (1 - Math.abs(a) / sp * 0.6)) return;
      const v = (R0 - d) / W;
      if (f === 0) return v < 0.5 ? C.YH : C.Y;
      if (f === 1) return v < 0.34 ? C.YH : v < 0.7 ? C.RH : C.R;
      if (f === 2) return v < 0.5 ? C.RH : C.R;
      return C.RD;
    });
  }
  // ② 길 금줄(0~1f): 손에서 국자 끝까지 쏘는 방향 1px — 어디로 가는지
  if (f <= 1) {
    const [ax, ay] = toS(4, 0), [bx, by] = toS(f === 0 ? 44 : 70, 0);
    p.line(ax, ay, bx, by, f === 0 ? C.YH : C.Y, (u) => (f === 1 && Math.floor(u * 50) % 2 ? 0 : 1));
  }
  // ③ 별자리 선: 두 별이 다 켜지면 이어진다. 흩어질 때는 손 쪽 선부터 점선 → 사라짐.
  const S = STARS.map(([x, y]) => toS(x, y).map(Math.round));
  const gone = (k) => 6 + Math.floor(k * 0.5);              // 별 k 가 사라지기 시작하는 프레임(손 쪽 먼저)
  for (let i = 0; i < LINKS.length; i++) {
    const [a, b] = LINKS[i];
    const on = Math.max(BORN[a], BORN[b]);
    if (f < on) continue;
    const end = Math.min(gone(a), gone(b));
    if (f > end + 1) continue;
    const fresh = f === on;
    const dots = f >= end ? (f === end ? 2 : 3) : 0;
    p.line(S[a][0], S[a][1], S[b][0], S[b][1], fresh ? C.Y : C.YD,
      (u) => (dots && (Math.floor(u * 40 + i) % dots) !== 0 ? 0 : u < 0.08 || u > 0.92 ? 0 : 1));
  }
  // ④ 별: 켜지는 프레임에 큰 십자(황백 심 + 황 팔), 다음은 작은 십자, 그다음은 반짝임 교대, 흩어질 때 점 → 금 부스러기
  for (let k = 0; k < 7; k++) {
    const age = f - BORN[k];
    if (age < 0) continue;
    const [X, Y] = S[k];
    const g = gone(k);
    if (f > g + 2) continue;
    if (f >= g) {
      // 흩어짐: 별에서 바깥으로 튀는 금 부스러기 두 점
      const q = f - g;
      for (let j = 0; j < 2; j++) {
        const an = rand(seed, k, j) * Math.PI * 2, dd = 1.5 + q * 1.6;
        p.px(Math.round(X + Math.cos(an) * dd), Math.round(Y + Math.sin(an) * dd), q === 0 ? C.Y : C.YD);
      }
      if (q === 0) p.px(X, Y, C.Y);
      continue;
    }
    p.px(X, Y, C.YH);
    const arm = age <= 1 ? 3 : (f + k) % 2 === 0 ? 2 : 1;
    for (let d = 1; d <= arm; d++) {
      const c = d === 1 ? (age <= 1 ? C.YH : C.Y) : d === 3 ? (age === 0 ? C.Y : C.YD) : C.Y;
      p.px(X + d, Y, c); p.px(X - d, Y, c); p.px(X, Y + d, c); p.px(X, Y - d, c);
    }
    if (age <= 1) for (const [dx, dy] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) p.px(X + dx, Y + dy, C.Y);
  }
  // ⑤ 칼끝 불티: 칼빛 두 끝에서 앞으로 튀는 짧은 금·적 줄(1~3f)
  for (let i = 0; i < 4; i++) {
    const q = f - 1;
    if (q < 0 || q > 2) continue;
    const side = i % 2 ? 1 : -1, a = side * (i < 2 ? 0.95 : 0.6);
    const d0 = 17 + q * (i < 2 ? 5 : 7);
    const x0 = -8 + Math.cos(a) * d0, y0 = Math.sin(a) * d0;
    const x1 = -8 + Math.cos(a) * (d0 - 3), y1 = Math.sin(a) * (d0 - 3);
    const [ax, ay] = toS(x1, y1), [bx, by] = toS(x0, y0);
    p.line(ax, ay, bx, by, q === 0 ? C.Y : q === 1 ? C.RH : C.R);
  }
  void clamp;
}
