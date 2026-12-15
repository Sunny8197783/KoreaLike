// 명두(明斗) M7 공용: 색 · 빛줄기 마디(타일) 기하.
// 빛줄기는 길이가 202~532px 라 한 장에 못 그린다 → 짧은 마디(타일)를 방향마다 1배로 따로 그리고, 코드가 마디를 이어 붙인다.
//   방향 d(0..DIRS-1, 0 = 동쪽, 시계 +)의 마디 벡터 S_d = (round(T·cos θ), round(T·sin θ)), θ = d·2π/DIRS.
//   S_d 는 정수 벡터라 마디 k 는 마디 0 을 정확히 정수 픽셀만큼 민 것 → 이음매 없이 이어진다(무늬는 S_d 축 기준).
//   시트 피벗 = 마디 시작 + H_d, H_d = (floor(S.x/2), floor(S.y/2)) — 캔버스를 마디 가운데에 두어 시트를 작게.
//   코드: 마디 k 를 a + S_d·k + H_d 에 그린다(k = 0..n-1, n = round(L/|S_d|)), 끝 마디(tip)는 a + S_d·n + H_d.
import { hex } from "../../vendor/pixelfx/src/core/index.js";

export const C = {
  D: hex("#6a4a12"),   // hw0 놋쇠 그늘·바깥 받침
  GD: hex("#a97c1b"),  // hw1 놋쇠
  Y: hex("#e8b931"),   // hw2 금빛
  YL: hex("#f5d66b"),  // hw3 밝은 금
  YH: hex("#fff1b8"),  // hw4 황백
  W: hex("#f2ece0"),   // bk1 흰 빛(백 무구 — allow_white)
  R: hex("#c8322d"),   // jk2 거울 술(매듭)
};

export const DIRS = 32;
export const T = 16;

/** 방향 각(라디안) → 마디 정보 { S:[x,y], L:|S|, ux, uy (단위), H:[x,y], k (부축 보정: 1px 줄이 한 칸이 되게) } */
export function seg(angle) {
  const Sx = Math.round(T * Math.cos(angle)), Sy = Math.round(T * Math.sin(angle));
  const L = Math.hypot(Sx, Sy), ux = Sx / L, uy = Sy / L;
  return { S: [Sx, Sy], L, ux, uy, H: [Math.floor(Sx / 2), Math.floor(Sy / 2)], k: Math.max(Math.abs(ux), Math.abs(uy)) };
}

/** 화가 지역 좌표(화가가 angle 만큼 돌려 놓은) → 화면 방향 좌표(피벗 기준) */
export function toScreen(lx, ly, angle) {
  const c = Math.cos(angle), s = Math.sin(angle);
  return [lx * c - ly * s, lx * s + ly * c];
}

export const fract = (x) => x - Math.floor(x);
export const pmod = (x, m) => x - Math.floor(x / m) * m;
