// 일월명두(日月明斗, 명두 진화) M7 공용: 색 · 별/해 도장 · 마디 기하(명두 공용 그대로 가져온다 — 이어 붙이기 계약이 같다).
// 명두의 놋쇠·금빛 가족 그대로 + 진화 표지 두 가지:
//   ① 해(日) = 붉은 해 원반(#c8322d, 일월오봉도의 붉은 해) · 달(月) = 흰 달 원반(#f2ece0).
//   ② 빛줄기가 '꼬인 금줄'(새끼줄처럼 두 가닥이 꼬인 빛 밧줄) — 해 가닥(금)과 달 가닥(흰)이 꼬이며 앞으로 흐른다.
// 마디(타일) 계약은 myeongdu_common.js 와 같다(32 방향, |S| ≈ 16px, 피벗 = 마디 시작 + H_d) — arch_beam.gd 가 그대로 이어 붙인다.
import { hex } from "../../vendor/pixelfx/src/core/index.js";
export { seg, toScreen, pmod, fract, DIRS, T } from "./myeongdu_common.js";

export const C = {
  D: hex("#6a4a12"),   // hw0 놋쇠 그늘 · 먹 받침
  GD: hex("#a97c1b"),  // hw1 놋쇠
  Y: hex("#e8b931"),   // hw2 금빛
  YL: hex("#f5d66b"),  // hw3 밝은 금
  YH: hex("#fff1b8"),  // hw4 황백
  W: hex("#f2ece0"),   // bk1 흰 빛 · 달(백 무구 — allow_white)
  R: hex("#c8322d"),   // jk2 붉은 해
  RD: hex("#8c1f22"),  // jk1 해 그늘
};

/** 화면 축 별(십자 + 대각): (dx, dy) 정수 → 색. arm 가로세로 팔, diag 대각 팔. */
export function starAt(dx, dy, arm, diag) {
  if (dx === 0 && dy === 0) return C.W;
  if (dx === 0 || dy === 0) {
    const d = Math.abs(dx) + Math.abs(dy);
    if (d <= arm) return d <= Math.max(1, arm * 0.3) ? C.W : d <= arm * 0.65 ? C.YH : C.Y;
  }
  if (diag > 0 && Math.abs(dx) === Math.abs(dy) && Math.abs(dx) <= diag) return Math.abs(dx) === 1 ? C.YH : C.Y;
}

/** 별 + (ink) 놋쇠 그늘 1px 받침 */
export function starInk(dx, dy, arm, diag, ink) {
  const c = starAt(dx, dy, arm, diag);
  if (c || !ink) return c;
  if (Math.abs(dx) + Math.abs(dy) > arm + 1) return;
  for (const [ex, ey] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (starAt(dx + ex, dy + ey, arm, diag)) return C.D;
}
