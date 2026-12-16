// 이십팔수검(evo_isippalsugeom) M7 공용 도구: 색(사인참사검 M7 과 같은 6색 — 같은 집안), 별 모양, 번개 길, 28수 별자리 배치.
// 사인참사검 원본(sainsageom_*.js)은 고치지 않는다. 이 파일만 이십팔수검 시트들이 나눠 쓴다.
import { hex, clamp, lerp, rand, TAU } from "../../vendor/pixelfx/src/core/index.js";

// 외곽 먹 · 적 3단 · 황 · 황백(뜨거운 심). 백(#f2ece0)은 흰 무구 전용이라 쓰지 않는다.
export const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"), Y: hex("#e8b931"), YH: hex("#fff1b8"),
};

/** 별 하나(화면 격자에 바로 선 십자): arm = 팔 길이, diag = 대각 팔, 심은 황백. */
export function star(p, X, Y, arm, cCore = C.YH, cArm = C.Y, diag = 0, cDiag = C.Y) {
  X = Math.round(X); Y = Math.round(Y);
  p.px(X, Y, cCore);
  for (let d = 1; d <= arm; d++) {
    const c = d === 1 && arm >= 3 ? cCore : cArm;
    p.px(X + d, Y, c); p.px(X - d, Y, c); p.px(X, Y + d, c); p.px(X, Y - d, c);
  }
  for (let d = 1; d <= diag; d++) {
    p.px(X + d, Y + d, cDiag); p.px(X - d, Y + d, cDiag); p.px(X + d, Y - d, cDiag); p.px(X - d, Y - d, cDiag);
  }
}

/** 하늘(0,-H) → 땅(0,-g) 번개 길: 좌우로 번갈아 꺾이는 점(결정적). 가운데가 가장 크게 흔들리고 양 끝은 축에 붙는다. */
export function boltPath(H, seed, k = 0, g = 2) {
  const pts = [[0, -H]];
  let y = -H, i = 0, side = rand(seed, k, 9) < 0.5 ? -1 : 1;
  while (true) {
    y += lerp(6, 10, rand(seed, k, i, 1));
    if (y >= -g - 4) break;
    const u = (y + H) / (H - g);
    const env = Math.sin(Math.PI * clamp(u, 0, 1));
    pts.push([Math.round(side * lerp(1.5, 4.5, rand(seed, k, i, 2)) * (0.35 + 0.65 * env)), Math.round(y)]);
    side = -side;
    i++;
  }
  pts.push([0, -g]);
  return pts;
}

/** 꺾인 길 그리기(세로 위주 → 가로로 dx 만큼 비켜 그어 굵기를 낸다). dash(u) 가 0 이면 그 마디를 건너뛴다. */
export function drawPath(p, pts, dx, c, dash) {
  for (let j = 1; j < pts.length; j++) {
    if (dash && !dash(j)) continue;
    p.line(pts[j - 1][0] + dx, pts[j - 1][1], pts[j][0] + dx, pts[j][1], c);
  }
}

/** 28수: 네 방위(동 청룡 · 북 현무 · 서 백호 · 남 주작) × 일곱 별자리. k = 0..27 의 각도(라디안, 화면 기준, 동쪽 0 에서 시계 방향). */
export const MANSIONS = 28;
export const mansionAng = (k, off = 0) => off + (k / MANSIONS) * TAU;
/** 방위의 첫 별자리(각 칠수의 머리)인가 — 크게 그린다. */
export const isHead = (k) => k % 7 === 0;

/** 별자리 하나의 작은 별 무늬(2~4 별, 접선 방향으로 늘어선 지그재그). 반환: 접선(t)·법선(n) px 쌍 목록. */
export function mansionShape(seed, k) {
  const n = 2 + Math.floor(rand(seed, k, 31) * 3);          // 2~4 별
  const out = [];
  let t = -((n - 1) * 3.5) / 2;
  for (let i = 0; i < n; i++) {
    out.push([Math.round(t), Math.round((rand(seed, k, i, 32) - 0.5) * 5)]);
    t += lerp(3, 4.5, rand(seed, k, i, 33));
  }
  return out;
}
