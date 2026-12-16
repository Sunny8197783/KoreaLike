// 이십팔수검 일제 낙뢰(M7, feel.fx_grand = vfx_isippalsu_constellation): 28번째 검기마다 무당 발밑에서 천문도(별자리 원판)가
// 번쩍 열리고, 하늘 고리가 화면 끝 쪽으로 퍼지며 28수 별자리를 싣고 나간다. 고리가 멈추면 28 별자리가 시계 방향으로 하나씩
// 번쩍인다 — 화면 안 귀신 28체에 낙뢰가 0.02초 간격으로 떨어지는 박자와 같다(0.1 + 0.02k 초).
//   f0  발밑 천문도: 두 겹 원 + 28 눈금 + 8줄기 섬광(핫 프레임, 2프레임 멈춤)
//   f1~f6  하늘 고리가 R0 → RMAX 로 퍼짐(금 앞 테 + 적 뒤 테 + 뒤따르는 점선 메아리), 네 방위 금 점선 빛살, 28수 별자리가 고리에 실려 나감
//   f6~f17 고리 도착 → 별자리가 시계 방향으로 하나씩 번쩍(큰 별) → 식어 사라짐, 천문도 눈금은 천천히 돌며 식는다
// 땅 층(L03, 귀신 아래). 기점 = 무당 위치(player_pos). 6색: 먹 · 적 3단 · 황 · 황백.
import { clamp, lerp, rand, TAU, ease } from "../../vendor/pixelfx/src/core/index.js";
import { C, star, MANSIONS, mansionAng, isHead, mansionShape } from "./evo_isippalsugeom_lib.js";

const FPS = 20, N = 20, R0 = 26, RMAX = 164, ARR = 6;   // ARR: 고리가 RMAX 에 닿는 프레임
const E = RMAX + 6;

export const meta = {
  name: "Isippalsu grand constellation (M7)",
  desc: "A star-chart seal flashes under the shaman; a heaven ring carrying the 28 lunar mansions sweeps out toward the screen edge, then the mansions flash one by one clockwise in time with the 28 bolts and cool away.",
  tags: ["nk2", "weapon_red", "evolution", "ground", "one-shot"], size: [E * 2 + 1, E * 2 + 1], origin: [E, E], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 28 },
};

const ringR = (t) => R0 + (RMAX - R0) * ease.outCubic(clamp(t / (ARR / FPS)));

export function draw(p, t, o) {
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const seed = o.seed;
  const rr = ringR(t);
  const arrived = f >= ARR;

  // ① 하늘 고리: 퍼지는 동안 앞 1px 황백/황 → 1px 적 밝음 → 토막 적. 도착 뒤 식으며 점선. 뒤따르는 메아리 점선(0.78 배).
  const echo = rr * 0.78;
  p.shade(-rr - 2, -rr - 2, rr + 2, rr + 2, (x, y) => {
    const d = Math.hypot(x, y);
    if (d > rr + 1) return;
    const a = Math.atan2(y, x);
    const L = Math.floor(((a + Math.PI) / TAU) * d * TAU);        // 원둘레 px 순번
    const e = rr - d;
    if (!arrived) {
      if (e >= 0 && e < 1) return f <= 3 ? C.YH : C.Y;
      if (e >= 1 && e < 2) return f <= 3 ? C.Y : C.RH;
      if (e >= 2 && e < 3) return f <= 3 ? C.RH : C.R;
      if (e >= 3 && e < 4) return L % 6 < 4 ? C.R : 0;
      if (e >= 4 && e < 5) return L % 7 < 2 ? C.RD : 0;
      if (f >= 2 && Math.abs(d - echo) < 0.5) return L % 9 < 4 ? (f <= 3 ? C.R : C.RD) : 0;
      return;
    }
    if (e < 0 || e >= 1) {
      if (f === ARR && e >= 1 && e < 2) return C.Y;
      if (f === ARR && e >= 2 && e < 3) return C.RH;
      if (f === ARR + 1 && e >= 1 && e < 2) return L % 6 < 4 ? C.RH : 0;
      return;
    }
    const q = f - ARR;
    if (q === 0) return C.YH;
    if (q === 1) return C.Y;
    if (q <= 3) return L % 8 < 6 ? C.R : 0;
    if (q <= 7) return L % 9 < 4 ? C.RD : 0;
    if (q <= 9) return L % 12 < 2 ? C.RD : 0;
  });

  // ② 네 방위 빛살(f1~f5): 천문도에서 고리까지 금 점선 — 동서남북으로 하늘이 열린다
  if (f >= 1 && f <= 5) {
    for (let k = 0; k < 4; k++) {
      const a = (k * TAU) / 4, ca = Math.cos(a), sa = Math.sin(a);
      const d0 = 31, d1 = rr - 5;
      for (let d = d0; d <= d1; d++) {
        const ph = (d + f * 2) % 5;
        if (ph >= 3) continue;
        const c = f <= 2 ? (ph === 0 ? C.YH : C.Y) : f <= 4 ? (ph === 0 ? C.Y : C.RH) : C.R;
        p.px(Math.round(ca * d), Math.round(sa * d), c);
      }
    }
  }

  // ③ 28수 별자리: 고리 안쪽에 실려 나가고, 도착 뒤 시계 방향으로 하나씩 번쩍인다(낙뢰 0.02초 간격 = 0.4 프레임).
  if (f >= 1) {
    const rm = rr - 7;
    for (let k = 0; k < MANSIONS; k++) {
      const a = mansionAng(k);
      const ca = Math.cos(a), sa = Math.sin(a);
      const pts = mansionShape(seed, k).map(([tt, nn]) => [Math.round(ca * (rm + nn) - sa * tt), Math.round(sa * (rm + nn) + ca * tt)]);
      const ff = ARR + 1 + Math.floor(k * 0.4);                     // 번쩍이는 프레임(f7..f17)
      const q = f - ff;
      if (q > 2) continue;
      const head = isHead(k);
      // 잇는 선(별 사이 1px): 실려 나갈 때 적, 번쩍일 때 황, 식으면 짙은 적
      const lc = q === 0 ? C.Y : q > 0 ? C.RD : !arrived ? C.R : C.RH;
      if (q < 2) for (let i = 1; i < pts.length; i++) {
        const [x0, y0] = pts[i - 1], [x1, y1] = pts[i];
        const n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0));
        for (let s = 1; s < n; s++) p.px(Math.round(x0 + ((x1 - x0) * s) / n), Math.round(y0 + ((y1 - y0) * s) / n), lc);
      }
      // 번쩍일 때: 별자리에서 안쪽(땅)으로 떨어지는 별똥 줄 — 낙뢰를 보내는 순간
      if (q >= 0 && q <= 1) {
        const [X0, Y0] = pts[Math.floor(pts.length / 2)];
        const d0 = 4 + q * 7, d1 = d0 + (head ? 14 : 10);
        p.line(X0 - ca * d0, Y0 - sa * d0, X0 - ca * d1, Y0 - sa * d1, q === 0 ? C.Y : C.R);
        if (q === 0) p.line(X0 - ca * d0, Y0 - sa * d0, X0 - ca * (d0 + 4), Y0 - sa * (d0 + 4), C.YH);
      }
      for (let i = 0; i < pts.length; i++) {
        const [X, Y] = pts[i];
        const lead = i === Math.floor(pts.length / 2);
        if (q === 0) star(p, X, Y, lead ? (head ? 5 : 3) : 1, C.YH, C.Y, lead ? (head ? 2 : 1) : 0);
        else if (q === 1) star(p, X, Y, lead ? 2 : 1, lead ? C.YH : C.Y, C.RH);
        else if (q === 2) { if (lead) star(p, X, Y, 1, C.R, C.RD); }
        else if (!arrived) star(p, X, Y, head && lead ? 2 : lead ? 1 : 0, f <= 2 ? C.YH : C.Y, f <= 2 ? C.Y : C.RH);
        else {
          const tw = (f + k + i) % 3 === 0;
          star(p, X, Y, head && lead ? 2 : tw || lead ? 1 : 0, tw ? C.YH : C.Y, C.RH);
        }
      }
    }
  }

  // ④ 발밑 천문도: 두 겹 원(10·17) + 28 눈금(12~15, 천천히 돈다) + 8줄기 섬광 → 식음
  const sealC = (q) => (q <= 0 ? C.YH : q <= 2 ? C.Y : q <= 5 ? C.RH : q <= 9 ? C.R : C.RD);
  if (f <= 15) {
    const c1 = sealC(f), c2 = sealC(f + 1);
    const rot = (f >> 1) * (TAU / MANSIONS) * 0.5;
    const dashed = f >= 11;
    p.shade(-26, -26, 26, 26, (x, y) => {
      const d = Math.hypot(x, y);
      const a = Math.atan2(y, x);
      const L = Math.floor(((a + Math.PI) / TAU) * d * TAU);
      if (dashed && L % 4 >= 2) return;
      if (Math.abs(d - 12) < 0.5) return c1;
      if (Math.abs(d - 22) < 0.5) return c2;
      if (f <= 1 && Math.abs(d - 23) < 0.5) return C.OUT;
    });
    // 28 눈금: 15~19px 반지름 위 곧은 1px 선(네 방위 머리는 안쪽까지 길게)
    for (let k = 0; k < MANSIONS; k++) {
      if (dashed && k % 2) continue;
      const a = rot + (k / MANSIONS) * TAU, ca = Math.cos(a), sa = Math.sin(a);
      const r0 = isHead(k) ? 14 : 16;
      p.line(ca * r0, sa * r0, ca * 19, sa * 19, isHead(k) ? c1 : sealC(f + 2));
    }
  }
  // 천문도 네 방위 별(사신: 청룡·현무·백호·주작 자리) — 바깥 원 밖 r=26
  if (f <= 12) for (let k = 0; k < 4; k++) {
    const a = (k * TAU) / 4;
    star(p, Math.cos(a) * 27, Math.sin(a) * 27, f <= 1 ? 3 : f <= 6 ? 2 : 1, f <= 6 ? C.YH : C.RH, f <= 3 ? C.Y : f <= 8 ? C.RH : C.R, f <= 1 ? 1 : 0);
  }
  // 섬광(f0~f3)
  const arm = [20, 13, 8, 4][f] ?? 0;
  if (arm) {
    for (let d = -arm; d <= arm; d++) {
      const c = Math.abs(d) <= arm * 0.45 ? C.YH : C.Y;
      p.px(d, 0, c); p.px(0, d, c);
    }
    const dg = Math.round(arm * 0.45);
    for (let d = 1; d <= dg; d++) for (const [sx, sy] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) p.px(sx * d, sy * d, f <= 1 ? C.Y : C.RH);
    p.circle(0, 0, f === 0 ? 3.5 : 2.2, C.YH);
  } else if (f <= 13) {
    star(p, 0, 0, f <= 7 ? 2 : 1, f <= 7 ? C.Y : C.RH, f <= 7 ? C.RH : C.R);
  }
  void lerp; void rand;
}
