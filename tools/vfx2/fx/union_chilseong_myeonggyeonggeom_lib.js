// 칠성명경검(결합: 이십팔수검 + 일월명두) M7 공용: 색 · 화면 격자 도우미 · 별 십자.
// 결합 = 사인참사검의 붉은 곧은 검기(적) + 명두의 놋쇠 거울 빛(황·백). 칠성(북두 일곱 별)이 둘을 잇는다.
// 시트마다 6색 이하로 아래에서 골라 쓴다. 흰 #f2ece0 은 명두(백 무구) 쪽 빛에만 — 작업에 allow_white.
import { hex } from "../../vendor/pixelfx/src/core/index.js";

export const C = {
  OUT: hex("#1a1a1a"), // hk 외곽(잡귀 회색 무리 위에서 읽히게)
  RK: hex("#561318"),  // jk0 가장 어두운 적
  RD: hex("#8c1f22"),  // jk1 적 그늘
  R: hex("#c8322d"),   // jk2 적
  RH: hex("#e4604f"),  // jk3 적 밝음
  D: hex("#6a4a12"),   // hw0 놋쇠 그늘
  GD: hex("#a97c1b"),  // hw1 놋쇠
  Y: hex("#e8b931"),   // hw2 금
  YL: hex("#f5d66b"),  // hw3 밝은 금
  YH: hex("#fff1b8"),  // hw4 황백
  W: hex("#f2ece0"),   // bk1 흰 거울빛(allow_white)
};

/** 방향 각 A 로 local(+x 앞) → 화면 좌표. 회전은 그리기 전에 직접(화면 격자에서 새로 래스터). */
export function rot(A) {
  const cs = Math.cos(A), sn = Math.sin(A);
  return {
    cs, sn,
    toS: (x, y) => [x * cs - y * sn, x * sn + y * cs],
    toL: (x, y) => [x * cs + y * sn, -x * sn + y * cs],
  };
}

/** 화면에 똑바로 선 십자 별: 가운데 c0, 팔 길이 arm(1팔 = c1, 끝 = c2), diag 가 참이면 대각 1px(c2). */
export function star(p, X, Y, arm, c0, c1, c2, diag = false) {
  X = Math.round(X); Y = Math.round(Y);
  p.px(X, Y, c0);
  for (let d = 1; d <= arm; d++) {
    const c = d === 1 ? c1 : d === arm ? c2 : c1;
    p.px(X + d, Y, c); p.px(X - d, Y, c); p.px(X, Y + d, c); p.px(X, Y - d, c);
  }
  if (diag) for (const [dx, dy] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) p.px(X + dx, Y + dy, c2);
}

/** 북두칠성 국자 꼴(손잡이 3 · 꺾임 1 · 국자 3) — 단위 길이 기준 local 점(+x 앞). */
export const DIPPER = [[0.0, -0.06], [0.17, -0.09], [0.35, -0.09], [0.53, -0.04], [0.56, 0.13], [0.82, 0.14], [0.8, -0.06]];
export const DIPPER_LINKS = [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6], [6, 3]];

/** 원 위 칠성 자리(위에서 시계 방향 일곱 칸). */
export const sevenAngles = (ph = 0) => Array.from({ length: 7 }, (_, k) => -Math.PI / 2 + ph + (k * Math.PI * 2) / 7);
